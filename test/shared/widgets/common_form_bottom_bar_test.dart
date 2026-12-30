import 'package:commonplant_frontend/core/theme/app_spacing.dart';
import 'package:commonplant_frontend/shared/widgets/common_button.dart';
import 'package:commonplant_frontend/shared/widgets/common_form_bottom_bar.dart';
import 'package:commonplant_frontend/shared/widgets/common_snack_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/text_layout.dart';
import '../../helpers/test_viewport.dart';

void main() {
  testWidgets('안내 교체와 키보드 표시·해제 중 하단 여백을 한 번만 적용하고 버튼을 노출한다', (tester) async {
    await configureTextLayout(tester, scale: 1.3);
    const safeBottom = 24.0;
    tester.view.viewPadding = const FakeViewPadding(bottom: safeBottom);
    tester.view.padding = const FakeViewPadding(bottom: safeBottom);
    addTearDown(tester.view.resetViewPadding);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewInsets);

    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: const SizedBox.expand(),
          bottomNavigationBar: CommonFormBottomBar(
            child: Builder(
              builder: (context) => CommonButton(
                label: '저장',
                onPressed: () {
                  taps++;
                  showCommonSnackBar(context, '저장에 실패했어요. 다시 시도해 주세요. ($taps)');
                },
              ),
            ),
          ),
        ),
      ),
    );

    final button = find.widgetWithText(FilledButton, '저장');
    final notice = find.byType(SnackBar);
    for (final keyboard in [0.0, 288.0, 0.0]) {
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      tester.view.padding = FakeViewPadding(
        bottom: keyboard == 0 ? safeBottom : 0,
      );
      await tester.pumpAndSettle();
      final bottom =
          TestViewports.compactWidth.height -
          (keyboard == 0 ? safeBottom : keyboard) -
          AppSpacing.x16;
      final rect = tester.getRect(button);
      expect(rect.bottom, bottom);
      if (taps > 0) {
        expect(tester.getRect(notice).bottom, lessThanOrEqualTo(rect.top));
      }
      final expected = taps + 1;
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(taps, expected);
      expect(find.textContaining('($expected)'), findsOneWidget);
      expect(tester.getRect(button), rect);
      expect(tester.getRect(notice).bottom, lessThanOrEqualTo(rect.top));
      expect(button.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
