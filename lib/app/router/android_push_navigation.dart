import 'dart:async';

import 'package:commonplant_frontend/app/router/app_router.dart';
import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/login/presentation/providers/auth_session_controller.dart';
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
  final delegate = router.routerDelegate;
  final binding = WidgetsBinding.instance;
  final useRemoteApi = ref.watch(useRemoteApiProvider);
  String? pendingLocation;
  var scheduled = false;
  var acceptInitialNotification = true;

  // 세션 복원 중에는 Navigator가 없고, 로그인 화면 위에 push하면
  // 인증 redirect가 목적지를 잃는다. 이동할 수 있는 화면이 준비될 때까지 보관한다.
  void scheduleNavigation() {
    if (pendingLocation == null || scheduled) return;
    scheduled = true;
    binding.addPostFrameCallback((_) {
      scheduled = false;
      final location = pendingLocation;
      if (!ref.mounted || location == null) return;

      final routes = delegate.currentConfiguration;
      if (routes.isEmpty || delegate.navigatorKey.currentState == null) return;
      final current = routes.last.matchedLocation;
      if (current == AppRoutePaths.onboarding) return;
      if (useRemoteApi) {
        final session = ref.read(authSessionControllerProvider).asData?.value;
        if (session?.isAuthenticated != true ||
            current == AppRoutePaths.login ||
            current == AppRoutePaths.profileSetup ||
            current == AppRoutePaths.terms) {
          return;
        }
      }

      pendingLocation = null;
      unawaited(router.push<void>(location));
    });
    binding.ensureVisualUpdate();
  }

  void openNotification(Object? data) {
    final location = wateringNotificationLocation(data);
    if (!ref.mounted || location == null) return;
    acceptInitialNotification = false;
    pendingLocation = location;
    scheduleNavigation();
  }

  delegate.addListener(scheduleNavigation);
  ref.onDispose(() => delegate.removeListener(scheduleNavigation));
  if (useRemoteApi) {
    ref.listen(userDataSessionProvider, (previous, next) {
      // 첫 로그인까지는 보류하고, 활성 계정이 끝나거나 바뀌면 폐기한다.
      if (previous?.isActive != true) return;
      pendingLocation = null;
      acceptInitialNotification = false;
    });
  }

  _channel.setMethodCallHandler((call) async {
    if (call.method == 'notificationOpened') openNotification(call.arguments);
  });
  ref.onDispose(() => _channel.setMethodCallHandler(null));
  unawaited(
    _startListening(ref, (notification) {
      if (acceptInitialNotification) openNotification(notification);
    }),
  );
});

Future<void> _startListening(
  Ref ref,
  void Function(Object?) openNotification,
) async {
  try {
    final initial = await _channel.invokeMethod<Object>(
      'takeInitialNotification',
    );
    if (!ref.mounted) return;
    openNotification(initial);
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
