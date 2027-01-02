import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/place/presentation/fixtures/place_detail_fixture.dart';
import 'package:commonplant_frontend/features/place/presentation/mappers/place_detail_view_mapper.dart';
import 'package:commonplant_frontend/features/place/presentation/models/place_detail_role.dart';
import 'package:commonplant_frontend/features/place/presentation/models/place_detail_view_data.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_detail_remote_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_exit_controller.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_detail_remote_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_form_edit_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_list_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef PlaceDetailViewRequest = ({String placeId, PlaceDetailRole? role});

final placeDetailViewProvider =
    Provider.family<AsyncValue<PlaceDetailViewData?>, PlaceDetailViewRequest>((
      ref,
      request,
    ) {
      if (!ref.watch(useRemoteApiProvider)) {
        return AsyncData(ref.watch(placeLocalDetailViewProvider(request)));
      }

      return ref.watch(placeRemoteDetailViewProvider(request)).unwrapPrevious();
    });

final placeLocalDetailViewProvider =
    Provider.family<PlaceDetailViewData, PlaceDetailViewRequest>((
      ref,
      request,
    ) {
      return placeDetailFixture(request.placeId, role: request.role);
    });

final placeRemoteDetailViewProvider =
    FutureProvider.family<PlaceDetailViewData?, PlaceDetailViewRequest>((
      ref,
      request,
    ) async {
      final detail = await ref.watch(
        placeDetailProvider(request.placeId).future,
      );

      // 애칭은 보조 정보다. 목록 로딩·오류 또는 페이지 밖 식물이 상세를 막지 않는다.
      if (!ref.mounted ||
          !detail.plants.any((plant) => plant.displayName == null)) {
        return mapPlaceDetailToViewData(detail);
      }
      final plants = ref.watch(remotePlantListProvider).asData?.value;
      return mapPlaceDetailToViewData(
        detail,
        namesById: {
          for (final plant in plants ?? const <PlantSummary>[])
            plant.id: plant.name,
        },
      );
    }, retry: (retryCount, error) => null);

void invalidatePlaceDetailView(WidgetRef ref, PlaceDetailViewRequest request) {
  ref.invalidate(placeDetailProvider(request.placeId));
  ref.invalidate(placeRemoteDetailViewProvider(request));
}

void refreshPlaceOnResume(WidgetRef ref, String placeId) {
  if (!ref.read(useRemoteApiProvider) ||
      !ref.read(userDataSessionProvider).isActive ||
      ref.read(placeExitControllerProvider).isSubmitting) {
    return;
  }
  // 상세 요청 중에도 다음 편집에서는 대표 사진을 다시 확인한다.
  ref.invalidate(placeSummaryProvider(placeId));
  final detail = placeDetailProvider(placeId);
  final current = ref.read(detail);
  if (current.isLoading) return;

  // 이전에 열어 본 식물의 수정 초안이 다른 멤버의 사진과 날짜를 덮어쓰지 않게 한다.
  // 상세와 수정 정보는 다시 진입할 때 읽고, 다른 장소의 캐시는 유지한다.
  if (current.asData?.value case final cached?) {
    for (final plant in cached.plants) {
      ref.invalidate(remotePlantDetailProvider(plant.id));
      ref.invalidate(remotePlantEditInfoProvider(plant.id));
    }
  }
  ref.invalidate(detail);
}
