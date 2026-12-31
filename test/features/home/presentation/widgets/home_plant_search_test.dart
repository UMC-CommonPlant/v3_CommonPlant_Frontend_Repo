import 'dart:async';

import 'package:commonplant_frontend/app/router/main_tab_shell.dart';
import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/home/presentation/home_screen.dart';
import 'package:commonplant_frontend/features/home/presentation/providers/home_plant_search.dart';
import 'package:commonplant_frontend/features/home/presentation/widgets/home_body.dart';
import 'package:commonplant_frontend/features/place/place_feature_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_invitation_controller.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_list_provider.dart';
import 'package:commonplant_frontend/shared/widgets/common_plant_card.dart';
import 'package:commonplant_frontend/shared/widgets/common_search_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../../helpers/test_viewport.dart';
import '../../../../helpers/text_layout.dart';
import '../../../../helpers/user_data_session.dart';

const _plants = [
  PlantSummary(id: 'a', name: '작은 Fern', placeId: 'garden1'),
  PlantSummary(id: 'b', name: '몬스테라'),
  PlantSummary(id: 'c', name: '작은 Fern', placeId: 'garden2'),
];

Future<void> _openSearch(WidgetTester tester) async {
  expect(find.byType(TextField), findsNothing);
  final search = find.bySemanticsLabel('애칭 검색');
  await tester.ensureVisible(search);
  await tester.pumpAndSettle();
  await tester.tap(search);
  await tester.pumpAndSettle();
  expect(find.text('My plant'), findsNothing);
  expect(tester.testTextInput.isVisible, isTrue);
}

void main() {
  test('애칭 일부를 대소문자와 앞뒤 공백에 관계없이 검색하고 같은 이름과 원순서를 유지한다', () {
    expect(matchingHomePlants(_plants, '  FeR  '), [_plants[0], _plants[2]]);
    expect(matchingHomePlants(_plants, '스테'), [_plants[1]]);
    expect(matchingHomePlants(_plants, '  '), _plants);
    expect(matchingHomePlants(_plants, 'garden'), isEmpty);
  });

  testWidgets('일치하는 애칭이 없을 때 등록 전과 구별하고 검색어를 지우면 추가 조회 없이 복원한다', (
    tester,
  ) async {
    var fetches = 0;
    await tester.pumpWidget(
      _app(
        fetch: () async {
          fetches++;
          return _plants;
        },
      ),
    );
    await tester.pumpAndSettle();
    await _openSearch(tester);
    final field = find.byType(TextField);
    await tester.enterText(field, '없는 애칭');
    await tester.pumpAndSettle();
    expect(find.text('애칭과 일치하는 식물이 없어요.'), findsOneWidget);
    expect(find.text('식물 추가하기'), findsNothing);
    expect(find.bySemanticsLabel('식물 추가'), findsNothing);
    expect(find.byType(CommonPlantCard), findsNothing);

    await tester.tap(find.bySemanticsLabel('검색어 삭제'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<CommonPlantCard>(find.byType(CommonPlantCard))
          .map((card) => card.key),
      _plants.map((plant) => ValueKey(plant.id)),
    );
    await tester.enterText(field, '몬스');
    await tester.pumpAndSettle();
    expect(find.byType(CommonPlantCard), findsOneWidget);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(find.text('My plant'), findsOneWidget);
    expect(find.bySemanticsLabel('식물 추가'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(CommonPlantCard), findsNWidgets(3));
    expect(fetches, 1);
  });

  testWidgets('식물이 없으면 검색창을 숨기고 기존 식물 추가 카드를 유지한다', (tester) async {
    await tester.pumpWidget(_app(fetch: () async => []));
    await tester.pumpAndSettle();
    expect(find.byType(CommonSearchTextField), findsNothing);
    expect(find.bySemanticsLabel('애칭 검색'), findsNothing);
    expect(find.text('식물 추가하기'), findsOneWidget);
  });

  testWidgets('작은 화면에서 같은 애칭의 두 번째 식물로 이동하고 돌아오면 검색 조건이 유지된다', (tester) async {
    await configureTextLayout(tester, scale: 2);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: HomeBody()),
        ),
        GoRoute(
          path: AppRoutePaths.plantDetail,
          builder: (_, state) => Scaffold(body: Text(state.uri.toString())),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(_app(router: router));
    await tester.pumpAndSettle();
    await _openSearch(tester);
    final field = find.byType(TextField);
    await tester.ensureVisible(field);
    await tester.enterText(field, 'feRN');
    await tester.pumpAndSettle();
    expect(find.text('몬스테라'), findsNothing);
    final second = find.byKey(const ValueKey('c'));
    await tester.ensureVisible(second);
    await tester.pumpAndSettle();
    await tester.tap(second);
    await tester.pumpAndSettle();
    expect(find.text('/plants/c?placeId=garden2'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, 'feRN');
    expect(find.text('몬스테라'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final size in [const Size(384, 853), TestViewports.compactWidth]) {
    testWidgets('키보드가 열린 첫 검색에서 결과와 애칭을 스크롤 없이 선택할 수 있다 ($size)', (
      tester,
    ) async {
      configureTestViewport(tester, size);
      addTearDown(tester.view.resetViewInsets);
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) =>
                const MainTabShell(location: '/', child: HomeScreen()),
          ),
          GoRoute(
            path: AppRoutePaths.plantDetail,
            builder: (_, state) => Scaffold(body: Text(state.uri.path)),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            useRemoteApiProvider.overrideWithValue(false),
            plantSummariesProvider.overrideWithValue(const AsyncData(_plants)),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      await _openSearch(tester);
      final field = find.byType(TextField);
      const keyboard = FakeViewPadding(bottom: 360);
      tester.view.viewInsets = keyboard;
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isTrue);
      await tester.enterText(field, '몬스');
      await tester.pumpAndSettle();
      expect(field.hitTestable(), findsOneWidget);
      expect(find.text('몬스테라').hitTestable(), findsOneWidget);
      expect(
        tester.getBottomLeft(find.text('몬스테라')).dy,
        lessThanOrEqualTo(size.height - keyboard.bottom),
      );
      expect(find.byType(CommonPlantCard).hitTestable(), findsOneWidget);

      await tester.enterText(field, '없는 애칭');
      await tester.pumpAndSettle();
      expect(find.text('애칭과 일치하는 식물이 없어요.').hitTestable(), findsOneWidget);
      FocusManager.instance.primaryFocus?.unfocus();
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(find.text('My place').hitTestable(), findsOneWidget);
      expect(tester.widget<TextField>(field).controller!.text, '없는 애칭');

      await tester.tap(field);
      tester.view.viewInsets = keyboard;
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isTrue);
      await tester.enterText(field, '몬스');
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CommonPlantCard));
      await tester.pumpAndSettle();
      expect(find.text('/plants/b'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('식물 재조회 중에는 검색을 유지하고 마지막 식물이 없어지면 닫는다', (tester) async {
    final reload = Completer<List<PlantSummary>>();
    var calls = 0;
    await tester.pumpWidget(
      _app(fetch: () async => ++calls == 1 ? _plants : await reload.future),
    );
    await tester.pumpAndSettle();
    await _openSearch(tester);
    final field = find.byType(TextField);
    await tester.enterText(field, '몬스');
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(tester.element(field));
    container.invalidate(remotePlantListProvider);
    await tester.pump();
    await tester.pump();
    expect(tester.widget<TextField>(field).controller!.text, '몬스');
    reload.complete([]);
    await tester.pumpAndSettle();
    expect(field, findsNothing);
    expect(find.text('식물 추가하기'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('데이터 세션이 바뀌면 입력창과 목록 필터를 함께 초기화한다', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await _openSearch(tester);
    final field = find.byType(TextField);
    await tester.enterText(field, '몬스');
    await tester.pumpAndSettle();
    expect(find.byType(CommonPlantCard), findsOneWidget);
    final container = ProviderScope.containerOf(tester.element(field));
    container.read(userDataSessionProvider.notifier).start();
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(find.text('My plant'), findsOneWidget);
    expect(find.byType(CommonPlantCard), findsNWidgets(3));
  });
}

Widget _app({Future<List<PlantSummary>> Function()? fetch, GoRouter? router}) {
  return ProviderScope(
    overrides: [
      authenticatedUserDataSession,
      useRemoteApiProvider.overrideWithValue(true),
      userPlaceSummariesProvider.overrideWith((ref) async => []),
      remotePlaceInvitationsProvider.overrideWith((ref) async => []),
      remotePlantListProvider.overrideWith(
        (ref) async => fetch?.call() ?? _plants,
      ),
    ],
    child: router == null
        ? const MaterialApp(home: Scaffold(body: HomeBody()))
        : MaterialApp.router(routerConfig: router),
  );
}
