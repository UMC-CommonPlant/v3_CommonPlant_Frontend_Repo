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

  testWidgets(
    '초기 알림과 앱 실행 중 알림 탭을 상세 화면으로 연결한다',
    (tester) async {
      const channel = MethodChannel('com.plant.common/android_push');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'takeInitialNotification');
        return {'type': 'watering_reminder', 'plantId': '42'};
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => const Text('홈')),
          GoRoute(
            path: '/plants/:plantId',
            builder: (_, state) =>
                Text('식물 ${state.pathParameters['plantId']}'),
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
      expect(find.text('식물 42'), findsOneWidget);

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
    },
    variant: const TargetPlatformVariant({TargetPlatform.android}),
  );
}
