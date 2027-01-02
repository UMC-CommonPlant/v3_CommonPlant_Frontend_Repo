import 'dart:async';

import 'package:commonplant_frontend/app/router/app_router.dart';
import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/core/theme/app_spacing.dart';
import 'package:commonplant_frontend/core/time/local_day_provider.dart';
import 'package:commonplant_frontend/features/image/data/gateways/image_selection_gateway.dart';
import 'package:commonplant_frontend/features/memo/presentation/providers/memo_list_provider.dart';
import 'package:commonplant_frontend/features/place/domain/entities/place_detail.dart';
import 'package:commonplant_frontend/features/place/domain/entities/place_summary.dart';
import 'package:commonplant_frontend/features/place/domain/repositories/place_repository.dart';
import 'package:commonplant_frontend/features/place/place_repository_provider.dart';
import 'package:commonplant_frontend/features/plant/domain/entities/plant_detail.dart';
import 'package:commonplant_frontend/features/plant/domain/repositories/plant_repository.dart';
import 'package:commonplant_frontend/features/plant/plant_repository_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/fixtures/plant_detail_fixture.dart';
import 'package:commonplant_frontend/features/plant/presentation/pages/plant_detail_page.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_detail_view_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_place_code_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/widgets/plant_care_summary.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../../helpers/image_selection.dart';
import '../../../../helpers/test_app.dart';
import '../../../../helpers/test_viewport.dart';
import '../../../../helpers/text_layout.dart';
import '../../../../helpers/user_data_session.dart';

void registerDeleteDuringMemoTests() {
  for (final (title, deleteFirst, openDeletedMemo) in [
    ('[427] 삭제한 식물 알림을 다시 열어도 다른 식물의 메모 초안은 남는다', true, false),
    ('메모 작성 중 다른 식물 알림에서 삭제해도 글과 사진을 유지한다', false, false),
    ('알림에서 삭제한 식물의 메모 폼만 닫고 다른 식물의 초안을 유지한다', false, true),
  ]) {
    testWidgets(title, (tester) async {
      final repository = _DeletablePlantRepository(
        const PlantDetail(id: '42', name: '필로덴드론', placeName: '거실 정원'),
      );
      final first = AppRoutePaths.plantDetailLocation('42', placeId: 'room');
      final second = AppRoutePaths.plantDetailLocation('7');
      final router = createAppRouter(
        initialLocation: deleteFirst ? first : second,
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authenticatedUserDataSession,
            useRemoteApiProvider.overrideWithValue(true),
            plantRepositoryProvider.overrideWithValue(repository),
            imageSelectionGatewayProvider.overrideWithValue(
              FakeImageSelectionGateway(() async => testSelectedImage()),
            ),
            for (final id in ['7', '42'])
              recentMemosProvider(id).overrideWith((ref) async => const []),
            plantDetailViewProvider((
              plantId: '7',
              placeCode: null,
            )).overrideWithValue(AsyncData(plantDetailFixture())),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> startDeletion() async {
        await tester.tap(find.byTooltip('식물 상세 메뉴'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('삭제하기'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('삭제'));
        await tester.pump();
        expect(repository.deleteCalls, 1);
      }

      if (deleteFirst) {
        await startDeletion();
        unawaited(router.push<void>(second));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        repository.barrier.complete();
        await tester.pumpAndSettle();
      }
      expect(router.state.uri.path, second);
      await tester.ensureVisible(find.text('작성하기'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('작성하기'));
      await tester.pumpAndSettle();
      final draft = AppRoutePaths.memoWriteLocation('7');
      expect(router.state.uri.path, draft);
      await tester.enterText(find.byType(TextField), '남겨 둘 초안');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('사진 추가'));
      await tester.pumpAndSettle();
      expect(find.text('남겨 둘 초안'), findsOneWidget);
      expect(find.byTooltip('첨부 사진 삭제'), findsOneWidget);
      unawaited(router.push<void>(first));
      await tester.pumpAndSettle();
      if (openDeletedMemo) {
        await tester.ensureVisible(find.text('작성하기'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('작성하기'));
        await tester.pumpAndSettle();
        expect(router.state.uri.path, AppRoutePaths.memoWriteLocation('42'));
        unawaited(router.push<void>(first));
        await tester.pumpAndSettle();
      }
      expect(router.state.uri.toString(), first);
      if (deleteFirst) {
        expect(find.text('식물 정보를 찾을 수 없어요'), findsOneWidget);
        expect(find.byTooltip('식물 상세 메뉴'), findsNothing);
        await tester.binding.handlePopRoute();
      } else {
        await startDeletion();
        repository.barrier.complete();
      }
      await tester.pumpAndSettle();
      expect(router.state.uri.path, draft);
      expect(find.text('남겨 둘 초안'), findsOneWidget);
      expect(find.byTooltip('첨부 사진 삭제'), findsOneWidget);
      expect(repository.deleteCalls, 1);
    });
  }
}

void main() {
  registerDeleteDuringMemoTests();

  testWidgets('확대된 식물 상세 날짜는 항목별로 짝을 유지하고 화면 안에 표시된다', (tester) async {
    await configureTextLayout(tester, scale: 2);
    await tester.pumpWidget(
      buildPageTestApp(
        const Scaffold(
          body: PlantCareSummary(
            name: '새싹',
            daysTogether: 26,
            dDayLabel: null,
            startDate: '2026.12.01',
            lastWateredDate: '2026.12.15',
          ),
        ),
      ),
    );
    final first = find.text('2026.12.01');
    final last = find.text('2026.12.15');
    for (final value in [first, last]) {
      expectFullText(tester, value);
      expect(
        tester.getRect(value).right,
        lessThanOrEqualTo(TestViewports.compactWidth.width),
      );
    }
    expect(
      tester.getRect(first).bottom,
      lessThanOrEqualTo(tester.getRect(find.text('마지막으로 물 준 날짜')).top),
    );
    expect(
      tester.getRect(find.text('처음 함께한 날')).bottom,
      lessThanOrEqualTo(tester.getRect(last).top),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('식물 상세는 Figma 주요 정보와 더보기 메뉴를 표시한다', (tester) async {
    await tester.pumpWidget(
      buildPageTestApp(const PlantDetailPage(plantId: 'plant-1')),
    );
    await tester.pumpAndSettle();

    expect(find.text('My plant'), findsOneWidget);
    expect(find.text('스윗홈_거실'), findsOneWidget);
    expect(find.text('몬테'), findsOneWidget);
    expect(find.text('Monstera deliciosa'), findsOneWidget);
    expect(find.text('D-3'), findsOneWidget);
    expect(find.text('Memo'), findsOneWidget);
    expect(find.text('식물정보'), findsOneWidget);
    expect(find.text('10 Day'), findsOneWidget);
    expect(
      tester.getCenter(find.byTooltip('식물 상세 메뉴')).dy,
      lessThanOrEqualTo(56),
    );
    expect(
      tester
          .getTopLeft(
            find.byKey(const ValueKey('plant-detail-section-divider')).first,
          )
          .dx,
      0,
    );
    expect(
      tester
          .getSize(
            find.byKey(const ValueKey('plant-detail-section-divider')).first,
          )
          .width,
      tester.view.physicalSize.width / tester.view.devicePixelRatio,
    );

    await tester.tap(find.byTooltip('식물 상세 메뉴'));
    await tester.pumpAndSettle();

    expect(find.text('수정하기'), findsOneWidget);
    expect(find.text('삭제하기'), findsOneWidget);
  });

  testWidgets('식물 삭제 메뉴는 확인 dialog를 표시한다', (tester) async {
    await tester.pumpWidget(
      buildPageTestApp(const PlantDetailPage(plantId: 'plant-1')),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('식물 상세 메뉴'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('삭제하기'));
    await tester.pumpAndSettle();

    expect(find.text('식물을 삭제할까요?'), findsOneWidget);
    expect(find.text('삭제하면 기록된 메모도 함께 사라져요.'), findsOneWidget);
  });

  testWidgets('날짜 요약 간격은 viewport 사이에서 최소·최대 범위로 변한다', (tester) async {
    const maxGap = 34.0;
    final gaps = <double>[];
    final viewports = <Size>[
      TestViewports.compactWidth,
      const Size(333, 800),
      TestViewports.reference,
    ];

    for (final viewport in viewports) {
      configureTestViewport(tester, viewport);
      await tester.pumpWidget(
        buildPageTestApp(const PlantDetailPage(plantId: 'plant-1')),
      );
      await tester.pumpAndSettle();

      expect(find.text('마지막으로 물 준 날짜'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: '$viewport');
      final gap = tester
          .getSize(find.byKey(const ValueKey('plant-date-summary-gap')))
          .width;
      gaps.add(gap);
      expect(gap, inInclusiveRange(AppSpacing.x8, maxGap));
    }

    expect(gaps.first, AppSpacing.x8);
    expect(gaps.last, maxGap);
    expect(gaps[0], lessThan(gaps[1]));
    expect(gaps[1], lessThan(gaps[2]));
  });

  testWidgets('remote loading 상태는 식물 상세 대신 로딩 안내를 표시한다', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          plantRepositoryProvider.overrideWithValue(_PendingPlantRepository()),
        ],
        child: const MaterialApp(
          home: PlantDetailPage(plantId: 'plant-remote'),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('식물 정보를 불러오고 있어요'), findsOneWidget);
    expect(find.text('몬테'), findsNothing);
  });

  testWidgets('remote empty 상태는 식물 없음 안내를 표시한다', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          plantRepositoryProvider.overrideWithValue(
            _StaticPlantRepository(
              detail: const PlantDetail(id: 'plant-empty', name: ''),
            ),
          ),
        ],
        child: const MaterialApp(home: PlantDetailPage(plantId: 'plant-empty')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('식물 정보를 찾을 수 없어요'), findsOneWidget);
    expect(find.text('다시 식물 목록에서 선택해 주세요'), findsOneWidget);
    expect(find.text('몬테'), findsNothing);
  });

  testWidgets('remote error 상태는 재시도 후 식물 상세 정보를 표시한다', (tester) async {
    final repository = _RetryPlantRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          plantRepositoryProvider.overrideWithValue(repository),
        ],
        child: const MaterialApp(home: PlantDetailPage(plantId: 'plant-retry')),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('식물 정보를 불러오지 못했어요'), findsOneWidget);
    expect(find.text('다시 시도'), findsOneWidget);

    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();

    expect(repository.detailFetchCalls, 2);
    expect(find.text('필로덴드론'), findsOneWidget);
    expect(find.text('식물 정보를 불러오지 못했어요'), findsNothing);
  });

  testWidgets('소속 장소 조회 오류는 상세 오류로 표시하고 재시도 후 복구한다', (tester) async {
    final placeRepository = _RetryPlaceResolverRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          plantRepositoryProvider.overrideWithValue(
            _StaticPlantRepository(
              detail: const PlantDetail(
                id: 'plant-place-retry',
                name: '필로덴드론',
                placeName: '거실 정원',
              ),
            ),
          ),
          placeRepositoryProvider.overrideWithValue(placeRepository),
        ],
        child: const MaterialApp(
          home: PlantDetailPage(plantId: 'plant-place-retry'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('식물 정보를 불러오지 못했어요'), findsOneWidget);
    expect(find.text('다시 시도'), findsOneWidget);

    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();

    expect(placeRepository.detailCalls, 2);
    expect(find.text('필로덴드론'), findsOneWidget);
    expect(find.text('식물 정보를 불러오지 못했어요'), findsNothing);
  });

  testWidgets('remote 상세는 Swagger 값과 미제공 상태만 표시한다', (tester) async {
    final repository = _StaticPlantRepository(
      detail: const PlantDetail(
        id: 'plant-remote',
        name: '필로덴드론',
        placeName: '거실 정원',
        species: 'Philodendron erubescens',
        description: '반양지에서 관리해 주세요.',
        lastWateredDate: '2026-05-25',
        memo: '새 잎이 올라오고 있어요.',
        registeredAt: '2026-05-12T19:30:00',
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          plantRepositoryProvider.overrideWithValue(repository),
          remotePlantPlaceCodeProvider(
            'plant-remote',
          ).overrideWith((ref) async => 'resolved-place'),
          recentMemosProvider('plant-remote').overrideWith(
            (ref) async => const [
              MemoItem(
                id: '1',
                author: '정원사',
                content: '최근 메모',
                dateLabel: '2026.05.24',
              ),
            ],
          ),
          localNowProvider.overrideWithValue(() => DateTime(2026, 5, 25)),
        ],
        child: const MaterialApp(
          home: PlantDetailPage(plantId: 'plant-remote'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('거실 정원'), findsOneWidget);
    expect(find.text('Philodendron erubescens'), findsOneWidget);
    expect(find.textContaining('14일', findRichText: true), findsOneWidget);
    expect(find.text('2026.05.12'), findsOneWidget);
    expect(find.text('2026.05.25'), findsOneWidget);
    expect(find.text('물주기 예정 정보 없음'), findsOneWidget);
    expect(find.text('물주기 주기 정보 없음'), findsOneWidget);
    expect(find.text('최근 메모'), findsOneWidget);
    expect(find.text('반양지에서 관리해 주세요.'), findsOneWidget);
    expect(find.text('D-3'), findsNothing);
    expect(find.text('10 Day'), findsNothing);
    expect(find.text('커먼플랜트'), findsNothing);
    expect(find.text('작성하기'), findsOneWidget);
    expect(find.bySemanticsLabel('메모 전체보기'), findsOneWidget);
  });

  for (final action in ['수정하기', '삭제하기', '삭제']) {
    testWidgets('A가 열어 둔 식물 $action 동작은 B에게 적용되지 않는다', (tester) async {
      final repository = _DeletablePlantRepository(
        const PlantDetail(
          id: 'plant-remote',
          name: '공유 식물',
          placeName: '거실 정원',
        ),
      );
      repository.barrier.complete();
      await tester.pumpWidget(_remotePlantDetailApp(repository));
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(PlantDetailPage)),
      );
      await tester.tap(find.byTooltip('식물 상세 메뉴'));
      await tester.pumpAndSettle();
      if (action == '삭제') {
        await tester.tap(find.text('삭제하기'));
        await tester.pumpAndSettle();
        expect(find.text('식물을 삭제할까요?'), findsOneWidget);
      }

      // 같은 식물이 B에게도 보인다. A의 메뉴가 사라지기 전 선택도 차단해야 한다.
      container.read(userDataSessionProvider.notifier).start();
      if (action == '삭제') await tester.pumpAndSettle();
      await tester.tap(find.text(action));
      await tester.pumpAndSettle();
      expect(repository.deleteCalls, 0);
      expect(find.text('식물 편집 화면'), findsNothing);
      expect(find.text('식물을 삭제할까요?'), findsNothing);
      expect(find.text('공유 식물'), findsOneWidget);
      expect(find.byTooltip('식물 상세 메뉴').hitTestable(), findsOneWidget);
    });
  }

  for (final fails in [false, true]) {
    testWidgets(
      '식물 삭제 중 화면 이탈을 막고 ${fails ? '실패하면 메뉴와 뒤로가기를 복구한다' : '성공하면 상세 재조회 없이 홈으로 이동한다'}',
      (tester) async {
        final repository = _DeletablePlantRepository(
          const PlantDetail(
            id: 'plant-remote',
            name: '필로덴드론',
            placeName: '거실 정원',
          ),
        );

        await tester.pumpWidget(_remotePlantDetailApp(repository));
        await tester.pumpAndSettle();

        expect(repository.detailFetchCalls, 1);
        await tester.ensureVisible(find.text('작성하기'));
        await tester.pumpAndSettle();
        final back = tester.getCenter(find.byIcon(Icons.arrow_back_ios_new));
        final menu = tester.getCenter(find.byTooltip('식물 상세 메뉴'));
        final write = tester.getCenter(find.text('작성하기'));
        await tester.tap(find.byTooltip('식물 상세 메뉴'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('삭제하기'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('삭제'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(repository.deleteCalls, 1);
        expect(repository.latestDeletedPlantId, 'plant-remote');
        expect(repository.latestDeletedPlaceCode, 'resolved-place');
        final detail = find.byType(PlantDetailPage);
        expect(find.text('식물을 삭제할까요?'), findsNothing);
        expect(find.bySemanticsLabel('식물 삭제 중'), findsOneWidget);
        expect(find.byIcon(Icons.arrow_back_ios_new), findsNothing);
        for (final target in [menu, write, back]) {
          await tester.tapAt(target);
          await tester.pump();
          expect(ModalRoute.isCurrentOf(tester.element(detail)), isTrue);
        }
        await tester.binding.handlePopRoute();
        await tester.pump();
        expect(ModalRoute.isCurrentOf(tester.element(detail)), isTrue);
        if (fails) {
          repository.barrier.completeError(StateError('삭제 실패'));
          await tester.pumpAndSettle();
          expect(find.bySemanticsLabel('식물 삭제 중'), findsNothing);
          expect(find.text('식물 삭제에 실패했어요'), findsOneWidget);
          expect(find.text('필로덴드론'), findsOneWidget);
          expect(find.byTooltip('식물 상세 메뉴').hitTestable(), findsOneWidget);
          await tester.tap(find.byIcon(Icons.arrow_back_ios_new));
        } else {
          repository.barrier.complete();
        }
        await tester.pumpAndSettle();
        expect(repository.deleteCalls, 1);
        expect(find.text('홈'), findsOneWidget);
        expect(repository.detailFetchCalls, 1);

        // 같은 경로를 직접 다시 열 때는 삭제가 성공한 경우에만 이전 캐시를 버린다.
        GoRouter.of(
          tester.element(find.text('홈')),
        ).push('/plants/plant-remote');
        await tester.pumpAndSettle();
        expect(repository.detailFetchCalls, fails ? 1 : 2);
        expect(find.text('필로덴드론'), fails ? findsOneWidget : findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets('식물 삭제 완료가 알림으로 연 다른 상세를 닫지 않는다', (tester) async {
    final repository = _DeletablePlantRepository(
      const PlantDetail(id: 'plant-remote', name: '필로덴드론', placeName: '거실 정원'),
    );
    await tester.pumpWidget(_remotePlantDetailApp(repository));
    await tester.pumpAndSettle();
    final router = GoRouter.of(tester.element(find.byType(PlantDetailPage)));
    await tester.tap(find.byTooltip('식물 상세 메뉴'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('삭제하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('삭제'));
    await tester.pump();
    expect(repository.deleteCalls, 1);
    unawaited(router.push<void>('/plants/7'));
    await tester.pumpAndSettle();
    repository.barrier.complete();
    await tester.pumpAndSettle();
    expect(find.text('알림 상세'), findsOneWidget);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('홈'), findsOneWidget);
    expect(repository.deleteCalls, 1);
    expect(repository.detailFetchCalls, 1);
  });

  testWidgets('삭제 중 알림으로 연 같은 식물 상세에는 삭제된 이름과 편집 메뉴가 남지 않는다', (tester) async {
    const plantId = '42';
    const placeId = 'resolved-place';
    final repository = _DeletablePlantRepository(
      const PlantDetail(id: plantId, name: '필로덴드론', placeName: '거실 정원'),
    );
    await tester.pumpWidget(
      _remotePlantDetailApp(repository, plantId: plantId, placeId: placeId),
    );
    await tester.pumpAndSettle();
    final router = GoRouter.of(tester.element(find.byType(PlantDetailPage)));
    final location = AppRoutePaths.plantDetailLocation(
      plantId,
      placeId: placeId,
    );
    expect(router.state.uri.toString(), location);
    await tester.tap(find.byTooltip('식물 상세 메뉴'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('삭제하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('삭제'));
    await tester.pump();
    expect(repository.latestDeletedPlantId, plantId);
    expect(repository.latestDeletedPlaceCode, placeId);

    unawaited(router.push<void>(location));
    await tester.pump();
    // 두 화면이 삭제 진행 상태를 공유하므로 전환 애니메이션만 진행한다.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.byType(PlantDetailPage, skipOffstage: false), findsNWidgets(2));
    expect(find.text('필로덴드론'), findsOneWidget);
    expect(repository.detailFetchCalls, 1);
    repository.barrier.complete();
    await tester.pumpAndSettle();

    expect(find.text('필로덴드론'), findsNothing);
    expect(find.byTooltip('식물 상세 메뉴'), findsNothing);
    expect(find.text('작성하기'), findsNothing);
    if (router.state.uri.path != AppRoutePaths.home) {
      expect(find.text('식물 정보를 찾을 수 없어요'), findsOneWidget);
      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pumpAndSettle();
    }
    expect(find.text('홈'), findsOneWidget);
    expect(repository.deleteCalls, 1);
    expect(tester.takeException(), isNull);
  });
}

Widget _remotePlantDetailApp(
  PlantRepository repository, {
  String plantId = 'plant-remote',
  String? placeId,
}) {
  final router = GoRouter(
    initialLocation: AppRoutePaths.plantDetailLocation(
      plantId,
      placeId: placeId,
    ),
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const Scaffold(body: Text('홈')),
        routes: [
          GoRoute(path: 'plants/7', builder: (_, _) => const Text('알림 상세')),
          GoRoute(
            path: 'plants/:plantId',
            builder: (context, state) => PlantDetailPage(
              plantId: state.pathParameters['plantId'] ?? '',
              placeId: state.uri.queryParameters['placeId'],
            ),
            routes: [
              GoRoute(
                path: 'edit',
                builder: (_, _) => const Scaffold(body: Text('식물 편집 화면')),
              ),
            ],
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);

  return ProviderScope(
    overrides: [
      authenticatedUserDataSession,
      useRemoteApiProvider.overrideWithValue(true),
      plantRepositoryProvider.overrideWithValue(repository),
      recentMemosProvider(plantId).overrideWith((ref) async => const []),
      remotePlantPlaceCodeProvider(
        plantId,
      ).overrideWith((ref) async => 'resolved-place'),
    ],
    child: MaterialApp.router(routerConfig: router),
  );
}

class _PendingPlantRepository extends Fake implements PlantRepository {
  final Completer<PlantDetail> _detailCompleter = Completer<PlantDetail>();

  @override
  Future<PlantDetail> fetchPlant({required String plantId}) {
    return _detailCompleter.future;
  }
}

class _StaticPlantRepository extends Fake implements PlantRepository {
  _StaticPlantRepository({required this.detail});

  final PlantDetail detail;

  @override
  Future<PlantDetail> fetchPlant({required String plantId}) async {
    return detail;
  }
}

class _RetryPlantRepository extends Fake implements PlantRepository {
  int detailFetchCalls = 0;

  @override
  Future<PlantDetail> fetchPlant({required String plantId}) async {
    detailFetchCalls++;

    if (detailFetchCalls == 1) {
      throw Exception('network');
    }

    return const PlantDetail(
      id: 'plant-retry',
      name: '필로덴드론',
      placeId: 'place-retry',
      placeName: '스윗홈_거실',
      species: 'Philodendron',
      lastWateredDate: '2026.05.25',
    );
  }
}

class _RetryPlaceResolverRepository extends Fake implements PlaceRepository {
  int detailCalls = 0;

  @override
  Future<List<PlaceSummary>> fetchUserPlaces() async {
    return const [PlaceSummary(id: 'place-retry', name: '거실 정원')];
  }

  @override
  Future<PlaceDetail> fetchPlaceDetail(String code) async {
    detailCalls++;
    if (detailCalls == 1) {
      throw StateError('장소 상세 실패');
    }

    return PlaceDetail(
      code: code,
      name: '거실 정원',
      address: '주소',
      isOwner: true,
      members: const [],
      plants: const [
        PlacePlant(id: 'plant-place-retry', scientificNameKo: '필로덴드론'),
      ],
    );
  }
}

class _DeletablePlantRepository extends Fake implements PlantRepository {
  _DeletablePlantRepository(this.detail);

  final PlantDetail detail;
  final barrier = Completer<void>();
  bool deleted = false;
  int detailFetchCalls = 0;
  int deleteCalls = 0;
  String? latestDeletedPlantId;
  String? latestDeletedPlaceCode;

  @override
  Future<PlantDetail> fetchPlant({required String plantId}) async {
    detailFetchCalls++;
    if (deleted) {
      throw const ApiException(message: '삭제된 식물', statusCode: 404);
    }
    return detail;
  }

  @override
  Future<void> deletePlant({
    required String plantId,
    required String placeCode,
  }) async {
    deleteCalls++;
    latestDeletedPlantId = plantId;
    latestDeletedPlaceCode = placeCode;
    await barrier.future;
    deleted = true;
  }
}
