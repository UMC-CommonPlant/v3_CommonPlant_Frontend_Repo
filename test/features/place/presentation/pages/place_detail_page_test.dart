import 'dart:async';

import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/core/theme/app_sizes.dart';
import 'package:commonplant_frontend/core/time/local_day_provider.dart';
import 'package:commonplant_frontend/features/place/domain/entities/place_detail.dart';
import 'package:commonplant_frontend/features/place/domain/repositories/place_repository.dart';
import 'package:commonplant_frontend/features/place/place_repository_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/models/place_detail_role.dart';
import 'package:commonplant_frontend/features/place/presentation/pages/place_detail_page.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_plant_options_controller.dart';
import 'package:commonplant_frontend/features/place/presentation/widgets/place_detail_fab.dart';
import 'package:commonplant_frontend/features/plant/domain/entities/plant_detail.dart';
import 'package:commonplant_frontend/features/plant/domain/repositories/plant_repository.dart';
import 'package:commonplant_frontend/features/plant/plant_repository_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_list_provider.dart';
import 'package:commonplant_frontend/shared/widgets/common_plant_card.dart';
import 'package:commonplant_frontend/shared/widgets/common_svg_icon.dart';
import 'package:commonplant_frontend/shared/widgets/common_watering_button.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../../helpers/test_app.dart';
import '../../../../helpers/test_viewport.dart';
import '../../../../helpers/text_layout.dart';
import '../../../../helpers/user_data_session.dart';

void main() {
  testWidgets('멤버와 첫 식물 카드 사이에 현황과 조절 버튼을 한 줄로 배치한다', (tester) async {
    await configureTextLayout(
      tester,
      scale: 1,
      viewport: TestViewports.reference,
    );
    await tester.pumpWidget(
      buildPageTestApp(const PlaceDetailPage(placeId: 'place-1')),
    );
    await tester.pumpAndSettle();

    final members = tester.getRect(find.bySemanticsLabel('친구 관리'));
    final summary = tester.getRect(find.textContaining('오늘 물줌 '));
    final tune = tester.getRect(find.byIcon(Icons.tune));
    final card = tester.getRect(find.byType(CommonPlacePlantCard).first);
    expect(card.top - members.bottom, 44);
    expect(summary.left, card.left);
    expect(summary.center.dy, tune.center.dy);
    expect(summary.top, greaterThan(members.bottom));
    expect(summary.bottom, lessThan(card.top));
    expect(tune.right, card.right);
    expect(tester.takeException(), isNull);
  });

  for (final scale in [1.3, 1.5, 2.0]) {
    testWidgets('장소 카드의 물주기 버튼과 날짜가 카드 안에 남는다 ($scale)', (tester) async {
      await configureTextLayout(tester, scale: scale);
      await tester.pumpWidget(
        buildPageTestApp(const PlaceDetailPage(placeId: 'place-1')),
      );
      await tester.pumpAndSettle();

      final card = find.byType(CommonPlacePlantCard).first;
      final button = find.byType(CommonWateringButton);
      final date = find.text('2022.11.20').first;
      final bounds = tester.getRect(card);
      expect(bounds.contains(tester.getRect(button).bottomRight), isTrue);
      expect(bounds.contains(tester.getRect(date).bottomRight), isTrue);
      expect(tester.getRect(date).overlaps(tester.getRect(button)), isFalse);
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.text('마지막 물주기'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('리더는 FAB에서 장소 수정 액션을 확인할 수 있다', (tester) async {
    await tester.pumpWidget(
      buildPageTestApp(
        const PlaceDetailPage(placeId: 'place-1', role: PlaceDetailRole.leader),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('장소 상세 메뉴'));
    await tester.pumpAndSettle();

    expect(find.text('식물 추가하기'), findsOneWidget);
    expect(find.text('장소 수정하기'), findsOneWidget);
    expect(find.text('장소 나가기'), findsOneWidget);
  });

  testWidgets('팀원은 FAB에서 장소 수정 액션을 보지 않는다', (tester) async {
    await tester.pumpWidget(
      buildPageTestApp(
        const PlaceDetailPage(placeId: 'place-1', role: PlaceDetailRole.member),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('장소 상세 메뉴'));
    await tester.pumpAndSettle();

    expect(find.text('식물 추가하기'), findsOneWidget);
    expect(find.text('장소 수정하기'), findsNothing);
    expect(find.text('장소 나가기'), findsOneWidget);
  });

  testWidgets('장소 식물 카드 이미지는 viewport 사이에서 최소·최대 범위로 변한다', (tester) async {
    final thumbnailSizes = <Size>[];
    final viewports = <Size>[
      TestViewports.compactWidth,
      const Size(340, 800),
      TestViewports.reference,
    ];

    for (final viewport in viewports) {
      configureTestViewport(tester, viewport);
      await tester.pumpWidget(
        buildPageTestApp(const PlaceDetailPage(placeId: 'place-1')),
      );
      await tester.pumpAndSettle();

      expect(find.text('몬테'), findsWidgets);
      expect(tester.takeException(), isNull, reason: '$viewport');
      final thumbnailSize = tester.getSize(
        find.byKey(const ValueKey('place-plant-card-thumbnail')).first,
      );
      thumbnailSizes.add(thumbnailSize);
      expect(
        thumbnailSize.width,
        inInclusiveRange(
          AppSizes.placePlantCardImageMinSize,
          AppSizes.placePlantCardImageMaxWidth,
        ),
      );
      expect(
        thumbnailSize.height,
        inInclusiveRange(
          AppSizes.placePlantCardImageMinSize,
          AppSizes.placePlantCardImageMaxHeight,
        ),
      );
    }

    expect(
      thumbnailSizes.first,
      const Size(
        AppSizes.placePlantCardImageMinSize,
        AppSizes.placePlantCardImageMinSize,
      ),
    );
    expect(
      thumbnailSizes.last,
      const Size(
        AppSizes.placePlantCardImageMaxWidth,
        AppSizes.placePlantCardImageMaxHeight,
      ),
    );
    expect(thumbnailSizes[0].width, lessThan(thumbnailSizes[1].width));
    expect(thumbnailSizes[1].width, lessThan(thumbnailSizes[2].width));
    expect(
      thumbnailSizes[0].height,
      lessThanOrEqualTo(thumbnailSizes[1].height),
    );
    expect(
      thumbnailSizes[1].height,
      lessThanOrEqualTo(thumbnailSizes[2].height),
    );
  });

  testWidgets('장소 나가기는 확인 dialog를 표시한다', (tester) async {
    await tester.pumpWidget(
      buildPageTestApp(const PlaceDetailPage(placeId: 'place-1')),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('장소 상세 메뉴'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('장소 나가기'));
    await tester.pumpAndSettle();

    expect(find.text('장소를 나가시겠어요?'), findsOneWidget);
    expect(find.text('나가면 더 이상 식물을 관리할 수 없어요.'), findsOneWidget);
  });

  testWidgets('remote loading 상태는 상세 정보 대신 로딩 안내를 표시한다', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          placeRepositoryProvider.overrideWithValue(_PendingPlaceRepository()),
        ],
        child: const MaterialApp(
          home: PlaceDetailPage(placeId: 'remote-place'),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('장소 정보를 불러오고 있어요'), findsOneWidget);
    expect(find.text('스윗 홈_거실'), findsNothing);
  });

  testWidgets('remote empty 상태는 장소 없음 안내를 표시한다', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          placeRepositoryProvider.overrideWithValue(
            _StaticPlaceRepository(
              const PlaceDetail(
                code: 'empty-place',
                name: '',
                address: '',
                isOwner: false,
                members: [],
                plants: [],
              ),
            ),
          ),
        ],
        child: const MaterialApp(home: PlaceDetailPage(placeId: 'empty-place')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('장소 정보를 찾을 수 없어요'), findsOneWidget);
    expect(find.text('다시 장소 목록에서 선택해 주세요'), findsOneWidget);
    expect(find.text('스윗 홈_거실'), findsNothing);
  });

  testWidgets('remote 상세는 API 정보와 좌표 없는 날씨 상태를 표시한다', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          placeRepositoryProvider.overrideWithValue(
            _StaticPlaceRepository(
              const PlaceDetail(
                code: 'remote-place',
                name: 'API 정원',
                address: '서울시 성북구',
                isOwner: false,
                members: [PlaceMember(name: 'API 멤버')],
                plants: [
                  PlacePlant(
                    id: '10',
                    scientificNameKo: '고무나무',
                    scientificNameEn: 'Ficus elastica',
                    lastWateredDate: '2026-08-24',
                    memo: 'API 메모',
                  ),
                ],
              ),
            ),
          ),
        ],
        child: const MaterialApp(
          home: PlaceDetailPage(placeId: 'remote-place'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('API 정원'), findsOneWidget);
    expect(find.text('판교역 기준'), findsNothing);
    expect(find.text('날씨 정보를 조회할 수 없어요'), findsOneWidget);
    expect(find.byTooltip('날씨 다시 불러오기'), findsNothing);
    expect(find.text('API 멤버'), findsOneWidget);
    expect(find.text('고무나무'), findsOneWidget);
    expect(find.text('Ficus elastica'), findsOneWidget);
    expect(find.text('API 메모'), findsOneWidget);
    expect(find.text('마지막 물주기'), findsOneWidget);
    expect(find.text('2026.08.24'), findsOneWidget);
    expect(find.text('스윗 홈_거실'), findsNothing);
    expect(find.text('9.3 / 5'), findsNothing);
    expect(find.text('69%'), findsNothing);

    await tester.tap(find.bySemanticsLabel('장소 상세 메뉴'));
    await tester.pumpAndSettle();

    expect(find.text('장소 나가기'), findsOneWidget);
    expect(find.text('장소 삭제하기'), findsNothing);
  });

  testWidgets('빠른 물주기는 누름 복귀를 기다리지 않고 저장하고 진행 표시 없이 버튼을 숨긴다', (tester) async {
    await configureTextLayout(tester, scale: 2);
    final repository = _WateringPlaceRepository();
    await tester.pumpWidget(_wateringApp(repository));
    await tester.pumpAndSettle();

    expect(find.text('2026.11.28'), findsOneWidget);
    final button = find.byType(CommonWateringButton);
    await tester.ensureVisible(button);
    final card = find.byType(CommonPlacePlantCard);
    final bounds = tester.getRect(card);
    final press = await tester.startGesture(tester.getCenter(button));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.getRect(card), bounds);
    expect(repository.editCalls, 0);
    await press.up();
    expect(repository.editCalls, 1);
    await tester.pump();

    expect(tester.widget<CommonWateringButton>(button).onPressed, isNull);
    expect(find.text('2026.11.28'), findsOneWidget);
    expect(repository.fetchCalls, 1);

    expect(find.text('오늘 물줌 0/1'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.getRect(card), bounds);
    expect(_wateringProgress, findsNothing);
    repository.pendingSave.complete();
    await tester.pumpAndSettle();

    expect(_wateringProgress, findsNothing);
    expect(find.text('2026.11.29'), findsOneWidget);
    expect(find.text('오늘 물주기를 기록했어요.'), findsOneWidget);
    expect(repository.fetchCalls, 2);
    expect(find.text('오늘 물줌 1/1'), findsOneWidget);
    expect(button, findsNothing);
  });

  testWidgets('계정 전환 직후 이전 물주기 버튼은 식물을 조회하거나 저장하지 않는다', (tester) async {
    final repository = _WateringPlaceRepository()..pendingSave.complete();
    await tester.pumpWidget(_wateringApp(repository));
    await tester.pumpAndSettle();
    final button = find.byType(CommonWateringButton);
    final previousTap = tester.widget<CommonWateringButton>(button).onPressed!;
    final container = ProviderScope.containerOf(tester.element(button));

    container.read(userDataSessionProvider.notifier).start();
    // 새 계정의 화면이 그려지기 전에 이전 버튼 콜백이 전달된다.
    previousTap();
    await tester.pumpAndSettle();

    expect((repository.editCalls, repository.saveCalls), (0, 0));
    expect(find.text('오늘 물줌 0/1'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect((repository.editCalls, repository.saveCalls), (1, 1));
    expect(find.text('오늘 물줌 1/1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('물주기 300ms부터 진행 상태를 표시하고 저장 중과 직후 연속 탭을 막는다', (tester) async {
    final repository = _WateringPlaceRepository();
    await tester.pumpWidget(_wateringApp(repository));
    await tester.pumpAndSettle();
    final button = find.byType(CommonWateringButton);
    await tester.ensureVisible(button);
    final bounds = tester.getRect(button);
    final point = bounds.center;
    final cardPoint = bounds.centerRight + const Offset(16, 0);
    await tester.tapAt(point);
    await tester.tapAt(cardPoint);
    await tester.pump();
    expect(find.bySemanticsLabel('물주기 기록 저장 중'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 299));
    expect(_wateringProgress, findsNothing);
    expect(
      find.descendant(of: button, matching: find.byType(CommonSvgIcon)),
      findsOneWidget,
    );
    await tester.tapAt(point);
    await tester.pump(const Duration(milliseconds: 1));
    expect(_wateringProgress, findsOneWidget);
    expect(tester.getRect(button), bounds);
    expect(tester.getCenter(_wateringProgress), point);
    await tester.tapAt(point);
    await tester.tapAt(cardPoint);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect((repository.editCalls, repository.saveCalls), (1, 1));
    final held = await tester.startGesture(point);
    repository.pendingSave.complete();
    await tester.pump();
    await tester.pump();
    expect(_wateringProgress, findsNothing);
    await held.up();
    await tester.pump(const Duration(milliseconds: 80));
    expect(button, findsNothing);
    await tester.tapAt(point);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(repository.saveCalls, 1);
    expect(find.text('오늘 물줌 1/1'), findsOneWidget);
  });

  testWidgets('빠른 실패와 지연 실패 모두 물주기 아이콘을 복원하고 재시도를 허용한다', (tester) async {
    final repository = _WateringPlaceRepository();
    await tester.pumpWidget(_wateringApp(repository));
    await tester.pumpAndSettle();
    final button = find.byType(CommonWateringButton);
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    repository.pendingSave.completeError(StateError('저장 실패'));
    await tester.pump();
    await tester.pump();
    expect(_wateringProgress, findsNothing);
    expect(tester.widget<CommonWateringButton>(button).onPressed, isNotNull);

    repository.pendingSave = Completer<void>();
    await tester.tap(button);
    await tester.pump();
    // 첫 요청의 표시 예정 시점에도 재시도는 아직 150ms만 경과했다.
    await tester.pump(const Duration(milliseconds: 150));
    expect(_wateringProgress, findsNothing);
    await tester.pump(const Duration(milliseconds: 150));
    expect(_wateringProgress, findsOneWidget);
    repository.pendingSave.completeError(StateError('저장 실패'));
    await tester.pump();
    await tester.pump();
    expect(_wateringProgress, findsNothing);
    expect(find.bySemanticsLabel('물주기'), findsOneWidget);
    expect(
      find.descendant(of: button, matching: find.byType(CommonSvgIcon)),
      findsOneWidget,
    );
    expect(find.text('오늘 물줌 0/1'), findsOneWidget);
    expect(tester.widget<CommonWateringButton>(button).onPressed, isNotNull);

    repository.pendingSave = Completer<void>()..complete();
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(repository.saveCalls, 3);
    expect(find.text('오늘 물줌 1/1'), findsOneWidget);
    expect(button, findsNothing);
  });

  testWidgets('계정이 바뀌면 같은 식물의 이전 저장 표시와 늦은 응답을 무시한다', (tester) async {
    final repository = _WateringPlaceRepository();
    final previous = repository.pendingSave;
    await tester.pumpWidget(_wateringApp(repository));
    await tester.pumpAndSettle();
    final button = find.byType(CommonWateringButton);
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(_wateringProgress, findsOneWidget);

    final container = ProviderScope.containerOf(tester.element(button));
    container.read(userDataSessionProvider.notifier).start();
    await tester.pumpAndSettle();
    expect(_wateringProgress, findsNothing);
    expect(find.bySemanticsLabel('물주기 기록 저장 중'), findsNothing);

    repository.pendingSave = Completer<void>();
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
    previous.completeError(StateError('이전 계정의 저장 실패'));
    await tester.pump(const Duration(milliseconds: 299));
    expect(_wateringProgress, findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    await tester.pump(const Duration(milliseconds: 1));
    expect(_wateringProgress, findsOneWidget);
    repository.pendingSave.complete();
    await tester.pumpAndSettle();
    expect(find.text('오늘 물줌 1/1'), findsOneWidget);
    expect(repository.saveCalls, 2);
  });

  testWidgets('정렬 후에도 선택한 식물만 저장 중이고 장소를 떠난 뒤 홈과 장소를 갱신한다', (tester) async {
    final repository = _WateringPlaceRepository()
      ..additionalPlants.add(const PlacePlant(id: '2', nickname: '고무나무'));
    await tester.pumpWidget(_wateringApp(repository));
    await tester.pumpAndSettle();

    final buttons = find.byType(CommonWateringButton);
    expect(buttons, findsNWidgets(2));
    await tester.ensureVisible(buttons.first);
    await tester.tap(buttons.first);
    await tester.pump();
    expect(
      tester.widget<CommonWateringButton>(buttons.first).onPressed,
      isNull,
    );
    expect(
      tester.widget<CommonWateringButton>(buttons.last).onPressed,
      isNotNull,
    );

    await tester.pump(const Duration(milliseconds: 150));
    final container = ProviderScope.containerOf(tester.element(buttons.first));
    container
        .read(placePlantOptionsProvider('water-place').notifier)
        .changeSort(PlacePlantSort.name);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(
      tester
          .widget<CommonPlacePlantCard>(find.byType(CommonPlacePlantCard).first)
          .name,
      '고무나무',
    );
    expect(_wateringProgress, findsOneWidget);
    expect(tester.getCenter(_wateringProgress), tester.getCenter(buttons.last));
    expect(
      tester.widget<CommonWateringButton>(buttons.first).onPressed,
      isNotNull,
    );

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(PlaceDetailPage, skipOffstage: false), findsNothing);
    expect(_wateringProgress, findsNothing);
    expect(repository.listReads, 1);
    repository.pendingSave.complete();
    await tester.pumpAndSettle();
    expect(repository.listReads, 2);
    expect(find.byType(SnackBar), findsNothing);

    unawaited(
      Navigator.of(tester.element(find.text('홈'))).pushNamed('/detail'),
    );
    await tester.pumpAndSettle();
    expect(repository.fetchCalls, 2);
    expect(find.text('2026.11.29'), findsOneWidget);
    expect(buttons, findsOneWidget);
  });

  testWidgets('remote 식물 목록이 비어 있으면 empty 안내를 표시한다', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          placeRepositoryProvider.overrideWithValue(
            _StaticPlaceRepository(
              const PlaceDetail(
                code: 'remote-place',
                name: 'API 정원',
                address: '서울시 성북구',
                isOwner: true,
                members: [],
                plants: [],
              ),
            ),
          ),
        ],
        child: const MaterialApp(
          home: PlaceDetailPage(placeId: 'remote-place'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('등록된 식물이 없어요'), findsOneWidget);
    expect(find.text('오늘 물줌 0/0'), findsOneWidget);
    expect(find.byTooltip('정렬 및 필터'), findsNothing);
  });

  testWidgets('remote error 상태는 재시도 후 상세 정보를 표시한다', (tester) async {
    final repository = _RetryPlaceRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          placeRepositoryProvider.overrideWithValue(repository),
        ],
        child: const MaterialApp(home: PlaceDetailPage(placeId: 'retry-place')),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('장소 정보를 불러오지 못했어요'), findsOneWidget);
    expect(find.text('다시 시도'), findsOneWidget);

    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();

    expect(repository.fetchCalls, 2);
    expect(find.text('옥상 정원'), findsOneWidget);
    expect(find.text('장소 정보를 불러오지 못했어요'), findsNothing);
  });

  testWidgets('remote owner 장소 삭제는 경고 후 삭제 API를 호출한다', (tester) async {
    final repository = _DeletablePlaceRepository(
      const PlaceDetail(
        code: 'remote-place',
        name: '옥상 정원',
        address: '서울시 노원구 광운로 20',
        isOwner: true,
        members: [],
        plants: [],
      ),
    );

    await tester.pumpWidget(_remotePlaceDetailApp(repository));
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('장소 상세 메뉴'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('장소 삭제하기'));
    await tester.pumpAndSettle();

    expect(find.text('장소를 삭제하시겠어요?'), findsOneWidget);
    expect(find.text('삭제하면 장소의 식물과 메모도 함께 사라져요.'), findsOneWidget);

    final pending = repository.pending = Completer<void>();
    await tester.tap(find.text('삭제'));
    await _expectExitLocked(tester);
    pending.complete();
    await tester.pumpAndSettle();

    expect(repository.deleteCalls, 1);
    expect(repository.latestDeleteCode, 'remote-place');
    await _expectExitedPlaceClosed(tester, repository);
  });

  for (final isOwner in [false, true]) {
    testWidgets('remote $isOwner 탈퇴는 삭제와 구분하며 서버 성공 후 홈으로 이동한다', (
      tester,
    ) async {
      configureTestViewport(tester, TestViewports.compactWidth);
      final repository = _DeletablePlaceRepository(_detail(isOwner));
      await tester.pumpWidget(_remotePlaceDetailApp(repository));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('장소 상세 메뉴'));
      await tester.pumpAndSettle();
      expect(find.text('장소 삭제하기'), isOwner ? findsOneWidget : findsNothing);
      await tester.tap(find.text('장소 나가기'));
      await tester.pumpAndSettle();
      expect(find.text('장소를 나가시겠어요?'), findsOneWidget);
      final policy = find.text('팀짱은 자동 위임돼요.\n혼자면 장소·식물도 삭제돼요.');
      expect(policy, findsOneWidget);
      expect(
        tester.renderObject<RenderParagraph>(policy).didExceedMaxLines,
        isFalse,
      );
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      expect(repository.leaveCalls, 0);
      await tester.tap(find.bySemanticsLabel('장소 상세 메뉴'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('장소 나가기'));
      await tester.pumpAndSettle();
      final pending = repository.pending = Completer<void>();
      await tester.tap(find.text('나가기'));
      await _expectExitLocked(tester);
      pending.complete();
      await tester.pumpAndSettle();
      expect(repository.leaveCalls, 1);
      expect(repository.latestLeaveCode, 'remote-place');
      expect(repository.deleteCalls, 0);
      await _expectExitedPlaceClosed(tester, repository);
    });
  }

  for (final deleting in [false, true]) {
    final action = deleting ? '장소 삭제' : '장소 나가기';
    testWidgets('$action 실패는 상세를 유지하고 오류 안내 뒤 재시도한다', (tester) async {
      final repository = _DeletablePlaceRepository(_detail(deleting))
        ..failExit = true;
      await tester.pumpWidget(_remotePlaceDetailApp(repository));
      await tester.pumpAndSettle();
      Future<void> submit() async {
        await tester.tap(find.bySemanticsLabel('장소 상세 메뉴'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(deleting ? '장소 삭제하기' : '장소 나가기'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(deleting ? '삭제' : '나가기'));
        await tester.pumpAndSettle();
      }

      await submit();
      expect(find.text('$action에 실패했어요'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back_ios_new), findsOneWidget);
      expect(find.text(repository.detail.name), findsOneWidget);
      expect(repository.detailFetchCalls, 1);
      expect(find.text('홈'), findsNothing);

      repository.failExit = false;
      await submit();
      expect(repository.leaveCalls, deleting ? 0 : 2);
      expect(repository.deleteCalls, deleting ? 2 : 0);
      expect(find.text('홈'), findsOneWidget);
      expect(repository.detailFetchCalls, 1);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('장소 삭제 완료가 알림으로 연 다른 상세를 닫지 않는다', (tester) async {
    final repository = _DeletablePlaceRepository(_detail(true))
      ..pending = Completer<void>();
    await tester.pumpWidget(_remotePlaceDetailApp(repository));
    await tester.pumpAndSettle();
    final router = GoRouter.of(tester.element(find.byType(PlaceDetailPage)));
    await tester.tap(find.bySemanticsLabel('장소 상세 메뉴'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('장소 삭제하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('삭제'));
    await tester.pump();
    expect(repository.deleteCalls, 1);
    unawaited(router.push<void>('/plants/7'));
    await tester.pumpAndSettle();
    repository.pending!.complete();
    await tester.pumpAndSettle();
    expect(find.text('알림 상세'), findsOneWidget);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('홈'), findsOneWidget);
    expect(repository.deleteCalls, 1);
    expect(repository.detailFetchCalls, 1);
  });

  testWidgets('계정 전환 직전의 상세 메뉴로 새 계정에서 삭제 확인을 열지 않는다', (tester) async {
    final repository = _DeletablePlaceRepository(_detail(true));
    await tester.pumpWidget(_remotePlaceDetailApp(repository));
    await tester.pumpAndSettle();
    final fab = find.byType(PlaceDetailFab);
    final previous = tester.widget<PlaceDetailFab>(fab).onRemove!;
    final container = ProviderScope.containerOf(tester.element(fab));
    container.read(userDataSessionProvider.notifier).start();
    previous();
    await tester.pumpAndSettle();
    expect(find.text('장소를 삭제하시겠어요?'), findsNothing);
    expect(repository.deleteCalls, 0);
    tester.widget<PlaceDetailFab>(fab).onRemove!();
    await tester.pumpAndSettle();
    expect(find.text('장소를 삭제하시겠어요?'), findsOneWidget);
  });

  testWidgets('확인 전 계정 전환은 이전 탈퇴 확인을 무효화한다', (tester) async {
    final repository = _DeletablePlaceRepository(_detail(false));
    await tester.pumpWidget(_remotePlaceDetailApp(repository));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(PlaceDetailPage)),
    );
    await tester.tap(find.bySemanticsLabel('장소 상세 메뉴'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('장소 나가기'));
    await tester.pumpAndSettle();
    container.read(userDataSessionProvider.notifier).end();
    container.read(userDataSessionProvider.notifier).start();
    await tester.pumpAndSettle();
    await tester.tap(find.text('나가기'));
    await tester.pumpAndSettle();
    expect(repository.leaveCalls, 0);
    expect(repository.deleteCalls, 0);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _expectExitedPlaceClosed(
  WidgetTester tester,
  _DeletablePlaceRepository repository,
) async {
  expect(find.text('홈'), findsOneWidget);
  expect(
    repository.detailFetchCalls,
    1,
    reason: '홈 전환 중 종료한 장소의 추가 조회는 없어야 한다.',
  );
  expect(tester.takeException(), isNull);

  // 같은 경로로 다시 들어가면 이전 상세 대신 현재 접근 가능 여부를 확인한다.
  GoRouter.of(tester.element(find.text('홈'))).push('/places/remote-place');
  await tester.pumpAndSettle();
  expect(repository.detailFetchCalls, 2);
  expect(find.text(repository.detail.name), findsNothing);
  expect(find.text('장소 정보를 불러오지 못했어요'), findsOneWidget);
  expect(tester.takeException(), isNull);
}

Future<void> _expectExitLocked(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  expect(find.byType(PlaceDetailPage), findsOneWidget);
  expect(find.bySemanticsLabel('장소 상세 메뉴').hitTestable(), findsNothing);
  expect(find.byIcon(Icons.arrow_back_ios_new).hitTestable(), findsNothing);
  expect(await tester.binding.handlePopRoute(), isTrue);
  await tester.pump();
  expect(find.text('홈'), findsNothing);
}

PlaceDetail _detail(bool isOwner) => PlaceDetail(
  code: 'remote-place',
  name: '정원',
  address: '',
  isOwner: isOwner,
  members: const [],
  plants: const [],
);

Widget _remotePlaceDetailApp(PlaceRepository repository) {
  final router = GoRouter(
    initialLocation: '/places/remote-place',
    routes: [
      GoRoute(path: '/', builder: (context, state) => const Text('홈')),
      GoRoute(path: '/plants/7', builder: (_, _) => const Text('알림 상세')),
      GoRoute(
        path: '/places/:placeId',
        builder: (context, state) => PlaceDetailPage(
          placeId: state.pathParameters['placeId'] ?? '',
          role: PlaceDetailRole.leader,
        ),
      ),
    ],
  );
  addTearDown(router.dispose);

  return ProviderScope(
    overrides: [
      authenticatedUserDataSession,
      useRemoteApiProvider.overrideWithValue(true),
      placeRepositoryProvider.overrideWithValue(repository),
    ],
    child: MaterialApp.router(routerConfig: router),
  );
}

Finder get _wateringProgress => find.descendant(
  of: find.byType(CommonWateringButton),
  matching: find.byType(CircularProgressIndicator),
);

Widget _wateringApp(_WateringPlaceRepository repository) => ProviderScope(
  overrides: [
    authenticatedUserDataSession,
    useRemoteApiProvider.overrideWithValue(true),
    placeRepositoryProvider.overrideWithValue(repository),
    plantRepositoryProvider.overrideWithValue(repository),
    localNowProvider.overrideWithValue(() => DateTime(2026, 11, 29)),
  ],
  child: MaterialApp(
    initialRoute: '/detail',
    routes: {'/detail': (_) => const PlaceDetailPage(placeId: 'water-place')},
    home: Consumer(
      builder: (context, ref, _) {
        ref.watch(remotePlantListProvider);
        return const Scaffold(body: Text('홈'));
      },
    ),
  ),
);

class _WateringPlaceRepository extends Fake
    implements PlaceRepository, PlantRepository {
  var pendingSave = Completer<void>();
  int editCalls = 0;
  int saveCalls = 0;
  final additionalPlants = <PlacePlant>[];
  int fetchCalls = 0;
  int listReads = 0;
  String? lastWateredDate = '2026-11-28';

  @override
  Future<List<PlantSummary>> fetchPlants({int page = 0, int size = 20}) async {
    listReads++;
    return const [];
  }

  @override
  Future<PlaceDetail> fetchPlaceDetail(String code) async {
    fetchCalls++;

    return PlaceDetail(
      code: code,
      name: '옥상 정원',
      address: '서울시 성북구',
      isOwner: true,
      members: const [],
      plants: [
        PlacePlant(
          id: '1',
          scientificNameKo: '몬스테라',
          lastWateredDate: lastWateredDate,
        ),
        ...additionalPlants,
      ],
    );
  }

  @override
  Future<PlantEditInfo> fetchPlantEditInfo({required String plantId}) async {
    editCalls++;
    return PlantEditInfo(
      name: '몬스테라',
      imageKey: 'images/monstera.png',
      lastWateredDate: lastWateredDate,
    );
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
    expect(plantId, '1');
    expect(placeCode, 'water-place');
    expect(imageKey, 'images/monstera.png');
    expect(image, isNull);
    expect(lastWateredDate, '2026-11-29');
    saveCalls++;
    await pendingSave.future;
    this.lastWateredDate = lastWateredDate;
  }
}

class _PendingPlaceRepository extends Fake implements PlaceRepository {
  final Completer<PlaceDetail> _completer = Completer<PlaceDetail>();

  @override
  Future<PlaceDetail> fetchPlaceDetail(String code) {
    return _completer.future;
  }
}

class _StaticPlaceRepository extends Fake implements PlaceRepository {
  _StaticPlaceRepository(this.detail);

  final PlaceDetail detail;

  @override
  Future<PlaceDetail> fetchPlaceDetail(String code) async {
    return detail;
  }
}

class _RetryPlaceRepository extends Fake implements PlaceRepository {
  int fetchCalls = 0;

  @override
  Future<PlaceDetail> fetchPlaceDetail(String code) async {
    fetchCalls++;

    if (fetchCalls == 1) {
      throw Exception('network');
    }

    return const PlaceDetail(
      code: 'retry-place',
      name: '옥상 정원',
      address: '서울시 노원구 광운로 20',
      isOwner: true,
      members: [],
      plants: [],
    );
  }
}

class _DeletablePlaceRepository extends Fake implements PlaceRepository {
  _DeletablePlaceRepository(this.detail);

  final PlaceDetail detail;
  int detailFetchCalls = 0;
  int deleteCalls = 0;
  String? latestDeleteCode;
  int leaveCalls = 0;
  String? latestLeaveCode;
  bool failExit = false;
  bool _exited = false;
  Completer<void>? pending;

  @override
  Future<void> leavePlace(String code) async {
    leaveCalls++;
    latestLeaveCode = code;
    await _completeExit();
  }

  @override
  Future<PlaceDetail> fetchPlaceDetail(String code) async {
    detailFetchCalls++;
    if (_exited) {
      throw ApiException(
        message: '접근할 수 없는 장소',
        statusCode: deleteCalls > 0 ? 404 : 403,
        code: deleteCalls > 0 ? 'P101' : 'P103',
      );
    }
    return detail;
  }

  @override
  Future<void> deletePlace(String code) async {
    deleteCalls++;
    latestDeleteCode = code;
    await _completeExit();
  }

  Future<void> _completeExit() async {
    await pending?.future;
    if (failExit) throw StateError('exit failed');
    _exited = true;
  }
}
