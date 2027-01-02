import 'package:commonplant_frontend/core/theme/app_motion.dart';
import 'package:commonplant_frontend/shared/widgets/common_svg_icon.dart';
import 'package:commonplant_frontend/shared/widgets/common_watering_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final button = find.byType(CommonWateringButton);
  final face = find.byType(FilledButton);

  testWidgets('누르면 버튼만 줄어들고 복귀를 기다리지 않고 탭을 실행한다', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_app(onPressed: () => taps++));
    final bounds = tester.getRect(button);
    expect(bounds.size, const Size(72, 40));

    final gesture = await tester.startGesture(bounds.center);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.getRect(face).width, lessThan(bounds.width));
    await tester.pump(AppMotion.fast);
    expect(tester.getRect(button), bounds);
    expect(tester.getRect(face).center, bounds.center);
    expect(tester.getRect(face).width, closeTo(bounds.width * 0.96, 0.001));
    expect(tester.getRect(face).height, closeTo(bounds.height * 0.96, 0.001));
    expect(taps, 0);

    await gesture.up();
    expect(taps, 1);
    await tester.pump();
    expect(tester.getRect(face).width, lessThan(bounds.width));
    await tester.pump(AppMotion.fast);
    expect(tester.getRect(face), bounds);
  });

  testWidgets('취소 후 복귀 중에도 원래 버튼 가장자리에서 탭을 받는다', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_app(onPressed: () => taps++));
    final bounds = tester.getRect(button);
    final gesture = await tester.startGesture(bounds.center);
    await tester.pump();
    await tester.pump(AppMotion.fast);
    await gesture.cancel();
    await tester.pump();
    expect(taps, 0);

    final edge = bounds.centerLeft + const Offset(0.5, 0);
    expect(tester.getRect(face).contains(edge), isFalse);
    await tester.tapAt(edge);
    expect(taps, 1);
    await tester.pumpAndSettle();
    expect(tester.getRect(face), bounds);
  });

  testWidgets('버튼에서 스크롤을 시작하면 손을 떼기 전에도 복귀하고 저장하지 않는다', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_app(onPressed: () => taps++));
    final start = tester.getCenter(button);
    final gesture = await tester.startGesture(start);
    await tester.pump();
    await tester.pump(AppMotion.fast);
    await gesture.moveBy(const Offset(0, -30));
    await gesture.moveBy(const Offset(0, -20));
    await tester.pump();
    await tester.pump(AppMotion.fast);
    expect(tester.getCenter(button).dy, lessThan(start.dy));
    expect(tester.getRect(face), tester.getRect(button));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(taps, 0);
  });

  testWidgets('비활성 버튼과 모션 축소 환경은 크기를 바꾸지 않는다', (tester) async {
    var taps = 0;
    for (final enabled in [false, true]) {
      await tester.pumpWidget(
        _app(onPressed: enabled ? () => taps++ : null, reduceMotion: enabled),
      );
      final gesture = await tester.startGesture(tester.getCenter(button));
      await tester.pump();
      await tester.pump(AppMotion.fast);
      expect(tester.getRect(face), tester.getRect(button));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(taps, enabled ? 1 : 0);
    }
  });

  testWidgets('저장은 즉시 안내하고 모션 축소 시 300ms 후 정적인 표시로 바꾼다', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _app(onPressed: () => taps++, isSaving: true, reduceMotion: true),
    );
    final bounds = tester.getRect(button);
    expect(
      tester.getSemantics(face),
      containsSemantics(
        label: '물주기 기록 저장 중',
        isButton: true,
        isEnabled: false,
        isLiveRegion: true,
        hasTapAction: false,
      ),
    );
    await tester.tapAt(bounds.center);
    await tester.pump(const Duration(milliseconds: 299));
    expect(find.byType(CommonSvgIcon), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1));
    expect(find.byIcon(Icons.hourglass_top_rounded), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.getRect(button), bounds);
    expect(taps, 0);

    await tester.pumpWidget(_app(onPressed: () => taps++, reduceMotion: true));
    expect(find.bySemanticsLabel('물주기'), findsOneWidget);
    expect(find.byIcon(Icons.hourglass_top_rounded), findsNothing);
    await tester.tap(button);
    expect(taps, 1);
  });

  testWidgets('대기 시간 안에 화면에서 제거하면 진행 표시가 남지 않는다', (tester) async {
    await tester.pumpWidget(_app(isSaving: true));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
  });
}

Widget _app({
  VoidCallback? onPressed,
  bool reduceMotion = false,
  bool isSaving = false,
}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduceMotion),
    child: Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: [
            const SizedBox(height: 100),
            CommonWateringButton(onPressed: onPressed, isSaving: isSaving),
            const SizedBox(height: 900),
          ],
        ),
      ),
    ),
  ),
);
