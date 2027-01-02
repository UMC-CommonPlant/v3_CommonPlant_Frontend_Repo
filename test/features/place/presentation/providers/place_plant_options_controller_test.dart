import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/place/domain/entities/place_detail.dart';
import 'package:commonplant_frontend/features/place/presentation/mappers/place_detail_view_mapper.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_plant_list_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_plant_options_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('같은 날짜면 애칭과 원래 순서로 구별하고 기록 없는 식물은 뒤에 둔다', () {
    final data = mapPlaceDetailToViewData(
      const PlaceDetail(
        code: 'place',
        name: '거실',
        address: '',
        isOwner: true,
        members: [],
        plants: [
          PlacePlant(id: '1', nickname: '나리', lastWateredDate: '2026-12-01'),
          PlacePlant(id: '2', nickname: '가지'),
          PlacePlant(id: '3', nickname: '고사리', lastWateredDate: '2026-12-01'),
          PlacePlant(id: '4', nickname: '고사리', lastWateredDate: '2026-12-01'),
        ],
      ),
    )!;
    final original = [
      for (final plant in data.plants) PlacePlantRow(plant, null),
    ];
    for (final sort in [PlacePlantSort.newest, PlacePlantSort.oldest]) {
      final result = PlacePlantOptions(sort: sort).apply(original);
      expect(result.map((r) => r.plant.id), ['3', '4', '1', '2']);
    }
    for (final sort in PlacePlantSort.values) {
      for (final filtered in [true, false]) {
        final options = PlacePlantOptions(sort: sort, unrecordedOnly: filtered);
        expect(options.resultCount(original), options.apply(original).length);
        expect(options.resultCount(original), filtered ? 1 : 4);
      }
    }
    expect(original.map((r) => r.plant.id), ['1', '2', '3', '4']);
  });

  test('장소와 세션에 따라 조회 조건을 분리한다', () {
    final container = ProviderContainer.test();
    final a = placePlantOptionsProvider('a');
    final b = placePlantOptionsProvider('b');
    container.listen(a, (_, _) {});
    container.read(a.notifier)
      ..changeSort(PlacePlantSort.newest)
      ..filterUnrecorded(true);
    expect(container.read(a).unrecordedOnly, isTrue);
    expect(container.read(b).unrecordedOnly, isFalse);
    expect(container.read(b).sort, PlacePlantSort.original);
    container.read(userDataSessionProvider.notifier).start();
    expect(container.read(a).unrecordedOnly, isFalse);
    expect(container.read(a).sort, PlacePlantSort.original);
  });
}
