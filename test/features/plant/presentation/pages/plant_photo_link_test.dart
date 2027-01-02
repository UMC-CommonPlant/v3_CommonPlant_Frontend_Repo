import 'dart:async';
import 'dart:convert';

import 'package:commonplant_frontend/app/router/app_router.dart';
import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/place/presentation/models/place_detail_role.dart';
import 'package:commonplant_frontend/features/place/presentation/models/place_detail_view_data.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_detail_view_provider.dart';
import 'package:commonplant_frontend/features/plant/domain/entities/plant_detail.dart';
import 'package:commonplant_frontend/features/plant/presentation/mappers/plant_detail_view_mapper.dart';
import 'package:commonplant_frontend/features/plant/presentation/models/plant_detail_view_data.dart';
import 'package:commonplant_frontend/features/plant/presentation/pages/plant_detail_page.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_detail_view_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_list_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/widgets/plant_hero.dart';
import 'package:commonplant_frontend/shared/widgets/common_plant_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/test_viewport.dart';
import '../../../../helpers/user_data_session.dart';

const _photo = NetworkImage('https://example.invalid/link.png');
const _request = (plantId: 'b', placeCode: 'garden');

void main() {
  for (final home in [true, false]) {
    testWidgets('${home ? '홈' : '장소'}에서 선택한 사진 한 쌍만 상세 첫 프레임과 복귀 시 연결한다', (
      tester,
    ) async {
      final page = _Page();
      await page.open(tester, home: home);
      final card = page.card;
      final start = tester.getRect(
        find.descendant(of: card, matching: find.byType(Hero)),
      );
      await tester.tap(card);
      await tester.pump();
      await tester.pump();
      final detail = tester.widget<PlantDetailPage>(
        find.byType(PlantDetailPage),
      );
      expect((detail.plantId, detail.placeId), ('b', 'garden'));
      expect(jsonEncode(detail.photoLink), 'null');
      expect(find.byType(PlantPhotoPreview), findsOneWidget);
      expect(page.reads, 1);
      final tag = tester
          .widget<Hero>(find.descendant(of: card, matching: find.byType(Hero)))
          .tag;
      final pair = find.byWidgetPredicate(
        (w) => w is Hero && w.tag == tag,
        skipOffstage: false,
      );
      expect(pair, findsNWidgets(2));
      await tester.pump(const Duration(milliseconds: 80));
      final flight = find.byWidgetPredicate(
        (widget) => widget is RawImage && widget.image?.width == 73,
      );
      // 양쪽 Image의 frameBuilder 안에서 Hero가 숨긴 원본 대신 비행 중인 사진만 그린다.
      expect(_paintedPhotos(tester), 1);
      expect(tester.getSize(flight).width, greaterThan(start.width));
      expect(tester.getSize(flight).width, lessThan(335));
      if (home) {
        page.complete();
        await tester.pump();
        await tester.pump();
        expect(find.byType(PlantHero), findsOneWidget);
        expect(pair, findsNWidgets(2));
        expect(_paintedPhotos(tester), 1);
      } else {
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump();
        expect(find.byType(PlantPhotoPreview), findsOneWidget);
        expect(_paintedPhotos(tester), 1);
        page.complete();
      }
      await tester.pumpAndSettle();
      expect(pair, findsNWidgets(2));
      expect(_paintedPhotos(tester), 1);
      expect(page.reads, 1);
      await tester.tap(find.byTooltip('식물 사진 확대'));
      await tester.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      expect(_paintedPhotos(tester), 1);
      await tester.pumpAndSettle();
      expect(find.byType(PlantDetailPage), findsNothing);
      expect(
        tester.getRect(find.descendant(of: card, matching: find.byType(Hero))),
        start,
      );
      expect(page.reads, 1);
    });
  }
  for (final state in ['사진 없음', '불러오기 실패', '모션 축소', '직접 진입']) {
    testWidgets('$state에서는 사진을 연결하지 않고 상세 화면을 연다', (tester) async {
      if (state == '모션 축소') {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
      }
      final page = _Page();
      final direct = state == '직접 진입';
      await page.open(
        tester,
        direct: direct,
        url: switch (state) {
          '사진 없음' => null,
          '불러오기 실패' => 'https://example.invalid/unavailable.png',
          _ => _photo.url,
        },
      );
      if (!direct) {
        expect(
          find.descendant(of: page.card, matching: find.byType(Hero)),
          findsNothing,
        );
        await tester.tap(page.card);
        await tester.pump();
        await tester.pump();
      }
      expect(
        tester.widget<PlantDetailPage>(find.byType(PlantDetailPage)).photoLink,
        isNull,
      );
      expect(find.byType(PlantPhotoPreview), findsNothing);
      page.complete();
      await tester.pumpAndSettle();
      expect(find.byType(PlantHero), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(PlantHero),
          matching: find.byType(Hero),
        ),
        findsNothing,
      );
      expect(page.reads, 1);
    });
  }

  testWidgets('같은 식물이 중복 표시되어도 누른 카드로 돌아오고 검색과 스크롤을 유지한다', (tester) async {
    final page = _Page();
    await page.open(tester, duplicate: true);
    await tester.tap(find.bySemanticsLabel('애칭 검색'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '새싹');
    await tester.pumpAndSettle();
    await tester.drag(page.card, const Offset(-320, 0));
    await tester.pumpAndSettle();
    final last = find.text('새싹 3');
    await tester.ensureVisible(last);
    await tester.pumpAndSettle();
    final x = tester.getCenter(last).dx;
    final heroes = tester.widgetList<Hero>(find.byType(Hero));
    expect(heroes.length, greaterThan(1));
    expect(heroes.map((hero) => hero.tag).toSet().length, heroes.length);
    await tester.tap(last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.byType(PlantPhotoPreview), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pump();
    page.complete();
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '새싹',
    );
    expect(tester.getCenter(last).dx, closeTo(x, 0.01));
    expect(page.reads, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('상세에 머무는 사이 목록에서 식물이 사라져도 기본 이동으로 돌아간다', (tester) async {
    final page = _Page();
    await page.open(tester);
    final container = ProviderScope.containerOf(tester.element(page.card));
    await tester.tap(page.card);
    await tester.pump();
    page.complete();
    await tester.pumpAndSettle();
    page.removed = true;
    container.invalidate(plantSummariesProvider);
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(PlantDetailPage), findsNothing);
    expect(find.byType(CommonPlantCard), findsNothing);
    expect(find.byType(PlantPhotoPreview), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('상세 응답에서 사진이 삭제된 경우 미리보기를 남기지 않는다', (tester) async {
    final page = _Page();
    await page.open(tester);
    await tester.tap(page.card);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    page.complete(withPhoto: false);
    await tester.pumpAndSettle();
    expect(find.byType(PlantHero), findsOneWidget);
    expect(find.byType(PlantPhotoPreview), findsNothing);
    expect(_paintedPhotos(tester), 0);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_paintedPhotos(tester), 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('상세 첫 화면을 여는 중 세션이 바뀌면 미리보기와 비행 사진을 즉시 제거한다', (tester) async {
    final page = _Page();
    await page.open(tester);
    final container = ProviderScope.containerOf(tester.element(page.card));
    await tester.tap(page.card);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 70));
    expect(find.byType(PlantPhotoPreview), findsOneWidget);
    container.read(userDataSessionProvider.notifier).start();
    await tester.pump();
    expect(container.read(plantSummariesProvider).isLoading, isTrue);
    expect(find.byType(PlantPhotoPreview), findsNothing);
    expect(_paintedPhotos(tester), 0);
    await tester.pump(const Duration(milliseconds: 480));
    await tester.pump();
    expect(_paintedPhotos(tester), 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('같은 식물과 사진을 공유하는 새 계정에서도 이전 사진의 전환을 중단한다', (tester) async {
    final page = _Page();
    await page.open(tester, shared: true);
    final container = ProviderScope.containerOf(tester.element(page.card));
    await tester.tap(page.card);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 70));
    // 홈 카드 밖에서 보이는 사진만 집계해 새 계정의 썸네일과 구분한다.
    final photo = find.byWidgetPredicate(
      (w) => w is RawImage && w.image?.width == 73,
    );
    final thumbnail = find.descendant(of: page.card, matching: photo);
    int outsideCard() => photo.evaluate().length - thumbnail.evaluate().length;
    expect(outsideCard(), 1);
    container.read(userDataSessionProvider.notifier).start();
    await tester.pump();
    expect(
      container.read(plantSummariesProvider).requireValue.single.imageUrl,
      _photo.url,
    );
    expect(find.byType(PlantPhotoPreview), findsNothing);
    expect(outsideCard(), 0);
    await tester.pump(const Duration(milliseconds: 480));
    await tester.pump();
    expect(_paintedPhotos(tester), 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('iOS 가장자리 뒤로가기 제스처 취소 시 상세 사진을 복원한다', (tester) async {
    final page = _Page();
    await page.open(tester, home: false, platform: TargetPlatform.iOS);
    await tester.tap(page.card);
    await tester.pump();
    page.complete();
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(const Offset(2, 300));
    await gesture.moveBy(const Offset(28, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(64, 0));
    await tester.pump(const Duration(milliseconds: 120));
    expect(
      Navigator.of(
        tester.element(find.byType(PlantHero)),
      ).userGestureInProgress,
      isTrue,
    );
    expect(_paintedPhotos(tester), 1);
    await gesture.moveBy(const Offset(-38, 0));
    await tester.pump(const Duration(milliseconds: 180));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.byType(PlantHero), findsOneWidget);
    expect(_paintedPhotos(tester), 1);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(page.card, findsOneWidget);
    expect(_paintedPhotos(tester), 1);
  });
}

int _paintedPhotos(WidgetTester tester) => tester
    .widgetList<RawImage>(find.byType(RawImage))
    .where((w) => w.image?.width == 73)
    .length;

class _Page {
  final response = Completer<PlantDetailViewData?>();
  int reads = 0;
  bool removed = false;
  late Finder card;

  void complete({bool withPhoto = true}) => response.complete(
    mapPlantDetailToViewData(
      detail: PlantDetail(
        id: 'b',
        name: '새싹',
        imageUrl: withPhoto ? _photo.url : null,
        placeName: '정원',
      ),
      placeCode: 'garden',
      now: DateTime(2027),
    ),
  );

  Future<void> open(
    WidgetTester tester, {
    bool home = true,
    bool direct = false,
    String? url = 'https://example.invalid/link.png',
    bool duplicate = false,
    bool shared = false,
    TargetPlatform platform = TargetPlatform.android,
  }) async {
    configureTestViewport(tester, TestViewports.reference);
    final image = (await tester.runAsync(
      () => createTestImage(width: 73, height: 57, cache: false),
    ))!;
    imageCache.putIfAbsent(
      _photo,
      () => OneFrameImageStreamCompleter(Future.value(ImageInfo(image: image))),
    );
    addTearDown(() => imageCache.evict(_photo));
    final router = createAppRouter(
      initialLocation: direct
          ? AppRoutePaths.plantDetailLocation('b', placeId: 'garden')
          : home
          ? AppRoutePaths.home
          : AppRoutePaths.placeDetailLocation('garden'),
    );
    addTearDown(router.dispose);
    final remote = FutureProvider<PlantDetailViewData?>((ref) {
      reads++;
      return response.future;
    });
    UserDataSession? owner;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(false),
          plantSummariesProvider.overrideWith((ref) {
            // 원격 목록은 계정이 바뀌면 이전 값을 폐기하고 다시 조회한다.
            final session = ref.watch(userDataSessionProvider);
            owner ??= session;
            if (!shared && !identical(owner, session)) {
              return const AsyncLoading();
            }
            return removed
                ? const AsyncData([])
                : AsyncData([
                    for (var i = 0; i < (duplicate ? 4 : 1); i++)
                      PlantSummary(
                        id: 'b',
                        name: '새싹 $i',
                        placeId: 'garden',
                        imageUrl: url,
                      ),
                  ]);
          }),
          placeDetailViewProvider((
            placeId: 'garden',
            role: null,
          )).overrideWithValue(
            AsyncData(
              PlaceDetailViewData(
                role: PlaceDetailRole.leader,
                name: '정원',
                address: '',
                friends: const [],
                plants: [
                  PlaceDetailPlantItem(
                    id: 'b',
                    name: '새싹',
                    species: '새싹',
                    description: '',
                    dDayLabel: null,
                    dateLabel: null,
                    imageUrl: _photo.url,
                  ),
                ],
              ),
            ),
          ),
          plantDetailViewProvider(
            _request,
          ).overrideWith((ref) => ref.watch(remote)),
        ],
        child: MaterialApp.router(
          theme: ThemeData(platform: platform),
          routerConfig: router,
        ),
      ),
    );
    if (direct) {
      await tester.pump();
      return;
    }
    await tester.pumpAndSettle();
    card = home
        ? find.byType(CommonPlantCard).first
        : find.byType(CommonPlacePlantCard);
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
  }
}
