import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/auth_token_store.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/login/data/dtos/auth_result.dart';
import 'package:commonplant_frontend/features/login/data/gateways/social_auth_credential_gateway.dart';
import 'package:commonplant_frontend/features/login/presentation/providers/auth_session_controller.dart';
import 'package:commonplant_frontend/features/place/domain/repositories/place_repository.dart';
import 'package:commonplant_frontend/features/place/place_repository_provider.dart';
import 'package:commonplant_frontend/features/user/presentation/pages/user_account_withdrawal_page.dart';
import 'package:commonplant_frontend/features/user/presentation/pages/user_settings_page.dart';
import 'package:commonplant_frontend/shared/widgets/common_button.dart';
import 'package:commonplant_frontend/shared/widgets/common_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/test_viewport.dart';

void main() {
  testWidgets('A가 탈퇴에 실패한 뒤 B로 전환하면 동의와 재시도 상태를 초기화한다', (tester) async {
    final places = _WithdrawalPlaces();
    final container = await _openAccountPage(
      tester,
      const UserAccountWithdrawalPage(),
      places: places,
    );
    final button = find.widgetWithText(CommonButton, '계정 삭제하기');
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(find.text('유의사항을 모두 확인하였습니다.'));
    await tester.pump();
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(places.leaveCalls, 1);
    expect(find.text('다시 시도'), findsOneWidget);

    _switchAccount(container);
    await tester.pumpAndSettle();
    expect(find.text('다시 시도'), findsNothing);
    expect(tester.widget<CommonButton>(button).onPressed, isNull);
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(find.text('유의사항을 모두 확인하였습니다.'));
    await tester.pump();
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(places.leaveCalls, 2);
  });

  testWidgets('계정 전환 직후 A의 동의 영역을 눌러도 B의 탈퇴가 활성화되지 않는다', (tester) async {
    final container = await _openAccountPage(
      tester,
      const UserAccountWithdrawalPage(),
    );
    final button = find.widgetWithText(CommonButton, '계정 삭제하기');
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();

    _switchAccount(container);
    await tester.tap(find.text('유의사항을 모두 확인하였습니다.'));
    await tester.pumpAndSettle();
    expect(tester.widget<CommonButton>(button).onPressed, isNull);
  });

  testWidgets('계정 전환 직후 다시 그리기 전 A의 탈퇴 버튼으로 B의 장소를 나가지 않는다', (tester) async {
    final places = _WithdrawalPlaces();
    final container = await _openAccountPage(
      tester,
      const UserAccountWithdrawalPage(),
      places: places,
    );
    final button = find.widgetWithText(CommonButton, '계정 삭제하기');
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(find.text('유의사항을 모두 확인하였습니다.'));
    await tester.pump();
    final deleteAsA = tester.widget<CommonButton>(button).onPressed!;

    _switchAccount(container);
    deleteAsA();
    await tester.pumpAndSettle();
    expect(places.leaveCalls, 0);
    expect(tester.widget<CommonButton>(button).onPressed, isNull);
  });

  testWidgets('A가 연 로그아웃 확인은 B를 유지하고 B가 다시 확인해야 로그아웃한다', (tester) async {
    final tokens = _SessionTokens();
    final container = await _openAccountPage(
      tester,
      const UserSettingsPage(),
      tokens: tokens,
    );
    final confirm = find.widgetWithText(CommonDialogActionButton, '로그아웃');
    await tester.tap(find.text('로그아웃'));
    await tester.pumpAndSettle();
    _switchAccount(container);
    final sessionB = container.read(userDataSessionProvider);
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(find.text('로그아웃 하시겠어요?'), findsNothing);
    expect(container.read(userDataSessionProvider), same(sessionB));
    expect(tokens.clearCalls, 0);

    await tester.tap(find.text('로그아웃'));
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(tokens.clearCalls, 1);
    expect(container.read(userDataSessionProvider).isActive, isFalse);
  });
}

Future<ProviderContainer> _openAccountPage(
  WidgetTester tester,
  Widget page, {
  _WithdrawalPlaces? places,
  _SessionTokens? tokens,
}) async {
  configureTestViewport(tester, TestViewports.reference);
  final container = ProviderContainer(
    overrides: [
      useRemoteApiProvider.overrideWithValue(true),
      authTokenStoreProvider.overrideWithValue(tokens ?? _SessionTokens()),
      socialAuthSessionCleanupProvider.overrideWithValue(() async {}),
      placeRepositoryProvider.overrideWithValue(places ?? _WithdrawalPlaces()),
    ],
  );
  addTearDown(container.dispose);
  await container.read(authSessionControllerProvider.future);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(home: page),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

void _switchAccount(ProviderContainer container) {
  container
      .read(authSessionControllerProvider.notifier)
      .applyAuthResult(
        const AuthenticatedResult(
          accessToken: 'access-b',
          refreshToken: 'refresh-b',
        ),
      );
}

class _WithdrawalPlaces extends Fake implements PlaceRepository {
  int leaveCalls = 0;

  @override
  Future<void> leaveAllPlaces() async {
    leaveCalls++;
    throw StateError('장소 나가기 실패');
  }
}

class _SessionTokens extends Fake implements AuthTokenStore {
  int clearCalls = 0;

  @override
  Future<String?> readAccessToken() async => 'access-a';

  @override
  Future<String?> readRefreshToken() async => 'refresh-a';

  @override
  Future<void> clear() async {
    clearCalls++;
  }
}
