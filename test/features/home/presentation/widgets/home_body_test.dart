import 'dart:async';
import 'dart:collection';

import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/home/presentation/widgets/home_body.dart';
import 'package:commonplant_frontend/features/home/presentation/widgets/home_sections.dart';
import 'package:commonplant_frontend/features/place/place_feature_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/models/place_invitation.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_invitation_controller.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_list_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_list_provider.dart';
import 'package:commonplant_frontend/shared/widgets/common_place_card.dart';
import 'package:commonplant_frontend/shared/widgets/common_plant_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../../helpers/app_lifecycle.dart';
import '../../../../helpers/test_viewport.dart';
import '../../../../helpers/text_layout.dart';
import '../../../../helpers/user_data_session.dart';

void main() {
  testWidgets('장소와 식물 각 500개 중 첫 화면과 캐시 영역의 카드만 읽는다', (tester) async {
    configureTestViewport(tester, TestViewports.reference);
    final places = _CountingList(List.generate(500, _placeAt));
    final plants = _CountingList(List.generate(500, _plantAt));
    await tester.pumpWidget(
      _buildHomeBody(const AsyncData(0), places: places, plants: plants),
    );
    await tester.pumpAndSettle();

    expect(find.text('장소 0'), findsOneWidget);
    expect(find.text('식물 0'), findsOneWidget);
    final reads = [places.reads, plants.reads];
    expect(reads, [
      find.byType(CommonPlaceCard, skipOffstage: false).evaluate().length,
      find.byType(CommonPlantCard, skipOffstage: false).evaluate().length,
    ]);
    // SDK의 캐시 경계 반올림을 허용하되 전체 목록 순회는 방지한다.
    expect(reads, everyElement(inInclusiveRange(1, 5)));
  });

  testWidgets('홈의 첫 카드와 끝 카드는 간격과 상세 경로를 유지한다', (tester) async {
    configureTestViewport(tester, TestViewports.reference);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: HomeBody()),
        ),
        for (final path in [
          AppRoutePaths.placeDetail,
          AppRoutePaths.plantDetail,
        ])
          GoRoute(
            path: path,
            builder: (_, state) => Scaffold(body: Text(state.uri.toString())),
          ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      _buildHomeBody(
        const AsyncData(0),
        places: List.generate(5, _placeAt),
        plants: List.generate(5, _plantAt),
        router: router,
      ),
    );
    await tester.pumpAndSettle();

    for (final (type, label) in [
      (CommonPlaceCard, '장소'),
      (CommonPlantCard, '식물'),
    ]) {
      Finder card(int index) => find.widgetWithText(type, '$label $index');
      final first = tester.getRect(card(0));
      final second = tester.getRect(card(1));
      final list = find.ancestor(of: card(0), matching: find.byType(ListView));
      final viewport = tester.getRect(list);
      expect(first.left, viewport.left);
      expect(second.left - first.right, 12);

      for (final index in [0, 4]) {
        if (index == 4) {
          await tester.drag(list, const Offset(-1400, 0));
          await tester.pumpAndSettle();
          expect(viewport.right - tester.getRect(card(index)).right, 12);
        }
        await tester.tap(card(index));
        await tester.pumpAndSettle();
        final path = type == CommonPlaceCard
            ? '/places/place-$index'
            : '/plants/plant-$index?placeId=place-$index';
        expect(find.text(path), findsOneWidget);
        router.pop();
        await tester.pumpAndSettle();
      }
    }
  });

  for (final width in [320.0, 375.0, 384.0]) {
    testWidgets('두 섹션의 추가 아이콘과 검색은 제목 중심에 맞고 애칭은 사진 밖에 온다 ($width)', (
      tester,
    ) async {
      await configureTextLayout(tester, scale: 1, viewport: Size(width, 812));
      await tester.pumpWidget(
        _buildHomeBody(
          const AsyncData(3),
          places: const [_place],
          plants: const [_plant],
        ),
      );
      await tester.pumpAndSettle();

      final myPlace = tester.getCenter(find.text('My place')).dy;
      final myPlant = tester.getCenter(find.text('My plant')).dy;
      expect(tester.getCenter(find.bySemanticsLabel('장소 추가')).dy, myPlace);
      expect(tester.getCenter(find.bySemanticsLabel('식물 추가')).dy, myPlant);
      expect(tester.getCenter(find.bySemanticsLabel('애칭 검색')).dy, myPlant);
      final photo = tester.getRect(
        find.descendant(
          of: find.byType(CommonPlantCard),
          matching: find.byType(ClipRRect),
        ),
      );
      expect(photo.size, const Size(164, 108));
      expect(
        tester.getTopLeft(find.text(_plant.name)),
        photo.bottomLeft + const Offset(0, 4),
      );
      expect(find.byType(TextField), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  for (final scale in [1.3, 2.0]) {
    testWidgets('홈의 요청 건수와 추가 동작은 글자를 확대해도 보인다 ($scale)', (tester) async {
      await configureTextLayout(tester, scale: scale);
      await tester.pumpWidget(
        _buildHomeBody(const AsyncData(12), places: const [_place]),
      );
      await tester.pumpAndSettle();

      final request = find.text('요청 12건');
      final add = find.bySemanticsLabel('장소 추가');
      expectFullText(tester, request);
      expect(tester.getRect(request).right, lessThan(tester.getRect(add).left));
      expectFullText(tester, find.text('식물 추가하기'));
      expect(tester.takeException(), isNull);
    });
  }

  final requests = find.byType(HomePlaceRequestButton);
  double buttonScale(WidgetTester tester) {
    final scales = find.descendant(
      of: requests,
      matching: find.byType(Transform),
    );
    if (scales.evaluate().isEmpty) return 1;
    return tester.widget<Transform>(scales.first).transform.entry(0, 0);
  }

  testWidgets('첫 조회와 같은 값은 그대로 보이고 0에서 생긴 요청만 한 번 나타난다', (tester) async {
    Future<void> show(int value) => tester.pumpWidget(
      _buildHomeBody(AsyncData(value), places: const [_place]),
    );

    await show(4);
    await tester.pump(const Duration(milliseconds: 60));
    expect(buttonScale(tester), 1);
    expect(find.text('요청 4건'), findsOneWidget);
    await show(0);
    expect(requests, findsNothing);
    final add = find.bySemanticsLabel('장소 추가');
    final position = tester.getRect(add);
    expect(
      tester
          .getSize(find.ancestor(of: add, matching: find.byType(Row)).first)
          .width,
      position.width,
    );

    await show(1);
    await tester.pump(const Duration(milliseconds: 60));
    final scale = buttonScale(tester);
    expect(scale, inExclusiveRange(.9, 1));
    expect(tester.getRect(add), position);
    expect(find.text('요청 1건'), findsOneWidget);
    await show(1);
    expect(buttonScale(tester), closeTo(scale, .001));
    await tester.pump(const Duration(milliseconds: 120));
    expect(buttonScale(tester), 1);
    await show(1);
    expect(buttonScale(tester), 1);
    await show(0);
    expect(requests, findsNothing);
    expect(tester.getRect(add), position);
  });

  testWidgets('1 → 2와 10 → 9에서는 숫자만 교체하고 최신 건수로 한 번 읽는다', (tester) async {
    Future<void> show(int value) =>
        tester.pumpWidget(_buildHomeBody(AsyncData(value)));
    await show(1);
    await show(2);
    await tester.pump(const Duration(milliseconds: 60));
    expect(buttonScale(tester), 1);
    expect(tester.getRect(find.text('1')), tester.getRect(find.text('2')));
    expect(find.bySemanticsLabel('장소 요청 1건'), findsNothing);
    expect(find.bySemanticsLabel('장소 요청 2건'), findsOneWidget);
    expect(find.bySemanticsLabel('요청 2건'), findsNothing);
    await show(10);
    await tester.pumpAndSettle();
    await show(9);
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.getRect(find.text('0')), tester.getRect(find.text('9')));
    expect(find.bySemanticsLabel('장소 요청 9건'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('요청 9건'), findsOneWidget);
  });

  testWidgets('모션 축소에서는 요청 등장과 건수 교체가 즉시 끝난다', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(_buildHomeBody(const AsyncData(0)));
    await tester.pumpWidget(_buildHomeBody(const AsyncData(1)));
    expect(buttonScale(tester), 1);
    expect(find.text('요청 1건'), findsOneWidget);
    await tester.pumpWidget(_buildHomeBody(const AsyncData(2)));
    expect(find.text('요청 2건'), findsOneWidget);
    expect(find.text('1'), findsNothing);
  });

  testWidgets('친구 요청 수 loading을 정상 0건과 구분한다', (tester) async {
    await tester.pumpWidget(_buildHomeBody(const AsyncLoading<int>()));
    await tester.pump();

    expect(find.bySemanticsLabel('장소 요청 불러오는 중'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('요청 0건'), findsNothing);
    expect(find.byType(RefreshIndicator), findsNothing);
  });

  testWidgets('장소 요청이 0건이면 버튼을 숨겨도 섹션 위치를 유지한다', (tester) async {
    configureTestViewport(tester, TestViewports.reference);
    final landmarks = [
      find.text('My place'),
      find.widgetWithText(HomeAddTile, '장소 추가하기'),
      find.text('My plant'),
      find.widgetWithText(HomeAddTile, '식물 추가하기'),
    ];

    await tester.pumpWidget(_buildHomeBody(const AsyncData(3)));
    await tester.pumpAndSettle();
    final positions = landmarks.map(tester.getTopLeft).toList();

    await tester.pumpWidget(_buildHomeBody(const AsyncData(0)));
    await tester.pumpAndSettle();

    expect(landmarks.map(tester.getTopLeft), positions);
    expect(find.byType(HomePlaceRequestButton), findsNothing);
    expect(find.bySemanticsLabel('장소 요청 0건'), findsNothing);
    expect(find.text('재시도'), findsNothing);
  });

  testWidgets('장소와 식물의 추가 카드가 각각 등록 카드와 같은 모서리를 쓴다', (tester) async {
    configureTestViewport(tester, TestViewports.reference);
    await tester.pumpWidget(_buildHomeBody(const AsyncData(0)));
    await tester.pumpAndSettle();

    final addCardRadii = ['장소 추가하기', '식물 추가하기'].map((label) {
      final card = find.descendant(
        of: find.widgetWithText(HomeAddTile, label),
        matching: find.byType(DecoratedBox),
      );
      final decoration = tester.widget<DecoratedBox>(card).decoration;
      return (decoration as BoxDecoration).borderRadius;
    }).toList();

    await tester.pumpWidget(
      _buildHomeBody(
        const AsyncData(0),
        places: const [_place],
        plants: const [_plant],
      ),
    );
    await tester.pumpAndSettle();

    final savedCardRadii = [
      for (final card in [CommonPlaceCard, CommonPlantCard])
        tester
            .widget<ClipRRect>(
              find.descendant(
                of: find.byType(card),
                matching: find.byType(ClipRRect),
              ),
            )
            .borderRadius,
    ];
    expect(addCardRadii, savedCardRadii);
  });

  testWidgets('친구 요청 조회 오류를 재시도해 0건이면 버튼을 숨긴다', (tester) async {
    var fetchCalls = 0;
    final retryResult = Completer<List<PlaceInvitation>>();

    await tester.pumpWidget(
      _buildRemoteHomeBody(() {
        fetchCalls++;
        if (fetchCalls == 1) {
          throw StateError('요청 조회 실패');
        }
        return retryResult.future;
      }),
    );
    await tester.pumpAndSettle();

    expect(find.text('재시도'), findsOneWidget);
    expect(find.bySemanticsLabel('장소 요청 조회 실패, 다시 시도'), findsOneWidget);
    expect(find.text('요청 0건'), findsNothing);

    await tester.tap(find.text('재시도'));
    await tester.pump();

    expect(fetchCalls, 2);
    expect(find.bySemanticsLabel('장소 요청 불러오는 중'), findsOneWidget);

    retryResult.complete(const []);
    await tester.pumpAndSettle();

    expect(find.byType(HomePlaceRequestButton), findsNothing);
    expect(find.text('재시도'), findsNothing);
  });

  testWidgets('같은 기본 이미지의 식물을 애칭으로 구분하고 확대 시 전체 이름을 읽는다', (tester) async {
    await configureTextLayout(tester, scale: 2);
    const other = PlantSummary(id: 'second', name: '창문 옆에서 자라는 긴 이름의 식물');
    await tester.pumpWidget(
      _buildHomeBody(const AsyncData(0), plants: const [_plant, other]),
    );
    await tester.pumpAndSettle();
    for (final item in [_plant, other]) {
      final title = find.text(item.name);
      expect(title, findsOneWidget);
      await tester.ensureVisible(title);
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(item.name), findsOneWidget);
      expect(tester.widget<Text>(title).overflow, TextOverflow.ellipsis);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('양수 친구 요청 수를 그대로 표시한다', (tester) async {
    await tester.pumpWidget(_buildHomeBody(const AsyncData(4)));
    await tester.pumpAndSettle();

    expect(find.text('요청 4건'), findsOneWidget);
    expect(find.bySemanticsLabel('장소 요청 4건'), findsOneWidget);
  });
  for (final placeFails in [true, false]) {
    final failedList = placeFails ? '장소' : '식물';
    testWidgets('$failedList만 실패하면 정상 목록을 보존하고 실패한 요청만 재시도한다', (tester) async {
      var placeCalls = 0;
      var plantCalls = 0;
      var invitationCalls = 0;
      final placeRetry = Completer<List<PlaceSummary>>();
      final plantRetry = Completer<List<PlantSummary>>();

      await tester.pumpWidget(
        _buildRemoteHomeBody(
          () async {
            invitationCalls++;
            return [];
          },
          fetchPlaces: () {
            placeCalls++;
            if (!placeFails) return const [_place];
            if (placeCalls == 1) throw StateError('장소 실패');
            return placeRetry.future;
          },
          fetchPlants: () {
            plantCalls++;
            if (placeFails) return const [_plant];
            if (plantCalls == 1) throw StateError('식물 실패');
            return plantRetry.future;
          },
        ),
      );
      await tester.pumpAndSettle();

      final healthy = placeFails
          ? find.bySemanticsLabel(_plant.name)
          : find.text(_place.name);
      final failedStatus = find.text('$failedList 목록을 불러오지 못했어요.');
      final retryButton = find.text('다시 시도');
      expect(healthy, findsOneWidget);
      expect(failedStatus, findsOneWidget);
      expect(find.byType(HomePlaceRequestButton), findsNothing);
      expect(retryButton, findsOneWidget);
      expect(find.text('$failedList 추가하기'), findsNothing);

      await tester.tap(retryButton);
      await tester.pump();

      expect(placeCalls, placeFails ? 2 : 1);
      expect(plantCalls, placeFails ? 1 : 2);
      expect(invitationCalls, 1);
      expect(healthy, findsOneWidget);
      expect(find.bySemanticsLabel('$failedList 목록 불러오는 중'), findsOneWidget);
      expect(retryButton, findsNothing);

      if (placeFails) {
        placeRetry.complete(const [_place]);
      } else {
        plantRetry.complete(const [_plant]);
      }
      await tester.pumpAndSettle();

      expect(find.text(_place.name), findsOneWidget);
      expect(find.bySemanticsLabel(_plant.name), findsOneWidget);
      expect(failedStatus, findsNothing);
    });
  }

  testWidgets('연습 모드의 홈은 복귀해도 초대 API를 호출하지 않는다', (tester) async {
    await tester.pumpWidget(_buildHomeBody(const AsyncData(3)));
    await tester.pumpAndSettle();
    await resumeFromBackground(tester);
    expect(find.text('요청 3건'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('홈 복귀 시 초대만 다시 조회하고 진행 중인 조회를 유지한다', (tester) async {
    final pending = Completer<List<PlaceInvitation>>();
    var calls = 0;
    var places = 0;
    var plants = 0;
    await tester.pumpWidget(
      _buildRemoteHomeBody(
        () async {
          if (++calls == 1) return [];
          return pending.future;
        },
        fetchPlaces: () {
          places++;
          return [];
        },
        fetchPlants: () {
          plants++;
          return [];
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(HomePlaceRequestButton), findsNothing);
    final lifecycle = tester.binding.handleAppLifecycleStateChanged;
    lifecycle(AppLifecycleState.inactive);
    lifecycle(AppLifecycleState.resumed);
    await tester.pump();
    expect(calls, 1);
    for (var i = 0; i < 2; i++) {
      await resumeFromBackground(tester);
      await tester.pump();
    }
    pending.complete(const [_invitation]);
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(buttonScale(tester), inExclusiveRange(.9, 1));
    await tester.pumpAndSettle();
    expect([calls, places, plants], [2, 1, 1]);
    expect(find.text('요청 1건'), findsOneWidget);
  });

  testWidgets('복귀 뒤 오류·재시도 때 마지막 성공 건수를 보존하고 같은 값에는 전환하지 않는다', (tester) async {
    var reads = 0;
    final retry = Completer<List<PlaceInvitation>>();
    await tester.pumpWidget(
      _buildRemoteHomeBody(() async {
        switch (++reads) {
          case 1:
            return [_invitation];
          case 2:
            throw StateError('조회 실패');
          case 3:
            return retry.future;
          default:
            return [_invitation, _invitation];
        }
      }),
    );
    await tester.pumpAndSettle();
    expect(find.text('요청 1건'), findsOneWidget);

    await resumeFromBackground(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('장소 요청 조회 실패, 다시 시도'));
    await tester.pump();
    expect(find.bySemanticsLabel('장소 요청 불러오는 중'), findsOneWidget);
    retry.complete([_invitation, _invitation]);
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(buttonScale(tester), 1);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    await tester.pumpAndSettle();

    await resumeFromBackground(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('요청 2건'), findsOneWidget);
    expect(buttonScale(tester), 1);
    expect(reads, 4);
  });

  testWidgets('계정이 달라지면 이전 0건과 양수 모두 이어서 표시하지 않는다', (tester) async {
    for (final count in [0, 5]) {
      await tester.pumpWidget(_buildHomeBody(AsyncData(count)));
      final ref = ProviderScope.containerOf(
        tester.element(find.byType(HomeBody)),
        listen: false,
      );
      ref.read(userDataSessionProvider.notifier).start();
      await tester.pumpWidget(_buildHomeBody(const AsyncLoading()));
      await tester.pumpWidget(_buildHomeBody(const AsyncData(2)));
      await tester.pump(const Duration(milliseconds: 50));
      expect(buttonScale(tester), 1);
      expect(find.text('요청 2건'), findsOneWidget);
      expect(find.text('5'), findsNothing);
    }
  });

  testWidgets('좁은 화면과 확대 글자에서도 전환 중인 요청과 장소 추가를 따로 누른다', (tester) async {
    await configureTextLayout(tester, scale: 2);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: AppRoutePaths.home,
          builder: (_, _) => const Scaffold(body: HomeBody()),
        ),
        for (final path in [
          AppRoutePaths.placeInvitations,
          AppRoutePaths.placeCreate,
        ])
          GoRoute(
            path: path,
            builder: (_, _) => Scaffold(body: Text(path)),
          ),
      ],
    );
    addTearDown(router.dispose);
    Future<void> show(int value) => tester.pumpWidget(
      _buildHomeBody(AsyncData(value), places: const [_place], router: router),
    );
    await show(0);
    await tester.pumpAndSettle();
    await show(10);
    await tester.pump(const Duration(milliseconds: 55));
    final add = find.bySemanticsLabel('장소 추가');
    final button = tester.getRect(requests);
    expect(button.overlaps(tester.getRect(add)), isFalse);
    expect(button.overlaps(tester.getRect(find.text('My place'))), isFalse);
    expectFullText(tester, find.text('요청 10건'));
    expect(buttonScale(tester), lessThan(1));
    await tester.tap(requests);
    await tester.pumpAndSettle();
    expect(find.text(AppRoutePaths.placeInvitations), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    await show(9);
    await tester.pump(const Duration(milliseconds: 55));
    expect(find.bySemanticsLabel('장소 요청 9건'), findsOneWidget);
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(find.text(AppRoutePaths.placeCreate), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('다른 화면 뒤에 있는 홈은 앱 복귀로 다시 조회하지 않는다', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      _buildRemoteHomeBody(() async {
        calls++;
        return [];
      }),
    );
    await tester.pumpAndSettle();
    unawaited(
      Navigator.of(
        tester.element(find.byType(HomeBody)),
      ).push<void>(MaterialPageRoute(builder: (_) => const Scaffold())),
    );
    await tester.pumpAndSettle();
    await resumeFromBackground(tester);
    await tester.pumpAndSettle();
    expect(calls, 1);
  });

  testWidgets('API 모드에서 홈을 아래로 당겨도 추가 조회하지 않는다', (tester) async {
    configureTestViewport(tester, TestViewports.reference);
    var placeCalls = 0;
    var plantCalls = 0;
    var invitationCalls = 0;
    await tester.pumpWidget(
      _buildRemoteHomeBody(
        () async {
          invitationCalls++;
          return const [_invitation];
        },
        fetchPlaces: () {
          placeCalls++;
          return const [_place];
        },
        fetchPlants: () {
          plantCalls++;
          return const [_plant];
        },
      ),
    );
    await tester.pumpAndSettle();
    expect([placeCalls, plantCalls, invitationCalls], [1, 1, 1]);

    await tester.drag(find.text('My place'), const Offset(0, 280));
    await tester.pumpAndSettle();

    expect([placeCalls, plantCalls, invitationCalls], [1, 1, 1]);
    expect(find.byType(RefreshIndicator), findsNothing);
    expect(find.text(_place.name), findsOneWidget);
    expect(find.bySemanticsLabel(_plant.name), findsOneWidget);
    expect(find.text('요청 1건'), findsOneWidget);
  });
}

const _place = PlaceSummary(id: 'place-test', name: '거실 정원');
const _plant = PlantSummary(id: 'plant-test', name: '몬스테라');
PlaceSummary _placeAt(int index) =>
    PlaceSummary(id: 'place-$index', name: '장소 $index');

PlantSummary _plantAt(int index) => PlantSummary(
  id: 'plant-$index',
  name: '식물 $index',
  placeId: 'place-$index',
);

class _CountingList<T> extends ListBase<T> {
  _CountingList(this.items);

  final List<T> items;
  int reads = 0;

  @override
  int get length => items.length;

  @override
  set length(int value) => throw UnsupportedError('읽기 전용 목록');

  @override
  T operator [](int index) {
    reads++;
    return items[index];
  }

  @override
  void operator []=(int index, T value) => throw UnsupportedError('읽기 전용 목록');
}

const _invitation = PlaceInvitation(
  id: 'invitation-test',
  inviterName: '초록',
  placeName: '공동 정원',
  address: '테스트 주소',
  avatarAsset: '',
);

Widget _buildHomeBody(
  AsyncValue<int> invitationCount, {
  List<PlaceSummary> places = const [],
  List<PlantSummary> plants = const [],
  GoRouter? router,
}) {
  return ProviderScope(
    overrides: [
      useRemoteApiProvider.overrideWithValue(false),
      placeSummariesProvider.overrideWithValue(AsyncData(places)),
      plantSummariesProvider.overrideWithValue(AsyncData(plants)),
      placeInvitationRequestCountProvider.overrideWithValue(invitationCount),
    ],
    child: router == null
        ? const MaterialApp(home: Scaffold(body: HomeBody()))
        : MaterialApp.router(routerConfig: router),
  );
}

Widget _buildRemoteHomeBody(
  Future<List<PlaceInvitation>> Function() fetchInvitations, {
  FutureOr<List<PlaceSummary>> Function()? fetchPlaces,
  FutureOr<List<PlantSummary>> Function()? fetchPlants,
}) {
  return ProviderScope(
    overrides: [
      useRemoteApiProvider.overrideWithValue(true),
      authenticatedUserDataSession,
      userPlaceSummariesProvider.overrideWith(
        (ref) => fetchPlaces?.call() ?? const [],
      ),
      remotePlantListProvider.overrideWith(
        (ref) => fetchPlants?.call() ?? const [],
      ),
      remotePlaceInvitationsProvider.overrideWith((ref) => fetchInvitations()),
    ],
    child: const MaterialApp(home: Scaffold(body: HomeBody())),
  );
}
