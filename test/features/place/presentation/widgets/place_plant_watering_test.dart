import 'package:commonplant_frontend/app/router/app_router.dart';
import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/core/time/local_day_provider.dart';
import 'package:commonplant_frontend/features/place/domain/entities/place_detail.dart';
import 'package:commonplant_frontend/features/place/presentation/mappers/place_detail_view_mapper.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_plant_options_controller.dart';
import 'package:commonplant_frontend/features/place/presentation/widgets/place_plant_list.dart';
import 'package:commonplant_frontend/shared/widgets/common_button.dart';
import 'package:commonplant_frontend/shared/widgets/common_plant_card.dart';
import 'package:commonplant_frontend/shared/widgets/common_watering_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/test_viewport.dart';
import '../../../../helpers/text_layout.dart';

void main() {
  testWidgets('장소별 정렬, 기록 없는 식물 필터와 저장 직후 전체 현황을 유지한다', (tester) async {
    await tester.pumpWidget(
      _list(() => DateTime(2026, 12, 31), const [
        PlacePlant(id: 'c', nickname: '다래', lastWateredDate: '2026-12-31'),
        PlacePlant(id: 'a', nickname: '고사리', registeredAt: '2026-12-30'),
        PlacePlant(id: 'b', nickname: '나리', lastWateredDate: '2026-12-21'),
      ]),
    );
    Future<void> sortBy(String label) async {
      await _openSheet(tester);
      await tester.tap(find.text(label).last);
      await tester.pump();
      await _apply(tester);
    }

    List<String> names() => tester
        .widgetList<CommonPlacePlantCard>(find.byType(CommonPlacePlantCard))
        .map((card) => card.name)
        .toList();
    await sortBy('애칭 가나다순');
    expect(names(), ['고사리', '나리', '다래']);
    await sortBy('물주기 오래된순');
    expect(names(), ['나리', '다래', '고사리']);
    await sortBy('물주기 최근순');
    expect(names(), ['다래', '나리', '고사리']);
    await sortBy('기본 순서');
    expect(names(), ['다래', '고사리', '나리']);
    await _openSheet(tester);
    await tester.tap(find.text('물주기 기록 없음'));
    await tester.pumpAndSettle();
    expect(names(), ['다래', '고사리', '나리']);
    await _apply(tester);
    expect(names(), ['고사리']);
    expect(find.text('기록 없음 1개'), findsOneWidget);
    expect(find.text('오늘 물줌 1/3'), findsOneWidget);
    expect(find.bySemanticsLabel('전체 식물 3개 중 오늘 물준 식물 1개'), findsOneWidget);
    await tester.tap(find.byType(CommonWateringButton));
    await tester.pumpAndSettle();
    expect(names(), isEmpty);
    expect(find.text('오늘 물줌 2/3'), findsOneWidget);
    expect(find.text('기록 없음 0개'), findsOneWidget);
    await tester.tap(find.text('필터 해제'));
    await tester.pumpAndSettle();
    expect(names(), ['다래', '고사리', '나리']);
  });

  for (final reduced in [false, true]) {
    testWidgets('정렬 중 순서를 다시 바꾸거나 필터를 해제해도 식물 ID와 좌표가 이어진다 (모션 축소 $reduced)', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: reduced);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.pumpWidget(
        _list(() => DateTime(2026, 12, 31), const [
          PlacePlant(id: 'z', nickname: '하늘', lastWateredDate: '2026-12-28'),
          PlacePlant(id: 'a', nickname: '가람'),
        ]),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(PlacePlantList)),
      );
      final controller = container.read(
        placePlantOptionsProvider('place').notifier,
      );
      final a = find.byKey(const ValueKey('a'));
      final z = find.byKey(const ValueKey('z'));
      double y(Finder item) => tester.getTopLeft(item).dy;
      final top = y(z);
      final bottom = y(a);
      final element = tester.element(a);
      controller.changeSort(PlacePlantSort.name);
      await tester.pump();
      expect(y(a), reduced ? top : bottom);
      await tester.pump(const Duration(milliseconds: 50));
      final during = y(a);
      if (!reduced) expect(during, inExclusiveRange(top, bottom));
      controller.changeSort(PlacePlantSort.original);
      await tester.pump();
      expect(y(a), closeTo(reduced ? bottom : during, 0.01));
      await tester.pumpAndSettle();
      expect(y(a), bottom);
      expect(tester.element(a), same(element));
      controller.filterUnrecorded(true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      if (reduced) {
        expect(z, findsNothing);
        expect(y(a), top);
      } else {
        expect(z.hitTestable(), findsNothing);
        expect(y(a), inExclusiveRange(top, bottom));
        expect(find.byType(CommonWateringButton).hitTestable(), findsNothing);
      }
      controller.filterUnrecorded(false);
      await tester.pump();
      await tester.pumpAndSettle();
      expect(z, findsOneWidget);
      expect(y(z), top);
      expect(y(a), bottom);
      expect(tester.element(a), same(element));
      expect(find.byType(CommonWateringButton).hitTestable(), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('0개 보기로 적용해도 분모를 보존하고 개별 조건을 해제할 수 있다', (tester) async {
    await tester.pumpWidget(
      _list(() => DateTime(2026, 12, 31), const [
        PlacePlant(id: 'a', nickname: '가람', lastWateredDate: '2026-12-31'),
      ]),
    );
    await _openSheet(tester);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('0개 보기'), findsOneWidget);
    expect(find.byType(CommonPlacePlantCard), findsOneWidget);
    await _apply(tester);
    expect(find.text('모든 식물에 물주기 기록이 있어요.'), findsOneWidget);
    expect(find.text('등록된 식물이 없어요'), findsNothing);
    expect(find.text('오늘 물줌 1/1'), findsOneWidget);
    await tester.tap(find.byTooltip('기록 없음 필터 해제'));
    await tester.pump();
    expect(find.bySemanticsLabel('기록 없음 0개'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.byType(CommonPlacePlantCard), findsOneWidget);
    expect(find.text('기록 없음 0개'), findsNothing);
  });

  testWidgets('정렬 시트의 적용 버튼과 시스템 내비게이션 사이에 여백을 둔다', (tester) async {
    configureTestViewport(tester, TestViewports.reference);
    tester.view.padding = const FakeViewPadding(bottom: 48);
    addTearDown(tester.view.resetPadding);
    await tester.pumpWidget(
      _list(() => DateTime(2026, 12, 31), const [PlacePlant(id: 'a')]),
    );
    await _openSheet(tester);
    final button = find.widgetWithText(CommonButton, '1개 보기');
    expect(
      tester.getBottomLeft(button).dy,
      TestViewports.reference.height - 48 - 16,
    );
  });

  testWidgets('조건은 적용할 때만 바뀌고 닫기와 바깥 터치는 임시 선택을 버린다', (tester) async {
    await configureTextLayout(
      tester,
      scale: 1,
      viewport: TestViewports.reference,
    );
    await tester.pumpWidget(
      _list(() => DateTime(2026, 12, 31), const [
        PlacePlant(id: 'c', nickname: '다래', lastWateredDate: '2026-12-31'),
        PlacePlant(id: 'b', nickname: '나리'),
        PlacePlant(id: 'a', nickname: '고사리'),
      ]),
    );
    final cards = find.byType(CommonPlacePlantCard);
    final top = tester.getTopLeft(cards.first).dy;
    await _openSheet(tester);
    expect(find.text('3개 보기'), findsOneWidget);
    await tester.tap(find.text('애칭 가나다순'));
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
    expect(find.text('2개 보기'), findsOneWidget);
    expect(cards, findsNWidgets(3));
    await tester.tap(find.byTooltip('닫기'));
    await tester.pumpAndSettle();
    expect(find.text('애칭 가나다순'), findsNothing);
    expect(cards, findsNWidgets(3));

    await _openSheet(tester);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
    await tester.tap(find.text('애칭 가나다순'));
    await tester.tap(find.text('물주기 기록 없음'));
    await tester.pumpAndSettle();
    await _apply(tester);
    expect(find.text('애칭 가나다순'), findsOneWidget);
    expect(find.text('기록 없음 2개'), findsOneWidget);
    expect(tester.widget<CommonPlacePlantCard>(cards.first).name, '고사리');
    expect(tester.getTopLeft(cards.first).dy, top);

    await _openSheet(tester);
    await tester.tap(find.text('초기화'));
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
    expect(find.text('3개 보기'), findsOneWidget);
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(cards, findsNWidgets(2));
    expect(find.text('애칭 가나다순'), findsOneWidget);
    await _openSheet(tester);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
    await tester.tap(find.text('초기화'));
    await tester.pumpAndSettle();
    await _apply(tester);
    expect(cards, findsNWidgets(3));
    expect(tester.widget<CommonPlacePlantCard>(cards.first).name, '다래');
    expect(find.text('애칭 가나다순'), findsNothing);
    expect(find.text('기록 없음 2개'), findsNothing);
  });

  testWidgets('이전 세션에서 연 시트는 새 세션의 조건을 바꾸지 못한다', (tester) async {
    await tester.pumpWidget(
      _list(() => DateTime(2026, 12, 31), const [
        PlacePlant(id: 'a', nickname: '나리', lastWateredDate: '2026-12-31'),
        PlacePlant(id: 'b', nickname: '고사리'),
      ]),
    );
    final scope = ProviderScope.containerOf(
      tester.element(find.byType(PlacePlantList)),
      listen: false,
    );
    await _openSheet(tester);
    await tester.tap(find.text('물주기 기록 없음'));
    await tester.pumpAndSettle();
    expect(find.text('1개 보기'), findsOneWidget);
    scope.read(userDataSessionProvider.notifier).start();
    await tester.pumpAndSettle();
    expect(find.text('1개 보기'), findsNothing);
    expect(find.text('정렬 및 필터'), findsNothing);
    expect(find.byType(CommonPlacePlantCard), findsNWidgets(2));
    expect(find.text('기록 없음 1개'), findsNothing);
  });

  testWidgets('작은 화면의 200% 글자에서도 시트 선택과 개별 조건 해제가 가능하다', (tester) async {
    await configureTextLayout(tester, scale: 2);
    await tester.pumpWidget(
      _list(() => DateTime(2026, 12, 31), const [
        PlacePlant(id: 'c', nickname: '다래', lastWateredDate: '2026-12-31'),
        PlacePlant(id: 'b', nickname: '나리'),
      ]),
    );
    await _openSheet(tester);
    for (final label in ['정렬 및 필터', '초기화', '2개 보기', '물주기 오래된순']) {
      expectFullText(tester, find.text(label));
    }
    await tester.tap(find.text('물주기 오래된순'));
    await tester.ensureVisible(find.text('물주기 기록 없음'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('물주기 기록 없음'));
    await tester.pumpAndSettle();
    await _apply(tester);
    expect(find.text('오늘 물줌 1/2'), findsOneWidget);
    expect(find.text('기록 없음 1개'), findsOneWidget);
    expect(find.byType(CommonPlacePlantCard), findsOneWidget);
    await tester.tap(find.byTooltip('기록 없음 필터 해제'));
    await tester.pumpAndSettle();
    expect(find.byType(CommonPlacePlantCard), findsNWidgets(2));
    expect(find.text('물주기 오래된순'), findsOneWidget);
    await tester.tap(find.byTooltip('정렬 해제'));
    await tester.pumpAndSettle();
    expect(find.text('물주기 오래된순'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('물주기는 해당 식물에서만 사라지고 화면을 유지해도 자정에 다시 표시된다', (tester) async {
    var now = DateTime(2026, 12, 31, 23, 59, 55);
    await tester.pumpWidget(
      _list(() => now, const [PlacePlant(id: 'a'), PlacePlant(id: 'b')]),
    );
    final button = find.byType(CommonWateringButton);
    expect(find.text('오늘 물줌 0/2'), findsOneWidget);
    expect(button, findsNWidgets(2));
    await tester.tap(button.first);
    await tester.pumpAndSettle();

    expect(find.text('오늘 물주기를 기록했어요.'), findsOneWidget);
    expect(find.text('2026.12.31'), findsOneWidget);
    expect(find.text('오늘 물줌 1/2'), findsOneWidget);
    expect(button, findsOneWidget);
    expect(
      find.descendant(of: find.byKey(const ValueKey('b')), matching: button),
      findsOneWidget,
    );

    now = DateTime(2027);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('오늘 물줌 0/2'), findsOneWidget);
    expect(button, findsNWidgets(2));
    expect(find.text('2026.12.31'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('물주기 버튼이 사라진 자리를 연속 탭해도 상세로 이동하지 않는다', (tester) async {
    await tester.pumpWidget(
      _list(() => DateTime(2026, 12, 31), const [PlacePlant(id: 'a')]),
    );
    final point = tester.getCenter(find.byType(CommonWateringButton));
    await tester.tapAt(point);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.byType(CommonWateringButton), findsNothing);
    await tester.tapAt(point);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('오늘 물줌 1/1'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('필터로 다음 식물이 당겨져도 한 번의 연속 탭으로 두 식물에 물을 주지 않는다', (tester) async {
    await tester.pumpWidget(
      _list(() => DateTime(2026, 12, 31), const [
        PlacePlant(id: 'a', nickname: '가'),
        PlacePlant(id: 'b', nickname: '나'),
      ]),
    );
    await _openSheet(tester);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await _apply(tester);
    final button = find.byType(CommonWateringButton);
    final point = tester.getCenter(button.first);
    await tester.tapAt(point);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    // 아래 식물이 아직 올라오는 동안과 도착한 직후의 재탭을 모두 차단한다.
    expect(tester.getCenter(button).dy, greaterThan(point.dy));
    expect(button.hitTestable(), findsNothing);
    await tester.tapAt(point);
    await tester.pump(const Duration(milliseconds: 115));
    expect(tester.getCenter(button), point);
    await tester.tapAt(point);
    await tester.pumpAndSettle();
    expect(find.text('오늘 물줌 1/2'), findsOneWidget);
    expect(button, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tapAt(point);
    await tester.pumpAndSettle();
    expect(find.text('오늘 물줌 2/2'), findsOneWidget);
  });

  testWidgets('물주기 직후 식물 상세를 열면 안내가 다음 화면을 가리지 않는다', (tester) async {
    final router = createAppRouter(
      initialLocation: AppRoutePaths.placeDetailLocation('place-1'),
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [useRemoteApiProvider.overrideWithValue(false)],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    final button = find.byType(CommonWateringButton);
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('오늘 물주기를 기록했어요.'), findsOneWidget);

    final name = find.text('몬테').first;
    await tester.ensureVisible(name);
    await tester.pumpAndSettle();
    await tester.tap(name);
    await tester.pumpAndSettle();
    expect(find.text('작성하기'), findsOneWidget);
    expect(find.text('오늘 물주기를 기록했어요.'), findsNothing);

    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('몬테'), findsWidgets);
    expect(button, findsNothing);
  });

  testWidgets('같은 장소에서 같은 식물은 한 번만 세고 날짜 없는 식물은 오늘 수에서 뺀다', (tester) async {
    await tester.pumpWidget(
      _list(() => DateTime(2026, 12, 31), const [
        PlacePlant(id: 'a', lastWateredDate: '2026-12-31T03:30:00'),
        PlacePlant(id: 'a', lastWateredDate: '2026-12-31'),
        PlacePlant(id: 'b'),
      ]),
    );
    expect(find.text('오늘 물줌 1/2'), findsOneWidget);
    expect(find.byType(CommonWateringButton), findsOneWidget);
  });

  testWidgets('서버의 오늘 물주기 기록만 버튼을 숨기고 등록일이나 어제 기록에는 표시한다', (tester) async {
    await tester.pumpWidget(
      _list(() => DateTime(2026, 11, 29), const [
        PlacePlant(id: 'a', lastWateredDate: '2026-11-29'),
        PlacePlant(id: 'b', registeredAt: '2026-11-29T12:30:00'),
        PlacePlant(id: 'c', lastWateredDate: '2026-11-28'),
      ]),
    );
    final button = find.byType(CommonWateringButton);
    expect(find.text('2026.11.29'), findsNWidgets(2));
    expect(button, findsNWidgets(2));
    expect(
      find.descendant(of: find.byKey(const ValueKey('a')), matching: button),
      findsNothing,
    );
  });
}

Future<void> _openSheet(WidgetTester tester) async {
  await tester.tap(find.byTooltip('정렬 및 필터'));
  await tester.pumpAndSettle();
  expect(find.text('정렬 및 필터'), findsOneWidget);
}

Future<void> _apply(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('plant-options-apply')));
  await tester.pumpAndSettle();
  expect(find.text('정렬 및 필터'), findsNothing);
}

Widget _list(DateTime Function() now, List<PlacePlant> plants) {
  final detail = mapPlaceDetailToViewData(
    PlaceDetail(
      code: 'place',
      name: '정원',
      address: '',
      isOwner: true,
      members: const [],
      plants: plants,
    ),
  )!;
  return ProviderScope(
    overrides: [
      useRemoteApiProvider.overrideWithValue(false),
      localNowProvider.overrideWithValue(now),
    ],
    child: MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: PlacePlantList(placeId: 'place', plants: detail.plants),
        ),
      ),
    ),
  );
}
