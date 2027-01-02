import 'dart:async';

import 'package:commonplant_frontend/app/router/app_routes.dart';
import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/image/data/gateways/image_selection_gateway.dart';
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
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../helpers/image_selection.dart';
import '../../../helpers/test_viewport.dart';
import '../../../helpers/user_data_session.dart';

const _plant = '7';
const _place = 'place-1';

void main() {
  for (final (plant, typeBeforeResponse) in [
    (true, false),
    (false, false),
    (true, true),
    (false, true),
  ]) {
    final target = plant ? '식물' : '장소';
    final outcome = typeBeforeResponse
        ? '이전 응답 전에 새로 쓴 이름만 보존한다'
        : '이전 응답 뒤 빈 폼에서 새 등록을 시작한다';
    testWidgets('$target 등록 중 폼을 교체하고 다시 열면 $outcome', (tester) async {
      configureTestViewport(tester, TestViewports.reference);
      final repository = _DelayedSaveRepository(false);
      final container = _container(repository);
      final path = plant
          ? AppRoutePaths.plantCreateDetails
          : AppRoutePaths.placeCreate;
      final router = GoRouter(
        initialLocation: path,
        routes: [
          GoRoute(
            path: AppRoutePaths.home,
            builder: (_, _) => const Scaffold(body: Text('테스트 홈')),
          ),
          if (!plant)
            GoRoute(
              path: AppRoutePaths.placeFriendAdd,
              builder: (_, _) => const Scaffold(body: Text('친구 추가')),
            ),
          buildAppRoutes().whereType<GoRoute>().singleWhere(
            (route) => route.path == path,
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      if (typeBeforeResponse) {
        await tester.tap(find.bySemanticsLabel('사진 선택'));
        await tester.pumpAndSettle();
        if (!plant) {
          await tester.tap(find.text('앨범에서 사진 선택'));
          await tester.pumpAndSettle();
        }
      }
      if (!plant) {
        // 주소 검색 연동 전이므로 테스트에서만 제출 가능한 주소를 준비한다.
        container
            .read(placeFormControllerProvider(null).notifier)
            .updateAddress('서울시 성북구');
      }
      await tester.enterText(find.byType(TextField).first, '첫 등록');
      await tester.pump();
      final submit = find.widgetWithText(FilledButton, plant ? '등록' : '다음');
      await tester.tap(submit);
      await tester.pump();
      expect(repository.writes, 1);
      expect(repository.registrations.single, (
        name: '첫 등록',
        address: plant ? null : '서울시 성북구',
        imageBytes: typeBeforeResponse
            ? testSelectedImage().bytes.length
            : null,
      ));

      if (!typeBeforeResponse) {
        // 제출한 화면에서만 바꾼 입력도 다음 등록으로 넘어가지 않는다.
        await tester.enterText(find.byType(TextField).first, '닫은 화면의 입력');
        await tester.pump();
      }
      router.go(AppRoutePaths.home);
      await tester.pumpAndSettle();
      expect(find.byType(TextField, skipOffstage: false), findsNothing);
      unawaited(router.push<void>(path));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(router.state.uri.path, path);
      final field = find.byType(TextField).first;
      if (typeBeforeResponse) {
        await tester.enterText(field, '다음 등록');
        await tester.pump();
        expect(find.text('다음 등록'), findsOneWidget);
        expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      }
      expect(repository.writes, 1);
      repository.save.complete();
      await tester.pumpAndSettle();

      expect(router.state.uri.path, path);
      expect(repository.name, '첫 등록');
      expect(find.text('첫 등록'), findsNothing);
      expect(find.text('서울시 성북구'), findsNothing);
      expect(find.bySemanticsLabel('사진 선택'), findsOneWidget);
      if (!typeBeforeResponse) {
        expect(tester.widget<TextField>(field).controller!.text, isEmpty);
        expect(tester.widget<FilledButton>(submit).onPressed, isNull);
        await tester.tap(submit);
        await tester.pump();
        expect(repository.writes, 1);
        await tester.enterText(field, '다음 등록');
        await tester.pump();
      }
      expect(find.text('다음 등록'), findsOneWidget);
      expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
      expect(repository.writes, 1);
      if (!plant) {
        container
            .read(placeFormControllerProvider(null).notifier)
            .updateAddress('서울시 종로구');
        await tester.pump();
      }
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(repository.writes, 2);
      expect(repository.registrations.last, (
        name: '다음 등록',
        address: plant ? null : '서울시 종로구',
        imageBytes: null,
      ));
      expect(
        router.state.uri.toString(),
        plant
            ? AppRoutePaths.home
            : AppRoutePaths.placeFriendAddLocation(_place),
      );
      expect(tester.takeException(), isNull);
    });
  }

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
    final pending = controller.submit(willClose: () => false);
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

  for (final switchAccount in [false, true]) {
    final outcome = switchAccount ? '새 계정의 정보만 사용한다' : '같은 계정의 다음 입력을 보존한다';
    test('다시 연 식물의 저장 직후 조회가 실패해도 재시도 시 $outcome', () async {
      final repository = _DelayedSaveRepository(true);
      final container = _container(repository);
      final form = plantFormControllerProvider(
        const PlantFormArgs(plantId: _plant, placeId: _place),
      );
      final visit = container.listen(form, (_, _) {});
      await container.read(remotePlantEditInfoProvider(_plant).future);
      await container.pump();
      final controller = container.read(form.notifier);
      controller.updateName('첫 저장');
      final pending = controller.submit(willClose: () => false);
      controller.updateName('다음 애칭');
      controller.updateLastWateredDate(DateTime(2024, 2, 29));
      repository.failRead = true;
      repository.save.complete();
      expect(await pending, isNotNull);
      await expectLater(
        container.read(remotePlantEditInfoProvider(_plant).future),
        throwsStateError,
      );
      await container.pump();
      expect(visit.read().loadStatus, PlantFormLoadStatus.failure);
      expect(repository.writes, 1);

      repository.failRead = false;
      if (switchAccount) {
        repository.name = '새 계정 식물';
        container.read(userDataSessionProvider.notifier).start();
      } else {
        controller.retryLoad();
      }
      await container.read(remotePlantEditInfoProvider(_plant).future);
      await container.pump();
      final ready = visit.read();
      expect(ready.initialName, switchAccount ? '새 계정 식물' : '첫 저장');
      expect(ready.currentName, switchAccount ? '새 계정 식물' : '다음 애칭');
      expect(ready.currentLastWateredDate, switchAccount ? null : '2024-02-29');
      expect(ready.canSubmit, !switchAccount);
      expect(repository.writes, 1);
    });
  }

  test('장소 수정 중 다시 연 폼에서 지운 주소는 원본을 다시 받아도 비어 있다', () async {
    final repository = _DelayedSaveRepository(true);
    final container = _container(repository);
    final form = placeFormControllerProvider(_place);
    final visit = container.listen(form, (_, _) {});
    await container.read(placeSummaryProvider(_place).future);
    await container.pump();
    final controller = container.read(form.notifier);
    controller.updateName('첫 수정');
    final pending = controller.submit(willClose: () => false);
    controller.clearAddress();
    repository.save.complete();
    expect(await pending, isNotNull);
    await container.read(placeSummaryProvider(_place).future);
    await container.pump();
    expect(visit.read().initialAddress, '서울시 성북구');
    expect(visit.read().currentAddress, isNull);
    expect(visit.read().currentName, '첫 수정');
    expect(repository.writes, 1);
  });

  test('다음 등록에서 선택한 장소가 있으면 이전 등록의 소속으로 되돌리지 않는다', () async {
    final repository = _DelayedSaveRepository(false);
    final container = _container(repository);
    final form = plantFormControllerProvider(
      const PlantFormArgs(plantId: null, placeId: _place),
    );
    final visit = container.listen(form, (_, _) {});
    await container.read(plantRegistrationPlaceProvider.future);
    await container.pump();
    final controller = container.read(form.notifier);
    controller.updateName('첫 등록');
    final pending = controller.submit(willClose: () => false);
    await container.pump();
    expect(repository.writes, 1);
    controller.selectPlace(plantRegistrationPlaceFallbacks[1]);
    repository.save.complete();
    expect(await pending, isNotNull);
    await container.pump();
    expect(visit.read().currentName, isEmpty);
    expect(visit.read().selectedPlaceId, plantRegistrationPlaceFallbacks[1].id);
    expect(repository.writes, 1);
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
        final pending = controller.submit(willClose: () => false);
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
        final pending = controller.submit(willClose: () => false);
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
      imageSelectionGatewayProvider.overrideWithValue(
        FakeImageSelectionGateway(() async => testSelectedImage()),
      ),
      plantRegistrationPlaceProvider.overrideWith(
        (ref) => plantRegistrationPlaceFallbacks,
      ),
    ],
  );
}

class _DelayedSaveRepository extends Fake
    implements PlantRepository, PlaceRepository {
  _DelayedSaveRepository(bool edit) : name = edit ? '기존 이름' : null;

  final save = Completer<void>();
  final registrations = <({String name, String? address, int? imageBytes})>[];
  int writes = 0;
  bool failRead = false;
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
  Future<PlantEditInfo> fetchPlantEditInfo({required String plantId}) async {
    if (failRead) throw StateError('수정 정보 조회 실패');
    return PlantEditInfo(name: name!);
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
  }) {
    registrations.add((
      name: nickname,
      address: null,
      imageBytes: image?.length,
    ));
    return _write(nickname);
  }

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
    String? idempotencyKey,
    MultipartFile? image,
    required String name,
    required String address,
  }) async {
    registrations.add((
      name: name,
      address: address,
      imageBytes: image?.length,
    ));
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
