import 'package:commonplant_frontend/shared/widgets/common_count_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget count(int value, {bool reduced = false, int? previous}) => MaterialApp(
    home: Scaffold(
      body: MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: CommonCountText(
          value: value,
          previousValue: previous,
          prefix: '개수 ',
          suffix: '/100',
          style: const TextStyle(fontSize: 14),
        ),
      ),
    ),
  );

  testWidgets('달라진 자릿수만 교체하고 연속 변경과 재빌드는 최신 문장 하나로 끝난다', (tester) async {
    await tester.pumpWidget(count(19));
    expect(find.text('개수 19/100'), findsOneWidget);
    await tester.pumpWidget(count(18));
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('1'), findsNothing);
    expect(find.text('9'), findsOneWidget);
    expect(find.text('8'), findsOneWidget);
    expect(tester.getRect(find.text('9')), tester.getRect(find.text('8')));
    expect(find.bySemanticsLabel('개수 18/100'), findsOneWidget);
    expect(find.bySemanticsLabel('개수 19/100'), findsNothing);

    await tester.pumpWidget(count(17));
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.text('9'), findsNothing);
    expect(find.text('8'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    await tester.pumpWidget(count(17));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('개수 17/100'), findsOneWidget);
    await tester.pumpWidget(count(17));
    expect(find.text('8'), findsNothing);
  });

  testWidgets('9 ↔ 10은 일의 자리를 겹쳐 그리고 모션 축소 시 잔상을 없앤다', (tester) async {
    await tester.pumpWidget(count(10, previous: 9));
    await tester.pump(const Duration(milliseconds: 70));
    expect(tester.getRect(find.text('0')), tester.getRect(find.text('9')));
    expect(find.text('1'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('개수 10/100'), findsOneWidget);
    await tester.pumpWidget(count(9));
    await tester.pump(const Duration(milliseconds: 70));
    expect(find.text('1'), findsOneWidget);
    expect(find.bySemanticsLabel('개수 9/100'), findsOneWidget);
    await tester.pumpWidget(count(9, reduced: true));
    expect(find.text('개수 9/100'), findsOneWidget);
    await tester.pumpWidget(count(10, reduced: true));
    await tester.pumpWidget(count(10));
    expect(find.text('개수 10/100'), findsOneWidget);
    expect(find.text('9'), findsNothing);
  });
}
