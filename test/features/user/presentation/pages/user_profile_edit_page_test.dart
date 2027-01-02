import 'dart:async';

import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/theme/app_theme.dart';
import 'package:commonplant_frontend/features/image/data/gateways/image_selection_gateway.dart';
import 'package:commonplant_frontend/features/user/data/dtos/user_requests.dart';
import 'package:commonplant_frontend/features/user/data/repositories/user_repository.dart';
import 'package:commonplant_frontend/features/user/domain/entities/user_profile.dart';
import 'package:commonplant_frontend/features/user/presentation/pages/user_profile_edit_page.dart';
import 'package:commonplant_frontend/features/user/presentation/pages/user_profile_page.dart';
import 'package:commonplant_frontend/shared/widgets/common_circle_image_box.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../../helpers/form_retry.dart';
import '../../../../helpers/image_selection.dart';
import '../../../../helpers/test_viewport.dart';
import '../../../../helpers/text_layout.dart';
import '../../../../helpers/user_data_session.dart';

void registerProfileReentryTests() {
  for (final (savedAgain, pickPhoto) in [
    (false, false),
    (true, false),
    (false, true),
  ]) {
    testWidgets(
      pickPhoto
          ? '프로필 재진입 후 선택한 사진과 이름은 이전 저장 응답 후에도 함께 제출할 수 있다'
          : '[427] 이전 프로필 저장 응답이 재진입 후 ${savedAgain ? "저장한 이름" : "입력 중인 이름"}을 되돌리지 않는다',
      (tester) async {
        final repository = _DelayedProfileRepository();
        final router = GoRouter(
          initialLocation: AppRoutePaths.userProfile,
          routes: [
            GoRoute(
              path: AppRoutePaths.home,
              builder: (_, _) => const Scaffold(body: Text('홈')),
            ),
            GoRoute(
              path: AppRoutePaths.userProfile,
              builder: (_, _) => const UserProfilePage(),
            ),
            GoRoute(
              path: AppRoutePaths.userProfileEdit,
              builder: (_, _) => const UserProfileEditPage(),
            ),
            GoRoute(
              path: AppRoutePaths.plantDetail,
              builder: (_, _) => const Scaffold(body: Text('알림 식물 상세')),
            ),
          ],
        );
        addTearDown(router.dispose);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authenticatedUserDataSession,
              useRemoteApiProvider.overrideWithValue(true),
              userRepositoryProvider.overrideWithValue(repository),
              imageSelectionGatewayProvider.overrideWithValue(
                FakeImageSelectionGateway(() async => testSelectedImage()),
              ),
            ],
            child: MaterialApp.router(
              theme: AppTheme.light,
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();
        final field = find.byType(TextField);
        Future<void> typeName(String name) async {
          await tester.tap(field);
          await tester.pumpAndSettle();
          await tester.enterText(field, name);
          await tester.pumpAndSettle();
          expect(tester.widget<TextField>(field).controller!.text, name);
          FocusManager.instance.primaryFocus?.unfocus();
          await tester.pumpAndSettle();
        }

        final submit = find.widgetWithText(FilledButton, '수정 완료');
        unawaited(router.push<void>(AppRoutePaths.userProfileEdit));
        await tester.pumpAndSettle();
        await typeName('초록');
        await tester.tap(submit);
        await tester.pump();
        expect(repository.names, ['초록']);

        unawaited(router.push<void>(AppRoutePaths.plantDetailLocation('42')));
        await tester.pumpAndSettle();
        // 알림에서 연 식물을 삭제하면 홈으로 이동하면서 원래 프로필 폼이 닫힌다.
        router.go(AppRoutePaths.home);
        await tester.pumpAndSettle();
        expect(
          find.byType(UserProfileEditPage, skipOffstage: false),
          findsNothing,
        );
        if (savedAgain) {
          repository.current = repository.current.copyWith(name: '초록');
        }
        unawaited(router.push<void>(AppRoutePaths.userProfile));
        await tester.pumpAndSettle();
        unawaited(router.push<void>(AppRoutePaths.userProfileEdit));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump();
        await typeName('두번째');
        expect(tester.widget<TextField>(field).controller!.text, '두번째');
        if (pickPhoto) {
          await tester.tap(find.byType(CommonCircleImageBox));
          await tester.pump();
          expect(find.text('선택 취소'), findsOneWidget);
        }
        if (savedAgain) {
          await tester.tap(submit);
          await tester.pumpAndSettle();
          expect(repository.names, ['초록', '두번째']);
          expect(find.text('두번째'), findsOneWidget);
        }
        // 서버에는 마지막으로 처리한 이름이 남고 첫 응답만 늦게 도착한다.
        repository.current = repository.current.copyWith(
          name: savedAgain ? '두번째' : '초록',
        );
        repository.firstResponse.complete(
          repository.current.copyWith(name: '초록'),
        );
        await tester.pumpAndSettle();
        if (savedAgain) {
          expect(find.text('두번째'), findsOneWidget);
        } else {
          expect(tester.widget<TextField>(field).controller!.text, '두번째');
          if (pickPhoto) {
            expect(find.text('선택 취소'), findsOneWidget);
          } else {
            // 늦게 저장된 이름이 이제 변경 여부를 판단하는 기준이다.
            await typeName('초록');
            expect(tester.widget<TextField>(field).controller!.text, '초록');
            expect(tester.widget<FilledButton>(submit).onPressed, isNull);
            await typeName('두번째');
          }
          await tester.tap(submit);
          await tester.pumpAndSettle();
          expect(repository.names, ['초록', '두번째']);
          expect(find.text('두번째'), findsOneWidget);
          expect(repository.images.first, isNull);
          if (pickPhoto) {
            expect(
              await repository.images.last!
                  .finalize()
                  .expand((b) => b)
                  .toList(),
              testSelectedImage().bytes,
            );
          } else {
            expect(repository.images.last, isNull);
          }
        }
      },
    );
  }
}

void main() {
  registerProfileReentryTests();

  for (final (viewport, scale, error, message) in [
    for (final size in [
      TestViewports.reference,
      TestViewports.compactWidth,
      TestViewports.shortHeight,
    ])
      (size, 1.0, StateError('첫 요청 실패'), '회원 정보를 수정하지 못했어요'),
    (
      TestViewports.reference,
      1.3,
      const ApiException(
        message: 'Service Unavailable',
        statusCode: 503,
        kind: ApiFailureKind.server,
      ),
      '서버에 문제가 발생했어요. 잠시 후 다시 시도해 주세요.',
    ),
    (
      TestViewports.compactWidth,
      1.3,
      const ApiException(message: 'offline', kind: ApiFailureKind.network),
      '네트워크 연결을 확인한 뒤 다시 시도해 주세요.',
    ),
  ]) {
    testWidgets('회원정보 수정 중 재탭을 막고 실패 안내 중 새 이름으로 재시도한다 ($viewport, $scale)', (
      tester,
    ) async {
      await configureTextLayout(tester, viewport: viewport, scale: scale);
      final repository = _RetryUserRepository();
      final router = GoRouter(
        initialLocation: AppRoutePaths.userProfileEdit,
        routes: [
          GoRoute(
            path: AppRoutePaths.userProfileEdit,
            builder: (context, state) => const UserProfileEditPage(),
          ),
          GoRoute(
            path: AppRoutePaths.userProfile,
            builder: (context, state) => const Scaffold(body: Text('프로필 도착')),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authenticatedUserDataSession,
            useRemoteApiProvider.overrideWithValue(true),
            userRepositoryProvider.overrideWithValue(repository),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), '첫 제출');
      await tester.pump();
      final button = find.widgetWithText(FilledButton, '수정 완료');
      final repeatSubmit = tester.widget<FilledButton>(button).onPressed!;
      await tester.tap(button);
      await tester.pump();
      await tester.enterText(find.byType(TextField), '다음 제출');
      await tester.pump();
      repeatSubmit();
      await tester.pump();

      expect(repository.names, ['첫 제출']);
      expect(tester.widget<FilledButton>(button).onPressed, isNull);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('다음 제출'), findsOneWidget);
      expect(find.text('프로필 도착'), findsNothing);

      repository.firstResponse.completeError(error);
      await tester.pumpAndSettle();
      expect(find.text(message), findsOneWidget);
      expect(find.text('다음 제출'), findsOneWidget);
      expect(tester.widget<FilledButton>(button).onPressed, isNotNull);

      await tapRetryDuringSnackBar(tester, button);

      expect(repository.names, ['첫 제출', '다음 제출']);
      expect(find.text('프로필 도착'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.byType(UserProfileEditPage), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('회원정보 저장 성공 시 알림 상세를 유지하고 복귀하면 프로필로 한 번 돌아간다', (tester) async {
    configureTestViewport(tester, TestViewports.reference);
    final repository = _RetryUserRepository();
    final router = GoRouter(
      initialLocation: AppRoutePaths.userProfile,
      routes: [
        GoRoute(
          path: AppRoutePaths.userProfile,
          builder: (_, _) => const Scaffold(body: Text('프로필 도착')),
        ),
        GoRoute(
          path: AppRoutePaths.userProfileEdit,
          builder: (_, _) => const UserProfileEditPage(),
        ),
        GoRoute(
          path: AppRoutePaths.plantDetail,
          builder: (_, _) => const Scaffold(body: Text('알림 식물 상세')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          userRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    unawaited(router.push<void>(AppRoutePaths.userProfileEdit));
    await tester.pumpAndSettle();
    var returns = 0;
    router.routerDelegate.addListener(() {
      if (router.state.uri.path == AppRoutePaths.userProfile) returns++;
    });
    await tester.enterText(find.byType(TextField), '초록');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '수정 완료'));
    await tester.pump();
    expect(repository.names, ['초록']);

    unawaited(router.push<void>(AppRoutePaths.plantDetailLocation('42')));
    await tester.pumpAndSettle();
    expect(find.text('알림 식물 상세'), findsOneWidget);
    repository.firstResponse.complete(
      _RetryUserRepository._user.copyWith(name: '초록'),
    );
    await tester.pumpAndSettle();
    expect(find.text('알림 식물 상세'), findsOneWidget);
    expect(returns, 0);

    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('프로필 도착'), findsOneWidget);
    expect(find.byType(UserProfileEditPage), findsNothing);
    expect(returns, 1);
    expect(router.canPop(), isFalse);
    expect(repository.names, ['초록']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('회원정보 저장 중 뒤로가기를 막고 실패 후에는 다시 나갈 수 있다', (tester) async {
    configureTestViewport(tester, TestViewports.reference);
    final repository = _RetryUserRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          userRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(
          home: const Scaffold(body: Text('이전 화면')),
          initialRoute: AppRoutePaths.userProfileEdit,
          routes: {
            AppRoutePaths.userProfileEdit: (_) => const UserProfileEditPage(),
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    final back = find.byIcon(Icons.arrow_back_ios_new);
    final backPosition = tester.getCenter(back);
    await tester.enterText(find.byType(TextField), '초록');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '수정 완료'));
    await tester.pump();
    expect(repository.names, ['초록']);
    expect(back, findsNothing);
    await tester.tapAt(backPosition);
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(UserProfileEditPage), findsOneWidget);
    expect(repository.names, ['초록']);

    repository.firstResponse.completeError(StateError('저장 실패'));
    await tester.pumpAndSettle();
    expect(find.text('초록'), findsOneWidget);
    expect(find.text('회원 정보를 수정하지 못했어요'), findsOneWidget);
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(find.text('이전 화면'), findsOneWidget);
    expect(repository.names, ['초록']);
  });
}

class _RetryUserRepository extends Fake implements UserRepository {
  static const _user = UserProfile(id: 'user-250', name: '초록집사');
  final firstResponse = Completer<UserProfile>();
  final names = <String?>[];

  @override
  Future<UserProfile> fetchMe() async => _user;

  @override
  Future<UserProfile> updateMe(
    UpdateUserRequest request, {
    MultipartFile? image,
  }) async {
    names.add(request.name);
    if (names.length == 1) return firstResponse.future;
    return _user.copyWith(name: request.name);
  }
}

class _DelayedProfileRepository extends _RetryUserRepository {
  UserProfile current = _RetryUserRepository._user;
  final images = <MultipartFile?>[];

  @override
  Future<UserProfile> updateMe(
    UpdateUserRequest request, {
    MultipartFile? image,
  }) {
    images.add(image);
    return super.updateMe(request, image: image);
  }

  @override
  Future<UserProfile> fetchMe() async => current;
}
