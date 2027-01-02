import 'dart:async';

import 'package:commonplant_frontend/core/assets/app_image_assets.dart';
import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/core/theme/app_sizes.dart';
import 'package:commonplant_frontend/features/friend/data/datasources/friend_remote_data_source.dart';
import 'package:commonplant_frontend/features/friend/data/dtos/friend_requests.dart';
import 'package:commonplant_frontend/features/friend/data/repositories/friend_repository.dart';
import 'package:commonplant_frontend/features/place/presentation/models/place_invitation.dart';
import 'package:commonplant_frontend/features/place/presentation/pages/place_invitations_page.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_invitation_controller.dart';
import 'package:commonplant_frontend/features/place/presentation/widgets/place_invitation_list_item.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/test_viewport.dart';
import '../../../../helpers/text_layout.dart';
import '../../../../helpers/user_data_session.dart';

void main() {
  testWidgets('확대 글자의 긴 장소명과 주소를 초대 버튼 위에 표시한다', (tester) async {
    await configureTextLayout(tester, scale: 2);
    const item = PlaceInvitation(
      id: 'request',
      inviterName: '초록',
      placeName: '우리집베란다식물정원',
      address: '서울시 성북구',
      avatarAsset: AppImageAssets.leafAvatarPlaceholder,
    );
    await _pumpPage(
      tester,
      viewport: TestViewports.compactWidth,
      scopeBuilder: (child) => ProviderScope(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          remotePlaceInvitationsProvider.overrideWith(
            (ref) async => const [item],
          ),
        ],
        child: child,
      ),
    );

    final name = find.text(item.placeName);
    final address = find.text(item.address);
    expectFullText(tester, name);
    expectFullText(tester, address);
    expect(
      tester.getRect(name).right,
      lessThanOrEqualTo(TestViewports.compactWidth.width),
    );
    expect(
      tester.getRect(address).bottom,
      lessThan(tester.getRect(find.text('확인')).top),
    );
    expect(tester.takeException(), isNull);
  });

  for (final reduced in [false, true]) {
    testWidgets('320 폭의 200% 글자에서 긴 결과를 표시하고 세션 변경 시 정리한다 (모션 축소 $reduced)', (
      tester,
    ) async {
      await configureTextLayout(tester, scale: 2);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: reduced);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final source = _InvitationDataSource(waitForDecision: true);
      const place = '우리집베란다식물정원';
      await _pumpPage(
        tester,
        viewport: TestViewports.compactWidth,
        scopeBuilder: (child) => ProviderScope(
          overrides: [
            authenticatedUserDataSession,
            useRemoteApiProvider.overrideWithValue(true),
            friendRemoteDataSourceProvider.overrideWithValue(source),
            remotePlaceInvitationsProvider.overrideWith(
              (ref) async => const [
                PlaceInvitation(
                  id: '41',
                  friendId: 41,
                  inviterName: '초록',
                  placeName: place,
                  address: '서울시 성북구',
                  avatarAsset: AppImageAssets.leafAvatarPlaceholder,
                ),
              ],
            ),
          ],
          child: child,
        ),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(PlaceInvitationsPage)),
      );
      final actions = find.byKey(const ValueKey('invitation-actions-41'));
      final width = tester.getSize(actions).width;
      await tester.tap(find.bySemanticsLabel('$place 확인'));
      await tester.pump();
      expect(find.bySemanticsLabel('$place 요청 처리 중'), findsOneWidget);
      expect(
        find.byType(CircularProgressIndicator),
        reduced ? findsNothing : findsOneWidget,
      );
      expect(
        find.byIcon(Icons.hourglass_empty),
        reduced ? findsOneWidget : findsNothing,
      );
      expect(tester.getSize(actions).width, width);
      source.completeDecision();
      await tester.pump();
      await tester.pumpAndSettle();
      const message = '$place에서 함께 해보세요:)';
      expectFullText(tester, find.text(message));
      expect(tester.getSize(actions).width, width);
      expect(find.bySemanticsLabel(message), findsOneWidget);
      container.read(userDataSessionProvider.notifier).start();
      await tester.pump();
      expect(find.text(message), findsNothing);
      await tester.pump(const Duration(seconds: 2));
      expect(find.bySemanticsLabel('$place 확인'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('장소 친구 요청 기본 화면을 Figma 항목과 버튼으로 표시한다', (
    WidgetTester tester,
  ) async {
    await _pumpPage(tester);

    expect(find.text('장소 친구 요청'), findsOneWidget);
    expect(find.text('초대받은 장소'), findsNothing);
    expect(find.text('커먼맘'), findsNWidgets(2));
    expect(find.text('도라에몽'), findsOneWidget);
    expect(find.text('스윗홈_욕실'), findsOneWidget);
    expect(find.text('스윗홈_베란다'), findsOneWidget);
    expect(find.text('낫 스윗 회사_중앙'), findsOneWidget);
    expect(find.text('서울시 노원구 광운로 20'), findsNWidgets(2));
    expect(find.text('서울시 강남구 커먼로 55'), findsOneWidget);
    expect(find.text('확인'), findsNWidgets(3));
    expect(find.text('삭제'), findsNWidgets(3));
    expect(
      tester.getSize(find.bySemanticsLabel('스윗홈_욕실 확인')),
      const Size(
        AppSizes.placeInvitationActionButtonMaxWidth,
        AppSizes.placeInvitationActionButtonHeight,
      ),
    );
  });

  testWidgets('확인과 삭제 버튼을 누르면 fixture 항목별 결과 상태로 분기한다', (
    WidgetTester tester,
  ) async {
    await _pumpPage(tester);

    await tester.tap(find.bySemanticsLabel('스윗홈_욕실 삭제'));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('요청 삭제됨'), findsOneWidget);
    expect(find.text('스윗홈_욕실'), findsNothing);
    expect(find.text('확인'), findsNWidgets(2));
    expect(find.text('삭제'), findsNWidgets(2));

    await tester.tap(find.bySemanticsLabel('스윗홈_베란다 확인'));
    await tester.pump();

    expect(find.text('스윗홈_베란다에서 함께 해보세요:)'), findsOneWidget);
    expect(find.text('스윗홈_베란다'), findsNothing);
    expect(find.text('낫 스윗 회사_중앙'), findsOneWidget);
    expect(find.text('확인'), findsOneWidget);
    expect(find.text('삭제'), findsOneWidget);
  });

  testWidgets('compact 폭에서도 초대 action button을 overflow 없이 표시한다', (
    WidgetTester tester,
  ) async {
    final buttonWidths = <double>[];

    for (final viewport in [TestViewports.compactWidth, const Size(360, 800)]) {
      await _pumpPage(tester, viewport: viewport);

      expect(tester.takeException(), isNull, reason: '$viewport viewport');
      final buttonWidth = tester
          .getSize(find.bySemanticsLabel('스윗홈_욕실 확인'))
          .width;
      buttonWidths.add(buttonWidth);
      expect(
        buttonWidth,
        inInclusiveRange(
          AppSizes.placeInvitationActionButtonMinWidth,
          AppSizes.placeInvitationActionButtonMaxWidth,
        ),
      );
    }

    expect(buttonWidths.first, lessThan(buttonWidths.last));
  });

  testWidgets('원격 목록을 조회하는 동안 loading 상태를 표시한다', (WidgetTester tester) async {
    final loading = Completer<List<PlaceInvitation>>();

    await _pumpPage(
      tester,
      settle: false,
      scopeBuilder: (child) => ProviderScope(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          remotePlaceInvitationsProvider.overrideWith((ref) => loading.future),
        ],
        child: child,
      ),
    );
    await tester.pump();

    expect(find.text('친구 요청을 불러오고 있어요'), findsOneWidget);
  });

  testWidgets('원격 요청이 없으면 empty 상태를 표시한다', (WidgetTester tester) async {
    await _pumpPage(
      tester,
      scopeBuilder: (child) => ProviderScope(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          remotePlaceInvitationsProvider.overrideWith((ref) async => const []),
        ],
        child: child,
      ),
    );

    expect(find.text('받은 장소 요청이 없어요'), findsOneWidget);
  });

  testWidgets('원격 목록 조회 실패는 재시도 가능한 error 상태를 표시한다', (
    WidgetTester tester,
  ) async {
    await _pumpPage(
      tester,
      scopeBuilder: (child) => ProviderScope(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          remotePlaceInvitationsProvider.overrideWith(
            (ref) => Future.error(StateError('load failed')),
          ),
        ],
        child: child,
      ),
    );

    expect(find.text('친구 요청을 불러오지 못했어요'), findsOneWidget);
    expect(find.text('다시 시도'), findsOneWidget);
  });

  for (final code in ['P101', 'U101']) {
    testWidgets('목록 갱신 중 $code 오류는 재시도 후 유효한 요청과 배지만 복원한다', (tester) async {
      final source = _RefreshDataSource(code);
      final container = ProviderContainer(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          friendRemoteDataSourceProvider.overrideWithValue(source),
        ],
      );
      addTearDown(container.dispose);
      final badge = container.listen(
        placeInvitationRequestCountProvider,
        (_, _) {},
      );
      addTearDown(badge.close);
      await _pumpPage(
        tester,
        scopeBuilder: (child) =>
            UncontrolledProviderScope(container: container, child: child),
      );
      expect(badge.read().requireValue, 2);
      expect(find.text('이전 정원'), findsOneWidget);

      container.invalidate(remotePlaceInvitationsProvider);
      await tester.pumpAndSettle();
      expect(source.calls, 2);
      expect(badge.read().hasError, isTrue);
      expect(badge.read().hasValue, isFalse);
      expect(find.text('친구 요청을 불러오지 못했어요'), findsOneWidget);
      expect(find.text('받은 장소 요청이 없어요'), findsNothing);
      expect(find.text('확인'), findsNothing);
      expect(find.text('삭제'), findsNothing);

      await tester.tap(find.text('다시 시도'));
      await tester.pumpAndSettle();
      expect(source.calls, 3);
      expect(badge.read().requireValue, 1);
      expect(find.text('이전 정원'), findsNothing);
      expect(find.text('거실 정원'), findsOneWidget);
      expect(source.acceptedFriendId, isNull);
      expect(source.deletedFriendId, isNull);

      if (code == 'P101') {
        await tester.tap(find.bySemanticsLabel('거실 정원 확인'));
      } else {
        await tester.tap(find.bySemanticsLabel('거실 정원 삭제'));
      }
      await tester.pumpAndSettle();
      expect(source.acceptedFriendId, code == 'P101' ? 41 : null);
      expect(source.deletedFriendId, code == 'U101' ? 41 : null);
      expect(badge.read().requireValue, 0);
      await _expectResultAndRemoval(tester, accepted: code == 'P101');
    });
  }

  for (final accept in [true, false]) {
    final action = accept ? '확인' : '삭제';
    testWidgets('계정 교체 직후 이전 초대의 $action 콜백을 무시하고 새 요청만 처리한다', (tester) async {
      if (!accept) {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
      }
      final source = _InvitationDataSource();
      await _pumpPage(
        tester,
        scopeBuilder: (child) => ProviderScope(
          overrides: [
            authenticatedUserDataSession,
            useRemoteApiProvider.overrideWithValue(true),
            friendRemoteDataSourceProvider.overrideWithValue(source),
          ],
          child: child,
        ),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(PlaceInvitationsPage)),
        listen: false,
      );
      final item = find.byType(PlaceInvitationListItem);
      final old = tester.widget<PlaceInvitationListItem>(item);
      expect(old.invitation.friendId, 41);
      final callback = accept ? old.onAccept : old.onDelete;

      source.friendId = 42;
      container.read(userDataSessionProvider.notifier).start();
      callback();
      await tester.pumpAndSettle();
      expect(source.acceptedFriendId, isNull);
      expect(source.deletedFriendId, isNull);
      expect(
        tester.widget<PlaceInvitationListItem>(item).invitation.friendId,
        42,
      );

      await tester.tap(find.bySemanticsLabel('거실 정원 $action'));
      await tester.pumpAndSettle();
      expect(source.acceptedFriendId, accept ? 42 : null);
      expect(source.deletedFriendId, accept ? null : 42);
      await _expectResultAndRemoval(tester, accepted: accept);
    });
  }

  testWidgets('원격 요청을 수락하는 동안 중복 action을 막고 성공 후 제거한다', (
    WidgetTester tester,
  ) async {
    final dataSource = _InvitationDataSource(
      waitForDecision: true,
      senderImageUrl: 'images/user/profile.png',
    );

    await _pumpPage(
      tester,
      scopeBuilder: (child) => ProviderScope(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          friendRemoteDataSourceProvider.overrideWithValue(dataSource),
        ],
        child: child,
      ),
    );

    expect(
      find.image(const AssetImage(AppImageAssets.leafAvatarPlaceholder)),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Image && widget.image is NetworkImage,
      ),
      findsNothing,
    );
    await tester.tap(find.bySemanticsLabel('거실 정원 확인'));
    await tester.pump();

    expect(find.bySemanticsLabel('거실 정원 요청 처리 중'), findsOneWidget);
    expect(find.bySemanticsLabel('거실 정원 확인'), findsNothing);
    expect(find.byIcon(Icons.arrow_back_ios_new), findsNothing);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pump();

    dataSource.completeDecision();
    await tester.pumpAndSettle();

    expect(dataSource.acceptedFriendId, 41);
    expect(find.byIcon(Icons.arrow_back_ios_new), findsOneWidget);
    expect(find.text('거실 정원'), findsNothing);
    await _expectResultAndRemoval(tester, accepted: true);
  });

  testWidgets('마지막 요청이 이미 사라졌으면 목록을 비우고 이유를 표시한다', (tester) async {
    final dataSource = _InvitationDataSource();
    await _pumpPage(
      tester,
      scopeBuilder: (child) => ProviderScope(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          friendRemoteDataSourceProvider.overrideWithValue(dataSource),
        ],
        child: child,
      ),
    );

    dataSource._resolved = true;
    await tester.tap(find.bySemanticsLabel('거실 정원 삭제'));
    await tester.pumpAndSettle();

    expect(find.text('거실 정원'), findsNothing);
    expect(find.text('받은 장소 요청이 없어요'), findsOneWidget);
    expect(find.text('이미 처리되었거나 삭제된 친구 요청이에요'), findsOneWidget);
  });

  testWidgets('받은 요청 삭제 실패는 요청과 사용자용 오류를 유지한다', (WidgetTester tester) async {
    final dataSource = _InvitationDataSource(shouldFailDecision: true);

    await _pumpPage(
      tester,
      scopeBuilder: (child) => ProviderScope(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          friendRemoteDataSourceProvider.overrideWithValue(dataSource),
        ],
        child: child,
      ),
    );

    await tester.tap(find.bySemanticsLabel('거실 정원 삭제'));
    await tester.pumpAndSettle();

    expect(dataSource.deletedFriendId, 41);
    expect(find.text('친구 요청을 처리하지 못했어요'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back_ios_new), findsOneWidget);
    expect(find.text('거실 정원'), findsOneWidget);
    expect(find.bySemanticsLabel('거실 정원 삭제'), findsOneWidget);
  });
}

Future<void> _expectResultAndRemoval(
  WidgetTester tester, {
  required bool accepted,
}) async {
  final result = accepted ? '거실 정원에서 함께 해보세요:)' : '요청 삭제됨';
  expect(find.text(result), findsOneWidget);
  expect(
    find.bySemanticsLabel(accepted ? result : '거실 정원 요청 삭제됨'),
    findsOneWidget,
  );
  expect(find.bySemanticsLabel('거실 정원 확인'), findsNothing);
  expect(find.bySemanticsLabel('거실 정원 요청 처리 중'), findsNothing);
  await tester.pump(const Duration(milliseconds: 1500));
  await tester.pumpAndSettle();
  expect(find.text(result), findsNothing);
  expect(find.text('받은 장소 요청이 없어요'), findsOneWidget);
}

Future<void> _pumpPage(
  WidgetTester tester, {
  Size viewport = TestViewports.reference,
  Widget Function(Widget child)? scopeBuilder,
  bool settle = true,
}) async {
  configureTestViewport(tester, viewport);

  const page = MaterialApp(home: PlaceInvitationsPage());
  final scopedPage =
      scopeBuilder?.call(page) ?? const ProviderScope(child: page);

  await tester.pumpWidget(scopedPage);
  if (settle) {
    await tester.pumpAndSettle();
  }
}

class _InvitationDataSource extends FriendRemoteDataSource {
  _InvitationDataSource({
    this.senderImageUrl,
    this.waitForDecision = false,
    this.shouldFailDecision = false,
  }) : super(Dio());

  final String? senderImageUrl;
  final bool waitForDecision;
  final bool shouldFailDecision;
  final Completer<void> _decisionCompleter = Completer<void>();
  int friendId = 41;
  int? acceptedFriendId;
  int? deletedFriendId;
  bool _resolved = false;

  @override
  Future<Object?> getRequestsRaw() async {
    return {
      'result': {
        'requests': _resolved
            ? <Object?>[]
            : <Object?>[
                {
                  'friendId': friendId,
                  'senderName': '커먼맘',
                  'senderImgUrl': senderImageUrl,
                  'placeCode': 'place-code',
                  'placeName': '거실 정원',
                  'placeAddress': '서울시 노원구',
                  'status': 'PENDING',
                },
              ],
      },
    };
  }

  @override
  Future<void> acceptRequest(FriendDecisionRequest request) async {
    acceptedFriendId = request.friendId;
    await _resolve();
  }

  @override
  Future<void> deleteRequest(FriendDecisionRequest request) {
    deletedFriendId = request.friendId;
    return _resolve();
  }

  Future<void> _resolve() async {
    if (_resolved) {
      throw const ApiException(
        statusCode: 404,
        code: 'F201',
        message: 'not found',
      );
    }
    if (shouldFailDecision) {
      throw StateError('decision failed');
    }
    if (waitForDecision) {
      await _decisionCompleter.future;
    }
    _resolved = true;
  }

  void completeDecision() {
    if (!_decisionCompleter.isCompleted) {
      _decisionCompleter.complete();
    }
  }
}

class _RefreshDataSource extends _InvitationDataSource {
  _RefreshDataSource(this.code);
  final String code;
  int calls = 0;

  @override
  Future<Object?> getRequestsRaw() async {
    calls++;
    if (calls == 2) {
      throw ApiException(statusCode: 404, code: code, message: 'not found');
    }
    if (calls != 1) return super.getRequestsRaw();
    return {
      'result': {
        'requests': [
          for (final id in [41, 42])
            {
              'friendId': id,
              'senderName': id == 41 ? '커먼맘' : '친구',
              'placeCode': id == 41 ? 'place-code' : 'old-code',
              'placeName': id == 41 ? '거실 정원' : '이전 정원',
              'placeAddress': '서울시 노원구',
              'status': 'PENDING',
            },
        ],
      },
    };
  }
}
