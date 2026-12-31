import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/auth_token_store.dart';
import 'package:commonplant_frontend/core/network/auth_token_writer.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/login/data/dtos/auth_requests.dart';
import 'package:commonplant_frontend/features/login/data/dtos/auth_result.dart';
import 'package:commonplant_frontend/features/login/data/gateways/social_auth_credential_gateway.dart';
import 'package:commonplant_frontend/features/login/data/repositories/auth_repository.dart';
import 'package:commonplant_frontend/features/login/presentation/providers/auth_session_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final authSessionControllerProvider =
    AsyncNotifierProvider<AuthSessionController, AuthSessionState>(
      AuthSessionController.new,
    );

class AuthSessionController extends AsyncNotifier<AuthSessionState> {
  @override
  Future<AuthSessionState> build() async {
    if (!ref.watch(useRemoteApiProvider)) {
      return const AuthSessionState.authenticated();
    }

    final tokenStore = ref.watch(authTokenStoreProvider);
    final buildRef = ref;
    final initialSession = ref.read(userDataSessionProvider);

    // 읽기·정리·갱신 도중 계정이 바뀌면 그 결과를 새 세션에 적용하지 않는다.
    AuthSessionState? newerSession() {
      if (!buildRef.mounted) return const AuthSessionState.unauthenticated();
      if (isCurrentUserDataSession(buildRef, initialSession)) return null;
      return state.value ?? const AuthSessionState.unauthenticated();
    }

    Future<AuthSessionState> discardIncompleteSession() async {
      if (newerSession() case final newer?) return newer;
      AuthSessionEndReason? reason;
      try {
        await buildRef.read(authTokenWriterProvider).clear();
      } catch (_) {
        reason = AuthSessionEndReason.tokenCleanupFailed;
      }
      return newerSession() ?? AuthSessionState.unauthenticated(reason: reason);
    }

    final String? accessToken;
    final String? refreshToken;
    try {
      accessToken = await tokenStore.readAccessToken();
      if (newerSession() case final newer?) return newer;
      refreshToken = await tokenStore.readRefreshToken();
    } catch (_) {
      return discardIncompleteSession();
    }
    if (newerSession() case final newer?) return newer;

    final hasAccessToken = accessToken != null && accessToken.trim().isNotEmpty;
    if (refreshToken == null || refreshToken.trim().isEmpty) {
      if (hasAccessToken) return discardIncompleteSession();
      return const AuthSessionState.unauthenticated();
    }

    if (!hasAccessToken) {
      try {
        await buildRef
            .read(authRepositoryProvider)
            .refresh(RefreshRequest(refreshToken: refreshToken.trim()));
      } catch (error) {
        // 갱신 실패 시 토큰 정리는 Repository가 해당 인증 시도에 한해 수행한다.
        return newerSession() ??
            AuthSessionState.unauthenticated(
              reason: error is RefreshCleanupException
                  ? AuthSessionEndReason.tokenCleanupFailed
                  : null,
            );
      }
      if (newerSession() case final newer?) return newer;
    }

    buildRef.read(userDataSessionProvider.notifier).start();
    return const AuthSessionState.authenticated();
  }

  void applyAuthResult(AuthResult result) {
    final dataSession = ref.read(userDataSessionProvider.notifier);
    if (result is AuthenticatedResult) {
      dataSession.start();
    } else {
      dataSession.end();
    }
    state = AsyncData(switch (result) {
      SignupRequiredResult(
        :final signupToken,
        :final suggestedName,
        :final suggestedImgUrl,
      ) =>
        AuthSessionState.signupRequired(
          signupToken: signupToken,
          suggestedName: suggestedName,
          suggestedImgUrl: suggestedImgUrl,
        ),
      AuthenticatedResult() => const AuthSessionState.authenticated(),
    });
  }

  Future<void> cancelSignup(UserDataSession expectedSession) async {
    final requestRef = ref;
    if (!isCurrentUserDataSession(requestRef, expectedSession) ||
        state.asData?.value.isSignupRequired != true) {
      return;
    }

    await _endAndClear(onFailure: AuthSessionEndReason.signupCleanupFailed);
  }

  Future<void> clearSession() async {
    final requestRef = ref;
    final writer = ref.read(authTokenWriterProvider);
    final cleanupSocialSession = ref.read(socialAuthSessionCleanupProvider);
    ref.read(userDataSessionProvider.notifier).end();
    final endedSession = ref.read(userDataSessionProvider);
    state = const AsyncLoading();

    AuthSessionEndReason? reason;
    try {
      await Future.wait([writer.clear(), Future.sync(cleanupSocialSession)]);
    } catch (_) {
      reason = AuthSessionEndReason.logoutCleanupFailed;
      rethrow;
    } finally {
      if (isCurrentUserDataSession(requestRef, endedSession)) {
        state = AsyncData(AuthSessionState.unauthenticated(reason: reason));
      }
    }
  }

  Future<void> expireSession(UserDataSession expectedSession) async {
    if (!expectedSession.isActive ||
        !isCurrentUserDataSession(ref, expectedSession)) {
      return;
    }

    // 시작 시 refresh-only 복원과 별개로, 활성 요청의 자동 재전송은 하지 않는다.
    await _endAndClear(
      reason: AuthSessionEndReason.expired,
      onFailure: AuthSessionEndReason.tokenCleanupFailed,
    );
  }

  Future<void> _endAndClear({
    AuthSessionEndReason? reason,
    required AuthSessionEndReason onFailure,
  }) async {
    final requestRef = ref;
    ref.read(userDataSessionProvider.notifier).end();
    final endedSession = ref.read(userDataSessionProvider);
    // 진행 중인 저장 뒤에 삭제를 예약하고 화면에는 즉시 세션 종료를 알린다.
    final clearing = ref.read(authTokenWriterProvider).clear();
    state = AsyncData(AuthSessionState.unauthenticated(reason: reason));
    try {
      await clearing;
    } catch (_) {
      if (isCurrentUserDataSession(requestRef, endedSession)) {
        state = AsyncData(AuthSessionState.unauthenticated(reason: onFailure));
      }
    }
  }
}
