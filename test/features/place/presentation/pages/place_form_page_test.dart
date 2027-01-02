import 'dart:async';

import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/theme/app_theme_tokens.dart';
import 'package:commonplant_frontend/features/image/data/gateways/image_selection_gateway.dart';
import 'package:commonplant_frontend/features/place/domain/entities/place_summary.dart';
import 'package:commonplant_frontend/features/place/domain/repositories/place_repository.dart';
import 'package:commonplant_frontend/features/place/place_repository_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/pages/place_form_page.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_form_controller.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../../helpers/image_selection.dart';
import '../../../../helpers/test_viewport.dart';
import '../../../../helpers/user_data_session.dart';

void main() {
  for (final isEdit in [false, true]) {
    for (final (viewport, keyboard) in [
      (TestViewports.compactWidth, 288.0),
      (TestViewports.shortHeight, 320.0),
    ]) {
      testWidgets(
        '장소 ${isEdit ? '수정' : '등록'} 중 키보드 위 버튼이 이름을 가리지 않는다 $viewport',
        (tester) async {
          configureTestViewport(tester, viewport);
          tester.view.padding = const FakeViewPadding(top: 24, bottom: 16);
          tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 16);
          addTearDown(tester.view.resetPadding);
          addTearDown(tester.view.resetViewPadding);
          addTearDown(tester.view.resetViewInsets);
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                authenticatedUserDataSession,
                useRemoteApiProvider.overrideWithValue(true),
                placeRepositoryProvider.overrideWithValue(
                  _EditablePlaceRepository(
                    const PlaceSummary(
                      id: 'room',
                      name: '거실',
                      address: '서울시 성북구',
                    ),
                  ),
                ),
              ],
              child: MaterialApp(
                home: PlaceFormPage(placeId: isEdit ? 'room' : null),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final name = find.byType(TextField);
          final action = find.widgetWithText(
            FilledButton,
            isEdit ? '완료' : '다음',
          );
          final initialButton = tester.getRect(action);
          await tester.tap(name);
          await tester.pumpAndSettle();
          tester.view.padding = const FakeViewPadding(top: 24);
          tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
          await tester.pumpAndSettle();
          tester.testTextInput.enterText('초록정원');
          await tester.pumpAndSettle();

          final button = tester.getRect(action);
          expect(tester.getBottomLeft(name).dy, lessThanOrEqualTo(button.top));
          expect(name.hitTestable(), findsOneWidget);
          expect(button.bottom, lessThanOrEqualTo(viewport.height - keyboard));
          expect(action.hitTestable(), findsOneWidget);

          tester.view.resetViewInsets();
          tester.view.padding = const FakeViewPadding(top: 24, bottom: 16);
          await tester.pumpAndSettle();
          expect(find.text('초록정원'), findsOneWidget);
          expect(tester.getRect(action), initialButton);
        },
      );
    }
  }

  testWidgets('키보드 위 비활성 다음 버튼은 불투명 배경과 입력 잠금을 유지한다', (tester) async {
    configureTestViewport(tester, TestViewports.shortHeight);
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: PlaceFormPage())),
    );
    await tester.pumpAndSettle();
    final button = find.widgetWithText(FilledButton, '다음');
    final initialBottom = tester.getBottomRight(button).dy;
    await tester.tap(find.byType(TextField));
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(tester.getBottomRight(button).dy, lessThan(initialBottom));
    expect(tester.getBottomRight(button).dy, lessThanOrEqualTo(667 - 300));
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    final material = tester.widget<Material>(
      find.descendant(of: button, matching: find.byType(Material)).first,
    );
    expect(material.color, AppThemeTokens.light.surfaceDisabled);
    expect(material.color!.a, 1);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.byType(PlaceFormPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final viewport in [
    TestViewports.reference,
    TestViewports.compactWidth,
    TestViewports.shortHeight,
  ]) {
    testWidgets('장소 수정 중 이름 변경·재탭은 요청을 늘리지 않는다 ($viewport)', (tester) async {
      configureTestViewport(tester, viewport);
      final response = Completer<PlaceSummary>();
      final repository = _EditablePlaceRepository(
        const PlaceSummary(id: 'place-1', name: '루프탑', address: '서울시 성북구'),
      )..updateResponse = response;
      await tester.pumpWidget(_remotePlaceEditApp(repository));
      await tester.pumpAndSettle();
      final initialFetches = repository.fetchCalls;

      await tester.enterText(find.byType(TextField), '첫 제출');
      await tester.pump();
      final button = find.widgetWithText(FilledButton, '완료');
      final repeatSubmit = tester.widget<FilledButton>(button).onPressed!;
      await tester.tap(button);
      await tester.pump();
      await tester.enterText(find.byType(TextField), '다음 제출');
      await tester.pump();
      // 비활성 프레임 전에 전달된 콜백도 Controller에서 차단해야 한다.
      repeatSubmit();
      await tester.pump();

      expect(repository.updateCalls, 1);
      expect(repository.latestUpdateName, '첫 제출');
      expect(tester.widget<FilledButton>(button).onPressed, isNull);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('다음 제출'), findsOneWidget);
      expect(find.text('홈'), findsNothing);

      response.complete(
        const PlaceSummary(id: 'place-1', name: '첫 제출', address: '서울시 성북구'),
      );
      await tester.pumpAndSettle();

      expect(repository.updateCalls, 1);
      expect(find.text('홈'), findsOneWidget);
      expect(find.byType(PlaceFormPage), findsNothing);
      expect(tester.takeException(), isNull);
      final fetchesAfterSave = repository.fetchCalls;

      repository.summary = const PlaceSummary(
        id: 'place-1',
        name: '최신 정원',
        address: '서울시 성북구',
      );
      GoRouter.of(tester.element(find.text('홈'))).go('/places/place-1/edit');
      await tester.pumpAndSettle();

      expect(
        [initialFetches, fetchesAfterSave, repository.fetchCalls],
        [1, 1, 2],
        reason: '수정 화면을 닫을 때는 재조회하지 않고 다시 열 때 최신 값을 한 번 조회한다.',
      );
      expect(repository.updateCalls, 1);
      expect(find.text('최신 정원'), findsOneWidget);
      expect(find.text('다음 제출'), findsNothing);
      expect(tester.widget<FilledButton>(button).onPressed, isNull);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('사진이 있는 장소 수정은 안내를 표시하고 화면과 입력을 유지한다', (tester) async {
    final repository = _EditablePlaceRepository(
      const PlaceSummary(
        id: 'place-1',
        name: '루프탑',
        address: '서울시 성북구',
        imageUrl: 'https://example.com/place.png',
      ),
    );
    await tester.pumpWidget(_remotePlaceEditApp(repository));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '루프탑 정원');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '완료'));
    await tester.pumpAndSettle();

    expect(repository.updateCalls, 0);
    expect(find.text(placeFormImagePreservationMessage), findsOneWidget);
    expect(find.text('루프탑 정원'), findsOneWidget);
    expect(find.text('홈'), findsNothing);
    expect(find.byType(PlaceFormPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('장소 수정 화면은 기존 장소 정보와 비활성 완료 버튼을 표시한다', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: PlaceFormPage(placeId: 'place-1')),
      ),
    );

    expect(find.text('장소 수정'), findsOneWidget);
    expect(find.text('스윗 홈_ 거실'), findsOneWidget);
    expect(find.text('주소'), findsOneWidget);
    expect(find.bySemanticsLabel('사진 선택'), findsOneWidget);
    expect(find.bySemanticsLabel('텍스트 삭제'), findsOneWidget);

    final completeButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, '완료'),
    );

    expect(completeButton.onPressed, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('장소 수정 화면은 이름이 변경되면 완료 버튼을 활성화한다', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: PlaceFormPage(placeId: 'place-1')),
      ),
    );

    await tester.enterText(find.byType(TextField), '스윗 홈_ 방');
    await tester.pump();

    final completeButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, '완료'),
    );

    expect(completeButton.onPressed, isNotNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('장소 등록 화면은 원격 주소가 없으면 안내하고 요청하지 않는다', (tester) async {
    final repository = _PendingPlaceRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          placeRepositoryProvider.overrideWithValue(repository),
        ],
        child: const MaterialApp(home: PlaceFormPage()),
      ),
    );

    await tester.enterText(find.byType(TextField), '거실');
    await tester.pump();

    await tester.tap(find.widgetWithText(FilledButton, '다음'));
    await tester.pump();

    expect(repository.createCalls, 0);
    expect(find.text('장소 주소를 입력해 주세요.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('remote 장소 수정 화면은 조회값으로 초기화하고 수정 API를 호출한다', (tester) async {
    final repository = _EditablePlaceRepository(
      const PlaceSummary(id: 'place-1', name: '루프탑', address: '서울시 성북구'),
    );

    await tester.pumpWidget(_remotePlaceEditApp(repository));
    await tester.pumpAndSettle();

    expect(find.text('루프탑'), findsOneWidget);
    expect(find.text('서울시 성북구'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '루프탑 정원');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '완료'));
    await tester.pumpAndSettle();

    expect(repository.updateCalls, 1);
    expect(repository.latestUpdateCode, 'place-1');
    expect(repository.latestUpdateName, '루프탑 정원');
    expect(repository.latestUpdateAddress, '서울시 성북구');
    expect(find.text('홈'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('장소 수정 중 연 알림 상세를 유지하고 복귀할 때만 저장을 마친다', (tester) async {
    final saved = Completer<PlaceSummary>();
    final repository = _EditablePlaceRepository(
      const PlaceSummary(id: 'place-1', name: '루프탑', address: '서울시 성북구'),
    )..updateResponse = saved;
    await tester.pumpWidget(_remotePlaceEditApp(repository));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '새 정원');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '완료'));
    await tester.pump();
    expect(repository.updateCalls, 1);
    final router = GoRouter.of(tester.element(find.byType(PlaceFormPage)));
    unawaited(router.push<void>('/plants/7'));
    await tester.pumpAndSettle();
    saved.complete(
      const PlaceSummary(id: 'place-1', name: '새 정원', address: '서울시 성북구'),
    );
    await tester.pumpAndSettle();
    expect(find.text('알림 상세'), findsOneWidget);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('홈'), findsOneWidget);
    expect(repository.updateCalls, 1);
    expect(repository.fetchCalls, 1);
  });

  for (final (replaced, editDuringSave) in [
    (false, false),
    (true, false),
    (true, true),
  ]) {
    testWidgets(
      editDuringSave
          ? '사진 저장 중 다시 연 장소의 다음 이름을 보존하고 사진 키 없는 추가 수정을 차단한다'
          : replaced
          ? '장소 수정 중 폼을 교체하고 다시 열면 늦게 저장된 대표 사진을 보호한다'
          : '가려진 장소 편집의 저장 후 같은 장소 편집을 열면 최신 대표 사진을 보호한다',
      (tester) async {
        if (replaced) configureTestViewport(tester, TestViewports.reference);
        const photo = NetworkImage('https://example.invalid/new.png');
        final image = (await tester.runAsync(
          () => createTestImage(cache: false),
        ))!;
        imageCache.putIfAbsent(
          photo,
          () => OneFrameImageStreamCompleter(
            Future.value(ImageInfo(image: image)),
          ),
        );
        addTearDown(() => imageCache.evict(photo));
        final saved = Completer<PlaceSummary>();
        final repository = _EditablePlaceRepository(
          const PlaceSummary(id: 'place-1', name: '거실', address: '서울시 성북구'),
        )..updateResponse = saved;
        final gateway = FakeImageSelectionGateway(
          () async => testSelectedImage(),
        );
        await tester.pumpWidget(
          _remotePlaceEditApp(repository, gateway: gateway),
        );
        await tester.pumpAndSettle();
        final router = GoRouter.of(tester.element(find.byType(PlaceFormPage)));
        final submit = find.widgetWithText(FilledButton, '완료');
        if (replaced) {
          await tester.tap(find.bySemanticsLabel('사진 선택'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('앨범에서 사진 선택'));
          await tester.pumpAndSettle();
        }
        await tester.enterText(find.byType(TextField), '우리 집');
        await tester.pump();
        await tester.tap(submit);
        await tester.pump();
        expect(repository.latestUpdateName, '우리 집');
        expect(repository.latestUpdateAddress, '서울시 성북구');
        if (replaced) {
          expect(
            repository.latestImage?.length,
            testSelectedImage().bytes.length,
          );
          router.go('/plants/7');
        } else {
          unawaited(router.push<void>('/plants/7'));
        }
        await tester.pumpAndSettle();
        if (replaced) {
          expect(find.byType(PlaceFormPage, skipOffstage: false), findsNothing);
          unawaited(router.push<void>('/places/place-1/edit'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          expect(router.state.uri.path, '/places/place-1/edit');
          expect(repository.updateCalls, 1);
          if (editDuringSave) {
            await tester.enterText(find.byType(TextField), '이름만 변경');
            FocusManager.instance.primaryFocus?.unfocus();
            await tester.pump();
            expect(find.text('이름만 변경'), findsOneWidget);
            expect(repository.fetchCalls, 1);
            expect(repository.latestUpdateName, '우리 집');
            expect(tester.widget<FilledButton>(submit).onPressed, isNull);
          }
        }
        repository.summary = const PlaceSummary(
          id: 'place-1',
          name: '서버의 이름',
          address: '서울시 성북구',
          imageUrl: 'https://example.invalid/new.png',
        );
        saved.complete(repository.summary);
        await tester.pumpAndSettle();
        if (!replaced) {
          unawaited(router.push<void>('/places/place-1/edit'));
          await tester.pumpAndSettle();
        }
        expect(repository.fetchCalls, 2);
        expect(find.image(photo), findsOneWidget);
        if (editDuringSave) {
          expect(find.text('이름만 변경'), findsOneWidget);
          expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
        } else {
          expect(find.text('서버의 이름'), findsOneWidget);
          expect(tester.widget<FilledButton>(submit).onPressed, isNull);
          await tester.enterText(find.byType(TextField), '이름만 변경');
          await tester.pump();
        }
        await tester.tap(submit);
        await tester.pumpAndSettle();
        expect(find.text(placeFormImagePreservationMessage), findsOneWidget);
        expect(find.text('이름만 변경'), findsOneWidget);
        expect(repository.latestUpdateName, '우리 집');
        expect(repository.updateCalls, 1);
        expect(repository.fetchCalls, 2);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('알림 상세'), findsOneWidget);
        unawaited(router.push<void>('/places/place-1/edit'));
        await tester.pumpAndSettle();
        expect(find.text('이름만 변경'), findsNothing);
        expect(find.text('서버의 이름'), findsOneWidget);
        expect(tester.widget<FilledButton>(submit).onPressed, isNull);
        expect(repository.updateCalls, 1);
        expect(repository.fetchCalls, 3);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('remote 장소 검증 오류를 폼 필드에 표시하고 원격 상세 메시지는 숨긴다', (tester) async {
    final repository =
        _EditablePlaceRepository(
            const PlaceSummary(id: 'place-1', name: '루프탑', address: '서울시 성북구'),
          )
          ..updateError = const ApiException(
            message: 'raw backend validation detail',
            statusCode: 400,
            code: 'C001',
            kind: ApiFailureKind.validation,
            fieldErrors: [
              ApiFieldError(field: 'request.name', reason: '이름 필드 오류'),
              ApiFieldError(field: 'address', reason: '주소 필드 오류'),
            ],
          );
    await tester.pumpWidget(_remotePlaceEditApp(repository));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '루프탑 정원');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '완료'));
    await tester.pumpAndSettle();

    expect(find.text('입력 내용을 확인해 주세요.'), findsOneWidget);
    expect(find.text('이름 필드 오류'), findsOneWidget);
    expect(find.text('주소 필드 오류'), findsOneWidget);
    expect(find.textContaining('raw backend'), findsNothing);

    await tester.enterText(find.byType(TextField), '새 이름');
    await tester.pump();
    expect(find.text('이름 필드 오류'), findsNothing);
    expect(find.text('주소 필드 오류'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

Widget _remotePlaceEditApp(
  PlaceRepository repository, {
  FakeImageSelectionGateway? gateway,
}) {
  final router = GoRouter(
    initialLocation: '/places/place-1/edit',
    routes: [
      GoRoute(path: '/', builder: (context, state) => const Text('홈')),
      GoRoute(path: '/plants/7', builder: (_, _) => const Text('알림 상세')),
      GoRoute(
        path: '/places/:placeId/edit',
        builder: (context, state) =>
            PlaceFormPage(placeId: state.pathParameters['placeId']),
      ),
    ],
  );
  addTearDown(router.dispose);

  return ProviderScope(
    overrides: [
      authenticatedUserDataSession,
      useRemoteApiProvider.overrideWithValue(true),
      placeRepositoryProvider.overrideWithValue(repository),
      if (gateway != null)
        imageSelectionGatewayProvider.overrideWithValue(gateway),
    ],
    child: MaterialApp.router(routerConfig: router),
  );
}

class _PendingPlaceRepository extends Fake implements PlaceRepository {
  final Completer<String> _completer = Completer<String>();
  int createCalls = 0;

  @override
  Future<String> createPlace({
    String? idempotencyKey,
    MultipartFile? image,
    required String name,
    required String address,
  }) {
    createCalls++;
    return _completer.future;
  }
}

class _EditablePlaceRepository extends Fake implements PlaceRepository {
  _EditablePlaceRepository(this.summary);

  PlaceSummary summary;
  Completer<PlaceSummary>? updateResponse;
  Object? updateError;
  int fetchCalls = 0;
  int updateCalls = 0;
  MultipartFile? latestImage;
  String? latestUpdateCode;
  String? latestUpdateName;
  String? latestUpdateAddress;

  @override
  Future<PlaceSummary> fetchPlace(String code) async {
    fetchCalls++;
    return summary;
  }

  @override
  Future<PlaceSummary> updatePlace({
    MultipartFile? image,
    required String code,
    required String name,
    required String address,
    String? imageKey,
  }) async {
    updateCalls++;
    latestImage = image;
    latestUpdateCode = code;
    latestUpdateName = name;
    latestUpdateAddress = address;

    if (updateError != null) throw updateError!;

    return updateResponse?.future ??
        PlaceSummary(id: code, name: name, address: address);
  }
}
