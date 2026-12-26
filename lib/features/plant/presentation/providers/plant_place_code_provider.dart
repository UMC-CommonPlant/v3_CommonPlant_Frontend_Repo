import 'package:commonplant_frontend/features/place/place_feature_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_detail_remote_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final remotePlantPlaceCodeProvider = FutureProvider.family<String?, String>((
  ref,
  plantId,
) async {
  final normalizedPlantId = plantId.trim();
  if (normalizedPlantId.isEmpty) {
    return null;
  }

  final places = await ref.watch(userPlaceSummariesProvider.future);

  for (final place in places) {
    final detail = await ref.watch(placeDetailProvider(place.id).future);
    final containsPlant = detail.plants.any(
      (plant) => plant.id.trim() == normalizedPlantId,
    );

    if (containsPlant) {
      final code = detail.code.trim();
      return code.isEmpty ? place.id.trim() : code;
    }
  }

  return null;
}, retry: (retryCount, error) => null);

void invalidateRemotePlantPlaceCode(Ref ref, String plantId) {
  // 목록과 장소 상세는 다른 화면과 공유하므로 실패한 캐시만 갱신한다.
  if (ref.exists(userPlaceSummariesProvider)) {
    final places = ref.read(userPlaceSummariesProvider);
    if (places.hasError) {
      ref.invalidate(userPlaceSummariesProvider);
    } else {
      for (final place in places.value ?? const []) {
        final provider = placeDetailProvider(place.id);
        if (ref.exists(provider) && ref.read(provider).hasError) {
          ref.invalidate(provider);
          break;
        }
      }
    }
  }
  ref.invalidate(remotePlantPlaceCodeProvider(plantId));
}
