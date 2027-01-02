import 'dart:async';

import 'package:commonplant_frontend/app/router/android_push_navigation.dart';
import 'package:commonplant_frontend/app/router/app_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  test('물주기 알림을 식물 상세 경로로 변환한다', () {
    expect(
      wateringNotificationLocation({
        'type': 'watering_reminder',
        'plantId': '42',
        'placeCode': ' ABC+123 ',
      }),
      '/plants/42?placeId=ABC%2B123',
    );
    expect(
      wateringNotificationLocation({
        'type': 'watering_reminder',
        'plantId': '42',
      }),
      '/plants/42',
    );
  });

  test('대상이 없거나 지원하지 않는 알림을 무시한다', () {
    for (final data in [
      null,
      {'type': 'invite', 'plantId': '42'},
      {'type': 'watering_reminder'},
      {'type': 'watering_reminder', 'plantId': 42},
      {'type': 'watering_reminder', 'plantId': '../login'},
    ]) {
      expect(wateringNotificationLocation(data), isNull);
    }
  });

  const channel = MethodChannel('com.plant.common/android_push');
  const android = TargetPlatformVariant({TargetPlatform.android});
  const registrationEnabled = bool.fromEnvironment(
    'COMMONPLANT_ANDROID_PUSH_TEST',
  );
  const initial = {'type': 'watering_reminder', 'plantId': '42'};

  Future<List<String>> pumpNavigation(
    WidgetTester tester, {
    String status = 'registered',
    Future<Object?>? delayedInitial,
  }) async {
    final calls = <String>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      if (call.method == 'takeInitialNotification') {
        if (delayedInitial != null) return delayedInitial;
        return initial;
      }
      if (status == 'fcm_registration_failed') {
        throw PlatformException(code: status);
      }
      return status;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const Text('홈')),
        GoRoute(
          path: '/plants/:plantId',
          builder: (_, state) => Text('식물 ${state.pathParameters['plantId']}'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appRouterProvider.overrideWithValue(router)],
        child: Consumer(
          builder: (context, ref, child) {
            ref.watch(androidPushNavigationProvider);
            return MaterialApp.router(routerConfig: router);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    return calls;
  }

  for (final status in [
    'registered',
    if (registrationEnabled) ...[
      'disabled',
      'unavailable',
      'fcm_registration_failed',
    ],
  ]) {
    testWidgets(
      status == 'registered'
          ? '초기 알림과 앱 실행 중 알림 탭을 상세 화면으로 연결한다'
          : 'Android 기기 등록 $status 이후에도 알림 탭을 상세 화면으로 연결한다',
      (tester) async {
        final calls = await pumpNavigation(tester, status: status);
        const expected = [
          'takeInitialNotification',
          if (registrationEnabled) 'registerTestDevice',
        ];
        expect(calls, expected);
        expect(find.text('식물 42'), findsOneWidget);

        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        await messenger.handlePlatformMessage(
          channel.name,
          channel.codec.encodeMethodCall(
            const MethodCall('notificationOpened', {
              'type': 'watering_reminder',
              'plantId': '43',
            }),
          ),
          null,
        );
        await tester.pumpAndSettle();
        expect(find.text('식물 43'), findsOneWidget);
        expect(calls, expected);
      },
      variant: android,
    );
  }

  testWidgets('초기 알림을 기다리다 구독이 종료되면 늦은 응답으로 기기를 등록하지 않는다', (tester) async {
    final pending = Completer<Object?>();
    final calls = await pumpNavigation(tester, delayedInitial: pending.future);
    expect(find.text('홈'), findsOneWidget);
    expect(calls, ['takeInitialNotification']);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    pending.complete(initial);
    await tester.pumpAndSettle();
    expect(calls, ['takeInitialNotification']);
    expect(tester.takeException(), isNull);
  }, variant: android);
}
