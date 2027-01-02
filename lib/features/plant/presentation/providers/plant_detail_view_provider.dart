import 'dart:async';

import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/time/local_day_provider.dart';
import 'package:commonplant_frontend/features/plant/domain/entities/plant_detail.dart';
import 'package:commonplant_frontend/features/plant/plant_detail_lookup.dart';
import 'package:commonplant_frontend/features/plant/presentation/fixtures/plant_detail_fixture.dart';
import 'package:commonplant_frontend/features/plant/presentation/mappers/plant_detail_view_mapper.dart';
import 'package:commonplant_frontend/features/plant/presentation/models/plant_detail_view_data.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_delete_controller.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_detail_remote_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_list_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_place_code_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef PlantDetailViewRequest = ({String plantId, String? placeCode});

final plantDetailViewProvider = Provider.autoDispose
    .family<AsyncValue<PlantDetailViewData?>, PlantDetailViewRequest>((
      ref,
      request,
    ) {
      if (!ref.watch(useRemoteApiProvider)) {
        return AsyncData(ref.watch(plantLocalDetailViewProvider(request)));
      }
      if (ref.watch(
        closingDeletedPlantIdsProvider.select(
          (ids) => ids.contains(request.plantId),
        ),
      )) {
        return const AsyncData(null);
      }

      final state = ref
          .watch(plantRemoteDetailViewProvider(request))
          .unwrapPrevious();
      // 화면을 처음 열 때만 이전 방문의 부분 실패를 재시도한다. 닫은 뒤 도착한 응답도 포함한다.
      if (ref.isFirstBuild && state.asData?.value?.hasLookupFailure == true) {
        scheduleMicrotask(() {
          if (ref.mounted && !ref.isPaused) {
            ref.read(retryPlantDetailProvider)(request);
          }
        });
      }
      return state;
    });

final plantLocalDetailViewProvider =
    Provider.family<PlantDetailViewData, PlantDetailViewRequest>((
      ref,
      request,
    ) {
      final plant = ref
          .watch(plantListProvider)
          .where((plant) => plant.id == request.plantId)
          .firstOrNull;
      return plantDetailFixture(
        placeCode: request.placeCode,
        localPlant: plant,
      );
    });

typedef _PlantDetailLookup = ({
  PlantDetail detail,
  String? placeCode,
  bool placeLookupFailed,
});

// 화면을 닫은 뒤 도착한 부분 실패도 다음 진입 시 한 번만 재시도하도록 보관한다.
final _plantDetailLookupProvider =
    FutureProvider.family<_PlantDetailLookup, PlantDetailViewRequest>((
      ref,
      request,
    ) async {
      final detail = await ref.watch(
        remotePlantDetailProvider(request.plantId).future,
      );
      var placeCode = _nonBlank(request.placeCode) ?? _nonBlank(detail.placeId);
      var placeLookupFailed = false;

      if (placeCode == null && detail.name.trim().isNotEmpty) {
        try {
          placeCode = await ref.watch(
            remotePlantPlaceCodeProvider(request.plantId).future,
          );
        } on ApiException catch (error) {
          if (!canSkipPlantDetailLookup(error)) {
            rethrow;
          }
          placeLookupFailed = true;
        }
      }

      return (
        detail: detail,
        placeCode: placeCode,
        placeLookupFailed: placeLookupFailed,
      );
    }, retry: (retryCount, error) => null);

// 물주기와 같은 현지 자정을 구독하되 화면을 닫으면 시계 구독만 해제한다.
final plantRemoteDetailViewProvider = FutureProvider.autoDispose
    .family<PlantDetailViewData?, PlantDetailViewRequest>((ref, request) {
      final lookup = _plantDetailLookupProvider(request);
      final response = ref.watch(lookup.future);
      final cached = ref.read(lookup).unwrapPrevious().asData?.value;
      final today = ref.watch(localDayProvider);

      PlantDetailViewData? toView(_PlantDetailLookup value) =>
          mapPlantDetailToViewData(
            detail: value.detail,
            placeCode: value.placeCode,
            placeLookupFailed: value.placeLookupFailed,
            now: today,
          );

      return cached == null ? response.then(toView) : toView(cached);
    }, retry: (retryCount, error) => null);

final retryPlantDetailProvider = Provider((ref) {
  return (PlantDetailViewRequest request) {
    final provider = plantRemoteDetailViewProvider(request);
    final state = ref.read(provider);
    if (state.isLoading) return;
    final detail = state.asData?.value;
    if (state.hasError || detail?.nameLookupFailed == true) {
      ref.invalidate(remotePlantDetailProvider(request.plantId));
    }
    if (detail?.placeLookupFailed == true ||
        (state.hasError && _nonBlank(request.placeCode) == null)) {
      invalidateRemotePlantPlaceCode(ref, request.plantId);
    }
    ref.invalidate(provider);
  };
});

String? _nonBlank(String? value) {
  final normalized = value?.trim();
  return normalized == null || normalized.isEmpty ? null : normalized;
}
