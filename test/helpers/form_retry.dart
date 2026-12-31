import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> tapRetryDuringSnackBar(WidgetTester tester, Finder button) async {
  final snackBar = find.byType(SnackBar);
  expect(snackBar, findsOneWidget);
  final bounds = tester.getRect(snackBar);
  expect(bounds.height, greaterThan(0));
  expect(bounds.bottom, lessThanOrEqualTo(tester.getRect(button).top));
  expect(button.hitTestable(), findsOneWidget);
  await tester.tap(button);
  await tester.pumpAndSettle();
}
