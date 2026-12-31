import 'package:commonplant_frontend/features/place/domain/entities/place_detail.dart';
import 'package:commonplant_frontend/features/place/presentation/mappers/place_detail_view_mapper.dart';
import 'package:commonplant_frontend/features/place/presentation/models/place_detail_role.dart';
import 'package:commonplant_frontend/features/place/presentation/models/place_detail_view_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('remote 상세를 fixture 없이 ViewData로 변환한다', () {
    final detail = mapPlaceDetailToViewData(
      const PlaceDetail(
        code: 'remote-place',
        name: '옥상 정원',
        address: '서울시 성북구',
        isOwner: true,
        members: [
          PlaceMember(name: '커먼맘', imageUrl: 'https://example.com/user.png'),
        ],
        plants: [
          PlacePlant(
            id: '1',
            scientificNameKo: '몬스테라',
            scientificNameEn: 'Monstera deliciosa',
            registeredAt: '2026-06-30T16:55:51',
            lastWateredDate: '2026-06-29',
            imageUrl: 'https://example.com/plant.png',
            memo: '새 잎',
          ),
        ],
      ),
    );

    expect(detail?.name, '옥상 정원');
    expect(detail?.address, '서울시 성북구');
    expect(detail?.role, PlaceDetailRole.leader);
    expect(detail?.friends.single.name, '커먼맘');
    expect(detail?.friends.single.imageUrl, 'https://example.com/user.png');
    expect(detail?.plants.single.name, '몬스테라');
    expect(detail?.plants.single.species, 'Monstera deliciosa');
    expect(detail?.plants.single.description, '새 잎');
    expect(detail?.plants.single.dDayLabel, '마지막 물주기');
    expect(detail?.plants.single.dateLabel, '2026.06.29');
    expect(detail?.plants.single.imageUrl, 'https://example.com/plant.png');
  });

  test('장소 목록 등록일은 시차로 전날이나 다음 해가 되어도 API의 날짜를 유지한다', () {
    final plants = _mapPlants(const [
      PlacePlant(id: '1', registeredAt: '2024-02-29T00:01:00+09:00'),
      PlacePlant(id: '2', registeredAt: '2026-12-31T23:59:59.123456789-04:00'),
    ]);

    expect(plants.map((plant) => plant.dateLabel), [
      '2024.02.29',
      '2026.12.31',
    ]);
    expect(plants.map((plant) => plant.dDayLabel), ['등록일', '등록일']);
  });

  test('유효하지 않은 등록일은 다음 달이나 원문으로 표시하지 않는다', () {
    final plants = _mapPlants(const [
      PlacePlant(id: '1', registeredAt: '2025-02-29T19:00:00'),
      PlacePlant(id: '2', registeredAt: '2025-04-31'),
      PlacePlant(id: '3', registeredAt: 'invalid'),
    ]);

    expect(plants, hasLength(3));
    for (final plant in plants) {
      expect(plant.dateLabel, isNull, reason: plant.id);
      expect(plant.dDayLabel, isNull, reason: plant.id);
    }
  });

  test('잘못된 물주기 기록은 등록일로 대체하고 실제 윤일의 물주기는 유지한다', () {
    final plants = _mapPlants(const [
      PlacePlant(
        id: '1',
        registeredAt: '2024-02-29',
        lastWateredDate: '2025-02-29',
      ),
      PlacePlant(id: '2', lastWateredDate: '2024-02-29T00:01:00+09:00'),
    ]);

    expect(plants.first.lastWateredDate, isNull);
    expect(plants.first.dateLabel, '2024.02.29');
    expect(plants.first.dDayLabel, '등록일');
    expect(plants.last.lastWateredDate, '2024-02-29');
    expect(plants.last.dateLabel, '2024.02.29');
    expect(plants.last.dDayLabel, '마지막 물주기');
  });
}

List<PlaceDetailPlantItem> _mapPlants(List<PlacePlant> plants) {
  return mapPlaceDetailToViewData(
    PlaceDetail(
      code: 'place',
      name: '정원',
      address: '',
      isOwner: true,
      members: const [],
      plants: plants,
    ),
  )!.plants;
}
