import 'package:commonplant_frontend/features/place/presentation/models/place_detail_view_data.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_detail_view_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_plant_watering_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef PlacePlantSource = ({
  String placeId,
  List<PlaceDetailPlantItem> plants,
  PlaceDetailViewRequest? detailRequest,
});

class PlacePlantRow {
  const PlacePlantRow(this.plant, this.localDate);

  final PlaceDetailPlantItem plant;
  final String? localDate;

  String? get lastWateredDate => localDate ?? plant.lastWateredDate;
}

class PlacePlantOverview {
  const PlacePlantOverview(this.rows, this.today);

  final List<PlacePlantRow> rows;
  final String today;

  int get wateredCount =>
      rows.where((row) => row.lastWateredDate == today).length;
}

// 카드와 집계는 같은 식물 ID, 현지 날짜, 저장 완료된 기록만 사용한다.
final placePlantOverviewProvider = Provider.autoDispose
    .family<PlacePlantOverview, PlacePlantSource>((ref, source) {
      final today = ref.watch(wateringTodayProvider);
      final rows = <PlacePlantRow>[];
      final seen = <String>{};
      for (final plant in source.plants) {
        if (!seen.add(plant.id)) continue;
        final localDate = plant.canWater
            ? ref.watch(
                placePlantWateringControllerProvider((
                  placeId: source.placeId,
                  plantId: plant.id,
                )).select((state) => state.localDate),
              )
            : null;
        rows.add(PlacePlantRow(plant, localDate));
      }
      return PlacePlantOverview(List.unmodifiable(rows), today);
    });
