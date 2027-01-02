import 'dart:async';

import 'package:commonplant_frontend/app/router/app_routes.dart';
import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/features/image/data/gateways/image_selection_gateway.dart';
import 'package:commonplant_frontend/features/plant/domain/entities/plant_detail.dart';
import 'package:commonplant_frontend/features/plant/domain/repositories/plant_repository.dart';
import 'package:commonplant_frontend/features/plant/plant_repository_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/fixtures/plant_registration_place_fixture.dart';
import 'package:commonplant_frontend/features/plant/presentation/pages/plant_form_page.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_form_controller.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_list_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_registration_place_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/widgets/plant_form_scaffold.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../../helpers/form_retry.dart';
import '../../../../helpers/image_selection.dart';
import '../../../../helpers/test_viewport.dart';
import '../../../../helpers/user_data_session.dart';

void main() {
  testWidgets('사진 key가 없는 식물 수정은 안내를 표시하고 API를 호출하지 않는다', (tester) async {
    final repository = _StaticEditInfoPlantRepository(
      const PlantEditInfo(
        name: '몬테',
        imageUrl: 'https://example.com/plant.png',
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          plantRepositoryProvider.overrideWithValue(repository),
        ],
        child: const MaterialApp(
          home: PlantFormPage(plantId: 'plant-1', placeId: 'place-1'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '몬테라');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '완료'));
    await tester.pumpAndSettle();

    expect(repository.updateCalls, 0);
    expect(find.text(plantFormImagePreservationMessage), findsOneWidget);
    expect(find.text('몬테라'), findsOneWidget);
    expect(find.byType(PlantFormPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('식물 등록 정보 입력 화면은 Figma 기준 필드를 표시한다', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: PlantFormPage())),
    );

    expect(find.text('식물 등록 (2/2)'), findsOneWidget);
    expect(find.text('장소 선택'), findsOneWidget);
    expect(find.text('스윗 홈_거실'), findsOneWidget);
    expect(find.text('낫 스윗 회사_가든'), findsOneWidget);
    expect(find.text('마지막으로 물 준 날짜'), findsOneWidget);
    expect(find.text('날짜 선택'), findsOneWidget);
    expect(find.text('2023. 01. 30'), findsNothing);
    expect(find.text('선택하지 않을 시, 등록일을 기준으로 설정합니다'), findsOneWidget);
    expect(find.text('취소'), findsOneWidget);
    expect(find.text('등록'), findsOneWidget);
  });

  testWidgets('식물 수정 화면은 Figma 기준 입력 상태와 비활성 완료 버튼을 표시한다', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: PlantFormPage(plantId: 'plant-1')),
      ),
    );

    expect(find.text('식물 수정'), findsOneWidget);
    expect(find.text('몬테'), findsOneWidget);
    expect(find.text('2/10', findRichText: true), findsOneWidget);
    expect(find.bySemanticsLabel('사진 선택'), findsOneWidget);

    final completeButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, '완료'),
    );
    expect(completeButton.onPressed, isNull);
  });

  testWidgets('식물 등록 화면에서 선택한 날짜를 폼에 표시한다', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: PlantFormPage())),
    );

    await tester.ensureVisible(find.text('날짜 선택'));
    await tester.tap(find.text('날짜 선택'));
    await tester.pumpAndSettle();

    final calendar = tester.widget<CalendarDatePicker>(
      find.byType(CalendarDatePicker),
    );
    calendar.onDateChanged(DateTime(2026, 8, 25));
    await tester.pump();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(find.text('2026. 08. 25'), findsOneWidget);
    expect(find.text('날짜 선택'), findsNothing);
  });

  for (final (apiDate, displayDate) in [
    ('2026-05-25', '2026. 05. 25'),
    ('2026-11-29T00:01:00+09:00', '2026. 11. 29'),
  ]) {
    testWidgets('식물 수정 화면은 API에서 불러온 마지막 물 준 날짜를 복원한다 ($apiDate)', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authenticatedUserDataSession,
            useRemoteApiProvider.overrideWithValue(true),
            plantRepositoryProvider.overrideWithValue(
              _StaticEditInfoPlantRepository(
                PlantEditInfo(name: '필로덴드론', lastWateredDate: apiDate),
              ),
            ),
          ],
          child: const MaterialApp(
            home: PlantFormPage(plantId: 'plant-1', placeId: 'place-1'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(displayDate), findsOneWidget);
      expect(find.text('필로덴드론'), findsOneWidget);
    });
  }

  testWidgets('미래 API 날짜는 보존하되 날짜 선택기는 오늘 이후를 허용하지 않는다', (tester) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final futureDate = DateTime(today.year + 1, today.month, today.day);
    final apiDate = _apiDate(futureDate);
    final displayDate = _displayDate(futureDate);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          plantRepositoryProvider.overrideWithValue(
            _StaticEditInfoPlantRepository(
              PlantEditInfo(name: '필로덴드론', lastWateredDate: apiDate),
            ),
          ),
        ],
        child: const MaterialApp(
          home: PlantFormPage(plantId: 'plant-1', placeId: 'place-1'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(displayDate), findsOneWidget);

    await tester.tap(find.text(displayDate));
    await tester.pumpAndSettle();

    final calendar = tester.widget<CalendarDatePicker>(
      find.byType(CalendarDatePicker),
    );
    expect(calendar.initialDate, today);
    expect(calendar.lastDate, today);

    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();

    expect(find.byType(CalendarDatePicker), findsNothing);
    expect(find.text(displayDate), findsOneWidget);
  });

  for (final isEdit in [false, true]) {
    testWidgets(
      '식물 ${isEdit ? '수정' : '등록'} 성공 시 알림 상세를 유지하고 복귀하면 완료 경로로 한 번 이동한다',
      (tester) async {
        configureTestViewport(tester, TestViewports.reference);
        late final create = _PendingPlantCreateRepository();
        late final edit = _PendingPlantRepository();
        final formRoute = isEdit
            ? AppRouteNames.plantEdit
            : AppRouteNames.plantCreateDetails;
        final savedLocation = isEdit
            ? AppRoutePaths.plantDetailLocation('7', placeId: 'room')
            : AppRoutePaths.home;
        final router = GoRouter(
          initialLocation: isEdit
              ? AppRoutePaths.plantEditLocation('7', placeId: 'room')
              : AppRoutePaths.plantCreateDetails,
          routes: [
            buildAppRoutes().whereType<GoRoute>().singleWhere(
              (route) => route.name == formRoute,
            ),
            GoRoute(
              path: AppRoutePaths.home,
              builder: (_, _) => const Scaffold(body: Text('테스트 홈')),
            ),
            GoRoute(
              path: AppRoutePaths.plantDetail,
              builder: (_, state) =>
                  Scaffold(body: Text('식물 ${state.pathParameters['plantId']}')),
            ),
          ],
        );
        addTearDown(router.dispose);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authenticatedUserDataSession,
              useRemoteApiProvider.overrideWithValue(true),
              plantRepositoryProvider.overrideWithValue(isEdit ? edit : create),
              plantRegistrationPlaceProvider.overrideWith(
                (ref) => [plantRegistrationPlaceFallbacks.first],
              ),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pumpAndSettle();
        var arrivals = 0;
        router.routerDelegate.addListener(() {
          if (router.state.uri.toString() == savedLocation) arrivals++;
        });
        await tester.enterText(find.byType(TextField).first, '반려식물');
        await tester.pump();
        await tester.tap(
          find.widgetWithText(FilledButton, isEdit ? '완료' : '등록'),
        );
        await tester.pump();
        expect(isEdit ? edit.updateCalls : create.createCalls, 1);

        unawaited(router.push<void>(AppRoutePaths.plantDetailLocation('42')));
        await tester.pumpAndSettle();
        expect(find.text('식물 42'), findsOneWidget);
        (isEdit ? edit._completer : create._completer).complete();
        await tester.pumpAndSettle();
        expect(find.text('식물 42'), findsOneWidget);
        expect(arrivals, 0);

        expect(await tester.binding.handlePopRoute(), isTrue);
        await tester.pumpAndSettle();
        expect(router.state.uri.toString(), savedLocation);
        expect(find.text(isEdit ? '식물 7' : '테스트 홈'), findsOneWidget);
        expect(find.byType(PlantFormPage), findsNothing);
        expect(arrivals, 1);
        expect(router.canPop(), isFalse);
        expect(isEdit ? edit.updateCalls : create.createCalls, 1);
        expect(tester.takeException(), isNull);
      },
    );
  }

  registerReopenedPlantEditTests();
  _registerPlantSubmissionTests();
}

void registerReopenedPlantEditTests() {
  void testReopenedEdit(
    String title, {
    bool discard = false,
    bool replaced = false,
    bool editDuringSave = false,
    bool coveredAgain = false,
    bool openThirdForm = false,
  }) {
    testWidgets(title, (tester) async {
      // Android 키보드의 물리 픽셀 여백도 기기의 배율로 환산한다.
      configureTestViewport(
        tester,
        TestViewports.reference,
        devicePixelRatio: tester.view.devicePixelRatio,
      );
      final repository = _PendingPlantRepository();
      if (editDuringSave) {
        repository.editInfo = const PlantEditInfo(
          name: '몬테',
          imageKey: 'before.png',
        );
      }
      final gateway = FakeImageSelectionGateway(
        () async => testSelectedImage(),
      );
      final edit = AppRoutePaths.plantEditLocation('7', placeId: 'room');
      final detail = AppRoutePaths.plantDetailLocation('7', placeId: 'room');
      final router = GoRouter(
        initialLocation: edit,
        routes: [
          buildAppRoutes().whereType<GoRoute>().singleWhere(
            (route) => route.name == AppRouteNames.plantEdit,
          ),
          GoRoute(
            path: AppRoutePaths.plantDetail,
            builder: (context, state) => Scaffold(
              body: TextButton(
                onPressed: () => context.push(edit),
                child: const Text('같은 식물 다시 수정'),
              ),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authenticatedUserDataSession,
            useRemoteApiProvider.overrideWithValue(true),
            plantRepositoryProvider.overrideWithValue(repository),
            imageSelectionGatewayProvider.overrideWithValue(gateway),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      expect(repository.editReads, 1);
      expect(find.text('몬테'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('사진 선택'));
      await tester.pumpAndSettle();
      expect(find.text('선택 취소'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, '첫 저장');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      final submit = find.widgetWithText(FilledButton, '완료');
      await tester.tap(submit);
      await tester.pump();
      expect(repository.updateCalls, 1);
      expect(repository.lastName, '첫 저장');
      expect(repository.lastImage?.length, testSelectedImage().bytes.length);
      expect(repository.lastImageKey, editDuringSave ? 'before.png' : null);

      if (replaced) {
        router.go(detail);
      } else {
        unawaited(router.push<void>(detail));
      }
      await tester.pumpAndSettle();
      expect(router.state.uri.toString(), detail);
      if (replaced) {
        expect(find.byType(PlantFormPage, skipOffstage: false), findsNothing);
      }
      if (replaced || editDuringSave) {
        await tester.tap(find.text('같은 식물 다시 수정'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(router.state.uri.toString(), edit);
        expect(repository.updateCalls, 1);
        if (editDuringSave) {
          await tester.enterText(find.byType(TextField).first, '이름만 변경');
          FocusManager.instance.primaryFocus?.unfocus();
          await tester.pump();
          expect(find.text('이름만 변경'), findsOneWidget);
          expect(repository.editReads, 1);
          expect(repository.lastName, '첫 저장');
          expect(tester.widget<FilledButton>(submit).onPressed, isNull);
        }
      }
      if (coveredAgain) {
        unawaited(router.push<void>(detail));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(router.state.uri.toString(), detail);
      }
      repository.editInfo = const PlantEditInfo(
        name: '서버 최신 이름',
        imageKey: 'uploaded.png',
      );
      repository._completer.complete();
      await tester.pumpAndSettle();
      if (coveredAgain) {
        expect(router.state.uri.toString(), detail);
        router.pop();
        await tester.pumpAndSettle();
        expect(router.state.uri.toString(), edit);
      }
      if (!replaced && !editDuringSave) {
        expect(router.state.uri.toString(), detail);
        await tester.tap(find.text('같은 식물 다시 수정'));
        await tester.pumpAndSettle();
      }

      expect(
        find.byType(PlantFormPage, skipOffstage: false),
        findsNWidgets(replaced ? 1 : 2),
      );
      expect(repository.editReads, 2);
      expect(find.text(editDuringSave ? '이름만 변경' : '서버 최신 이름'), findsOneWidget);
      expect(find.text('첫 저장'), findsNothing);
      expect(find.text('선택 취소'), findsNothing);
      expect(
        tester.widget<FilledButton>(submit).onPressed,
        editDuringSave ? isNotNull : isNull,
      );

      if (replaced) {
        await tester.tap(find.bySemanticsLabel('사진 선택'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('선택 취소'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<FilledButton>(submit).onPressed,
          editDuringSave ? isNotNull : isNull,
        );
      }

      if (discard) {
        await tester.tap(find.bySemanticsLabel('사진 선택'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).first, '버릴 이름');
        await tester.pump();
        unawaited(router.push<void>(detail));
        await tester.pumpAndSettle();
        if (openThirdForm) {
          await tester.tap(find.text('같은 식물 다시 수정'));
          await tester.pumpAndSettle();
          expect(router.state.uri.toString(), edit);
          expect(await tester.binding.handlePopRoute(), isTrue);
          await tester.pumpAndSettle();
          expect(router.state.uri.toString(), detail);
        }
        expect(await tester.binding.handlePopRoute(), isTrue);
        await tester.pumpAndSettle();
        expect(repository.updateCalls, 1);
        expect(repository.editReads, 2);
        expect(find.text('버릴 이름'), findsOneWidget);
        expect(find.text('선택 취소'), findsOneWidget);
        expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
        expect(await tester.binding.handlePopRoute(), isTrue);
        await tester.pumpAndSettle();
        expect(router.state.uri.toString(), detail);
        expect(repository.updateCalls, 1);

        await tester.tap(find.text('같은 식물 다시 수정'));
        await tester.pumpAndSettle();
        expect(router.state.uri.toString(), edit);
        expect(repository.editReads, 3);
        expect(find.text('버릴 이름'), findsNothing);
        expect(find.text('서버 최신 이름'), findsOneWidget);
        expect(find.text('선택 취소'), findsNothing);
        expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      }

      if (!editDuringSave) {
        await tester.enterText(find.byType(TextField).first, '이름만 변경');
      }
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      expect(repository.updateCalls, 1);
      expect(find.text('이름만 변경'), findsOneWidget);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(repository.updateCalls, 2);
      expect(repository.lastName, '이름만 변경');
      expect(repository.lastImageKey, 'uploaded.png');
      expect(repository.lastImage, isNull);
      expect(gateway.calls, discard || replaced ? 2 : 1);
      expect(router.state.uri.toString(), detail);
      expect(repository.editReads, discard ? 3 : 2);
      expect(tester.takeException(), isNull);
    });
  }

  testReopenedEdit(
    '[427] 알림에서 식물 수정을 한 번 더 열었다가 돌아오면 기존 초안과 사진을 유지한다',
    discard: true,
    openThirdForm: true,
  );
  testReopenedEdit('사진 저장 중 알림으로 연 같은 식물을 다시 수정하면 서버의 새 사진을 유지한다');
  testReopenedEdit(
    '알림 상세에서 식물 수정을 취소하고 다시 열면 이름만 저장할 때 폐기한 사진을 보내지 않는다',
    discard: true,
  );
  testReopenedEdit(
    '식물 수정 중 폼을 교체하고 다시 열면 사진 선택 취소 후에도 새 키를 유지한다',
    replaced: true,
  );
  testReopenedEdit(
    '사진 저장 중 다시 연 식물의 다음 애칭을 보존하고 최신 사진 키로 저장한다',
    replaced: true,
    editDuringSave: true,
  );
  testReopenedEdit(
    '사진 저장 중 알림에서 겹쳐 연 식물 편집도 다음 애칭과 최신 사진을 함께 저장한다',
    editDuringSave: true,
  );
  testReopenedEdit(
    '두 번째 알림이 가려도 다시 연 식물의 다음 애칭과 최신 사진을 함께 저장한다',
    editDuringSave: true,
    coveredAgain: true,
  );
}

void _registerPlantSubmissionTests() {
  for (final (result, fails, retries) in [
    ('성공하면 홈으로 돌아가 목록을 한 번 갱신한다', false, false),
    ('실패하면 초안을 유지하고 갱신 없이 취소할 수 있다', true, false),
    ('실패 후 재시도에 성공해야 목록을 갱신한다', true, true),
  ]) {
    testWidgets('식물 등록 중 이탈을 막고 $result', (tester) async {
      configureTestViewport(tester, TestViewports.reference);
      final repository = _PendingPlantCreateRepository();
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
      addTearDown(container.dispose);
      container.listen(remotePlantListProvider, (_, _) {});
      final router = GoRouter(
        initialLocation: AppRoutePaths.home,
        routes: [
          GoRoute(
            path: AppRoutePaths.home,
            builder: (context, state) => const Scaffold(body: Text('테스트 홈')),
          ),
          buildAppRoutes().whereType<GoRoute>().singleWhere(
            (route) => route.name == AppRouteNames.plantCreateDetails,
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
      expect(repository.listReads, 1);
      unawaited(router.push<void>(AppRoutePaths.plantCreateDetails));
      await tester.pumpAndSettle();
      expect(router.canPop(), isTrue);
      await tester.enterText(find.byType(TextField).first, '반려식물');
      await tester.pump();

      final back = find.byIcon(Icons.arrow_back_ios_new);
      final backPosition = tester.getCenter(back);
      final cancel = find.widgetWithText(FilledButton, '취소');
      final submit = find.widgetWithText(FilledButton, '등록');
      final staleCancel = tester.widget<FilledButton>(cancel).onPressed!;
      await tester.tap(submit);
      await tester.pump();
      expect(tester.widget<FilledButton>(cancel).onPressed, isNull);
      expect(back, findsNothing);
      await tester.tap(cancel);
      staleCancel();
      await tester.pump();
      await tester.tapAt(backPosition);
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(router.state.uri.path, AppRoutePaths.plantCreateDetails);
      expect(repository.createCalls, 1);
      expect(repository.listReads, 1);

      if (fails) {
        repository._completer.completeError(StateError('등록 실패'));
        await tester.pumpAndSettle();
        expect(find.text('식물 등록에 실패했어요'), findsOneWidget);
        expect(find.text('반려식물'), findsOneWidget);
        expect(back.hitTestable(), findsOneWidget);
        expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
        expect(tester.widget<FilledButton>(cancel).onPressed, isNotNull);
        expect(repository.listReads, 1);
        await tester.pump(
          tester.widget<SnackBar>(find.byType(SnackBar)).duration,
        );
        await tester.pumpAndSettle();
        if (retries) {
          repository._completer = Completer<void>();
          await tester.tap(submit);
          await tester.pump();
          expect(repository.createCalls, 2);
          expect(repository.listReads, 1);
          expect(tester.widget<FilledButton>(cancel).onPressed, isNull);
        } else {
          await tester.tap(cancel);
        }
      }
      final saved = !fails || retries;
      if (saved) {
        repository._completer.complete();
      }
      await tester.pumpAndSettle();
      expect(router.state.uri.path, AppRoutePaths.home);
      expect(find.text('테스트 홈'), findsOneWidget);
      expect(repository.createCalls, retries ? 2 : 1);
      expect(repository.listReads, saved ? 2 : 1);
      expect(tester.takeException(), isNull);
    });
  }

  for (final viewport in [
    TestViewports.reference,
    TestViewports.compactWidth,
    TestViewports.shortHeight,
  ]) {
    testWidgets('식물 등록 중 장소 변경·재탭도 잠금을 유지하고 실패하면 해제한다 ($viewport)', (
      tester,
    ) async {
      configureTestViewport(tester, viewport);
      final repository = _PendingPlantCreateRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authenticatedUserDataSession,
            useRemoteApiProvider.overrideWithValue(true),
            plantRepositoryProvider.overrideWithValue(repository),
            plantRegistrationPlaceProvider.overrideWith(
              (ref) => plantRegistrationPlaceFallbacks.take(2).toList(),
            ),
          ],
          child: const MaterialApp(home: PlantFormPage()),
        ),
      );
      await tester.pumpAndSettle();

      final button = find.widgetWithText(FilledButton, '등록');
      expect(tester.widget<FilledButton>(button).onPressed, isNull);
      await tester.enterText(find.byType(TextField).first, '반려식물');
      await tester.pump();
      final repeatSubmit = tester.widget<FilledButton>(button).onPressed!;
      await tester.tap(button);
      await tester.pump();
      final nextPlace = find.text(plantRegistrationPlaceFallbacks[1].name);
      await tester.ensureVisible(nextPlace);
      await tester.pump();
      await tester.tap(nextPlace);
      await tester.pump();
      repeatSubmit();
      await tester.pump();

      expect(repository.createCalls, 1);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      final submitButton = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, '등록'),
      );
      expect(submitButton.onPressed, isNull);
      expect(
        tester
            .widget<PlantCreateScaffold>(find.byType(PlantCreateScaffold))
            .selectedPlaceId,
        plantRegistrationPlaceFallbacks[1].id,
      );

      repository._completer.completeError(StateError('첫 요청 실패'));
      await tester.pumpAndSettle();
      expect(find.text('식물 등록에 실패했어요'), findsOneWidget);
      expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
      expect(
        tester
            .widget<PlantCreateScaffold>(find.byType(PlantCreateScaffold))
            .selectedPlaceId,
        plantRegistrationPlaceFallbacks[1].id,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('식물 등록 실패 안내가 떠 있어도 입력을 유지하고 즉시 다시 등록한다', (tester) async {
    configureTestViewport(tester, TestViewports.compactWidth);
    final repository = _FailingPlantCreateRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          plantRepositoryProvider.overrideWithValue(repository),
          plantRegistrationPlaceProvider.overrideWith(
            (ref) => [plantRegistrationPlaceFallbacks.first],
          ),
        ],
        child: const MaterialApp(home: PlantFormPage()),
      ),
    );
    await tester.pumpAndSettle();

    final button = find.widgetWithText(FilledButton, '등록');
    await tester.enterText(find.byType(TextField).first, '반려식물');
    await tester.pump();
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(repository.createCalls, 1);
    expect(find.text('식물 등록에 실패했어요'), findsOneWidget);
    expect(find.textContaining('raw failure'), findsNothing);

    expect(find.text('반려식물'), findsOneWidget);
    expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
    await tapRetryDuringSnackBar(tester, button);
    expect(repository.createCalls, 2);
  });

  for (final viewport in [
    TestViewports.reference,
    TestViewports.compactWidth,
    TestViewports.shortHeight,
  ]) {
    testWidgets('식물 수정 중 이름 변경·재탭도 잠금을 유지하고 실패하면 해제한다 ($viewport)', (
      tester,
    ) async {
      configureTestViewport(tester, viewport);
      final repository = _PendingPlantRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authenticatedUserDataSession,
            useRemoteApiProvider.overrideWithValue(true),
            plantRepositoryProvider.overrideWithValue(repository),
          ],
          child: const MaterialApp(
            home: PlantFormPage(plantId: 'plant-1', placeId: 'place-1'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, '몬테라');
      await tester.pump();

      final button = find.widgetWithText(FilledButton, '완료');
      final repeatSubmit = tester.widget<FilledButton>(button).onPressed!;
      await tester.tap(button);
      await tester.pump();
      await tester.enterText(find.byType(TextField).first, '다음 이름');
      await tester.pump();
      repeatSubmit();
      await tester.pump();

      expect(repository.updateCalls, 1);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      final completeButton = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, '완료'),
      );

      expect(completeButton.onPressed, isNull);
      expect(find.text('다음 이름'), findsOneWidget);

      repository._completer.completeError(StateError('첫 요청 실패'));
      await tester.pumpAndSettle();
      expect(find.text('식물 수정에 실패했어요'), findsOneWidget);
      expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
      expect(find.text('다음 이름'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('식물 수정 실패 안내가 떠 있어도 입력을 유지하고 즉시 다시 저장한다', (tester) async {
    configureTestViewport(tester, TestViewports.reference);
    final repository = _FailingPlantUpdateRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          plantRepositoryProvider.overrideWithValue(repository),
        ],
        child: const MaterialApp(
          home: PlantFormPage(plantId: 'plant-1', placeId: 'place-1'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final button = find.widgetWithText(FilledButton, '완료');
    await tester.enterText(find.byType(TextField).first, '몬테라');
    await tester.pump();
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(repository.updateCalls, 1);
    expect(find.text('식물 수정에 실패했어요'), findsOneWidget);
    expect(find.textContaining('raw failure'), findsNothing);

    expect(find.text('몬테라'), findsOneWidget);
    expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
    await tapRetryDuringSnackBar(tester, button);
    expect(repository.updateCalls, 2);
  });

  testWidgets('remote loading 상태는 식물 수정 폼 대신 로딩 안내를 표시한다', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          plantRepositoryProvider.overrideWithValue(
            _PendingEditInfoPlantRepository(),
          ),
        ],
        child: const MaterialApp(
          home: PlantFormPage(plantId: 'plant-remote', placeId: 'place-1'),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('식물 수정 정보를 불러오고 있어요'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('remote empty 상태는 식물 수정 정보 없음 안내를 표시한다', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          plantRepositoryProvider.overrideWithValue(
            _StaticEditInfoPlantRepository(const PlantEditInfo(name: '')),
          ),
        ],
        child: const MaterialApp(
          home: PlantFormPage(plantId: 'plant-empty', placeId: 'place-1'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('식물 수정 정보를 찾을 수 없어요'), findsOneWidget);
    expect(find.text('다시 식물 상세에서 수정해 주세요'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('remote error 상태는 재시도 후 식물 수정 폼을 표시한다', (tester) async {
    final repository = _RetryEditInfoPlantRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          plantRepositoryProvider.overrideWithValue(repository),
        ],
        child: const MaterialApp(
          home: PlantFormPage(plantId: 'plant-retry', placeId: 'place-1'),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('식물 수정 정보를 불러오지 못했어요'), findsOneWidget);
    expect(find.text('다시 시도'), findsOneWidget);

    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();

    expect(repository.editInfoFetchCalls, 2);
    expect(find.text('필로덴드론'), findsOneWidget);
    expect(find.text('식물 수정 정보를 불러오지 못했어요'), findsNothing);
  });
}

String _apiDate(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');

  return '${date.year}-$month-$day';
}

String _displayDate(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');

  return '${date.year}. $month. $day';
}

class _PendingPlantCreateRepository extends Fake implements PlantRepository {
  var _completer = Completer<void>();
  int createCalls = 0;
  int listReads = 0;

  @override
  Future<List<PlantSummary>> fetchPlants({int page = 0, int size = 20}) async {
    listReads++;
    return const [];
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
    createCalls++;
    return _completer.future;
  }
}

class _FailingPlantCreateRepository extends Fake implements PlantRepository {
  int createCalls = 0;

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
    throw StateError('raw failure');
  }
}

class _PendingPlantRepository extends Fake implements PlantRepository {
  final Completer<void> _completer = Completer<void>();
  PlantEditInfo editInfo = const PlantEditInfo(name: '몬테');
  int editReads = 0;
  int updateCalls = 0;
  String? lastName;
  String? lastImageKey;
  MultipartFile? lastImage;

  @override
  Future<void> updatePlant({
    MultipartFile? image,
    required String plantId,
    required String placeCode,
    String? imageKey,
    String? nickname,
    String? lastWateredDate,
  }) {
    updateCalls++;
    lastName = nickname;
    lastImageKey = imageKey;
    lastImage = image;
    return _completer.future;
  }

  @override
  Future<PlantEditInfo> fetchPlantEditInfo({required String plantId}) async {
    editReads++;
    return editInfo;
  }
}

class _FailingPlantUpdateRepository extends Fake implements PlantRepository {
  int updateCalls = 0;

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
    throw StateError('raw failure');
  }

  @override
  Future<PlantEditInfo> fetchPlantEditInfo({required String plantId}) async {
    return const PlantEditInfo(name: '몬테');
  }
}

class _PendingEditInfoPlantRepository extends Fake implements PlantRepository {
  final Completer<PlantEditInfo> _completer = Completer<PlantEditInfo>();

  @override
  Future<PlantEditInfo> fetchPlantEditInfo({required String plantId}) {
    return _completer.future;
  }
}

class _StaticEditInfoPlantRepository extends Fake implements PlantRepository {
  _StaticEditInfoPlantRepository(this.editInfo);

  final PlantEditInfo editInfo;
  int updateCalls = 0;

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
  }

  @override
  Future<PlantEditInfo> fetchPlantEditInfo({required String plantId}) async {
    return editInfo;
  }
}

class _RetryEditInfoPlantRepository extends Fake implements PlantRepository {
  int editInfoFetchCalls = 0;

  @override
  Future<PlantEditInfo> fetchPlantEditInfo({required String plantId}) async {
    editInfoFetchCalls++;

    if (editInfoFetchCalls == 1) {
      throw Exception('network');
    }

    return const PlantEditInfo(name: '필로덴드론');
  }
}
