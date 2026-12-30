import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/features/login/presentation/providers/auth_session_state.dart';

String? authRedirectLocation({
  required AuthSessionState? session,
  required bool isChecking,
  bool hasCompletedOnboarding = true,
  bool isCheckingOnboarding = false,
  required Uri currentUri,
}) {
  if (isCheckingOnboarding) {
    return null;
  }

  final currentPath = currentUri.path;
  if (!hasCompletedOnboarding) {
    if (currentPath == AppRoutePaths.onboarding) {
      return null;
    }

    return AppRoutePaths.onboardingLocation(
      redirect: _preservedRedirect(currentUri),
    );
  }

  if (isChecking) {
    return null;
  }

  final isPublicRoute = currentPath == AppRoutePaths.login;
  final isEntryRoute = isPublicRoute || currentPath == AppRoutePaths.onboarding;
  final isSignupRoute =
      currentPath == AppRoutePaths.profileSetup ||
      currentPath == AppRoutePaths.terms;
  final resolvedSession = session ?? const AuthSessionState.unauthenticated();

  return switch (resolvedSession.status) {
    AuthSessionStatus.unauthenticated =>
      isPublicRoute
          ? null
          : AppRoutePaths.loginLocation(
              redirect: _preservedRedirect(currentUri),
            ),
    AuthSessionStatus.signupRequired =>
      isSignupRoute ? null : _signupLocation(currentUri),
    AuthSessionStatus.authenticated =>
      isEntryRoute || isSignupRoute ? _authenticatedTarget(currentUri) : null,
  };
}

String _authenticatedTarget(Uri currentUri) {
  if (currentUri.path == AppRoutePaths.login ||
      currentUri.path == AppRoutePaths.onboarding) {
    final redirect = _preservedRedirect(currentUri);
    if (redirect != null) {
      return redirect;
    }
  }

  return AppRoutePaths.home;
}

String _signupLocation(Uri currentUri) {
  final target = _preservedRedirect(currentUri);
  if (target == null || target == AppRoutePaths.home) {
    return AppRoutePaths.profileSetup;
  }
  return Uri(
    path: AppRoutePaths.profileSetup,
    queryParameters: {'redirect': target},
  ).toString();
}

const _authPaths = {
  AppRoutePaths.login,
  AppRoutePaths.onboarding,
  AppRoutePaths.profileSetup,
  AppRoutePaths.terms,
};

String? _preservedRedirect(Uri currentUri) {
  if (!_authPaths.contains(currentUri.path)) return currentUri.toString();

  // 가입 중단 후 다시 인증할 때 프로필·약관으로 되돌아가지 않는다.
  final target = currentUri.queryParameters['redirect'];
  if (target == null || !target.startsWith('/')) return null;
  final uri = Uri.tryParse(target);
  if (uri == null || uri.hasAuthority || _authPaths.contains(uri.path)) {
    return null;
  }
  return target;
}
