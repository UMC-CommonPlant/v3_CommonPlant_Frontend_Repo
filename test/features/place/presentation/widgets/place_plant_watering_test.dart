import 'package:commonplant_frontend/app/router/app_router.dart';
import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/features/place/domain/entities/place_detail.dart';
import 'package:commonplant_frontend/features/place/presentation/mappers/place_detail_view_mapper.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_plant_watering_controller.dart';
import 'package:commonplant_frontend/features/place/presentation/widgets/place_plant_list.dart';
import 'package:commonplant_frontend/shared/widgets/common_plant_card.dart';
import 'package:commonplant_frontend/shared/widgets/common_watering_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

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
      await tester.tap(find.byTooltip('식물 정렬'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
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
    await tester.tap(find.text('물주기 기록 없음'));
    await tester.pumpAndSettle();
    expect(names(), ['고사리']);
    expect(find.text('전체 식물 3개'), findsOneWidget);
    expect(find.text('오늘 물준 식물 1개'), findsOneWidget);
    await tester.tap(find.byType(CommonWateringButton));
    await tester.pumpAndSettle();
    expect(names(), isEmpty);
    expect(find.text('오늘 물준 식물 2개'), findsOneWidget);
    await tester.tap(find.text('필터 해제'));
    await tester.pumpAndSettle();
    expect(names(), ['다래', '고사리', '나리']);
  });

  testWidgets('물주기는 해당 식물에서만 사라지고 화면을 유지해도 자정에 다시 표시된다', (tester) async {
    var now = DateTime(2026, 12, 31, 23, 59, 55);
    await tester.pumpWidget(
      _list(() => now, const [PlacePlant(id: 'a'), PlacePlant(id: 'b')]),
    );
    final button = find.byType(CommonWateringButton);
    expect(find.text('전체 식물 2개'), findsOneWidget);
    expect(find.text('오늘 물준 식물 0개'), findsOneWidget);
    expect(button, findsNWidgets(2));
    await tester.tap(button.first);
    await tester.pumpAndSettle();

    expect(find.text('오늘 물주기를 기록했어요.'), findsOneWidget);
    expect(find.text('2026.12.31'), findsOneWidget);
    expect(find.text('오늘 물준 식물 1개'), findsOneWidget);
    expect(button, findsOneWidget);
    expect(
      find.descendant(of: find.byKey(const ValueKey('b')), matching: button),
      findsOneWidget,
    );

    now = DateTime(2027);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('전체 식물 2개'), findsOneWidget);
    expect(find.text('오늘 물준 식물 0개'), findsOneWidget);
    expect(button, findsNWidgets(2));
    expect(find.text('2026.12.31'), findsOneWidget);
    expect(tester.takeException(), isNull);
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
    expect(find.text('전체 식물 2개'), findsOneWidget);
    expect(find.text('오늘 물준 식물 1개'), findsOneWidget);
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
      wateringNowProvider.overrideWithValue(now),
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
