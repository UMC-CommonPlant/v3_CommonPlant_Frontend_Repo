import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/features/place/data/mappers/place_mapper.dart';
import 'package:commonplant_frontend/features/place/domain/entities/place_detail.dart';
import 'package:commonplant_frontend/features/place/domain/repositories/place_repository.dart';
import 'package:commonplant_frontend/features/place/place_repository_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/models/place_detail_role.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_detail_view_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_list_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/user_data_session.dart';

void main() {
  group('placeDetailViewProvider', () {
    for (final fails in [false, true]) {
      test('학명이 없는 식물은 ID로 구분하고 목록 조회 실패($fails)에도 물주기를 유지한다', () async {
        final detail = placeDetailFromResponse({
          'result': {
            'name': '거실',
            'plantList': [
              {
                'plantId': 8,
                'scientificNameKo': null,
                'lastWateredDate': '2026-12-15',
              },
              {'plantId': 9, 'scientificNameKo': ' '},
              {'plantId': 10, 'scientificNameEn': 'Iris'},
              {'plantId': 11, 'nickname': '햇살'},
            ],
          },
        }, fallbackCode: 'P');
        var calls = 0;
        final container = ProviderContainer(
          overrides: [
            authenticatedUserDataSession,
            useRemoteApiProvider.overrideWithValue(true),
            placeRepositoryProvider.overrideWithValue(
              _StaticPlaceRepository(detail),
            ),
            remotePlantListProvider.overrideWith((ref) async {
              calls++;
              if (fails) throw const ApiException(message: '조회 실패');
              return const [
                PlantSummary(id: '80', name: '다른 식물'),
                PlantSummary(id: '8', name: '새싹'),
              ];
            }),
          ],
        );
        addTearDown(container.dispose);
        final view = placeRemoteDetailViewProvider((placeId: 'P', role: null));
        container.listen(view, (_, _) {});
        await container.read(view.future);
        await container.pump();
        final plants = (await container.read(view.future))!.plants;
        expect(plants.map((p) => p.name), [
          fails ? '식물 #8' : '새싹',
          '식물 #9',
          'Iris',
          '햇살',
        ]);
        expect(plants.first.species, '학명 정보 없음');
        expect(plants.first.dateLabel, '2026.12.15');
        expect(plants.first.canWater, isTrue);
        expect(calls, 1);
      });
    }

    test('식별자가 없는 장소 식물은 임의로 복구하지 않는다', () {
      for (final id in [null, '   ', false]) {
        expect(
          () => placePlantFromJson({'plantId': id, 'nickname': '새싹'}),
          throwsA(isA<ApiException>()),
        );
      }
    });

    test('local mode는 fixture 상세를 즉시 반환한다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final state = container.read(
        placeDetailViewProvider((
          placeId: 'place-1',
          role: PlaceDetailRole.member,
        )),
      );

      final detail = state.requireValue;
      expect(detail?.name, '스윗 홈_거실');
      expect(detail?.role, PlaceDetailRole.member);
    });

    test('remote mode는 API 상세만 ViewData로 변환한다', () async {
      final repository = _StaticPlaceRepository(
        const PlaceDetail(
          code: 'remote-place',
          name: '옥상 정원',
          address: '서울시 노원구 광운로 20',
          isOwner: false,
          members: [
            PlaceMember(name: '커먼맘', nanoId: 'owner-id', isOwner: true),
          ],
          plants: [],
        ),
      );
      final container = ProviderContainer(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          placeRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);

      final request = (placeId: 'remote-place', role: PlaceDetailRole.leader);
      await container.read(placeRemoteDetailViewProvider(request).future);

      final detail = container
          .read(placeDetailViewProvider(request))
          .requireValue;

      expect(detail?.name, '옥상 정원');
      expect(detail?.address, '서울시 노원구 광운로 20');
      expect(detail?.role, PlaceDetailRole.member);
      expect(detail?.friends.single.name, '커먼맘');
      expect(detail?.friends.single.id, 'owner-id');
      expect(detail?.friends.single.isOwner, isTrue);
      expect(detail?.friends.single.toProfile().isOwner, isTrue);
      expect(detail?.plants, isEmpty);
      expect(repository.fetchCalls, 1);
    });

    test('remote mode에서 빈 summary는 null data로 표시한다', () async {
      final repository = _StaticPlaceRepository(
        const PlaceDetail(
          code: 'empty-place',
          name: '',
          address: '',
          isOwner: false,
          members: [],
          plants: [],
        ),
      );
      final container = ProviderContainer(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          placeRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);

      final request = (placeId: 'empty-place', role: null);
      await container.read(placeRemoteDetailViewProvider(request).future);

      expect(
        container.read(placeDetailViewProvider(request)).requireValue,
        isNull,
      );
    });
  });
}

class _StaticPlaceRepository extends Fake implements PlaceRepository {
  _StaticPlaceRepository(this.detail);

  final PlaceDetail detail;
  int fetchCalls = 0;

  @override
  Future<PlaceDetail> fetchPlaceDetail(String code) async {
    fetchCalls++;
    return detail;
  }
}
