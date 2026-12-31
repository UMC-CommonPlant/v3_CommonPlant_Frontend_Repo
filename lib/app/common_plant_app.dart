import 'package:commonplant_frontend/app/router/android_push_navigation.dart';
import 'package:commonplant_frontend/app/router/app_router.dart';
import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/theme/app_colors.dart';
import 'package:commonplant_frontend/core/theme/app_theme.dart';
import 'package:commonplant_frontend/core/time/local_day_provider.dart';
import 'package:commonplant_frontend/features/login/presentation/providers/auth_session_controller.dart';
import 'package:commonplant_frontend/features/onboarding/presentation/providers/onboarding_controller.dart';
import 'package:commonplant_frontend/shared/widgets/visible_resume_listener.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class CommonPlantApp extends ConsumerWidget {
  const CommonPlantApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(androidPushNavigationProvider);
    final router = ref.watch(appRouterProvider);
    final onboarding = ref.watch(onboardingControllerProvider);
    // 이미 열린 온보딩은 저장 중에도 유지해야 실패 안내와 재시도가 가능하다.
    final isReadingOnboarding =
        onboarding.isLoading &&
        router.routerDelegate.currentConfiguration.uri.path !=
            AppRoutePaths.onboarding;
    final isRestoringSession =
        ref.watch(useRemoteApiProvider) &&
        (isReadingOnboarding ||
            (onboarding.value == true &&
                ref.watch(authSessionControllerProvider).isLoading));

    return MaterialApp.router(
      title: 'CommonPlant',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: router,
      builder: (context, child) => VisibleResumeListener(
        // 백그라운드에서 기기 시각·시간대가 바뀌면 다음 자정도 다시 계산한다.
        onResume: () => ref.invalidate(localDayProvider),
        child: isRestoringSession
            ? const Scaffold(
                body: Center(
                  child: CircularProgressIndicator(
                    color: AppColors.brandPrimary,
                    semanticsLabel: '로그인 확인 중',
                  ),
                ),
              )
            : child ?? const SizedBox.shrink(),
      ),
    );
  }
}
