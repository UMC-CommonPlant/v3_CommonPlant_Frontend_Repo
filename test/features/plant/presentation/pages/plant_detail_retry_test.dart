import 'dart:async';

import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/memo/presentation/providers/memo_list_provider.dart';
import 'package:commonplant_frontend/features/place/domain/entities/place_detail.dart';
import 'package:commonplant_frontend/features/place/domain/entities/place_summary.dart';
import 'package:commonplant_frontend/features/place/domain/repositories/place_repository.dart';
import 'package:commonplant_frontend/features/place/place_repository_provider.dart';
import 'package:commonplant_frontend/features/plant/data/datasources/plant_remote_data_source.dart';
import 'package:commonplant_frontend/features/plant/data/repositories/plant_repository.dart';
import 'package:commonplant_frontend/features/plant/plant_repository_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/models/plant_detail_view_data.dart';
import 'package:commonplant_frontend/features/plant/presentation/pages/plant_detail_page.dart';
import 'package:commonplant_frontend/features/plant/presentation/pages/plant_form_page.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_detail_view_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../../helpers/test_viewport.dart';
import '../../../../helpers/user_data_session.dart';

void main() {
  testWidgets('이름 조회만 실패하면 상세를 유지하고 재시도 때 장소를 다시 조회하지 않는다', (tester) async {
    configureTestViewport(tester, TestViewports.compactWidth);
    final source = _PlantSource()..nameFails = true;
    final places = _Places();
    await _openDetail(tester, source, places);

    expect(find.text('이름을 불러오지 못한 식물'), findsWidgets);
    expect(find.text('2026.12.15'), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(source.nameCalls, 1);
    source.nameFails = false;
    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();

    expect(find.text('새싹'), findsWidgets);
    expect(find.text('다시 시도'), findsNothing);
    expect(source.nameCalls, 2);
    expect(places.detailCalls, 1);
  });

  testWidgets('장소 조회 실패 시 수정과 삭제를 막고 재시도 후 복구한 코드로 삭제한다', (tester) async {
    final source = _PlantSource();
    final places = _Places()..detailFails = true;
    final router = await _openDetail(tester, source, places);
    expect(find.text('새싹'), findsWidgets);
    expect(find.text('2026.12.15'), findsOneWidget);
    expect(find.text('다시 시도'), findsOneWidget);

    await _chooseAction(tester, '수정하기');
    expect(find.text('장소 정보를 확인할 수 없어요'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    await _chooseAction(tester, '삭제하기');
    expect(source.deletedCodes, isEmpty);

    places.detailFails = false;
    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();
    expect(find.text('다시 시도'), findsNothing);
    expect(source.nameCalls, 1);
    await _chooseAction(tester, '삭제하기');
    expect(source.deletedCodes, ['room']);
  });

  testWidgets('두 조회 중 하나씩 복구되면 아직 실패한 항목만 다시 시도한다', (tester) async {
    final source = _PlantSource()..nameFails = true;
    final places = _Places()..detailFails = true;
    await _openDetail(tester, source, places);
    expect(find.text('식물 이름과 장소 정보를 불러오지 못했어요'), findsOneWidget);
    expect(find.text('다시 시도'), findsOneWidget);

    source.nameFails = false;
    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();
    expect(find.text('새싹'), findsWidgets);
    expect(find.text('장소 정보를 불러오지 못했어요'), findsOneWidget);
    expect(places.detailCalls, 2);

    places.detailFails = false;
    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();
    expect(find.text('다시 시도'), findsNothing);
    expect(_detail(tester)?.placeCode, 'room');
    expect(source.nameCalls, 2);
    expect(places.detailCalls, 3);
  });

  testWidgets('두 조회 실패 뒤 재진입하면 다시 조회하고 정상 결과는 재사용한다', (tester) async {
    final source = _PlantSource()..nameFails = true;
    final places = _Places()..listFails = true;
    final router = await _openDetail(tester, source, places);
    expect(find.text('2026.12.15'), findsOneWidget);
    expect(source.nameCalls, 1);
    expect(places.listCalls, 1);

    // 장애가 이어져도 화면이 열려 있는 동안 자동으로 요청을 반복하지 않는다.
    router.pop();
    await tester.pumpAndSettle();
    router.push('/plants/19');
    await tester.pumpAndSettle();
    expect(find.text('다시 시도'), findsOneWidget);
    expect(source.nameCalls, 2);
    expect(places.listCalls, 2);

    source.nameFails = false;
    places.listFails = false;

    for (var visit = 0; visit < 2; visit++) {
      router.pop();
      await tester.pumpAndSettle();
      router.push('/plants/19');
      await tester.pumpAndSettle();
      expect(find.text('새싹'), findsWidgets);
      expect(_detail(tester)?.placeCode, 'room');
      expect(find.text('다시 시도'), findsNothing);
    }
    expect(source.nameCalls, 3);
    expect(places.listCalls, 3);
    expect(places.detailCalls, 1);
  });

  testWidgets('상세를 닫은 뒤 늦게 실패한 조회도 다시 열면 한 번만 복구한다', (tester) async {
    final pending = Completer<Object?>();
    final source = _PlantSource()..pendingName = pending;
    final router = await _openDetail(tester, source, _Places(), settle: false);
    expect(source.nameCalls, 1);
    router.pop();
    await tester.pumpAndSettle();
    source.pendingName = null;
    pending.completeError(_failure);
    await tester.pumpAndSettle();
    expect(source.nameCalls, 1);

    router.push('/plants/19');
    await tester.pumpAndSettle();
    expect(find.text('새싹'), findsWidgets);
    expect(find.text('다시 시도'), findsNothing);
    expect(source.nameCalls, 2);
  });

  testWidgets('정상 응답에 소속 식물이 없으면 재시도 안내가 없다', (tester) async {
    final places = _Places()..hasPlant = false;
    await _openDetail(tester, _PlantSource(), places);
    expect(find.text('새싹'), findsWidgets);
    expect(_detail(tester)?.placeCode, isNull);
    expect(find.text('다시 시도'), findsNothing);
    expect(places.detailCalls, 1);
  });

  testWidgets('부분 실패 후 계정이 바뀌면 새 세션의 애칭과 장소 코드를 표시한다', (tester) async {
    final source = _PlantSource()..nameFails = true;
    final places = _Places();
    await _openDetail(tester, source, places);
    expect(_detail(tester)?.placeCode, 'room');
    source.nameFails = false;
    places.code = 'garden';
    _container(tester).read(userDataSessionProvider.notifier).start();
    await tester.pumpAndSettle();
    expect(find.text('새싹'), findsWidgets);
    expect(_detail(tester)?.placeCode, 'garden');
    expect(find.text('다시 시도'), findsNothing);
  });
}

ProviderContainer _container(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(PlantDetailPage)),
  listen: false,
);

PlantDetailViewData? _detail(WidgetTester tester) => _container(
  tester,
).read(plantDetailViewProvider((plantId: '19', placeCode: null))).requireValue;

Future<GoRouter> _openDetail(
  WidgetTester tester,
  _PlantSource source,
  _Places places, {
  bool settle = true,
}) async {
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => const Scaffold()),
      GoRoute(
        path: '/plants/19',
        builder: (_, _) => const PlantDetailPage(plantId: '19'),
      ),
      GoRoute(
        path: '/plants/19/edit',
        builder: (_, state) => PlantFormPage(
          plantId: '19',
          placeId: state.uri.queryParameters['placeId'],
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authenticatedUserDataSession,
        useRemoteApiProvider.overrideWithValue(true),
        plantRepositoryProvider.overrideWithValue(PlantRepositoryImpl(source)),
        placeRepositoryProvider.overrideWithValue(places),
        recentMemosProvider('19').overrideWith((ref) async => const []),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  router.push('/plants/19');
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }
  return router;
}

Future<void> _chooseAction(WidgetTester tester, String action) async {
  await tester.tap(find.byTooltip('식물 상세 메뉴'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(action));
  await tester.pumpAndSettle();
  if (action == '삭제하기') {
    await tester.tap(find.text('삭제'));
    await tester.pumpAndSettle();
  }
}

const _failure = ApiException(message: 'server', kind: ApiFailureKind.server);

class _PlantSource extends Fake implements PlantRemoteDataSource {
  Completer<Object?>? pendingName;
  bool nameFails = false;
  int nameCalls = 0;
  final deletedCodes = <String>[];

  @override
  Future<Object?> getPlant({required String plantId}) async => {
    'plantId': plantId,
    'lastWateredDate': '2026-12-15',
  };

  @override
  Future<Object?> getPlantEditInfo({required String plantId}) async {
    nameCalls++;
    if (pendingName != null) return pendingName!.future;
    if (nameFails) throw _failure;
    return {'nickname': '새싹'};
  }

  @override
  Future<void> deletePlant({
    required String plantId,
    required String placeCode,
  }) async {
    deletedCodes.add(placeCode);
  }
}

class _Places extends Fake implements PlaceRepository {
  bool listFails = false;
  bool detailFails = false;
  bool hasPlant = true;
  String code = 'room';
  int listCalls = 0;
  int detailCalls = 0;

  @override
  Future<List<PlaceSummary>> fetchUserPlaces() async {
    listCalls++;
    if (listFails) throw _failure;
    return [PlaceSummary(id: code, name: '거실')];
  }

  @override
  Future<PlaceDetail> fetchPlaceDetail(String code) async {
    detailCalls++;
    if (detailFails) throw _failure;
    return PlaceDetail(
      code: code,
      name: '거실',
      address: '',
      isOwner: true,
      members: const [],
      plants: [if (hasPlant) const PlacePlant(id: '19', nickname: '새싹')],
    );
  }
}
