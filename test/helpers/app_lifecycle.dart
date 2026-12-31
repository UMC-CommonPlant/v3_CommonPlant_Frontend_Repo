import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> resumeFromBackground(WidgetTester tester) async {
  final change = tester.binding.handleAppLifecycleStateChanged;
  change(AppLifecycleState.inactive);
  change(AppLifecycleState.hidden);
  change(AppLifecycleState.paused);
  change(AppLifecycleState.hidden);
  change(AppLifecycleState.inactive);
  change(AppLifecycleState.resumed);
  await tester.pump();
}
