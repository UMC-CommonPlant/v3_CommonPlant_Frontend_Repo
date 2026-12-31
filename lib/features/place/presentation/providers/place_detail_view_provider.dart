import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/place/presentation/fixtures/place_detail_fixture.dart';
import 'package:commonplant_frontend/features/place/presentation/mappers/place_detail_view_mapper.dart';
import 'package:commonplant_frontend/features/place/presentation/models/place_detail_role.dart';
import 'package:commonplant_frontend/features/place/presentation/models/place_detail_view_data.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_detail_remote_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_exit_controller.dart';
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
  final detail = placeDetailProvider(placeId);
  if (!ref.read(detail).isLoading) ref.invalidate(detail);
}
