import 'package:commonplant_frontend/app/common_plant_app.dart';
import 'package:commonplant_frontend/app/router/app_router.dart';
import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/features/plant/presentation/fixtures/plant_registration_place_fixture.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_registration_place_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/golden_test_helper.dart';
import '../../../../helpers/test_viewport.dart';

void main() {
  for (final remote in [false, true]) {
    testWidgets('좁은 화면에서 글자를 두 배로 키워도 등록 단계와 뒤로가기가 보인다 (API $remote)', (
      tester,
    ) async {
      await tester.runAsync(loadGoldenTestFonts);
      configureTestViewport(tester, TestViewports.compactWidth);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final router = createAppRouter(
        initialLocation: AppRoutePaths.plantSearch,
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appRouterProvider.overrideWithValue(router),
            useRemoteApiProvider.overrideWithValue(remote),
            plantRegistrationPlaceProvider.overrideWith(
              (ref) => plantRegistrationPlaceFallbacks,
            ),
          ],
          child: const CommonPlantApp(),
        ),
      );
      await tester.pumpAndSettle();
      _expectTitle(tester, '식물 등록  (1/2)');

      if (remote) {
        await tester.tap(find.text('직접 등록하기'));
      } else {
        await tester.enterText(find.byType(TextField), '몬스테라');
        await tester.pump();
        await tester.tap(find.text('몬스테라 델리오사'));
      }
      await tester.pumpAndSettle();
      _expectTitle(tester, '식물 등록 (2/2)');
      await tester.tap(find.byIcon(Icons.arrow_back_ios_new));
      await tester.pumpAndSettle();
      _expectTitle(tester, '식물 등록  (1/2)');
      expect(tester.takeException(), isNull);
    });
  }
}

void _expectTitle(WidgetTester tester, String text) {
  final label = find.text(text);
  final back = find.widgetWithIcon(IconButton, Icons.arrow_back_ios_new);
  expect(
    tester.renderObject<RenderParagraph>(label).didExceedMaxLines,
    isFalse,
    reason: text,
  );
  expect(back.hitTestable(), findsOneWidget);
  expect(tester.getRect(label).overlaps(tester.getRect(back)), isFalse);
}
