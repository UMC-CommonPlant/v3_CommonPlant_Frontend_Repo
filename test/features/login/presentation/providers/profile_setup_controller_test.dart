import 'dart:async';

import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/features/image/data/gateways/image_selection_gateway.dart';
import 'package:commonplant_frontend/features/login/data/dtos/auth_requests.dart';
import 'package:commonplant_frontend/features/login/data/dtos/auth_result.dart';
import 'package:commonplant_frontend/features/login/data/repositories/auth_repository.dart';
import 'package:commonplant_frontend/features/login/presentation/providers/auth_session_controller.dart';
import 'package:commonplant_frontend/features/login/presentation/providers/auth_session_state.dart';
import 'package:commonplant_frontend/features/login/presentation/providers/profile_setup_controller.dart';
import 'package:commonplant_frontend/features/login/presentation/providers/profile_setup_state.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/image_selection.dart';

void main() {
  test('추천 프로필에서 사용자가 바꾼 값이 있을 때만 작성 중으로 판정한다', () async {
    final container = _remoteSignupContainer(_FakeAuthRepository());
    addTearDown(container.dispose);
    await container.read(authSessionControllerProvider.future);
    container.listen(profileSetupControllerProvider, (_, _) {});
    final controller = container.read(profileSetupControllerProvider.notifier);
    bool hasEdits() => container.read(profileSetupControllerProvider).hasEdits;

    expect(hasEdits(), isFalse);
    controller.updateNickname('새 이름');
    expect(hasEdits(), isTrue);
    controller.updateNickname('초록');
    expect(hasEdits(), isFalse);
    controller.toggleAgeConfirmed();
    expect(hasEdits(), isTrue);
    controller.toggleAgeConfirmed();
    controller.setPrivacyTermsAccepted(true);
    expect(hasEdits(), isTrue);
    controller.setPrivacyTermsAccepted(false);
    expect(hasEdits(), isFalse);
    await controller.selectImage();
    expect(hasEdits(), isTrue);
    controller.clearSelectedImage();
    expect(hasEdits(), isTrue);
  });

  for (final error in const [
    ApiException(message: 'raw', statusCode: 500, kind: ApiFailureKind.server),
    ApiException(message: 'raw', statusCode: 503),
    ApiException(message: 'raw', kind: ApiFailureKind.network),
    ApiException(message: 'raw', kind: ApiFailureKind.timeout),
  ]) {
    test(
      '가입 ${error.statusCode ?? error.kind.name} 후 초안과 사진을 유지하고 수동 재시도한다',
      () async {
        final repository = _FakeAuthRepository(firstError: error);
        final container = _remoteSignupContainer(repository);
        addTearDown(container.dispose);
        await container.read(authSessionControllerProvider.future);
        container.listen(profileSetupControllerProvider, (_, _) {});
        final controller = container.read(
          profileSetupControllerProvider.notifier,
        );
        controller.updateNickname('내 이름');
        await controller.selectImage();
        controller.toggleAgeConfirmed();
        controller.setPrivacyTermsAccepted(true);
        final image = container
            .read(profileSetupControllerProvider)
            .selectedImage;

        expect(await controller.submit(), isFalse);
        final failed = container.read(profileSetupControllerProvider);
        expect(repository.registerCalls, 1);
        expect(failed.recovery, ProfileSetupRecovery.retry);
        expect(
          failed.errorMessage,
          error.userMessage(fallback: profileSetupSubmitFailureMessage),
        );
        expect(failed.canSubmit, isTrue);
        expect(failed.selectedImage, same(image));
        expect(failed.nickname, '내 이름');
        expect(failed.isAgeConfirmed && failed.isPrivacyTermsAccepted, isTrue);

        final retry = controller.submit();
        expect(container.read(profileSetupControllerProvider).recovery, isNull);
        expect(await controller.submit(), isFalse);
        expect(await retry, isTrue);
        expect(repository.registerCalls, 2);
        expect(repository.latestRequest?.name, '내 이름');
        expect(repository.latestRequest?.signupToken, 'signup-token');
        expect(repository.images.last, isNotNull);
        expect(repository.images.last, isNot(same(repository.images.first)));
      },
    );
  }

  for (final (status, code, recovery) in const [
    (401, 'A004', ProfileSetupRecovery.expired),
    (401, 'A003', ProfileSetupRecovery.invalid),
    (401, 'A013', ProfileSetupRecovery.invalid),
    (409, 'A011', ProfileSetupRecovery.alreadyRegistered),
    (409, 'A007', null),
    (401, 'A011', null),
  ]) {
    test('가입 $status $code 응답에 맞춰 같은 가입 인증의 재사용을 제어한다', () async {
      final repository = _FakeAuthRepository(
        firstError: ApiException(
          message: 'raw',
          statusCode: status,
          code: code,
        ),
      );
      final container = _remoteSignupContainer(repository);
      addTearDown(container.dispose);
      await container.read(authSessionControllerProvider.future);
      container.listen(profileSetupControllerProvider, (_, _) {});
      final controller = container.read(
        profileSetupControllerProvider.notifier,
      );
      controller.toggleAgeConfirmed();
      controller.setPrivacyTermsAccepted(true);
      expect(await controller.submit(), isFalse);
      final failed = container.read(profileSetupControllerProvider);
      expect(failed.recovery, recovery);
      expect(failed.canSubmit, recovery == null);
      if (recovery == null) {
        expect(failed.errorMessage, profileSetupSubmitFailureMessage);
        return;
      }

      expect(failed.errorMessage, isNull);
      controller.updateNickname('새 이름');
      await controller.selectImage();
      controller.clearSelectedImage();
      expect(container.read(profileSetupControllerProvider).recovery, recovery);
      expect(await controller.submit(), isFalse);
      expect(repository.registerCalls, 1);
    });
  }

  test('가입 사진을 register multipart에 전달한다', () async {
    final repository = _FakeAuthRepository();
    final container = _remoteSignupContainer(repository);
    addTearDown(container.dispose);
    await container.read(authSessionControllerProvider.future);
    container.listen(profileSetupControllerProvider, (_, _) {});
    final controller = container.read(profileSetupControllerProvider.notifier);
    await controller.selectImage();
    controller.toggleAgeConfirmed();
    controller.setPrivacyTermsAccepted(true);
    expect(await controller.submit(), isTrue);
    expect(repository.images.single?.contentType.toString(), 'image/png');
  });

  for (final fails in [false, true]) {
    test(
      '가입 프로필 요청 중 닉네임·사진·동의 변경은 잠금을 유지하고 ${fails ? '실패 후 재시도한다' : '성공을 한 번 반환한다'}',
      () async {
        final container = ProviderContainer(
          overrides: [useRemoteApiProvider.overrideWithValue(false)],
        );
        addTearDown(container.dispose);
        container.listen(profileSetupControllerProvider, (_, _) {});
        final controller = container.read(
          profileSetupControllerProvider.notifier,
        );
        controller.updateNickname('첫 제출');
        controller.toggleAgeConfirmed();
        controller.setPrivacyTermsAccepted(true);
        final barrier = Completer<void>();
        var calls = 0;
        Future<void> action() {
          calls++;
          return barrier.future;
        }

        final first = controller.submit(action: action);
        final duplicates = <Future<bool>>[];
        final pendingStates = <ProfileSetupState>[];
        for (final edit in <void Function()>[
          () => controller.updateNickname('다음 제출'),
          controller.selectImage,
          controller.resetProfileImage,
          () => controller.setPrivacyTermsAccepted(true),
          controller.togglePrivacyTermsAccepted,
          controller.toggleAgeConfirmed,
        ]) {
          edit();
          pendingStates.add(container.read(profileSetupControllerProvider));
          duplicates.add(controller.submit(action: action));
        }
        if (fails) {
          barrier.completeError(StateError('첫 요청 실패'));
        } else {
          barrier.complete();
        }
        final results = await Future.wait([first, ...duplicates]);

        expect(pendingStates.every((state) => state.isSubmitting), isTrue);
        expect(pendingStates.every((state) => !state.canSubmit), isTrue);
        expect(pendingStates.every((state) => state.isAgeConfirmed), isTrue);
        expect(
          pendingStates.every((state) => state.isPrivacyTermsAccepted),
          isTrue,
        );
        expect(pendingStates.last.nickname, '다음 제출');
        expect(calls, 1);
        expect(results.first, !fails);
        expect(results.skip(1), everyElement(isFalse));
        if (!fails) return;

        expect(
          container.read(profileSetupControllerProvider).errorMessage,
          profileSetupSubmitFailureMessage,
        );
        expect(
          container.read(profileSetupControllerProvider).canSubmit,
          isTrue,
        );
        expect(
          await controller.submit(
            action: () async {
              calls++;
            },
          ),
          isTrue,
        );
        expect(calls, 2);
      },
    );
  }

  test('회원가입 요청은 세션 확인 중 이름을 바꿔도 제출 시점 이름을 사용한다', () async {
    final result = Completer<AuthResult>();
    final repository = _FakeAuthRepository(pendingResult: result);
    final container = _remoteSignupContainer(repository);
    addTearDown(container.dispose);
    await container.read(authSessionControllerProvider.future);
    container.listen(profileSetupControllerProvider, (_, _) {});
    final controller = container.read(profileSetupControllerProvider.notifier);
    controller.updateNickname('첫 제출');
    controller.toggleAgeConfirmed();
    controller.setPrivacyTermsAccepted(true);
    final first = controller.submit();
    controller.updateNickname('다음 제출');
    final duplicate = controller.submit();
    await repository.started.future;
    result.complete(
      const AuthenticatedResult(accessToken: 'access', refreshToken: 'refresh'),
    );

    expect(await first, isTrue);
    expect(await duplicate, isFalse);
    expect(repository.registerCalls, 1);
    expect(repository.latestRequest?.name, '첫 제출');
  });

  test('닉네임이 유효하고 두 확인 항목을 모두 선택해야 제출할 수 있다', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final controller = container.read(profileSetupControllerProvider.notifier);

    expect(container.read(profileSetupControllerProvider).canSubmit, isFalse);

    controller.updateNickname('커');
    expect(container.read(profileSetupControllerProvider).canSubmit, isFalse);

    controller.updateNickname('커먼');
    expect(container.read(profileSetupControllerProvider).nickname, '커먼');
    expect(container.read(profileSetupControllerProvider).canSubmit, isFalse);
    controller.toggleAgeConfirmed();
    expect(container.read(profileSetupControllerProvider).canSubmit, isFalse);
    controller.setPrivacyTermsAccepted(true);
    expect(container.read(profileSetupControllerProvider).canSubmit, isTrue);
    controller.toggleAgeConfirmed();
    expect(container.read(profileSetupControllerProvider).canSubmit, isFalse);
  });

  test('개인정보 약관 동의 상태를 설정하고 전환한다', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final controller = container.read(profileSetupControllerProvider.notifier);

    controller.setPrivacyTermsAccepted(true);
    expect(
      container.read(profileSetupControllerProvider).isPrivacyTermsAccepted,
      isTrue,
    );

    controller.togglePrivacyTermsAccepted();
    expect(
      container.read(profileSetupControllerProvider).isPrivacyTermsAccepted,
      isFalse,
    );
  });

  test('제출은 중복 실행을 막고 submitting과 success 상태를 거친다', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final statuses = <ProfileSetupSubmitStatus>[];
    final subscription = container.listen(
      profileSetupControllerProvider,
      (previous, next) => statuses.add(next.submitStatus),
    );
    addTearDown(subscription.close);
    final controller = container.read(profileSetupControllerProvider.notifier);
    final completer = Completer<void>();

    controller.updateNickname('커먼');
    controller.toggleAgeConfirmed();
    controller.setPrivacyTermsAccepted(true);
    final submitFuture = controller.submit(action: () => completer.future);
    await Future<void>.delayed(Duration.zero);

    expect(container.read(profileSetupControllerProvider).isSubmitting, isTrue);
    expect(await controller.submit(), isFalse);

    completer.complete();
    expect(await submitFuture, isTrue);
    expect(
      statuses,
      containsAllInOrder([
        ProfileSetupSubmitStatus.submitting,
        ProfileSetupSubmitStatus.success,
      ]),
    );
  });

  test('제출 실패는 사용자 메시지를 제공하고 재시도할 수 있다', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final controller = container.read(profileSetupControllerProvider.notifier);

    controller.updateNickname('커먼');
    controller.toggleAgeConfirmed();
    controller.setPrivacyTermsAccepted(true);
    final didSubmit = await controller.submit(
      action: () async => throw StateError('raw failure'),
    );

    expect(didSubmit, isFalse);
    expect(
      container.read(profileSetupControllerProvider).submitStatus,
      ProfileSetupSubmitStatus.failure,
    );
    expect(
      container.read(profileSetupControllerProvider).errorMessage,
      profileSetupSubmitFailureMessage,
    );
    expect(container.read(profileSetupControllerProvider).canSubmit, isTrue);
  });

  test('회원가입 필드 오류는 닉네임에 표시하고 입력 변경 시 지운다', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final controller = container.read(profileSetupControllerProvider.notifier);
    controller.updateNickname('커먼');
    controller.toggleAgeConfirmed();
    controller.setPrivacyTermsAccepted(true);

    final didSubmit = await controller.submit(
      action: () async => throw const ApiException(
        message: '요청 값이 유효하지 않습니다.',
        statusCode: 400,
        code: 'C001',
        kind: ApiFailureKind.validation,
        fieldErrors: [
          ApiFieldError(field: 'request.name', reason: '이미 사용 중인 이름이에요.'),
        ],
      ),
    );

    expect(didSubmit, isFalse);
    expect(container.read(profileSetupControllerProvider).errorMessage, isNull);
    expect(container.read(profileSetupControllerProvider).recovery, isNull);
    expect(container.read(profileSetupControllerProvider).canSubmit, isFalse);
    expect(
      container.read(profileSetupControllerProvider).nicknameErrorMessage,
      '이미 사용 중인 이름이에요.',
    );

    controller.updateNickname('새이름');
    expect(container.read(profileSetupControllerProvider).canSubmit, isTrue);
    expect(
      container.read(profileSetupControllerProvider).nicknameErrorMessage,
      isNull,
    );
  });

  test('제출 후 이름을 수정하면 이전 이름의 오류로 재시도가 막히지 않는다', () async {
    final result = Completer<AuthResult>();
    final repository = _FakeAuthRepository(pendingResult: result);
    final container = _remoteSignupContainer(repository);
    addTearDown(container.dispose);
    await container.read(authSessionControllerProvider.future);
    container.listen(profileSetupControllerProvider, (_, _) {});
    final controller = container.read(profileSetupControllerProvider.notifier);
    controller.toggleAgeConfirmed();
    controller.setPrivacyTermsAccepted(true);
    final pending = controller.submit();
    await repository.started.future;
    controller.updateNickname('새 이름');
    result.completeError(
      const ApiException(
        message: 'raw',
        kind: ApiFailureKind.validation,
        fieldErrors: [
          ApiFieldError(field: 'nickname', reason: '이미 사용 중인 이름이에요.'),
        ],
      ),
    );

    expect(await pending, isFalse);
    final state = container.read(profileSetupControllerProvider);
    expect(state.nickname, '새 이름');
    expect(state.nicknameErrorMessage, isNull);
    expect(state.errorMessage, isNull);
    expect(state.canSubmit, isTrue);
  });

  test('신규 로그인 추천 프로필로 초기 상태를 구성한다', () async {
    final container = _remoteSignupContainer(_FakeAuthRepository());
    addTearDown(container.dispose);
    await container.read(authSessionControllerProvider.future);

    final state = container.read(profileSetupControllerProvider);

    expect(state.nickname, '초록');
    expect(state.hasImage, isTrue);
    expect(state.profileImageUrl, 'https://example.com/profile.png');
  });

  test('API 모드 제출은 signup token으로 회원가입하고 인증 상태를 전환한다', () async {
    final repository = _FakeAuthRepository();
    final container = _remoteSignupContainer(repository);
    addTearDown(container.dispose);
    await container.read(authSessionControllerProvider.future);
    final controller = container.read(profileSetupControllerProvider.notifier);

    controller.updateNickname('커먼');
    expect(await controller.submit(), isFalse);
    expect(repository.registerCalls, 0);

    controller.toggleAgeConfirmed();
    expect(await controller.submit(), isFalse);
    expect(repository.registerCalls, 0);
    controller.toggleAgeConfirmed();

    controller.setPrivacyTermsAccepted(true);
    expect(await controller.submit(), isFalse);
    expect(repository.registerCalls, 0);
    controller.toggleAgeConfirmed();

    final didSubmit = await controller.submit();

    expect(didSubmit, isTrue);
    expect(repository.latestRequest?.signupToken, 'signup-token');
    expect(repository.latestRequest?.name, '커먼');
    expect(
      container.read(authSessionControllerProvider).requireValue.status,
      AuthSessionStatus.authenticated,
    );
  });

  for (final fails in [false, true]) {
    test(
      '회원가입 계정이 바뀌면 초안을 교체하고 이전 제출 ${fails ? '실패' : '성공'} 응답을 무시한다',
      () async {
        final result = Completer<AuthResult>();
        final repository = _FakeAuthRepository(pendingResult: result);
        final container = _remoteSignupContainer(repository);
        addTearDown(container.dispose);
        await container.read(authSessionControllerProvider.future);
        container.listen(profileSetupControllerProvider, (_, _) {});
        final controller = container.read(
          profileSetupControllerProvider.notifier,
        );
        controller.updateNickname('A 초안');
        controller.toggleAgeConfirmed();
        controller.setPrivacyTermsAccepted(true);
        final pending = controller.submit();
        await repository.started.future;

        container
            .read(authSessionControllerProvider.notifier)
            .applyAuthResult(
              const SignupRequiredResult(
                signupToken: 'signup-B',
                suggestedName: '새 계정',
              ),
            );
        expect(container.read(profileSetupControllerProvider).nickname, '새 계정');
        if (fails) {
          result.completeError(
            const ApiException(message: 'raw', statusCode: 401, code: 'A004'),
          );
        } else {
          result.complete(
            const AuthenticatedResult(accessToken: 'A', refreshToken: 'A'),
          );
        }

        expect(await pending, isFalse);
        expect(
          container
              .read(authSessionControllerProvider)
              .requireValue
              .signupToken,
          'signup-B',
        );
        expect(container.read(profileSetupControllerProvider).nickname, '새 계정');
        expect(
          container.read(profileSetupControllerProvider).isAgeConfirmed,
          isFalse,
        );
        expect(
          container.read(profileSetupControllerProvider).errorMessage,
          isNull,
        );
        expect(container.read(profileSetupControllerProvider).recovery, isNull);
        expect(
          container.read(profileSetupControllerProvider).hasEdits,
          isFalse,
        );
      },
    );
  }
}

ProviderContainer _remoteSignupContainer(AuthRepository repository) {
  return ProviderContainer(
    overrides: [
      useRemoteApiProvider.overrideWithValue(true),
      authRepositoryProvider.overrideWithValue(repository),
      imageSelectionGatewayProvider.overrideWithValue(
        FakeImageSelectionGateway(() async => testSelectedImage()),
      ),
      authSessionControllerProvider.overrideWith(
        _SignupAuthSessionController.new,
      ),
    ],
  );
}

class _SignupAuthSessionController extends AuthSessionController {
  @override
  Future<AuthSessionState> build() async {
    return const AuthSessionState.signupRequired(
      signupToken: 'signup-token',
      suggestedName: '초록',
      suggestedImgUrl: 'https://example.com/profile.png',
    );
  }
}

class _FakeAuthRepository extends Fake implements AuthRepository {
  _FakeAuthRepository({this.pendingResult, this.firstError});

  final Completer<AuthResult>? pendingResult;
  final ApiException? firstError;
  final started = Completer<void>();
  final images = <MultipartFile?>[];
  int registerCalls = 0;
  RegisterRequest? latestRequest;

  @override
  Future<AuthResult> register(
    RegisterRequest request, {
    MultipartFile? image,
  }) async {
    registerCalls++;
    images.add(image);
    latestRequest = request;
    if (!started.isCompleted) started.complete();
    if (registerCalls == 1 && firstError != null) throw firstError!;
    return pendingResult?.future ??
        const AuthenticatedResult(
          accessToken: 'access-token',
          refreshToken: 'refresh-token',
        );
  }
}
