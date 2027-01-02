import 'dart:async';

import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/features/image/data/gateways/image_selection_gateway.dart';
import 'package:commonplant_frontend/features/place/domain/entities/place_detail.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_detail_remote_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_plant_watering_controller.dart';
import 'package:commonplant_frontend/features/plant/domain/repositories/plant_repository.dart';
import 'package:commonplant_frontend/features/plant/plant_repository_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/fixtures/plant_registration_place_fixture.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_form_controller.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_form_edit_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_form_state.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_list_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_registration_place_provider.dart';
import 'package:commonplant_frontend/shared/forms/form_submit_state.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/image_selection.dart';
import '../../../../helpers/user_data_session.dart';

void registerWateringEditTests() {
  for (final watering in [true, false]) {
    test('이전 화면의 늦은 조회가 새 편집 원본을 덮지 않는다 (물주기 실패 $watering)', () async {
      final previous = Completer<void>();
      final repository = _RecordingPlantRepository()..readBarrier = previous;
      final container = ProviderContainer.test(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          plantRepositoryProvider.overrideWithValue(repository),
          wateringTodayProvider.overrideWithValue('2026-06-03'),
        ],
      );
      final first = container.listen(_photoEdit, (_, _) {});
      expect(first.read().loadStatus, PlantFormLoadStatus.loading);
      first.close();
      await container.pump();
      repository.readBarrier = null;
      repository.editInfo = const PlantEditInfo(
        name: '몬테',
        imageKey: 'new.png',
        lastWateredDate: '2026-06-01',
      );
      final barrier = Completer<void>();
      Future<String?>? pending;
      if (watering) {
        repository.writeBarrier = barrier;
        pending = container
            .read(
              placePlantWateringControllerProvider((
                placeId: 'place-1',
                plantId: 'plant-1',
              )).notifier,
            )
            .recordWatering(displayedImageUrl: null);
        await container.pump();
        expect(repository.updatedImageKeys.single, 'new.png');
      }
      final next = container.listen(_photoEdit, (_, _) {});
      addTearDown(next.close);
      previous.complete();
      await container.pump();
      if (pending != null) {
        expect(next.read().canSubmit, isFalse);
        barrier.completeError(StateError('물주기 실패'));
        await pending;
        repository.writeBarrier = null;
      }
      await container.read(remotePlantEditInfoProvider('plant-1').future);
      await container.pump();
      final editor = container.read(_photoEdit.notifier);
      editor.updateName('이름만 수정');
      expect(await editor.submit(), isNotNull);
      expect(repository.images.last, isNull);
      expect(repository.updatedImageKeys.last, 'new.png');
      expect(repository.latestUpdateLastWateredDate, '2026-06-01');
    });
  }

  for (final fail in [true, false]) {
    for (final oldKey in [null, 'previous.png']) {
      test(
        '[427] 물주기 ${fail ? "실패" : "성공"} 뒤 이름만 저장해도 사진과 날짜를 유지한다 ($oldKey)',
        () async {
          final repository = _RecordingPlantRepository(
            editInfo: PlantEditInfo(
              name: '몬테',
              imageKey: oldKey,
              lastWateredDate: '2026-05-25',
            ),
          );
          final container = ProviderContainer.test(
            overrides: [
              authenticatedUserDataSession,
              useRemoteApiProvider.overrideWithValue(true),
              plantRepositoryProvider.overrideWithValue(repository),
              imageSelectionGatewayProvider.overrideWithValue(
                FakeImageSelectionGateway(() async => testSelectedImage()),
              ),
              wateringTodayProvider.overrideWithValue('2026-06-03'),
            ],
          );
          final first = container.listen(_photoEdit, (_, _) {});
          await container.read(remotePlantEditInfoProvider('plant-1').future);
          await container.pump();
          final editor = container.read(_photoEdit.notifier);
          await editor.selectImage();
          editor.updateLastWateredDate(DateTime(2026, 6, 1));
          expect(await editor.submit(willClose: () => true), isNotNull);
          expect(repository.images.last, isNotNull);
          expect(repository.latestUpdateLastWateredDate, '2026-06-01');
          first.close();
          await container.pump();

          PlantEditInfo saved(String date) => PlantEditInfo(
            name: '몬테',
            imageKey: 'uploaded.png',
            imageUrl: 'https://example.com/uploaded.png',
            lastWateredDate: date,
          );
          repository.editInfo = saved('2026-06-01');
          final watering = placePlantWateringControllerProvider((
            placeId: 'place-1',
            plantId: 'plant-1',
          ));
          final barrier = Completer<void>();
          repository.writeBarrier = barrier;
          final water = container
              .read(watering.notifier)
              .recordWatering(
                displayedImageUrl: 'https://example.com/uploaded.png',
              );
          await container.pump();
          expect(repository.updatedImageKeys.last, 'uploaded.png');
          final form = container.listen(_photoEdit, (_, _) {});
          addTearDown(form.close);
          expect(form.read().loadStatus, PlantFormLoadStatus.loading);
          if (fail) {
            barrier.completeError(StateError('물주기 실패'));
          } else {
            repository.editInfo = saved('2026-06-03');
            barrier.complete();
          }
          await water;
          repository.writeBarrier = null;
          await container.pump();
          await container.read(remotePlantEditInfoProvider('plant-1').future);
          await container.pump();
          expect(form.read().loadStatus, PlantFormLoadStatus.ready);
          final second = container.read(_photoEdit.notifier);
          second.updateName('이름만 변경');
          expect(await second.submit(willClose: () => true), isNotNull);
          expect(repository.images.last, isNull);
          expect(
            (
              repository.updatedImageKeys.last,
              repository.latestUpdateLastWateredDate,
            ),
            ('uploaded.png', fail ? '2026-06-01' : '2026-06-03'),
          );
        },
      );
    }
  }
}

void main() {
  registerWateringEditTests();

  for (final edit in [false, true]) {
    test('사진만 변경한 식물 ${edit ? '수정' : '등록'}에 multipart 파일을 전달한다', () async {
      final repository = _RecordingPlantRepository(
        editInfo: const PlantEditInfo(
          name: '몬테',
          imageUrl: 'https://example.com/old.png',
        ),
      );
      var detailReads = 0;
      final cachedPlace = placeDetailProvider('place-1');
      final container = ProviderContainer(
        overrides: [
          authenticatedUserDataSession,
          cachedPlace.overrideWith((ref) async {
            detailReads++;
            return const PlaceDetail(
              code: 'place-1',
              name: '거실',
              address: '주소',
              isOwner: true,
              members: [],
              plants: [],
            );
          }),
          useRemoteApiProvider.overrideWithValue(true),
          plantRepositoryProvider.overrideWithValue(repository),
          plantRegistrationPlaceProvider.overrideWith(
            (ref) => plantRegistrationPlaceFallbacks,
          ),
          imageSelectionGatewayProvider.overrideWithValue(
            FakeImageSelectionGateway(() async => testSelectedImage()),
          ),
        ],
      );
      addTearDown(container.dispose);
      await container.read(cachedPlace.future);
      final provider = plantFormControllerProvider(
        PlantFormArgs(
          plantId: edit ? 'plant-1' : null,
          placeId: edit ? 'place-1' : null,
          initialPlantName: '몬테',
        ),
      );
      container.listen(provider, (_, _) {});
      if (edit) {
        await container.read(remotePlantEditInfoProvider('plant-1').future);
      } else {
        await container.read(plantRegistrationPlaceProvider.future);
      }
      await container.pump();
      final controller = container.read(provider.notifier);
      await controller.selectImage();
      expect(container.read(provider).canSubmit, isTrue);
      expect(await controller.submit(), isNotNull);
      expect(repository.images.single?.contentType.toString(), 'image/png');
      await container.read(cachedPlace.future);
      expect(detailReads, 2);
    });
  }

  group('PlantFormController', () {
    for (final fails in [false, true]) {
      test('같은 식물 물주기가 ${fails ? '실패' : '성공'}한 뒤 수정 초안을 연다', () async {
        final pending = Completer<void>();
        final repository = _RecordingPlantRepository(failFirstUpdate: fails)
          ..writeBarrier = pending;
        final container = ProviderContainer(
          overrides: [
            authenticatedUserDataSession,
            useRemoteApiProvider.overrideWithValue(true),
            plantRepositoryProvider.overrideWithValue(repository),
            wateringTodayProvider.overrideWithValue('2026-06-01'),
          ],
        );
        addTearDown(container.dispose);
        final watering = placePlantWateringControllerProvider((
          placeId: 'place-1',
          plantId: 'plant-1',
        ));
        final result = container
            .read(watering.notifier)
            .recordWatering(displayedImageUrl: null);
        const args = PlantFormArgs(plantId: 'plant-1', placeId: 'place-1');
        final form = plantFormControllerProvider(args);
        container.listen(form, (_, _) {});
        await container.pump();
        expect(repository.updateCalls, 1);
        expect(container.read(form).loadStatus, PlantFormLoadStatus.loading);
        expect(container.read(form).canSubmit, isFalse);

        pending.complete();
        await result;
        await container.read(remotePlantEditInfoProvider('plant-1').future);
        await container.pump();
        expect(container.read(form).loadStatus, PlantFormLoadStatus.ready);
        final controller = container.read(form.notifier);
        controller.updateName('새 이름');
        expect(await controller.submit(), isNotNull);
        expect(repository.latestUpdateNickname, '새 이름');
        expect(repository.updateCalls, 2);
      });
    }

    for (final isEdit in [false, true]) {
      for (final fails in [false, true]) {
        test(
          '식물 ${isEdit ? '수정' : '생성'} 중 입력해도 한 번만 제출하고 ${fails ? '실패 후 재시도한다' : '이동 결과를 한 번 반환한다'}',
          () async {
            final barrier = Completer<void>();
            final repository = _RecordingPlantRepository()
              ..writeBarrier = barrier;
            final container = ProviderContainer(
              overrides: [
                authenticatedUserDataSession,
                useRemoteApiProvider.overrideWithValue(true),
                plantRepositoryProvider.overrideWithValue(repository),
                plantRegistrationPlaceProvider.overrideWith(
                  (ref) => plantRegistrationPlaceFallbacks,
                ),
              ],
            );
            addTearDown(container.dispose);
            final args = PlantFormArgs(
              plantId: isEdit ? 'plant-1' : null,
              placeId: isEdit ? 'place-1' : null,
              initialPlantName: '첫 제출',
            );
            final provider = plantFormControllerProvider(args);
            container.listen(provider, (_, _) {});
            if (isEdit) {
              await container.read(
                remotePlantEditInfoProvider('plant-1').future,
              );
            } else {
              await container.read(plantRegistrationPlaceProvider.future);
            }
            await container.pump();
            final controller = container.read(provider.notifier);
            controller.updateName('첫 제출');
            controller.updateLastWateredDate(DateTime(2026, 8, 20));
            final first = controller.submit();
            final duplicates = <Future<PlantFormSubmitResult?>>[];
            final pendingStates = <PlantFormState>[];

            for (final edit in <void Function()>[
              () => controller.updateName('다음 제출'),
              () => controller.updateLastWateredDate(DateTime(2026, 8, 21)),
              if (!isEdit)
                () =>
                    controller.selectPlace(plantRegistrationPlaceFallbacks[1]),
            ]) {
              edit();
              pendingStates.add(container.read(provider));
              duplicates.add(controller.submit());
            }
            if (fails) {
              barrier.completeError(StateError('첫 요청 실패'));
            } else {
              barrier.complete();
            }
            final results = await Future.wait([first, ...duplicates]);

            expect(pendingStates.every((state) => state.isSubmitting), isTrue);
            expect(pendingStates.every((state) => !state.canSubmit), isTrue);
            expect(pendingStates.last.currentName, '다음 제출');
            expect(pendingStates.last.currentLastWateredDate, '2026-08-21');
            expect(isEdit ? repository.updateCalls : repository.createCalls, 1);
            expect(
              isEdit
                  ? repository.latestUpdateNickname
                  : repository.latestCreateNickname,
              '첫 제출',
            );
            expect(
              isEdit
                  ? repository.latestUpdateLastWateredDate
                  : repository.latestCreateLastWateredDate,
              '2026-08-20',
            );
            if (!isEdit) expect(repository.latestCreatePlaceCode, 'place-1');
            expect(results.skip(1), everyElement(isNull));
            if (!fails) {
              expect(
                results.first?.destination,
                isEdit
                    ? PlantFormSubmitDestination.plantDetail
                    : PlantFormSubmitDestination.home,
              );
              return;
            }

            expect(results.first, isNull);
            expect(
              container.read(provider).submitState.errorMessage,
              isNotNull,
            );
            expect(container.read(provider).canSubmit, isTrue);
            repository.writeBarrier = null;
            expect(await controller.submit(), isNotNull);
            expect(isEdit ? repository.updateCalls : repository.createCalls, 2);
            expect(
              isEdit
                  ? repository.latestUpdateNickname
                  : repository.latestCreateNickname,
              '다음 제출',
            );
            expect(
              isEdit
                  ? repository.latestUpdateLastWateredDate
                  : repository.latestCreateLastWateredDate,
              '2026-08-21',
            );
            if (!isEdit) expect(repository.latestCreatePlaceCode, 'place-2');
          },
        );
      }
    }

    test('local 식물 생성은 선택 장소와 plant draft를 목록에 저장한다', () async {
      final container = ProviderContainer();
      const args = PlantFormArgs(initialPlantName: ' 몬스테라 ');
      final subscription = container.listen(
        plantFormControllerProvider(args),
        (previous, next) {},
      );

      addTearDown(subscription.close);
      addTearDown(container.dispose);

      final controller = container.read(
        plantFormControllerProvider(args).notifier,
      );
      controller.updateWateringCycle('7');
      controller.selectPlace(plantRegistrationPlaceFallbacks[1]);
      controller.updateLastWateredDate(DateTime(2026, 8, 25));

      final result = await controller.submit();
      final plants = container.read(plantListProvider);

      expect(result?.destination, PlantFormSubmitDestination.home);
      expect(
        container.read(plantFormControllerProvider(args)).submitState,
        const FormSubmitState.idle(),
      );
      expect(plants, hasLength(1));
      expect(plants.single.name, '몬스테라');
      expect(plants.single.placeId, 'place-2');
      expect(plants.single.placeName, '낫 스윗 회사_가든');
    });

    test('remote 식물 생성은 Provider 장소를 사용해 repository를 호출한다', () async {
      final repository = _RecordingPlantRepository();
      final container = ProviderContainer(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          plantRepositoryProvider.overrideWithValue(repository),
          plantRegistrationPlaceProvider.overrideWith(
            (ref) => [plantRegistrationPlaceFallbacks.first],
          ),
        ],
      );
      const args = PlantFormArgs(initialPlantName: '몬스테라');
      final subscription = container.listen(
        plantFormControllerProvider(args),
        (previous, next) {},
      );

      addTearDown(subscription.close);
      addTearDown(container.dispose);

      await container.read(plantRegistrationPlaceProvider.future);
      await Future<void>.delayed(Duration.zero);

      final controller = container.read(
        plantFormControllerProvider(args).notifier,
      );
      controller.updateLastWateredDate(DateTime(2026, 8, 5));
      final result = await controller.submit();
      final plants = container.read(plantListProvider);

      expect(result?.destination, PlantFormSubmitDestination.home);
      expect(repository.createCalls, 1);
      expect(repository.latestCreatePlaceCode, 'place-1');
      expect(repository.latestCreateNickname, '몬스테라');
      expect(repository.latestCreateScientificNameKo, isNull);
      expect(repository.latestCreateLastWateredDate, '2026-08-05');
      expect(plants.single.name, '몬스테라');
    });

    test('local 식물 수정은 조회 초기값과 변경한 이름을 목록에 반영한다', () async {
      final container = ProviderContainer();

      addTearDown(container.dispose);

      final plant = container
          .read(plantListProvider.notifier)
          .addPlant(name: '몬테', placeId: 'place-1', placeName: '거실');
      final args = PlantFormArgs(plantId: plant.id, placeId: 'place-1');
      final subscription = container.listen(
        plantFormControllerProvider(args),
        (previous, next) {},
      );
      addTearDown(subscription.close);

      final initialState = container.read(plantFormControllerProvider(args));
      final controller = container.read(
        plantFormControllerProvider(args).notifier,
      );

      expect(initialState.loadStatus, PlantFormLoadStatus.ready);
      expect(initialState.currentName, '몬테');
      expect(initialState.canSubmit, isFalse);

      controller.updateWateringCycle('7');
      controller.updateName('몬테라');
      final result = await controller.submit();
      final plants = container.read(plantListProvider);

      expect(result?.destination, PlantFormSubmitDestination.plantDetail);
      expect(result?.plantId, plant.id);
      expect(result?.placeId, 'place-1');
      expect(plants.single.name, '몬테라');
    });

    test('remote 식물 수정은 조회값을 draft로 사용하고 repository를 호출한다', () async {
      final repository = _RecordingPlantRepository();
      final container = ProviderContainer(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          plantRepositoryProvider.overrideWithValue(repository),
        ],
      );
      const args = PlantFormArgs(plantId: 'plant-1', placeId: 'place-1');
      final subscription = container.listen(
        plantFormControllerProvider(args),
        (previous, next) {},
      );

      addTearDown(subscription.close);
      addTearDown(container.dispose);

      await container.read(remotePlantEditInfoProvider('plant-1').future);
      await Future<void>.delayed(Duration.zero);

      final initialState = container.read(plantFormControllerProvider(args));
      final controller = container.read(
        plantFormControllerProvider(args).notifier,
      );

      expect(initialState.currentName, '몬테');
      expect(initialState.currentLastWateredDate, '2026-05-25');

      controller.updateName('몬테라');
      controller.updateLastWateredDate(DateTime(2026, 8, 24));
      final result = await controller.submit();

      expect(result?.destination, PlantFormSubmitDestination.plantDetail);
      expect(repository.updateCalls, 1);
      expect(repository.latestUpdatePlantId, 'plant-1');
      expect(repository.latestUpdatePlaceCode, 'place-1');
      expect(repository.latestUpdateNickname, '몬테라');
      expect(repository.latestUpdateLastWateredDate, '2026-08-24');
      expect(repository.updatedImageKeys, [null]);
    });

    test('이름만 수정하면 UTC 전날인 물주기 시각도 조회한 달력 날짜로 전송한다', () async {
      final repository = _RecordingPlantRepository(
        editInfo: const PlantEditInfo(
          name: '몬테',
          lastWateredDate: '2026-11-29T00:01:00+09:00',
        ),
      );
      final container = await _openPhotoEdit(repository);
      final initial = container.read(_photoEdit);
      final controller = container.read(_photoEdit.notifier);
      controller.updateName('몬테라');
      final result = await controller.submit();

      expect(result?.destination, PlantFormSubmitDestination.plantDetail);
      expect(repository.updateCalls, 1);
      expect(repository.latestUpdateNickname, '몬테라');
      expect(repository.latestUpdateLastWateredDate, '2026-11-29');
      expect(initial.currentLastWateredDate, '2026-11-29');
      expect(initial.hasChanges, isFalse);
    });

    for (final changeName in [true, false]) {
      test('${changeName ? '이름' : '날짜'}만 수정해도 기존 이미지 key를 전달한다', () async {
        final repository = _RecordingPlantRepository(
          editInfo: const PlantEditInfo(
            name: '몬테',
            lastWateredDate: '2026-05-25',
            imageKey: 'images/existing.png',
            imageUrl: 'https://example.com/existing.png?signature=old',
          ),
        );
        final container = ProviderContainer(
          overrides: [
            authenticatedUserDataSession,
            useRemoteApiProvider.overrideWithValue(true),
            plantRepositoryProvider.overrideWithValue(repository),
          ],
        );
        addTearDown(container.dispose);
        const args = PlantFormArgs(plantId: 'plant-1', placeId: 'place-1');
        final subscription = container.listen(
          plantFormControllerProvider(args),
          (previous, next) {},
        );
        addTearDown(subscription.close);
        await container.read(remotePlantEditInfoProvider('plant-1').future);
        await container.pump();
        final controller = container.read(
          plantFormControllerProvider(args).notifier,
        );

        if (changeName) {
          controller.updateName('몬테라');
        } else {
          controller.updateLastWateredDate(DateTime(2026, 8, 24));
        }
        final result = await controller.submit();

        expect(result?.destination, PlantFormSubmitDestination.plantDetail);
        expect(repository.updatedImageKeys, ['images/existing.png']);
      });
    }

    for (final imageKey in [null, '   ']) {
      test('사진 URL만 있고 유효한 key가 없으면 수정 요청을 막는다 ($imageKey)', () async {
        final repository = _RecordingPlantRepository(
          editInfo: PlantEditInfo(
            name: '몬테',
            imageKey: imageKey,
            imageUrl: 'https://example.com/existing.png',
          ),
        );
        final container = ProviderContainer(
          overrides: [
            authenticatedUserDataSession,
            useRemoteApiProvider.overrideWithValue(true),
            plantRepositoryProvider.overrideWithValue(repository),
          ],
        );
        addTearDown(container.dispose);
        const args = PlantFormArgs(plantId: 'plant-1', placeId: 'place-1');
        final subscription = container.listen(
          plantFormControllerProvider(args),
          (previous, next) {},
        );
        addTearDown(subscription.close);
        await container.read(remotePlantEditInfoProvider('plant-1').future);
        await container.pump();
        final controller = container.read(
          plantFormControllerProvider(args).notifier,
        );

        controller.updateName('몬테라');
        final result = await controller.submit();

        expect(result, isNull);
        expect(repository.updateCalls, 0);
        final state = container.read(plantFormControllerProvider(args));
        expect(state.submitState.errorMessage, contains('기존 사진'));
        expect(state.currentName, '몬테라');
        expect(state.isSubmitting, isFalse);
      });
    }

    test('수정 실패 후 입력을 바꿔 재시도해도 기존 이미지 key를 보존한다', () async {
      final repository = _RecordingPlantRepository(
        editInfo: const PlantEditInfo(
          name: '몬테',
          imageKey: 'images/existing.png',
        ),
        failFirstUpdate: true,
      );
      final container = ProviderContainer(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          plantRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);
      const args = PlantFormArgs(plantId: 'plant-1', placeId: 'place-1');
      final subscription = container.listen(
        plantFormControllerProvider(args),
        (previous, next) {},
      );
      addTearDown(subscription.close);
      await container.read(remotePlantEditInfoProvider('plant-1').future);
      await container.pump();
      final controller = container.read(
        plantFormControllerProvider(args).notifier,
      );

      controller.updateName('몬테라');
      expect(await controller.submit(), isNull);
      controller.updateLastWateredDate(DateTime(2026, 8, 24));
      final result = await controller.submit();

      expect(result?.destination, PlantFormSubmitDestination.plantDetail);
      expect(repository.updatedImageKeys, [
        'images/existing.png',
        'images/existing.png',
      ]);
    });

    for (final changeName in [true, false]) {
      final field = changeName ? '애칭' : '마지막 물 준 날짜';
      test('식물 저장 중 $field 변경 후 도착한 400은 그대로인 필드에만 표시한다', () async {
        final barrier = Completer<void>();
        final repository = _RecordingPlantRepository()..writeBarrier = barrier;
        final container = await _openPhotoEdit(repository);
        final controller = container.read(_photoEdit.notifier);
        controller.updateName('첫 애칭');
        final pending = controller.submit();
        if (changeName) {
          controller.updateName('새 애칭');
        } else {
          controller.updateLastWateredDate(DateTime(2026, 5, 26));
        }
        expect(container.read(_photoEdit).canSubmit, isFalse);
        expect(repository.latestUpdateNickname, '첫 애칭');
        expect(repository.latestUpdateLastWateredDate, '2026-05-25');
        barrier.completeError(
          const ApiException(
            message: 'validation failed',
            kind: ApiFailureKind.validation,
            statusCode: 400,
            fieldErrors: [
              ApiFieldError(field: 'request.nickname', reason: '애칭 오류'),
              ApiFieldError(field: 'lastWateredDate', reason: '날짜 오류'),
            ],
          ),
        );
        expect(await pending, isNull);

        final failed = container.read(_photoEdit);
        expect(failed.isSubmitting, isFalse);
        expect(failed.currentName, changeName ? '새 애칭' : '첫 애칭');
        expect(
          failed.currentLastWateredDate,
          changeName ? '2026-05-25' : '2026-05-26',
        );
        expect(failed.submitState.errorMessage, '입력 내용을 확인해 주세요.');
        expect(failed.nameErrorMessage, changeName ? null : '애칭 오류');
        expect(failed.lastWateredDateErrorMessage, changeName ? '날짜 오류' : null);

        repository.writeBarrier = null;
        if (changeName) {
          controller.updateLastWateredDate(DateTime(2026, 5, 26));
        } else {
          controller.updateName('새 애칭');
        }
        expect(container.read(_photoEdit).canSubmit, isTrue);
        expect(await controller.submit(), isNotNull);
        expect(repository.updateCalls, 2);
        expect(repository.latestUpdateNickname, '새 애칭');
        expect(repository.latestUpdateLastWateredDate, '2026-05-26');
      });
    }

    test('수정을 취소한 동안 공동 관리자가 추가한 첫 사진과 물주기 날짜를 재진입 후 보존한다', () async {
      final repository = _RecordingPlantRepository();
      final container = ProviderContainer.test(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          plantRepositoryProvider.overrideWithValue(repository),
        ],
      );
      const args = PlantFormArgs(plantId: 'plant-1', placeId: 'place-1');
      final provider = plantFormControllerProvider(args);
      final first = container.listen(provider, (_, _) {});
      await container.read(remotePlantEditInfoProvider('plant-1').future);
      await container.pump();
      expect(first.read().initialImageKey, isNull);
      expect(first.read().currentLastWateredDate, '2026-05-25');
      container.read(provider.notifier).updateName('저장하지 않은 이름');
      first.close();
      await container.pump();
      expect(repository.updateCalls, 0);

      repository.editInfo = const PlantEditInfo(
        name: '몬테',
        imageKey: 'images/first.png',
        imageUrl: 'https://example.com/first.png',
        lastWateredDate: '2026-06-01',
      );
      final next = container.listen(provider, (_, _) {});
      addTearDown(next.close);
      await container.read(remotePlantEditInfoProvider('plant-1').future);
      await container.pump();
      expect(next.read().currentName, '몬테');
      final controller = container.read(provider.notifier);
      controller.updateName('새 이름');
      expect(await controller.submit(), isNotNull);
      expect(repository.updateCalls, 1);
      expect(repository.latestUpdateNickname, '새 이름');
      expect(repository.images.single, isNull);
      expect(repository.updatedImageKeys.single, 'images/first.png');
      expect(repository.latestUpdateLastWateredDate, '2026-06-01');
    });

    for (final oldKey in [null, 'images/previous.png']) {
      test(
        '${oldKey == null ? '첫 사진' : '사진 교체'} 저장 응답 유실 후 선택 취소로 사진을 지우지 않고 새 사진을 저장할 수 있다',
        () async {
          final repository = _RecordingPlantRepository(
            editInfo: PlantEditInfo(
              name: '몬테',
              imageKey: oldKey,
              imageUrl: oldKey == null
                  ? null
                  : 'https://example.com/previous.png',
            ),
          );
          final container = await _openPhotoEdit(repository);
          final controller = container.read(_photoEdit.notifier);
          await controller.selectImage();
          await _failPhotoSave(controller, repository, _lostReply);
          await container.pump();
          expect(container.read(_photoEdit).selectedImage, isNotNull);

          controller.clearSelectedImage();
          controller.updateName('새 이름');
          expect(await controller.submit(), isNull);
          expect(repository.updateCalls, 1);
          final blocked = container.read(_photoEdit);
          expect(
            blocked.submitState.errorMessage,
            plantFormImagePreservationMessage,
          );
          expect(blocked.currentName, '새 이름');
          expect(blocked.isSubmitting, isFalse);

          await controller.selectImage();
          expect(await controller.submit(), isNotNull);
          expect(repository.updateCalls, 2);
          expect(repository.latestUpdateNickname, '새 이름');
          expect(repository.images, everyElement(isA<MultipartFile>()));
        },
      );
    }

    test('사진 저장이 400 입력 오류로 거절된 경우 선택 취소 후 기존 키로 수정할 수 있다', () async {
      final repository = _RecordingPlantRepository(
        editInfo: const PlantEditInfo(
          name: '몬테',
          imageKey: 'images/previous.png',
          imageUrl: 'https://example.com/previous.png',
        ),
      );
      final container = await _openPhotoEdit(repository);
      final controller = container.read(_photoEdit.notifier);
      await controller.selectImage();
      await _failPhotoSave(controller, repository, _validationFailure);
      expect(container.read(_photoEdit).nameErrorMessage, '애칭 오류');

      controller.clearSelectedImage();
      controller.updateName('바른 이름');
      expect(await controller.submit(), isNotNull);
      expect(repository.updateCalls, 2);
      expect(repository.images.last, isNull);
      expect(repository.updatedImageKeys.last, 'images/previous.png');
    });

    test('응답 유실 이후 사진 재시도가 400으로 거절돼도 첫 저장 결과는 확정되지 않는다', () async {
      final repository = _RecordingPlantRepository();
      final container = await _openPhotoEdit(repository);
      final controller = container.read(_photoEdit.notifier);
      await controller.selectImage();
      await _failPhotoSave(controller, repository, _lostReply);
      await controller.selectImage();
      await _failPhotoSave(controller, repository, _validationFailure);

      controller.clearSelectedImage();
      controller.updateName('새 이름');
      expect(await controller.submit(), isNull);
      expect(repository.updateCalls, 2);
      expect(
        container.read(_photoEdit).submitState.errorMessage,
        plantFormImagePreservationMessage,
      );
    });
  });
}

class _RecordingPlantRepository extends Fake implements PlantRepository {
  _RecordingPlantRepository({
    this.editInfo = const PlantEditInfo(
      name: '몬테',
      lastWateredDate: '2026-05-25',
    ),
    this.failFirstUpdate = false,
  });

  PlantEditInfo editInfo;
  final bool failFirstUpdate;
  Completer<void>? readBarrier;
  Completer<void>? writeBarrier;
  final List<String?> updatedImageKeys = [];
  final images = <MultipartFile?>[];
  int createCalls = 0;
  int updateCalls = 0;
  String? latestUpdatePlantId;
  String? latestUpdatePlaceCode;
  String? latestCreatePlaceCode;
  String? latestCreateNickname;
  String? latestCreateScientificNameKo;
  String? latestCreateLastWateredDate;
  String? latestUpdateNickname;
  String? latestUpdateLastWateredDate;

  @override
  Future<PlantEditInfo> fetchPlantEditInfo({required String plantId}) async {
    final snapshot = editInfo;
    if (readBarrier case final barrier?) await barrier.future;
    return snapshot;
  }

  @override
  Future<void> createPlant({
    String? idempotencyKey,
    MultipartFile? image,
    required String placeCode,
    required String nickname,
    String? scientificNameKo,
    String? scientificNameEn,
    String? lastWateredDate,
    String? description,
  }) async {
    createCalls++;
    images.add(image);
    latestCreatePlaceCode = placeCode;
    latestCreateNickname = nickname;
    latestCreateScientificNameKo = scientificNameKo;
    latestCreateLastWateredDate = lastWateredDate;
    await writeBarrier?.future;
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
    updateCalls++;
    images.add(image);
    updatedImageKeys.add(imageKey);
    latestUpdatePlantId = plantId;
    latestUpdatePlaceCode = placeCode;
    latestUpdateNickname = nickname;
    latestUpdateLastWateredDate = lastWateredDate;
    await writeBarrier?.future;

    if (failFirstUpdate && updateCalls == 1) {
      throw StateError('첫 수정 실패');
    }
  }
}

final _photoEdit = plantFormControllerProvider(
  const PlantFormArgs(plantId: 'plant-1', placeId: 'place-1'),
);
const _lostReply = ApiException(
  message: '저장 후 응답 유실',
  kind: ApiFailureKind.timeout,
);
const _validationFailure = ApiException(
  message: '입력 오류',
  kind: ApiFailureKind.validation,
  statusCode: 400,
  fieldErrors: [ApiFieldError(field: 'nickname', reason: '애칭 오류')],
);

Future<ProviderContainer> _openPhotoEdit(
  _RecordingPlantRepository repository,
) async {
  final container = ProviderContainer.test(
    overrides: [
      authenticatedUserDataSession,
      useRemoteApiProvider.overrideWithValue(true),
      plantRepositoryProvider.overrideWithValue(repository),
      imageSelectionGatewayProvider.overrideWithValue(
        FakeImageSelectionGateway(() async => testSelectedImage()),
      ),
    ],
  );
  final visit = container.listen(_photoEdit, (_, _) {});
  addTearDown(visit.close);
  await container.read(remotePlantEditInfoProvider('plant-1').future);
  await container.pump();
  return container;
}

Future<void> _failPhotoSave(
  PlantFormController controller,
  _RecordingPlantRepository repository,
  ApiException error,
) async {
  final barrier = Completer<void>();
  repository.writeBarrier = barrier;
  final pending = controller.submit();
  expect(repository.images.last, isNotNull);
  if (error.kind == ApiFailureKind.timeout) {
    // 서버는 사진을 저장했지만 응답이 클라이언트까지 오지 않았다.
    repository.editInfo = const PlantEditInfo(
      name: '몬테',
      imageKey: 'images/saved.png',
      imageUrl: 'https://example.com/saved.png',
    );
  }
  barrier.completeError(error);
  expect(await pending, isNull);
  repository.writeBarrier = null;
}
