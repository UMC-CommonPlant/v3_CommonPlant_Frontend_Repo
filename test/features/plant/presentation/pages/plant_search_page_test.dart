import 'package:commonplant_frontend/app/common_plant_app.dart';
import 'package:commonplant_frontend/app/router/app_router.dart';
import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/features/plant/presentation/fixtures/plant_registration_place_fixture.dart';
import 'package:commonplant_frontend/features/plant/presentation/pages/plant_search_page.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_registration_place_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/widgets/plant_form_scaffold.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/test_viewport.dart';

void main() {
  for (final viewport in [
    TestViewports.reference,
    TestViewports.compactWidth,
  ]) {
    testWidgets('API 모드에서는 검색 결과 대신 직접 등록을 제공한다 ($viewport)', (tester) async {
      configureTestViewport(tester, viewport);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [useRemoteApiProvider.overrideWithValue(true)],
          child: const MaterialApp(home: PlantSearchPage()),
        ),
      );

      expect(find.textContaining('식물 검색 서비스가 아직 연결되지 않았어요'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('직접 등록하기'), findsOneWidget);
      expect(find.text('몬스테라 델리오사'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('장소 코드가 검색 화면에서 직접 등록 폼까지 전달된다', (tester) async {
    final placeId = plantRegistrationPlaceFallbacks[1].id;
    final router = createAppRouter(
      initialLocation: Uri(
        path: AppRoutePaths.plantSearch,
        queryParameters: {'placeId': placeId},
      ).toString(),
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appRouterProvider.overrideWithValue(router),
          useRemoteApiProvider.overrideWithValue(true),
          plantRegistrationPlaceProvider.overrideWith(
            (ref) => plantRegistrationPlaceFallbacks,
          ),
        ],
        child: const CommonPlantApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('직접 등록하기'));
    await tester.pumpAndSettle();
    final form = tester.widget<PlantCreateScaffold>(
      find.byType(PlantCreateScaffold),
    );
    expect(form.selectedPlaceId, placeId);
    expect(form.name, isEmpty);
    expect(form.onSubmit, isNull);
  });

  testWidgets('식물 등록 검색 전에는 결과를 표시하지 않는다', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: PlantSearchPage())),
    );

    expect(find.text('식물 등록  (1/2)'), findsOneWidget);
    expect(find.text('식물을 입력해 주세요.'), findsOneWidget);
    expect(find.text('몬스테라 델리오사'), findsNothing);
    expect(find.text('검색 결과가 없어요'), findsNothing);
  });

  testWidgets('식물 검색어를 입력하면 Figma 기준 결과 목록을 표시한다', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: PlantSearchPage())),
    );

    await tester.enterText(find.byType(TextField), '몬스테라');
    await tester.pump();

    expect(find.text('몬스테라 델리오사'), findsOneWidget);
    expect(find.text('몬스테라 알보 바리에가타'), findsOneWidget);
    expect(find.text('몬스테라 보르시지아나'), findsOneWidget);
    expect(find.text('무늬 몬스테라'), findsOneWidget);
    expect(find.text('검색 결과가 없어요'), findsNothing);
  });

  testWidgets('식물 검색 결과가 없으면 빈 상태 안내를 표시한다', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: PlantSearchPage())),
    );

    await tester.enterText(find.byType(TextField), '선인장');
    await tester.pump();

    expect(find.text('검색 결과가 없어요'), findsOneWidget);
    expect(find.text('다른 이름으로 다시 검색해 주세요'), findsOneWidget);
    expect(find.text('몬스테라 델리오사'), findsNothing);
  });

  testWidgets('식물 검색 결과를 선택하면 등록 정보 입력 화면으로 이동한다', (tester) async {
    final router = createAppRouter(initialLocation: AppRoutePaths.plantSearch);
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appRouterProvider.overrideWithValue(router)],
        child: const CommonPlantApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '몬스테라');
    await tester.pumpAndSettle();
    await tester.tap(find.text('몬스테라 델리오사'));
    await tester.pumpAndSettle();

    expect(find.text('식물 등록 (2/2)'), findsOneWidget);
    expect(find.text('장소 선택'), findsOneWidget);
  });

  testWidgets('검색어 삭제를 누르면 결과 목록을 닫는다', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: PlantSearchPage())),
    );

    await tester.enterText(find.byType(TextField), '몬스테라');
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('검색어 삭제'));
    await tester.pump();

    expect(find.text('몬스테라 델리오사'), findsNothing);
  });
}
