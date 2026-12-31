import 'package:commonplant_frontend/shared/widgets/common_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_viewport.dart';

void main() {
  testWidgets('짧은 안내는 기존 카드 크기와 44 높이의 두 버튼을 유지한다', (tester) async {
    configureTestViewport(tester, TestViewports.reference);
    await tester.pumpWidget(
      const MaterialApp(
        home: CommonDialogCard(
          title: '삭제할까요?',
          message: '삭제 후 복구할 수 없어요.',
          actions: [
            CommonDialogActionButton(label: '취소'),
            CommonDialogActionButton.confirm(label: '삭제'),
          ],
        ),
      ),
    );

    expect(
      tester.getSize(find.byType(SingleChildScrollView)),
      const Size(270, 148),
    );
    final left = tester.getRect(
      find.widgetWithText(CommonDialogActionButton, '취소'),
    );
    final right = tester.getRect(
      find.widgetWithText(CommonDialogActionButton, '삭제'),
    );
    expect(left.height, 44);
    expect(left.size, right.size);
    expect(left.top, right.top);
    expect(left.right, lessThan(right.left));
  });

  const title = '가입 결과를 확인하지 못했어요';
  const message = '서버에 문제가 발생했어요. 잠시 후 다시 시도해 주세요.';
  const cancel = '로그인으로 돌아가기';
  const confirm = '다시 시도';

  for (final keyboardHeight in [0.0, 440.0]) {
    testWidgets(
      '320×640, 글자 1.5배에서 안내가 잘리지 않고 버튼을 누를 수 있다 (키보드 $keyboardHeight)',
      (tester) async {
        configureTestViewport(tester, TestViewports.compactWidth);
        final taps = <String>[];
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: TestViewports.compactWidth,
                textScaler: TextScaler.linear(1.5),
                viewInsets: EdgeInsets.only(bottom: keyboardHeight),
              ),
              child: CommonDialogCard(
                title: title,
                message: message,
                actions: [
                  CommonDialogActionButton(
                    label: cancel,
                    onPressed: () => taps.add(cancel),
                  ),
                  CommonDialogActionButton.confirm(
                    label: confirm,
                    onPressed: () => taps.add(confirm),
                  ),
                ],
              ),
            ),
          ),
        );

        for (final text in [title, message, cancel, confirm]) {
          final paragraph = tester.renderObject<RenderParagraph>(
            find.text(text),
          );
          expect(paragraph.didExceedMaxLines, isFalse, reason: text);
        }
        if (keyboardHeight > 0) {
          expect(find.text(confirm).hitTestable(), findsNothing);
          await tester.ensureVisible(find.text(confirm));
          await tester.pumpAndSettle();
        }
        await tester.tap(find.text(cancel));
        await tester.tap(find.text(confirm));
        expect(taps, [cancel, confirm]);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
