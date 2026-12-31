import 'dart:async';

import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/place/domain/entities/place_detail.dart';
import 'package:commonplant_frontend/features/place/domain/repositories/place_repository.dart';
import 'package:commonplant_frontend/features/place/place_feature_provider.dart';
import 'package:commonplant_frontend/features/place/place_repository_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_detail_remote_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_form_controller.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_list_provider.dart';
import 'package:commonplant_frontend/features/plant/domain/entities/plant_detail.dart';
import 'package:commonplant_frontend/features/plant/domain/repositories/plant_repository.dart';
import 'package:commonplant_frontend/features/plant/plant_repository_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/fixtures/plant_registration_place_fixture.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_detail_remote_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_form_controller.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_form_edit_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_form_state.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_list_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_registration_place_provider.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/user_data_session.dart';

const _plant = '7';
const _place = 'place-1';

void main() {
  test('등록 전 장소를 확인하는 동안 폼이 폐기되면 새 식물 등록을 시작하지 않는다', () async {
    final repository = _DelayedSaveRepository(true)..save.complete();
    final checking = Completer<List<PlaceSummary>>();
    var reads = 0;
    final container = ProviderContainer.test(
      overrides: [
        authenticatedUserDataSession,
        useRemoteApiProvider.overrideWithValue(true),
        plantRepositoryProvider.overrideWithValue(repository),
        userPlaceSummariesProvider.overrideWith((ref) async {
          if (++reads == 1) return [repository._summary];
          return checking.future;
        }),
      ],
    );
    final form = plantFormControllerProvider(
      const PlantFormArgs(plantId: null, placeId: _place),
    );
    final visit = container.listen(form, (_, _) {});
    await container.read(plantRegistrationPlaceProvider.future);
    await container.pump();
    final controller = container.read(form.notifier);
    controller.updateName('새 식물');
    final pending = controller.submit(closeOnSuccess: true);
    await container.pump();
    expect(reads, 2);
    expect(repository.writes, 0);
    visit.close();
    await container.pump();
    checking.complete([repository._summary]);
    expect(await pending, isNull);
    await container.pump();
    expect(repository.writes, 0);
    expect(container.exists(form), isFalse);
  });

  for (final edit in [false, true]) {
    for (final switchAccount in [false, true]) {
      final operation = edit ? '수정' : '등록';
      final outcome = switchAccount ? '새 계정의 캐시를 유지한다' : '목록과 관련 상세를 갱신한다';

      test('식물 $operation 중 폼이 닫혀도 성공하면 $outcome', () async {
        final repository = _DelayedSaveRepository(edit);
        final container = _container(repository);
        final form = plantFormControllerProvider(
          PlantFormArgs(plantId: edit ? _plant : null, placeId: _place),
        );
        final visit = container.listen(form, (_, _) {});
        if (edit) {
          await container.read(remotePlantEditInfoProvider(_plant).future);
        } else {
          await container.read(plantRegistrationPlaceProvider.future);
        }
        await container.pump();
        final controller = container.read(form.notifier);
        controller.updateName('새 식물');
        final pending = controller.submit(closeOnSuccess: true);
        await container.pump();
        expect(repository.writes, 1);
        visit.close();
        await container.pump();
        if (switchAccount) {
          repository.name = '다른 계정';
          container.read(userDataSessionProvider.notifier).start();
        }

        Future<List<String?>> names() async {
          final plants = await container.read(remotePlantListProvider.future);
          final place = await container.read(
            placeDetailProvider(_place).future,
          );
          return [
            plants.firstOrNull?.name,
            place.plants.firstOrNull?.nickname,
            if (edit)
              (await container.read(
                remotePlantDetailProvider(_plant).future,
              )).name,
          ];
        }

        // 알림 화면에서 홈으로 먼저 돌아와 저장 직전의 목록을 읽은 상황.
        final before = await names();
        expect(before, everyElement(repository.name));
        repository.save.complete();
        await pending;
        await container.pump();
        expect(await names(), switchAccount ? before : everyElement('새 식물'));
        expect(repository.writes, 1);
        expect(container.exists(form), isFalse);
      });

      test('장소 $operation 중 폼이 닫혀도 성공하면 $outcome', () async {
        final repository = _DelayedSaveRepository(edit);
        final container = _container(repository);
        final form = placeFormControllerProvider(edit ? _place : null);
        final visit = container.listen(form, (_, _) {});
        if (edit) {
          await container.read(placeSummaryProvider(_place).future);
          await container.pump();
        }
        final controller = container.read(form.notifier);
        controller.updateName('새 장소');
        if (!edit) controller.updateAddress('서울시 성북구');
        final pending = controller.submit(closeOnSuccess: true);
        expect(repository.writes, 1);
        visit.close();
        await container.pump();
        if (switchAccount) {
          repository.name = '다른 계정';
          container.read(userDataSessionProvider.notifier).start();
        }

        Future<List<String?>> names() async => [
          (await container.read(
            userPlaceSummariesProvider.future,
          )).firstOrNull?.name,
          (await container.read(
            remotePlaceListProvider.future,
          )).firstOrNull?.name,
          if (edit)
            (await container.read(placeDetailProvider(_place).future)).name,
        ];

        final before = await names();
        expect(before, everyElement(repository.name));
        repository.save.complete();
        await pending;
        await container.pump();
        expect(await names(), switchAccount ? before : everyElement('새 장소'));
        expect(repository.writes, 1);
        expect(container.exists(form), isFalse);
      });
    }
  }
}

ProviderContainer _container(_DelayedSaveRepository repository) {
  return ProviderContainer.test(
    overrides: [
      authenticatedUserDataSession,
      useRemoteApiProvider.overrideWithValue(true),
      plantRepositoryProvider.overrideWithValue(repository),
      placeRepositoryProvider.overrideWithValue(repository),
      plantRegistrationPlaceProvider.overrideWith(
        (ref) => [plantRegistrationPlaceFallbacks.first],
      ),
    ],
  );
}

class _DelayedSaveRepository extends Fake
    implements PlantRepository, PlaceRepository {
  _DelayedSaveRepository(bool edit) : name = edit ? '기존 이름' : null;

  final save = Completer<void>();
  int writes = 0;
  String? name;

  Future<void> _write(String value) async {
    writes++;
    await save.future;
    name = value;
  }

  @override
  Future<List<PlantSummary>> fetchPlants({int page = 0, int size = 20}) async =>
      [if (name != null) PlantSummary(id: _plant, name: name!)];

  @override
  Future<PlantDetail> fetchPlant({required String plantId}) async =>
      PlantDetail(id: plantId, name: name!);

  @override
  Future<PlantEditInfo> fetchPlantEditInfo({required String plantId}) async =>
      PlantEditInfo(name: name!);

  @override
  Future<void> createPlant({
    MultipartFile? image,
    required String placeCode,
    required String nickname,
    String? scientificNameKo,
    String? scientificNameEn,
    String? lastWateredDate,
    String? description,
  }) => _write(nickname);

  @override
  Future<void> updatePlant({
    MultipartFile? image,
    required String plantId,
    required String placeCode,
    String? imageKey,
    String? nickname,
    String? lastWateredDate,
  }) => _write(nickname!);

  PlaceSummary get _summary =>
      PlaceSummary(id: _place, name: name!, address: '서울시 성북구');

  @override
  Future<List<PlaceSummary>> fetchUserPlaces() async => [
    if (name != null) _summary,
  ];

  @override
  Future<List<PlaceSummary>> fetchMyGardenPlaces() => fetchUserPlaces();

  @override
  Future<PlaceSummary> fetchPlace(String code) async => _summary;

  @override
  Future<PlaceDetail> fetchPlaceDetail(String code) async => PlaceDetail(
    code: code,
    name: name ?? '거실',
    address: '서울시 성북구',
    isOwner: true,
    members: const [],
    plants: [if (name != null) PlacePlant(id: _plant, nickname: name)],
  );

  @override
  Future<String> createPlace({
    MultipartFile? image,
    required String name,
    required String address,
  }) async {
    await _write(name);
    return _place;
  }

  @override
  Future<PlaceSummary> updatePlace({
    MultipartFile? image,
    required String code,
    required String name,
    required String address,
    String? imageKey,
  }) async {
    await _write(name);
    return _summary;
  }
}
