import 'dart:async';

import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_plant_watering_controller.dart';
import 'package:commonplant_frontend/features/plant/domain/entities/plant_detail.dart';
import 'package:commonplant_frontend/features/plant/domain/repositories/plant_repository.dart';
import 'package:commonplant_frontend/features/plant/plant_repository_provider.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/user_data_session.dart';

const _target = (placeId: 'place-1', plantId: '41');
final _provider = placePlantWateringControllerProvider(_target);
const _today = '2026-11-29';
const _imageUrl = 'https://example.com/plant.png';
const _imageKey = 'images/plant.png';

void main() {
  test('샘플 날짜는 선택한 식물에서만 화면을 다시 열 때 유지된다', () async {
    final container = ProviderContainer.test(
      overrides: [
        useRemoteApiProvider.overrideWithValue(false),
        wateringNowProvider.overrideWithValue(
          () => DateTime(2026, 11, 29, 23, 50),
        ),
      ],
    );
    final subscription = container.listen(_provider, (_, _) {});

    await container
        .read(_provider.notifier)
        .recordWatering(displayedImageUrl: null);
    subscription.close();
    await container.pump();

    const otherTarget = (placeId: 'place-1', plantId: '42');
    expect(container.read(_provider).localDate, _today);
    expect(
      container
          .read(placePlantWateringControllerProvider(otherTarget))
          .localDate,
      isNull,
    );
  });

  test('사진 표시 중에 키를 확인할 수 없으면 업데이트를 보내지 않는다', () async {
    final repository = _WateringRepository();
    final container = _container(repository);
    final message = await container
        .read(_provider.notifier)
        .recordWatering(displayedImageUrl: _imageUrl);

    expect(message, contains('기존 식물 사진'));
    expect(repository.editCalls, 1);
    expect(repository.updates, isEmpty);
    expect(container.read(_provider).isSaving, isFalse);
  });

  test('목록에 사진이 없더라도 수정 조회의 사진을 보호한다', () async {
    final repository = _WateringRepository()
      ..editInfo = const PlantEditInfo(name: '몬스테라', imageUrl: _imageUrl);
    final container = _container(repository);
    final message = await container
        .read(_provider.notifier)
        .recordWatering(displayedImageUrl: null);

    expect(message, contains('기존 식물 사진'));
    expect(repository.updates, isEmpty);
  });

  test('사진 없는 식물은 날짜를 저장하고 실패 이후 재시도할 수 있다', () async {
    final repository = _WateringRepository()..updateError = StateError('실패');
    final container = _container(repository);
    final controller = container.read(_provider.notifier);

    expect(
      await controller.recordWatering(displayedImageUrl: null),
      contains('기록하지 못했어요'),
    );
    expect(container.read(_provider).isSaving, isFalse);
    expect(container.read(_provider).localDate, isNull);

    repository.updateError = null;
    expect(
      await controller.recordWatering(displayedImageUrl: null),
      contains('기록했어요'),
    );
    expect(repository.editCalls, 2);
    expect(repository.updates, [
      (_target.plantId, _target.placeId, null, _today),
      (_target.plantId, _target.placeId, null, _today),
    ]);
  });

  test('이미 오늘 기록된 식물은 중복 PUT을 생략한다', () async {
    final repository = _WateringRepository()
      ..editInfo = const PlantEditInfo(
        name: '몬스테라',
        imageKey: _imageKey,
        lastWateredDate: _today,
      );
    final container = _container(repository);

    expect(
      await container
          .read(_provider.notifier)
          .recordWatering(displayedImageUrl: _imageUrl),
      contains('기록했어요'),
    );
    expect(repository.updates, isEmpty);
  });

  test('저장 중 같은 식물의 중복 입력을 막고 기존 사진을 보존한다', () async {
    final repository = _WateringRepository()
      ..pendingEdit = Completer<PlantEditInfo>();
    final container = _container(repository);
    final controller = container.read(_provider.notifier);
    final request = controller.recordWatering(displayedImageUrl: _imageUrl);

    expect(container.read(_provider).isSaving, isTrue);
    expect(
      await controller.recordWatering(displayedImageUrl: _imageUrl),
      isNull,
    );
    repository.pendingEdit!.complete(
      const PlantEditInfo(name: '몬스테라', imageKey: _imageKey),
    );

    expect(await request, contains('기록했어요'));
    expect(repository.editCalls, 1);
    expect(repository.updates, [
      (_target.plantId, _target.placeId, _imageKey, _today),
    ]);
    expect(container.read(_provider).isSaving, isFalse);
  });

  test('키 조회 중 계정이 바뀌면 이전 요청을 전송하지 않는다', () async {
    final repository = _WateringRepository()
      ..pendingEdit = Completer<PlantEditInfo>();
    final container = _container(repository);
    final request = container
        .read(_provider.notifier)
        .recordWatering(displayedImageUrl: _imageUrl);

    container.read(userDataSessionProvider.notifier).start();
    repository.pendingEdit!.complete(
      const PlantEditInfo(name: '몬스테라', imageKey: _imageKey),
    );

    expect(await request, isNull);
    expect(repository.updates, isEmpty);
    expect(container.read(_provider).isSaving, isFalse);
  });
}

ProviderContainer _container(_WateringRepository repository) {
  final container = ProviderContainer.test(
    overrides: [
      authenticatedUserDataSession,
      useRemoteApiProvider.overrideWithValue(true),
      plantRepositoryProvider.overrideWithValue(repository),
      wateringNowProvider.overrideWithValue(
        () => DateTime(2026, 11, 29, 23, 50),
      ),
    ],
  );
  final subscription = container.listen(_provider, (_, _) {});
  addTearDown(subscription.close);
  return container;
}

class _WateringRepository extends Fake implements PlantRepository {
  PlantEditInfo editInfo = const PlantEditInfo(name: '몬스테라');
  Completer<PlantEditInfo>? pendingEdit;
  StateError? updateError;
  int editCalls = 0;
  final updates = <(String, String, String?, String?)>[];

  @override
  Future<PlantEditInfo> fetchPlantEditInfo({required String plantId}) async {
    editCalls++;
    expect(plantId, _target.plantId);
    return pendingEdit?.future ?? editInfo;
  }

  @override
  Future<void> updatePlant({
    MultipartFile? image,
    required String plantId,
    required String placeCode,
    String? imageKey,
    String? nickname,
    String? lastWateredDate,
  }) async {
    expect(image, isNull);
    expect(nickname, isNull);
    updates.add((plantId, placeCode, imageKey, lastWateredDate));
    if (updateError case final error?) throw error;
  }
}
