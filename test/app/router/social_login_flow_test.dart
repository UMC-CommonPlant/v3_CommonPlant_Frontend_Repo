import 'dart:async';
import 'dart:convert';

import 'package:commonplant_frontend/app/common_plant_app.dart';
import 'package:commonplant_frontend/app/router/app_router.dart';
import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/api_client.dart';
import 'package:commonplant_frontend/core/network/auth_token_store.dart';
import 'package:commonplant_frontend/features/home/presentation/home_screen.dart';
import 'package:commonplant_frontend/features/image/data/gateways/image_selection_gateway.dart';
import 'package:commonplant_frontend/features/login/data/dtos/auth_result.dart';
import 'package:commonplant_frontend/features/login/data/gateways/social_auth_credential_gateway.dart';
import 'package:commonplant_frontend/features/login/domain/models/social_auth.dart';
import 'package:commonplant_frontend/features/login/presentation/providers/auth_session_controller.dart';
import 'package:commonplant_frontend/features/login/presentation/providers/login_controller.dart';
import 'package:commonplant_frontend/features/onboarding/presentation/providers/onboarding_controller.dart';
import 'package:commonplant_frontend/features/plant/presentation/pages/plant_detail_page.dart';
import 'package:commonplant_frontend/features/user/presentation/providers/user_account_controller.dart';
import 'package:commonplant_frontend/shared/widgets/common_button.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/image_selection.dart';
import '../../helpers/test_app.dart';

void main() {
  for (final switchAccount in [false, true]) {
    testWidgets(
      '늦은 시작 알림이 ${switchAccount ? '새 계정의 홈' : '최근에 누른 알림'}을 덮어쓰지 않는다',
      (tester) async {
        const channel = MethodChannel('com.plant.common/android_push');
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        final initial = Completer<Object?>();
        messenger.setMockMethodCallHandler(channel, (call) async {
          return call.method == 'takeInitialNotification'
              ? initial.future
              : null;
        });
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
        final store = _TokenStore()
          ..accessToken = 'access-a'
          ..refreshToken = 'refresh-a';
        final container = _container(store, _AuthAdapter()..registered = true);
        addTearDown(container.dispose);
        await _pumpApp(tester, container);
        expect(find.byType(HomeScreen), findsOneWidget);

        if (switchAccount) {
          container
              .read(authSessionControllerProvider.notifier)
              .applyAuthResult(
                const AuthenticatedResult(
                  accessToken: 'access-b',
                  refreshToken: 'refresh-b',
                ),
              );
        } else {
          await messenger.handlePlatformMessage(
            channel.name,
            channel.codec.encodeMethodCall(
              const MethodCall('notificationOpened', {
                'type': 'watering_reminder',
                'plantId': '20',
              }),
            ),
            null,
          );
        }
        await tester.pumpAndSettle();
        initial.complete({'type': 'watering_reminder', 'plantId': '19'});
        await tester.pumpAndSettle();
        final page = find.byType(PlantDetailPage);
        if (!switchAccount) {
          expect(tester.widget<PlantDetailPage>(page).plantId, '20');
          expect(await tester.binding.handlePopRoute(), isTrue);
          await tester.pumpAndSettle();
        }
        expect(page, findsNothing);
        expect(find.byType(HomeScreen), findsOneWidget);
      },
      variant: const TargetPlatformVariant({TargetPlatform.android}),
    );
  }

  testWidgets('앱 재실행 시 저장소 읽기가 실패해도 다시 로그인할 수 있다', (tester) async {
    final store = _RestoringTokenStore(failRead: true)
      ..accessToken = 'old-access'
      ..refreshToken = 'old-refresh';
    final server = _AuthAdapter()..registered = true;
    final container = _container(store, server);
    addTearDown(container.dispose);
    await _pumpApp(tester, container, settle: false);
    await tester.pump();
    expect(find.byType(HomeScreen), findsNothing);
    store.ready.complete();
    await tester.pumpAndSettle();
    expect(store.accessToken, isNull);
    expect(store.refreshToken, isNull);
    expect(find.byType(HomeScreen), findsNothing);

    await _tapText(tester, '카카오로 로그인');
    expect(server.logins, hasLength(1));
    expect(store.accessToken, 'existing-access');
    expect(store.refreshToken, 'existing-refresh');
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  for (final (description, hasSession, initial) in [
    ('저장된 세션을 복원하는 중', true, true),
    ('로그인이 필요한 세션을 확인하는 중', false, true),
    ('로그인 화면에서 대기 중', false, false),
  ]) {
    testWidgets(
      '$description 받은 물주기 알림은 인증 후 상세를 한 번 열고 홈으로 돌아간다',
      (tester) async {
        const channel = MethodChannel('com.plant.common/android_push');
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        const message = {
          'type': 'watering_reminder',
          'plantId': '19',
          'placeCode': 'A+B',
        };
        messenger.setMockMethodCallHandler(channel, (call) async {
          if (call.method != 'takeInitialNotification') return null;
          return initial ? message : null;
        });
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

        final store = _RestoringTokenStore();
        final server = _AuthAdapter()..registered = true;
        final container = _container(store, server);
        addTearDown(container.dispose);
        await _pumpApp(tester, container, settle: false);
        await tester.pump();
        await tester.pump();
        expect(find.byType(PlantDetailPage), findsNothing);

        if (hasSession) {
          store.accessToken = 'saved-access';
          store.refreshToken = 'saved-refresh';
        }
        store.ready.complete();
        await tester.pumpAndSettle();
        if (!initial) {
          await messenger.handlePlatformMessage(
            channel.name,
            channel.codec.encodeMethodCall(
              const MethodCall('notificationOpened', message),
            ),
            null,
          );
          await tester.pumpAndSettle();
        }
        if (!hasSession) {
          expect(find.byType(PlantDetailPage), findsNothing);
          await tester.tap(find.text('카카오로 로그인'));
          await tester.pumpAndSettle();
        }

        final detail = tester.widget<PlantDetailPage>(
          find.byType(PlantDetailPage),
        );
        expect(detail.plantId, '19');
        expect(detail.placeId, 'A+B');
        expect(await tester.binding.handlePopRoute(), isTrue);
        await tester.pumpAndSettle();
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.byType(PlantDetailPage), findsNothing);
      },
      variant: const TargetPlatformVariant({TargetPlatform.android}),
    );
  }

  for (final provider in [
    SocialAuthProvider.kakao,
    SocialAuthProvider.google,
  ]) {
    final label = provider == SocialAuthProvider.kakao ? '카카오로 로그인' : '구글로 로그인';
    testWidgets('$provider 신규 → 가입 완료 → 재로그인 → 새 앱 세션 복원', (tester) async {
      final store = _TokenStore();
      final server = _AuthAdapter();
      final container = _container(store, server);
      addTearDown(container.dispose);
      await _pumpApp(tester, container);

      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(
        container
            .read(appRouterProvider)
            .routeInformationProvider
            .value
            .uri
            .path,
        AppRoutePaths.profileSetup,
      );
      expect(find.text('닉네임을 입력해 주세요'), findsOneWidget);
      expect(
        container.read(authSessionControllerProvider).requireValue.signupToken,
        'signup-token',
      );
      expect(store.saveCalls, 0);
      expect(store.accessToken, isNull);
      expect(store.refreshToken, isNull);
      expect(server.logins.single, {
        'provider': provider.apiValue,
        'token': '${provider.name}-sdk-token',
      });

      await _fillProfile(tester, '초록');
      await _tapText(tester, '완료');
      expect(server.registration, {
        'signupToken': 'signup-token',
        'name': '초록',
      });
      expect(store.saveCalls, 1);
      expect(store.accessToken, 'registered-access');
      expect(store.refreshToken, 'registered-refresh');
      expect(
        container
            .read(authSessionControllerProvider)
            .requireValue
            .isAuthenticated,
        isTrue,
      );
      expect(
        container
            .read(appRouterProvider)
            .routeInformationProvider
            .value
            .uri
            .path,
        AppRoutePaths.home,
      );
      expect(find.byType(HomeScreen), findsOneWidget);

      await container
          .read(authSessionControllerProvider.notifier)
          .clearSession();
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(server.logins.length, 2);
      expect(store.saveCalls, 2);
      expect(store.accessToken, 'existing-access');
      expect(store.refreshToken, 'existing-refresh');
      expect(
        container
            .read(appRouterProvider)
            .routeInformationProvider
            .value
            .uri
            .path,
        AppRoutePaths.home,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      final restarted = _container(store, server);
      addTearDown(restarted.dispose);
      await _pumpApp(tester, restarted);
      expect(
        restarted
            .read(authSessionControllerProvider)
            .requireValue
            .isAuthenticated,
        isTrue,
      );
      expect(
        restarted
            .read(appRouterProvider)
            .routeInformationProvider
            .value
            .uri
            .path,
        AppRoutePaths.home,
      );
      expect(server.logins.length, 2);
    });

    for (final failure in [
      'cancel',
      'sdk',
      'backend',
      'missing-signup',
      'invalid-token',
      'not-json',
    ]) {
      testWidgets('$provider $failure 실패 후 버튼·세션 복구와 재시도', (tester) async {
        final store = _TokenStore();
        final server = _AuthAdapter()..failure = failure;
        final barrier = Completer<String?>();
        var sdkCalls = 0;
        Future<String?> load() async {
          sdkCalls++;
          if (sdkCalls == 1) return barrier.future;
          return '${provider.name}-sdk-token';
        }

        final container = _container(store, server, tokenLoader: load);
        addTearDown(container.dispose);
        await _pumpApp(tester, container);
        final firstCallback = tester
            .widget<InkWell>(
              find.descendant(
                of: find.byKey(
                  ValueKey(
                    provider == SocialAuthProvider.kakao
                        ? 'loginKakaoButton'
                        : 'loginGoogleButton',
                  ),
                ),
                matching: find.byType(InkWell),
              ),
            )
            .onTap!;
        firstCallback();
        firstCallback();
        await tester.pump();
        expect(sdkCalls, 1);
        expect(container.read(loginControllerProvider).isSubmitting, isTrue);
        for (final button in ['loginKakaoButton', 'loginGoogleButton']) {
          expect(
            tester
                .widget<InkWell>(
                  find.descendant(
                    of: find.byKey(ValueKey(button)),
                    matching: find.byType(InkWell),
                  ),
                )
                .onTap,
            isNull,
          );
        }
        if (failure == 'cancel') {
          barrier.completeError(const SocialAuthCanceledException());
        } else if (failure == 'sdk') {
          barrier.completeError(StateError('private-sdk-details'));
        } else {
          barrier.complete('${provider.name}-sdk-token');
        }
        await tester.pumpAndSettle();
        expect(container.read(loginControllerProvider).isSubmitting, isFalse);
        expect(
          container
              .read(authSessionControllerProvider)
              .requireValue
              .isUnauthenticated,
          isTrue,
        );
        expect(store.saveCalls, 0);
        expect(store.accessToken, isNull);
        expect(store.refreshToken, isNull);
        expect(
          container
              .read(appRouterProvider)
              .routeInformationProvider
              .value
              .uri
              .path,
          AppRoutePaths.login,
        );
        expect(
          find.text(
            failure == 'backend'
                ? '서버에 문제가 발생했어요. 잠시 후 다시 시도해 주세요.'
                : socialLoginFailureMessage,
          ),
          failure == 'cancel' ? findsNothing : findsOneWidget,
        );
        expect(find.textContaining('private-'), findsNothing);
        expect(
          server.logins.length,
          ['cancel', 'sdk'].contains(failure) ? 0 : 1,
        );

        server.failure = null;
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(sdkCalls, 2);
        expect(
          container
              .read(authSessionControllerProvider)
              .requireValue
              .isSignupRequired,
          isTrue,
        );
        expect(find.text('닉네임을 입력해 주세요'), findsOneWidget);
      });
    }
  }

  for (final rejectsNickname in [true, false]) {
    testWidgets(
      rejectsNickname
          ? '가입 중 닉네임이 거절되면 프로필에 초안과 동의를 보존한다'
          : '가입 서버 장애는 프로필에서 안내하고 다시 제출할 수 있다',
      (tester) async {
        const nicknameError = '이 닉네임은 사용할 수 없어요.';
        final initialName = rejectsNickname ? '새싹' : '초록';
        final store = _TokenStore();
        final server = _AuthAdapter()
          ..registrationFailure = ResponseBody.fromString(
            jsonEncode(
              rejectsNickname
                  ? {
                      'errors': [
                        {'field': 'name', 'reason': nicknameError},
                      ],
                    }
                  : {'message': 'Unavailable'},
            ),
            rejectsNickname ? 400 : 503,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        await _openSignup(tester, server, store);
        await _fillProfile(tester, initialName, withImage: true);
        await _tapText(tester, '완료');

        expect(store.saveCalls, 0);
        expect(server.registration, {
          'signupToken': 'signup-token',
          'name': initialName,
        });
        expect(server.registrations, hasLength(1));
        expect(find.text(initialName), findsOneWidget);
        expect(find.bySemanticsLabel('사진 교체'), findsOneWidget);
        expect(find.bySemanticsLabel('개인정보 이용약관 동의됨'), findsOneWidget);
        expect(find.byType(SnackBar), findsNothing);
        server.registrationFailure = null;
        if (rejectsNickname) {
          expect(find.text(nicknameError).hitTestable(), findsOneWidget);
          final nickname = find.byType(TextField);
          await tester.ensureVisible(nickname);
          await tester.tap(nickname);
          await tester.pumpAndSettle();
          await tester.enterText(nickname, '초록');
          expect(tester.widget<TextField>(nickname).controller!.text, '초록');
          await tester.tapAt(const Offset(24, 24));
          await tester.pumpAndSettle();
          expect(find.text(nicknameError), findsNothing);
          await tester.ensureVisible(find.text('완료'));
          await tester.tap(find.text('완료'));
        } else {
          expect(find.text('서버에 문제가 발생했어요. 잠시 후 다시 시도해 주세요.'), findsOneWidget);
          await tester.tap(find.text('다시 시도'));
        }
        await tester.pumpAndSettle();

        expect(server.registrations, hasLength(2));
        expect(server.registrationImages, [true, true]);
        expect(server.registration, {
          'signupToken': 'signup-token',
          'name': '초록',
        });
        expect(store.saveCalls, 1);
        expect(find.byType(HomeScreen), findsOneWidget);
      },
    );
  }

  for (final (code, action) in [
    ('A011', '로그인하러 가기'),
    ('A004', '다시 시작하기'),
    ('A003', '계정 다시 선택하기'),
    ('A013', '계정 다시 선택하기'),
  ]) {
    testWidgets('가입 응답 유실 후 $code이면 이전 가입 인증을 폐기하고 계정을 다시 선택한다', (
      tester,
    ) async {
      final store = _TokenStore();
      final server = _AuthAdapter()
        ..registrationFailure = _registrationError(500);
      final container = await _openSignup(tester, server, store);
      await _fillProfile(tester, '초록', withImage: true);
      await _tapText(tester, '완료');
      expect(server.registrations, hasLength(1));

      final registered = code == 'A011';
      server
        ..registered = registered
        ..registrationFailure = _registrationError(
          registered ? 409 : 401,
          code,
        );
      await _tapText(tester, '다시 시도');
      const original = {'signupToken': 'signup-token', 'name': '초록'};
      expect(server.registrations, [original, original]);
      expect(server.registrationImages, [true, true]);
      expect(find.text('다시 시도'), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      expect(store.saveCalls, 0);
      // 인증을 새로 받아야 하는 안내는 뒤로가기로 닫고 재제출할 수 없다.
      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pumpAndSettle();
      if (code == 'A004') {
        expect(find.text('가입 인증 시간이 지났어요.'), findsOneWidget);
        expect(find.text('회원가입을 처음부터 다시 시작해 주세요.'), findsOneWidget);
      }
      await _tapText(tester, action);
      final session = container
          .read(authSessionControllerProvider)
          .requireValue;
      expect(session.isUnauthenticated, isTrue);
      expect(session.signupToken, isNull);
      expect(server.logins, hasLength(1));
      expect(find.text('카카오로 로그인'), findsOneWidget);

      server
        ..registrationFailure = null
        ..signupToken = 'new-signup-token';
      await _tapText(tester, '카카오로 로그인');
      expect(server.logins, hasLength(2));
      expect(server.registrations, hasLength(2));
      if (!registered) {
        expect(find.text('초록'), findsNothing);
        expect(find.bySemanticsLabel('사진 선택'), findsOneWidget);
        expect(find.bySemanticsLabel('개인정보 이용약관 동의 필요'), findsOneWidget);
        expect(store.saveCalls, 0);
        await _fillProfile(tester, '새싹');
        await _tapText(tester, '완료');
        expect(server.registrations, hasLength(3));
        expect(server.registration, {
          'signupToken': 'new-signup-token',
          'name': '새싹',
        });
        expect(server.registrationImages.last, isFalse);
      }
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(store.saveCalls, 1);
      expect(
        store.accessToken,
        registered ? 'existing-access' : 'registered-access',
      );
    });
  }

  testWidgets(
    '약관에서 돌아오면 프로필이 유지되고 작성 중인 가입만 중단 여부를 확인한다',
    (tester) async {
      final server = _AuthAdapter();
      await _openSignup(tester, server, _TokenStore());
      await tester.enterText(find.byType(TextField), '초록');
      await _tapText(tester, '보기');
      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pumpAndSettle();
      expect(find.text('초록'), findsOneWidget);
      expect(find.text('가입 중단'), findsNothing);

      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pumpAndSettle();
      await _tapText(tester, '계속 작성하기');
      expect(find.text('초록'), findsOneWidget);
      await tester.tap(find.byTooltip('뒤로가기'));
      await tester.pumpAndSettle();
      await _tapText(tester, '가입 중단');
      expect(find.text('카카오로 로그인'), findsOneWidget);

      await _tapText(tester, '구글로 로그인');
      expect(find.text('초록'), findsNothing);
      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pumpAndSettle();
      expect(find.text('가입 중단'), findsNothing);
      expect(find.text('구글로 로그인'), findsOneWidget);
      expect(server.registrations, isEmpty);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets('제출 중 뒤로가기는 막고 서버 장애 후 로그인 복귀는 중단을 확인한다', (tester) async {
    final response = Completer<ResponseBody>();
    final server = _AuthAdapter()..registrationFailure = response.future;
    await _openSignup(tester, server, _TokenStore());
    await _fillProfile(tester, '초록');
    await tester.tap(find.text('완료'));
    await tester.pump();
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.tap(find.byTooltip('뒤로가기'));
    await tester.pump();
    expect(find.text('가입 중단'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    response.complete(_registrationError(500));
    await tester.pumpAndSettle();
    await _tapText(tester, '로그인으로 돌아가기');
    await _tapText(tester, '가입 중단');
    expect(find.text('카카오로 로그인'), findsOneWidget);
    expect(server.registrations, hasLength(1));
  });

  testWidgets('회원탈퇴의 자동 시도 3회 후 계정 단계만 수동으로 재시도한다', (tester) async {
    final store = _TokenStore()
      ..accessToken = 'active-access'
      ..refreshToken = 'active-refresh';
    final deletionResponses = List.generate(
      4,
      (_) => Completer<ResponseBody>(),
    );
    final server = _AuthAdapter()
      ..accountDeletionResponse = (attempt) =>
          deletionResponses[attempt - 1].future;

    void failAttempt(int attempt) {
      deletionResponses[attempt - 1].complete(
        ResponseBody.fromString(
          '{}',
          503,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        ),
      );
    }

    final delays = <Duration>[];
    final ready = <Completer<void>>[];

    Future<void> waitForStep(bool Function() reached) async {
      // 실기기의 프레임 하나로 계정 확인 GET과 다음 DELETE가 끝나지는 않는다.
      final deadline = tester.binding.clock.fromNowBy(
        const Duration(seconds: 5),
      );
      while (!reached() && tester.binding.clock.now().isBefore(deadline)) {
        await tester.pump(const Duration(milliseconds: 10));
      }
      expect(
        reached(),
        isTrue,
        reason: '탈퇴 요청 ${server.withdrawalRequests}, 재시도 대기 $delays',
      );
    }

    final container = _container(
      store,
      server,
      waitForRetry: (delay) {
        delays.add(delay);
        final gate = Completer<void>();
        ready.add(gate);
        return gate.future;
      },
    );
    addTearDown(container.dispose);
    await _pumpApp(tester, container);
    final router = container.read(appRouterProvider);
    router.go(AppRoutePaths.userSettings);
    await tester.pumpAndSettle();
    await tester.tap(find.text('회원탈퇴'));
    await tester.pumpAndSettle();

    final deleteButton = find.widgetWithText(CommonButton, '계정 삭제하기');
    await tester.ensureVisible(deleteButton);
    await tester.pumpAndSettle();
    expect(tester.widget<CommonButton>(deleteButton).onPressed, isNull);
    expect(server.withdrawalRequests, isEmpty);

    await tester.tap(find.text('유의사항을 모두 확인하였습니다.'));
    await tester.pump();
    expect(tester.widget<CommonButton>(deleteButton).onPressed, isNotNull);
    await tester.tap(deleteButton);
    await tester.pump();
    await waitForStep(() => server.accountDeletionCalls >= 1);

    expect(tester.widget<CommonButton>(deleteButton).isLoading, isTrue);
    expect(server.withdrawalRequests, ['leave', 'delete']);
    await tester.tap(deleteButton);
    await tester.pump();
    expect(server.accountDeletionCalls, 1);

    for (final (attempt, delay) in [
      (1, const Duration(milliseconds: 500)),
      (2, const Duration(seconds: 1)),
    ]) {
      failAttempt(attempt);
      await waitForStep(() => ready.length >= attempt);
      expect(server.withdrawalRequests, [
        'leave',
        'delete',
        if (attempt == 2) ...['get', 'delete'],
      ]);
      // 기기에서는 pump 사이에도 시간이 흐른다. 실제 지연 경계는 가상 시계로 별도 검증한다.
      expect(delays, hasLength(attempt));
      expect(delays.last, delay);
      expect(server.accountDeletionCalls, attempt);
      expect(tester.widget<CommonButton>(deleteButton).onPressed, isNull);

      ready.last.complete();
      await waitForStep(() => server.accountDeletionCalls >= attempt + 1);
      expect(server.accountDeletionCalls, attempt + 1);
    }

    failAttempt(3);
    await tester.pumpAndSettle();
    expect(delays, hasLength(2));
    expect(server.accountDeletionCalls, 3);
    expect(
      find.text('모든 장소에서 나갔어요. 계정 탈퇴 결과를 확인하지 못했어요. 다시 시도해 주세요.'),
      findsOneWidget,
    );
    expect(server.withdrawalRequests, [
      'leave',
      'delete',
      'get',
      'delete',
      'get',
      'delete',
    ]);
    expect(store.accessToken, 'active-access');
    final retryButton = find.widgetWithText(CommonButton, '다시 시도');
    await tester.ensureVisible(retryButton);
    await tester.pumpAndSettle();
    expect(tester.widget<CommonButton>(retryButton).onPressed, isNotNull);

    tester.semantics.tap(find.semantics.byLabel('다시 시도'));
    await tester.pump();
    await waitForStep(() => server.accountDeletionCalls >= 4);

    expect(tester.widget<CommonButton>(deleteButton).isLoading, isTrue);
    expect(server.withdrawalRequests, [
      'leave',
      'delete',
      'get',
      'delete',
      'get',
      'delete',
      'get',
      'delete',
    ]);
    expect(store.accessToken, 'active-access');
    deletionResponses[3].complete(
      ResponseBody.fromString('{"success":true,"result":null}', 200),
    );
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, AppRoutePaths.login);
    expect(store.accessToken, isNull);
    expect(store.refreshToken, isNull);
  });

  for (final succeeds in [true, false]) {
    testWidgets(
      'refresh-only 확인 중 로그인하지 않고 결과에 따라 보호 route를 처리한다 ($succeeds)',
      (tester) async {
        final response = Completer<ResponseBody>();
        final store = _TokenStore()..refreshToken = 'saved-refresh';
        final server = _AuthAdapter()..refreshResponse = response;
        final container = _container(store, server);
        addTearDown(container.dispose);
        await _pumpApp(tester, container, settle: false);
        await tester.pump(const Duration(milliseconds: 100));
        container.read(appRouterProvider).go(AppRoutePaths.userSettings);
        await tester.pump(const Duration(milliseconds: 100));

        expect(container.read(authSessionControllerProvider).isLoading, isTrue);
        expect(find.text('카카오로 로그인'), findsNothing);
        expect(find.bySemanticsLabel('로그인 확인 중'), findsOneWidget);
        expect(find.text('데이터를 불러오지 못했어요'), findsNothing);
        expect(find.text('사용자 정보를 불러오지 못했어요'), findsNothing);
        expect(find.text('로그아웃'), findsNothing);
        // 실기기에서는 pump와 동시에 실행되는 HTTP 콜백 밖에서 검증한다.
        expect(server.refreshRequests, [
          {'refreshToken': 'saved-refresh'},
        ]);
        expect(store.saveCalls, 0);
        response.complete(
          ResponseBody.fromString(
            jsonEncode(
              succeeds
                  ? {
                      'result': {'accessToken': 'refreshed-access'},
                    }
                  : {'code': 'A004', 'message': 'expired'},
            ),
            succeeds ? 200 : 401,
            headers: {
              Headers.contentTypeHeader: ['application/json'],
            },
          ),
        );
        await tester.pumpAndSettle();

        final uri = container
            .read(appRouterProvider)
            .routeInformationProvider
            .value
            .uri;
        expect(
          uri.path,
          succeeds ? AppRoutePaths.userSettings : AppRoutePaths.login,
        );
        expect(server.logins, isEmpty);
        expect(find.bySemanticsLabel('로그인 확인 중'), findsNothing);
        expect(store.accessToken, succeeds ? 'refreshed-access' : isNull);
        expect(store.refreshToken, succeeds ? 'saved-refresh' : isNull);
        if (!succeeds) {
          expect(uri.queryParameters['redirect'], AppRoutePaths.userSettings);
          expect(find.text('카카오로 로그인'), findsOneWidget);
        }
      },
    );
  }

  testWidgets('기존 사용자의 로그인 전 보호 route를 성공 후 보존한다', (tester) async {
    final container = _container(
      _TokenStore(),
      _AuthAdapter()..registered = true,
    );
    addTearDown(container.dispose);
    await _pumpApp(tester, container);
    container.read(appRouterProvider).go(AppRoutePaths.userSettings);
    await tester.pumpAndSettle();
    await tester.tap(find.text('카카오로 로그인'));
    await tester.pumpAndSettle();
    expect(
      container.read(appRouterProvider).routeInformationProvider.value.uri.path,
      AppRoutePaths.userSettings,
    );
  });
}

ResponseBody _registrationError(int status, [String? code]) =>
    ResponseBody.fromString(
      jsonEncode({'code': code}),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

Future<ProviderContainer> _openSignup(
  WidgetTester tester,
  _AuthAdapter server,
  _TokenStore store,
) async {
  final container = _container(
    store,
    server,
    imageGateway: FakeImageSelectionGateway(() async => testSelectedImage()),
  );
  addTearDown(container.dispose);
  await _pumpApp(tester, container);
  await _tapText(tester, '카카오로 로그인');
  return container;
}

Future<void> _tapText(WidgetTester tester, String text) async {
  final target = find.text(text);
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _fillProfile(
  WidgetTester tester,
  String name, {
  bool withImage = false,
}) async {
  await tester.enterText(find.byType(TextField), name);
  if (withImage) {
    await tester.tap(find.bySemanticsLabel('사진 선택'));
    await tester.pumpAndSettle();
  }
  await _tapText(tester, '만 14세 이상입니다.');
  await _tapText(tester, '보기');
  await _tapText(tester, '동의합니다');
  await _tapText(tester, '확인');
}

Future<void> _pumpApp(
  WidgetTester tester,
  ProviderContainer container, {
  bool settle = true,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(375, 812);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const CommonPlantApp(),
    ),
  );
  if (settle) await tester.pumpAndSettle();
}

ProviderContainer _container(
  _TokenStore store,
  _AuthAdapter server, {
  SocialAuthTokenLoader? tokenLoader,
  ImageSelectionGateway? imageGateway,
  Future<void> Function(Duration)? waitForRetry,
}) {
  final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'))
    ..httpClientAdapter = server;
  return ProviderContainer(
    overrides: [
      useRemoteApiProvider.overrideWithValue(true),
      dioProvider.overrideWithValue(dio),
      authTokenStoreProvider.overrideWithValue(store),
      if (waitForRetry != null)
        userAccountControllerProvider.overrideWith(
          () => UserAccountController(waitForRetry: waitForRetry),
        ),
      if (imageGateway != null)
        imageSelectionGatewayProvider.overrideWithValue(imageGateway),
      onboardingLocalStoreProvider.overrideWithValue(
        TestOnboardingLocalStore(completed: true),
      ),
      socialAuthSessionCleanupProvider.overrideWithValue(() async {}),
      socialAuthCredentialGatewayProvider.overrideWithValue(
        SdkSocialAuthCredentialGateway(
          kakaoNativeAppKey: 'test-key',
          googleServerClientId: 'test-client',
          googleIosClientId: '',
          targetPlatform: TargetPlatform.android,
          kakaoTokenLoader: tokenLoader ?? () async => 'kakao-sdk-token',
          googleTokenLoader: tokenLoader ?? () async => 'google-sdk-token',
        ),
      ),
    ],
  );
}

class _AuthAdapter implements HttpClientAdapter {
  bool registered = false;
  String? failure;
  final logins = <Object?>[];
  String signupToken = 'signup-token';
  final registrations = <Object?>[];
  final registrationImages = <bool>[];
  Object? get registration => registrations.last;
  FutureOr<ResponseBody>? registrationFailure;
  final refreshRequests = <Object?>[];
  int accountDeletionCalls = 0;
  final withdrawalRequests = <String>[];
  Future<ResponseBody> Function(int attempt)? accountDeletionResponse;
  Completer<ResponseBody>? refreshResponse;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    await requestStream?.drain<void>();
    if (options.path == '/place/leave' && options.method == 'DELETE') {
      withdrawalRequests.add('leave');
      return ResponseBody.fromString('{"success":true,"result":null}', 200);
    }
    if (options.path == '/users' && options.method == 'DELETE') {
      accountDeletionCalls++;
      withdrawalRequests.add('delete');
      return accountDeletionResponse!(accountDeletionCalls);
    }
    if (options.path == '/auth/refresh') {
      refreshRequests.add(options.data);
      return refreshResponse!.future;
    }
    Object? body;
    var status = 200;
    if (options.path == '/users' && withdrawalRequests.isNotEmpty) {
      withdrawalRequests.add('get');
      body = {
        'success': true,
        'result': {'id': 'active-user', 'name': '사용자'},
      };
    } else if (options.path == '/auth/login') {
      logins.add(options.data);
      body = {
        'result': registered
            ? {
                'isNewUser': false,
                'accessToken': 'existing-access',
                'refreshToken': 'existing-refresh',
              }
            : {
                'isNewUser': true,
                'signupToken': signupToken,
                'accessToken': 'must-not-save',
                'refreshToken': 'must-not-save',
              },
      };
      switch (failure) {
        case 'backend':
          status = 500;
          body = {'message': 'private-backend-details'};
        case 'missing-signup':
          body = {
            'result': {
              'isNewUser': true,
              'accessToken': 'must-not-save',
              'refreshToken': 'must-not-save',
            },
          };
        case 'invalid-token':
          body = {
            'result': {
              'isNewUser': false,
              'accessToken': 123,
              'refreshToken': 'refresh',
            },
          };
        case 'not-json':
          body = ['invalid'];
      }
    } else if (options.path == '/auth/register') {
      final data = options.data as FormData;
      final part = data.files
          .singleWhere((entry) => entry.key == 'register')
          .value;
      registrations.add(
        jsonDecode(
          utf8.decode(
            await part.clone().finalize().expand((bytes) => bytes).toList(),
          ),
        ),
      );
      registrationImages.add(data.files.any((file) => file.key == 'image'));
      if (registrationFailure case final failure?) return failure;
      registered = true;
      body = {
        'result': {
          'isNewUser': true,
          'accessToken': 'registered-access',
          'refreshToken': 'registered-refresh',
        },
      };
    } else {
      // 인증 외 Home 조회는 실패 UI로 종료하며 실제 네트워크를 사용하지 않는다.
      status = 503;
      body = {'message': 'Unavailable in auth test'};
    }
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _TokenStore implements AuthTokenStore {
  String? accessToken;
  String? refreshToken;
  int saveCalls = 0;

  @override
  Future<String?> readAccessToken() async => accessToken;
  @override
  Future<String?> readRefreshToken() async => refreshToken;
  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    saveCalls++;
    this.accessToken = accessToken;
    this.refreshToken = refreshToken;
  }

  @override
  Future<void> clear() async {
    accessToken = null;
    refreshToken = null;
  }
}

class _RestoringTokenStore extends _TokenStore {
  _RestoringTokenStore({this.failRead = false});

  final bool failRead;
  final ready = Completer<void>();

  @override
  Future<String?> readAccessToken() async {
    await ready.future;
    if (failRead) throw StateError('저장소 읽기 실패');
    return super.readAccessToken();
  }
}
