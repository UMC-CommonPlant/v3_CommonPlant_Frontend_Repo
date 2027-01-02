import 'package:commonplant_frontend/shared/widgets/common_selection_check.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final filled in [false, true]) {
    testWidgets('처음 선택된 체크는 정적이고 새 선택만 그린다 (채운 원 $filled)', (tester) async {
      Widget app(bool checked, {bool reduced = false}) => MaterialApp(
        home: Center(
          child: MediaQuery(
            data: MediaQueryData(disableAnimations: reduced),
            child: CommonSelectionCheck(checked: checked, filled: filled),
          ),
        ),
      );
      final check = find.byType(CommonSelectionCheck);
      final drawing = find.descendant(
        of: check,
        matching: find.byType(ClipRect),
      );
      await tester.pumpWidget(app(true));
      final bounds = tester.getRect(check);
      expect(drawing, findsNothing);
      await tester.pumpWidget(app(false));
      expect(drawing, findsNothing);
      await tester.pumpWidget(app(true));
      await tester.pump(const Duration(milliseconds: 60));
      final clipper = tester.widget<ClipRect>(drawing).clipper!;
      final size = tester.getSize(drawing);
      expect(clipper.getClip(size).width, inExclusiveRange(0, size.width));
      expect(tester.getRect(check), bounds);
      await tester.pumpWidget(app(true));
      await tester.pump(const Duration(milliseconds: 120));
      expect(drawing, findsNothing);
      await tester.pumpWidget(app(false, reduced: true));
      await tester.pumpWidget(app(true, reduced: true));
      expect(drawing, findsNothing);
      expect(tester.getRect(check), bounds);
    });
  }
}
