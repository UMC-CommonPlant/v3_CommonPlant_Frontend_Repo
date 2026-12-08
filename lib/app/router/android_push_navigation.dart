import 'dart:async';

import 'package:commonplant_frontend/app/router/app_router.dart';
import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const _channel = MethodChannel('com.plant.common/android_push');
const _testRegistrationEnabled = bool.fromEnvironment(
  'COMMONPLANT_ANDROID_PUSH_TEST',
);

final androidPushNavigationProvider = Provider.autoDispose<void>((ref) {
  // iOS 출시 재개 시 APNs 및 FlutterFire 연결을 검토합니다. 작업 기록 #358 참고.
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;

  final router = ref.watch(appRouterProvider);
  final binding = WidgetsBinding.instance;

  void openNotification(Object? data) {
    final location = wateringNotificationLocation(data);
    if (location == null) return;
    binding.addPostFrameCallback((_) {
      if (ref.mounted) unawaited(router.push<void>(location));
    });
    binding.ensureVisualUpdate();
  }

  _channel.setMethodCallHandler((call) async {
    if (call.method == 'notificationOpened') openNotification(call.arguments);
  });
  ref.onDispose(() => _channel.setMethodCallHandler(null));
  unawaited(_startListening(openNotification));
});

Future<void> _startListening(void Function(Object?) openNotification) async {
  try {
    openNotification(
      await _channel.invokeMethod<Object>('takeInitialNotification'),
    );
    if (kDebugMode && _testRegistrationEnabled) {
      final status = await _channel.invokeMethod<String>('registerTestDevice');
      debugPrint('CommonPlant Android push test registration: $status');
    }
  } on MissingPluginException {
    // Flutter 위젯 테스트에서는 Android 채널이 연결되지 않습니다.
  } on PlatformException catch (error) {
    debugPrint('CommonPlant Android push: ${error.code}');
  }
}

String? wateringNotificationLocation(Object? data) {
  if (data is! Map<Object?, Object?> || data['type'] != 'watering_reminder') {
    return null;
  }
  final plantId = data['plantId'];
  if (plantId is! String || !RegExp(r'^[1-9]\d*$').hasMatch(plantId)) {
    return null;
  }

  final rawPlaceCode = data['placeCode'];
  final placeCode = rawPlaceCode is String ? rawPlaceCode.trim() : '';
  return AppRoutePaths.plantDetailLocation(
    plantId,
    placeId: placeCode.isEmpty ? null : placeCode,
  );
}
