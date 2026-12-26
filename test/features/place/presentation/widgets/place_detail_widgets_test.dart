import 'package:commonplant_frontend/features/place/presentation/models/place_detail_view_data.dart';
import 'package:commonplant_frontend/features/place/presentation/widgets/place_detail_fab.dart';
import 'package:commonplant_frontend/features/place/presentation/widgets/place_detail_header.dart';
import 'package:commonplant_frontend/features/place/presentation/widgets/place_plant_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../../helpers/golden_test_helper.dart';
import '../../../../helpers/test_viewport.dart';

void main() {
  for (final scale in [1.0, 2.0]) {
    testWidgets('장소 멤버 이름을 생략하지 않고 스크롤해 친구 관리로 이동한다 ($scale)', (tester) async {
      configureTestViewport(tester, TestViewports.compactWidth);
      await tester.runAsync(loadGoldenTestFonts);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      const longName = '즐거운우리집초록정원';
      await tester.pumpWidget(
        _buildRouterApp(
          const PlaceDetailHeader(
            placeId: 'place-1',
            name: '옥상 정원',
            address: '서울',
            friends: [
              PlaceDetailFriendItem(id: 'owner', name: '커먼맘', isOwner: true),
              PlaceDetailFriendItem(id: 'mate', name: longName),
              PlaceDetailFriendItem(id: 'third', name: '베란다 식물집사'),
              PlaceDetailFriendItem(id: 'fourth', name: '겨울정원'),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      const names = ['커먼맘', longName, '베란다 식물집사', '겨울정원'];
      for (final name in names) {
        final paragraph = tester.renderObject<RenderParagraph>(find.text(name));
        expect(paragraph.didExceedMaxLines, isFalse, reason: name);
        expect(
          paragraph.size.width,
          lessThanOrEqualTo(TestViewports.compactWidth.width - 40),
        );
      }
      final first = tester.getRect(find.text(names.first));
      final second = tester.getRect(find.text(longName));
      expect(first.right, lessThan(second.left));
      expect(first.top, second.top);

      final shortcut = find.bySemanticsLabel('친구 관리');
      expect(shortcut.hitTestable(), findsNothing);
      await tester.ensureVisible(shortcut);
      await tester.pumpAndSettle();
      await tester.tap(shortcut);
      await tester.pumpAndSettle();
      expect(find.text('친구 관리 화면'), findsOneWidget);
    });
  }

  testWidgets('PlaceDetailHeader는 장소 정보와 친구 관리 이동을 제공한다', (tester) async {
    await tester.pumpWidget(
      _buildRouterApp(
        PlaceDetailHeader(
          placeId: 'place-1',
          name: '옥상 정원',
          address: '서울시 노원구 광운로 20',
          friends: const [
            PlaceDetailFriendItem(id: 'me', name: '나', isOwner: true),
            PlaceDetailFriendItem(id: 'mate', name: '커먼맘'),
          ],
        ),
      ),
    );

    expect(find.text('옥상 정원'), findsOneWidget);
    expect(find.text('서울시 노원구 광운로 20'), findsOneWidget);
    expect(find.text('날씨 정보를 조회할 수 없어요'), findsOneWidget);
    expect(find.text('나'), findsOneWidget);
    expect(find.text('커먼맘'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('친구 관리'));
    await tester.pumpAndSettle();

    expect(find.text('친구 관리 화면'), findsOneWidget);
  });

  testWidgets('PlacePlantList는 식물 정보를 표시하고 식물 상세로 이동한다', (tester) async {
    await tester.pumpWidget(
      _buildRouterApp(
        const PlacePlantList(
          placeId: 'place-1',
          plants: [
            PlaceDetailPlantItem(
              id: 'plant-1',
              name: '몬테',
              species: '몬스테라',
              description: '일주일에 x번 물주는 거 잊지 않기',
              dDayLabel: 'D-3',
              dateLabel: '2022.11.20',
              canWater: true,
            ),
          ],
        ),
      ),
    );

    expect(find.text('몬테'), findsOneWidget);
    expect(find.text('몬스테라'), findsOneWidget);
    expect(find.text('D-3'), findsOneWidget);
    expect(find.text('2022.11.20'), findsOneWidget);

    await tester.tap(find.text('몬테'));
    await tester.pumpAndSettle();

    expect(find.text('식물 상세 화면'), findsOneWidget);
  });

  testWidgets('PlaceDetailFab는 권한에 따라 장소 수정 액션을 표시한다', (tester) async {
    await tester.pumpWidget(
      _buildRouterApp(
        PlaceDetailFab(
          placeId: 'place-1',
          canEditPlace: false,
          onRemove: () {},
        ),
      ),
    );

    await tester.tap(find.bySemanticsLabel('장소 상세 메뉴'));
    await tester.pumpAndSettle();

    expect(find.text('식물 추가하기'), findsOneWidget);
    expect(find.text('장소 수정하기'), findsNothing);
    expect(find.text('장소 나가기'), findsOneWidget);
  });
}

Widget _buildRouterApp(Widget home) {
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => Scaffold(body: home),
      ),
      GoRoute(
        path: '/places/:placeId/friends',
        builder: (context, state) => const Text('친구 관리 화면'),
      ),
      GoRoute(
        path: '/plants/:plantId',
        builder: (context, state) => const Text('식물 상세 화면'),
      ),
      GoRoute(
        path: '/plants/new/search',
        builder: (context, state) => const Text('식물 검색 화면'),
      ),
      GoRoute(
        path: '/places/:placeId/edit',
        builder: (context, state) => const Text('장소 수정 화면'),
      ),
    ],
  );

  return ProviderScope(child: MaterialApp.router(routerConfig: router));
}
