import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'golden_test_helper.dart';
import 'test_viewport.dart';

Future<void> configureTextLayout(
  WidgetTester tester, {
  required double scale,
  Size viewport = TestViewports.compactWidth,
}) async {
  configureTestViewport(tester, viewport);
  await tester.runAsync(loadGoldenTestFonts);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

void expectFullText(WidgetTester tester, Finder finder) {
  final paragraph = tester.renderObject<RenderParagraph>(finder);
  expect(
    paragraph.didExceedMaxLines,
    isFalse,
    reason: paragraph.text.toPlainText(),
  );
}
