import 'package:commonplant_frontend/features/plant/presentation/widgets/plant_watering_date_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/golden_test_helper.dart';
import '../../../../helpers/test_viewport.dart';

void main() {
  for (final selected in [false, true]) {
    testWidgets('확대된 물주기 날짜 라벨과 값, 안내가 잘리지 않는다 (선택 $selected)', (tester) async {
      const error = '마지막으로 물을 준 날짜는 오늘 또는 이전 날짜로 선택해 주세요';
      const helper = '선택하지 않을 시, 등록일을 기준으로 설정합니다';
      var taps = 0;
      await tester.runAsync(loadGoldenTestFonts);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      configureTestViewport(tester, TestViewports.compactWidth);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: PlantWateringDateField(
                lastWateredDate: selected ? '2026-12-15' : null,
                errorText: selected ? error : null,
                onTap: () => taps++,
              ),
            ),
          ),
        ),
      );

      final label = find.text('마지막으로\n물 준 날짜');
      final value = find.text(selected ? '2026. 12. 15' : '날짜 선택');
      final message = find.text(selected ? error : helper);
      for (final finder in [label, value, message]) {
        final paragraph = tester.renderObject<RenderParagraph>(
          find.descendant(of: finder, matching: find.byType(RichText)),
        );
        expect(
          paragraph.didExceedMaxLines,
          isFalse,
          reason: paragraph.text.toPlainText(),
        );
      }
      expect(
        tester.getBottomLeft(label).dy,
        lessThanOrEqualTo(tester.getTopLeft(value).dy),
      );
      expect(
        tester.getBottomLeft(value).dy,
        lessThan(tester.getTopLeft(message).dy),
      );
      await tester.tap(label);
      await tester.tap(value);
      expect(taps, 2);
    });
  }

  testWidgets('기본 글자와 충분한 폭에서는 날짜와 라벨이 같은 줄에 남는다', (tester) async {
    await tester.runAsync(loadGoldenTestFonts);
    configureTestViewport(tester, TestViewports.reference);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: PlantWateringDateField(
              lastWateredDate: '2026-12-15',
              onTap: () {},
            ),
          ),
        ),
      ),
    );

    final label = tester.getRect(find.text('마지막으로 물 준 날짜'));
    final date = tester.getRect(find.text('2026. 12. 15'));
    expect(label.center.dy, date.center.dy);
    expect(label.right, lessThan(date.left));
    expect(date.right, lessThanOrEqualTo(TestViewports.reference.width - 20));
  });
}
