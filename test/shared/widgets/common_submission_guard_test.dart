import 'package:commonplant_frontend/shared/widgets/common_scaffold.dart';
import 'package:commonplant_frontend/shared/widgets/common_submission_guard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('제출 중에만 상단 뒤로가기와 iOS 가장자리 스와이프를 막는다', (tester) async {
    final pending = ValueNotifier(true);
    addTearDown(pending.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.iOS),
        initialRoute: '/edit',
        home: const Scaffold(body: Text('목록')),
        routes: {
          '/edit': (_) => ValueListenableBuilder<bool>(
            valueListenable: pending,
            builder: (_, submitting, child) =>
                CommonSubmissionGuard(isSubmitting: submitting, child: child!),
            child: const CommonScaffold(title: '수정', child: TextField()),
          ),
        },
      ),
    );
    await tester.pumpAndSettle();
    final back = find.byIcon(Icons.arrow_back_ios_new);
    expect(back, findsNothing);
    await tester.enterText(find.byType(TextField), '변경한 내용');
    await tester.dragFrom(const Offset(1, 300), const Offset(600, 0));
    await tester.pumpAndSettle();
    expect(find.text('변경한 내용'), findsOneWidget);

    pending.value = false;
    await tester.pumpAndSettle();
    expect(back, findsOneWidget);
    expect(find.text('변경한 내용'), findsOneWidget);
    await tester.dragFrom(const Offset(1, 300), const Offset(600, 0));
    await tester.pumpAndSettle();
    expect(find.text('목록'), findsOneWidget);
  });

  testWidgets('삭제하는 동안에는 상세 화면의 탭과 키보드 포커스도 막는다', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    var taps = 0;
    Widget buildPage(bool pending) => MaterialApp(
      home: CommonSubmissionGuard.blocking(
        isSubmitting: pending,
        progressLabel: '삭제 중',
        child: Scaffold(
          body: TextButton(
            focusNode: focus,
            onPressed: () => taps++,
            child: const Text('편집'),
          ),
        ),
      ),
    );
    await tester.pumpWidget(buildPage(false));
    final position = tester.getCenter(find.text('편집'));
    await tester.pumpWidget(buildPage(true));
    expect(find.bySemanticsLabel('삭제 중'), findsOneWidget);
    expect(focus.canRequestFocus, isFalse);
    await tester.tapAt(position);
    expect(taps, 0);

    await tester.pumpWidget(buildPage(false));
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(focus.canRequestFocus, isTrue);
    await tester.tapAt(position);
    expect(taps, 1);
  });
}
