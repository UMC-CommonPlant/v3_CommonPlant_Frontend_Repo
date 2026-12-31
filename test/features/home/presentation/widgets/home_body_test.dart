import 'dart:async';

import 'package:commonplant_frontend/core/config/app_environment.dart';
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

import '../../../../helpers/app_lifecycle.dart';
import '../../../../helpers/test_viewport.dart';
import '../../../../helpers/text_layout.dart';
import '../../../../helpers/user_data_session.dart';

void main() {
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
    await tester.pumpAndSettle();
    expect([calls, places, plants], [2, 1, 1]);
    expect(find.text('요청 1건'), findsOneWidget);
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
}) {
  return ProviderScope(
    overrides: [
      useRemoteApiProvider.overrideWithValue(false),
      placeSummariesProvider.overrideWithValue(AsyncData(places)),
      plantSummariesProvider.overrideWithValue(AsyncData(plants)),
      placeInvitationRequestCountProvider.overrideWithValue(invitationCount),
    ],
    child: const MaterialApp(home: Scaffold(body: HomeBody())),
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
