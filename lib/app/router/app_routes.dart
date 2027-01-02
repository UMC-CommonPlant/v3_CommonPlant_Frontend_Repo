import 'package:commonplant_frontend/app/router/app_route_spec.dart';
import 'package:commonplant_frontend/app/router/main_tab_shell.dart';
import 'package:commonplant_frontend/app/router/route_parameter_error_page.dart';
import 'package:commonplant_frontend/app/router/route_parameters.dart';
import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/app/router/route_placeholder_page.dart';
import 'package:commonplant_frontend/features/home/presentation/home_screen.dart';
import 'package:commonplant_frontend/features/login/presentation/pages/login_page.dart';
import 'package:commonplant_frontend/features/login/presentation/pages/profile_setup_page.dart';
import 'package:commonplant_frontend/features/memo/presentation/pages/memo_list_page.dart';
import 'package:commonplant_frontend/features/memo/presentation/pages/memo_write_page.dart';
import 'package:commonplant_frontend/features/onboarding/presentation/pages/onboarding_page.dart';
import 'package:commonplant_frontend/features/place/presentation/models/place_detail_role.dart';
import 'package:commonplant_frontend/features/place/presentation/pages/address_search_page.dart';
import 'package:commonplant_frontend/features/place/presentation/pages/friend_management_page.dart';
import 'package:commonplant_frontend/features/place/presentation/pages/place_detail_page.dart';
import 'package:commonplant_frontend/features/place/presentation/pages/place_form_page.dart';
import 'package:commonplant_frontend/features/place/presentation/pages/place_friend_add_page.dart';
import 'package:commonplant_frontend/features/place/presentation/pages/place_invitations_page.dart';
import 'package:commonplant_frontend/features/plant/presentation/pages/plant_detail_page.dart';
import 'package:commonplant_frontend/features/plant/presentation/pages/plant_form_page.dart';
import 'package:commonplant_frontend/features/plant/presentation/pages/plant_search_page.dart';
import 'package:commonplant_frontend/features/plant/presentation/widgets/plant_photo_link.dart';
import 'package:commonplant_frontend/features/terms/presentation/pages/terms_page.dart';
import 'package:commonplant_frontend/features/user/presentation/pages/user_account_withdrawal_page.dart';
import 'package:commonplant_frontend/features/user/presentation/pages/user_profile_edit_page.dart';
import 'package:commonplant_frontend/features/user/presentation/pages/user_profile_page.dart';
import 'package:commonplant_frontend/features/user/presentation/pages/user_settings_page.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

const List<AppRouteSpec> appRouteSpecs = [
  AppRouteSpec(
    name: AppRouteNames.home,
    path: AppRoutePaths.home,
    title: '홈',
    figmaFrames: ['#2 Main', '#2 Main/D'],
  ),
  AppRouteSpec(
    name: AppRouteNames.onboarding,
    path: AppRoutePaths.onboarding,
    title: '온보딩',
    figmaFrames: ['#1-1'],
  ),
  AppRouteSpec(
    name: AppRouteNames.login,
    path: AppRoutePaths.login,
    title: '로그인',
    figmaFrames: ['#1-2 Log in'],
  ),
  AppRouteSpec(
    name: AppRouteNames.profileSetup,
    path: AppRoutePaths.profileSetup,
    title: '프로필 설정',
    figmaFrames: [
      '#1-2-2 Log in',
      '#1-2-2 Log in / Clear',
      '#1-2-2 Log in / Picture',
    ],
  ),
  AppRouteSpec(
    name: AppRouteNames.terms,
    path: AppRoutePaths.terms,
    title: '개인정보 이용약관',
    figmaFrames: ['#1-2-3 Sign up / 2D'],
  ),
  AppRouteSpec(
    name: AppRouteNames.placeInvitations,
    path: AppRoutePaths.placeInvitations,
    title: '장소 친구 요청',
    figmaFrames: ['#2-2 Main / 장소 친구 요청', '#2-2 Main / 장소 친구 요청 (BTN 결과값)'],
  ),
  AppRouteSpec(
    name: AppRouteNames.placeCreate,
    path: AppRoutePaths.placeCreate,
    title: '장소 등록',
    figmaFrames: ['#2-2-2 장소 등록'],
  ),
  AppRouteSpec(
    name: AppRouteNames.addressSearch,
    path: AppRoutePaths.addressSearch,
    title: '주소 검색',
    figmaFrames: ['#2-2-2-2 장소 등록 / 주소 검색'],
  ),
  AppRouteSpec(
    name: AppRouteNames.placeFriendAdd,
    path: AppRoutePaths.placeFriendAdd,
    title: '친구 추가',
    figmaFrames: ['#2-2-2-2 장소 등록-친구 추가', '#2-2-2-2 장소 등록-친구 추가 과정'],
  ),
  AppRouteSpec(
    name: AppRouteNames.placeEdit,
    path: AppRoutePaths.placeEdit,
    title: '장소 수정',
    figmaFrames: ['#2-2-2 장소 수정'],
  ),
  AppRouteSpec(
    name: AppRouteNames.friendManagement,
    path: AppRoutePaths.friendManagement,
    title: '친구 관리',
    figmaFrames: ['#2-3-2 친구 관리', '#2-3-2 친구 관리 - 삭제 알럿'],
  ),
  AppRouteSpec(
    name: AppRouteNames.placeDetail,
    path: AppRoutePaths.placeDetail,
    title: '장소 상세',
    figmaFrames: ['#2-3 My place 리더화면', '#2-3 My place 팀원화면'],
  ),
  AppRouteSpec(
    name: AppRouteNames.plantSearch,
    path: AppRoutePaths.plantSearch,
    title: '식물 등록 검색',
    figmaFrames: ['#2-2-3 식물 등록', '#2-2-3 식물 등록(검색 후)'],
  ),
  AppRouteSpec(
    name: AppRouteNames.plantCreateDetails,
    path: AppRoutePaths.plantCreateDetails,
    title: '식물 등록 정보 입력',
    figmaFrames: ['#2-2-3-2 식물 등록'],
  ),
  AppRouteSpec(
    name: AppRouteNames.plantEdit,
    path: AppRoutePaths.plantEdit,
    title: '식물 수정',
    figmaFrames: ['#2-2-3-3 식물 수정'],
  ),
  AppRouteSpec(
    name: AppRouteNames.memoWrite,
    path: AppRoutePaths.memoWrite,
    title: '메모 작성',
    figmaFrames: ['#2-4-2 메모 작성'],
  ),
  AppRouteSpec(
    name: AppRouteNames.memoList,
    path: AppRoutePaths.memoList,
    title: '메모',
    figmaFrames: ['#2-4-3 메모', '#2-4-3 메모 수정/삭제', '#2-4-3 메모 삭제 alert'],
  ),
  AppRouteSpec(
    name: AppRouteNames.plantDetail,
    path: AppRoutePaths.plantDetail,
    title: '식물 상세',
    figmaFrames: ['#2-4 My plants'],
  ),
  AppRouteSpec(
    name: AppRouteNames.userProfile,
    path: AppRoutePaths.userProfile,
    title: '마이페이지',
    figmaFrames: ['04 마이페이지 - 메인'],
  ),
  AppRouteSpec(
    name: AppRouteNames.userSettings,
    path: AppRoutePaths.userSettings,
    title: '설정',
    figmaFrames: ['#4-3설정'],
  ),
  AppRouteSpec(
    name: AppRouteNames.userAccountWithdrawal,
    path: AppRoutePaths.userAccountWithdrawal,
    title: '회원탈퇴',
    figmaFrames: ['#4-3-2 회원탈퇴'],
  ),
  AppRouteSpec(
    name: AppRouteNames.userProfileEdit,
    path: AppRoutePaths.userProfileEdit,
    title: '회원 정보 수정',
    figmaFrames: ['#4 -2 수정'],
  ),
];

const Set<String> _mainTabRouteNames = {
  AppRouteNames.home,
  AppRouteNames.userProfile,
};

List<RouteBase> buildAppRoutes() {
  return [
    ShellRoute(
      builder: (context, state, child) =>
          MainTabShell(location: state.uri.path, child: child),
      routes: [
        for (final route in appRouteSpecs)
          if (_mainTabRouteNames.contains(route.name))
            _buildGoRoute(route, withoutTransition: true),
      ],
    ),
    for (final route in appRouteSpecs)
      if (!_mainTabRouteNames.contains(route.name)) _buildGoRoute(route),
  ];
}

GoRoute _buildGoRoute(AppRouteSpec route, {bool withoutTransition = false}) {
  return GoRoute(
    name: route.name,
    path: route.path,
    pageBuilder: withoutTransition
        ? (context, state) => NoTransitionPage<void>(
            key: state.pageKey,
            child: _buildRoutePage(route, state),
          )
        : null,
    builder: withoutTransition
        ? null
        : (context, state) => _buildRoutePage(route, state),
  );
}

Widget _buildRoutePage(AppRouteSpec route, GoRouterState state) {
  return switch (route.name) {
    AppRouteNames.home => const HomeScreen(),
    AppRouteNames.onboarding => OnboardingPage(
      redirect: _queryParameter(state, 'redirect'),
    ),
    AppRouteNames.login => const LoginPage(),
    AppRouteNames.profileSetup => const ProfileSetupPage(),
    AppRouteNames.terms => const TermsPage(),
    AppRouteNames.placeInvitations => const PlaceInvitationsPage(),
    AppRouteNames.placeCreate => const PlaceFormPage(),
    AppRouteNames.addressSearch => const AddressSearchPage(),
    AppRouteNames.placeFriendAdd => PlaceFriendAddPage(
      placeCode: _queryParameter(state, 'placeCode'),
    ),
    AppRouteNames.placeEdit => _buildWithRequiredPathParameter(
      route: route,
      state: state,
      parameterName: 'placeId',
      builder: (placeId) => PlaceFormPage(placeId: placeId),
    ),
    AppRouteNames.friendManagement => _buildWithRequiredPathParameter(
      route: route,
      state: state,
      parameterName: 'placeId',
      builder: (placeId) => FriendManagementPage(placeId: placeId),
    ),
    AppRouteNames.placeDetail => _buildWithRequiredPathParameter(
      route: route,
      state: state,
      parameterName: 'placeId',
      builder: (placeId) => PlaceDetailPage(
        placeId: placeId,
        role: placeDetailRoleFromQuery(_queryParameter(state, 'role')),
      ),
    ),
    AppRouteNames.plantSearch => PlantSearchPage(
      placeId: _queryParameter(state, 'placeId'),
    ),
    AppRouteNames.plantCreateDetails => PlantFormPage(
      initialPlantName: _queryParameter(state, 'name'),
      placeId: _queryParameter(state, 'placeId'),
    ),
    AppRouteNames.plantEdit => _buildWithRequiredPathParameter(
      route: route,
      state: state,
      parameterName: 'plantId',
      builder: (plantId) => PlantFormPage(
        plantId: plantId,
        placeId: _queryParameter(state, 'placeId'),
      ),
    ),
    AppRouteNames.memoWrite => _buildWithRequiredPathParameter(
      route: route,
      state: state,
      parameterName: 'plantId',
      builder: (plantId) => MemoWritePage(
        plantId: plantId,
        memoId: _queryParameter(state, 'memoId'),
      ),
    ),
    AppRouteNames.memoList => _buildWithRequiredPathParameter(
      route: route,
      state: state,
      parameterName: 'plantId',
      builder: (plantId) => MemoListPage(plantId: plantId),
    ),
    AppRouteNames.plantDetail => _buildWithRequiredPathParameter(
      route: route,
      state: state,
      parameterName: 'plantId',
      builder: (plantId) => PlantDetailPage(
        plantId: plantId,
        photoLink: switch (state.extra) {
          final PlantPhotoLink link => link,
          _ => null,
        },
        placeId: _queryParameter(state, 'placeId'),
      ),
    ),
    AppRouteNames.userProfile => const UserProfilePage(),
    AppRouteNames.userSettings => const UserSettingsPage(),
    AppRouteNames.userAccountWithdrawal => const UserAccountWithdrawalPage(),
    AppRouteNames.userProfileEdit => const UserProfileEditPage(),
    _ => RoutePlaceholderPage(
      route: route,
      pathParameters: state.pathParameters,
    ),
  };
}

String? _queryParameter(GoRouterState state, String parameterName) {
  return optionalQueryParameter(state.uri.queryParameters, parameterName);
}

Widget _buildWithRequiredPathParameter({
  required AppRouteSpec route,
  required GoRouterState state,
  required String parameterName,
  required Widget Function(String value) builder,
}) {
  final parameterValue = requiredPathParameter(
    state.pathParameters,
    parameterName,
  );

  if (parameterValue == null) {
    return RouteParameterErrorPage(route: route, parameterName: parameterName);
  }

  return builder(parameterValue);
}
