import 'dart:async';

import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/friend/data/datasources/friend_remote_data_source.dart';
import 'package:commonplant_frontend/features/friend/data/dtos/friend_requests.dart';
import 'package:commonplant_frontend/features/friend/data/repositories/friend_repository.dart';
import 'package:commonplant_frontend/features/place/presentation/pages/place_friend_add_page.dart';
import 'package:commonplant_frontend/features/place/presentation/widgets/place_friend_candidate_list.dart';
import 'package:commonplant_frontend/features/user/data/datasources/user_remote_data_source.dart';
import 'package:commonplant_frontend/features/user/data/repositories/user_repository.dart';
import 'package:commonplant_frontend/features/user/domain/entities/user_profile.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../../helpers/form_retry.dart';
import '../../../../helpers/text_layout.dart';
import '../../../../helpers/user_data_session.dart';

void main() {
  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets('좁은 화면에서 친구 추가와 건너뛰기를 모두 표시한다 ($scale)', (tester) async {
      await configureTextLayout(tester, scale: scale);
      await tester.pumpWidget(_friendAddApp());

      final title = find.text('친구 추가');
      final skip = find.text('건너뛰기');
      expectFullText(tester, title);
      expectFullText(tester, skip);
      expect(tester.getRect(title).right, lessThan(tester.getRect(skip).left));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('글자를 확대해도 선택한 친구 이름을 읽고 해제할 수 있다', (tester) async {
    await configureTextLayout(tester, scale: 2);
    await tester.pumpWidget(_friendAddApp());
    await tester.enterText(find.byType(TextField), '커먼');
    await tester.pumpAndSettle();
    await tester.tap(find.text('커먼맘'));
    await tester.pumpAndSettle();

    final mark = find.byKey(const ValueKey('selected-friend-friend-1'));
    final name = find.descendant(of: mark, matching: find.text('커먼맘'));
    expectFullText(tester, name);
    expect(
      tester.getRect(name).bottom,
      lessThanOrEqualTo(tester.getRect(mark).bottom),
    );
    expect(tester.takeException(), isNull);
    await tester.tap(
      find.byKey(const ValueKey('selected-friend-remove-friend-1')),
    );
    await tester.pumpAndSettle();
    expect(mark, findsNothing);
  });

  testWidgets('동명이인 중 새로 선택한 ID의 체크만 그리며 완료 전에는 발송하지 않는다', (tester) async {
    final repository = _RecordingFriendRepository();
    final harness = _friendAddRemoteRouterApp(
      userRepository: _StaticUserRepository(const [
        UserProfile(id: 'first', name: '초록'),
        UserProfile(id: 'second', name: '초록'),
      ]),
      friendRepository: repository,
      placeCode: 'garden',
    );
    addTearDown(harness.router.dispose);
    await tester.pumpWidget(harness.app);
    final field = find.byType(TextField);
    await tester.enterText(field, '초록');
    await tester.pumpAndSettle();
    final first = find.byKey(const ValueKey('first'));
    final second = find.byKey(const ValueKey('second'));
    expect(find.bySemanticsLabel('초록 선택 안됨'), findsNWidgets(2));
    await tester.tap(second);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(
      find.descendant(
        of: first,
        matching: find.byIcon(Icons.radio_button_unchecked),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: second, matching: find.byIcon(Icons.check_rounded)),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('초록 선택됨'), findsOneWidget);
    expect(find.bySemanticsLabel('초록 선택 안됨'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('selected-friend-second')),
      findsOneWidget,
    );
    await tester.pumpAndSettle();
    await tester.enterText(field, '초');
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: second, matching: find.byIcon(Icons.check_circle)),
      findsOneWidget,
    );
    await tester.tap(first);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('초록 선택됨'), findsNWidgets(2));
    expect(repository.sendCalls, 0);
    await tester.tap(second);
    // 중간 빌드 전에도 제출은 최종 선택 ID만 읽어야 한다.
    await tester.tap(find.widgetWithText(FilledButton, '완료'));
    await tester.pumpAndSettle();
    expect(repository.sendCalls, 1);
    expect(repository.latestRequest?.receiverNanoIds, ['first']);
  });

  testWidgets('친구 추가 기본 화면은 검색 전 결과 없이 액션을 표시한다', (WidgetTester tester) async {
    await tester.pumpWidget(_friendAddApp());

    expect(find.text('친구 추가'), findsOneWidget);
    expect(find.text('건너뛰기'), findsOneWidget);
    expect(find.text('닉네임 검색'), findsOneWidget);
    expect(find.text('취소'), findsOneWidget);
    expect(find.text('완료'), findsOneWidget);
    expect(find.text('커먼맘'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('친구 닉네임 검색 후 결과를 선택할 수 있다', (WidgetTester tester) async {
    await tester.pumpWidget(_friendAddApp());

    await tester.enterText(find.byType(TextField), '커먼');
    await tester.pumpAndSettle();

    expect(find.text('커먼맘'), findsOneWidget);
    expect(find.text('커먼인척'), findsOneWidget);
    expect(find.text('커먼일뻔'), findsOneWidget);
    expect(find.text('커먼일지도'), findsOneWidget);
    expect(find.text('커먼 파파'), findsOneWidget);
    expect(find.byIcon(Icons.radio_button_unchecked), findsNWidgets(5));

    await tester.tap(find.text('커먼맘'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('selected-friend-friend-1')),
      findsOneWidget,
    );
    expect(find.text('커먼맘'), findsNWidgets(2));
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(find.byIcon(Icons.radio_button_unchecked), findsNWidgets(4));
    expect(tester.takeException(), isNull);
  });

  for (final reduced in [false, true]) {
    testWidgets('첫 선택과 중간·마지막 해제 시 높이와 간격만 바뀌고 검색 포커스를 유지한다 (모션 축소 $reduced)', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: reduced);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.pumpWidget(_friendAddApp());
      final field = find.byType(TextField);
      await tester.enterText(field, '커먼');
      await tester.pumpAndSettle();
      final focus = tester.widget<TextField>(field).focusNode!;
      expect(focus.hasFocus, isTrue);
      double top() => tester.getTopLeft(field).dy;
      final initial = top();
      Finder row(int id) => find.byKey(ValueKey('friend-$id'));
      Finder selected(int id) =>
          find.byKey(ValueKey('selected-friend-friend-$id'));
      Finder remove(int id) =>
          find.byKey(ValueKey('selected-friend-remove-friend-$id'));
      await tester.tap(row(1));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 55));
      final midway = top();
      await tester.pumpAndSettle();
      final expanded = top();
      expect(expanded, greaterThan(initial));
      expect(
        midway,
        reduced ? equals(expanded) : inExclusiveRange(initial, expanded),
      );
      expect(focus.hasFocus, isTrue);
      for (final id in [2, 3]) {
        await tester.tap(row(id));
        await tester.pumpAndSettle();
      }
      final formerX = tester.getTopLeft(selected(2)).dx;
      final start = tester.getTopLeft(selected(3)).dx;
      await tester.tap(remove(2));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(remove(2), findsNothing);
      expect(find.bySemanticsLabel('커먼인척 선택 안됨'), findsOneWidget);
      expect(
        tester.getTopLeft(selected(3)).dx,
        reduced ? equals(formerX) : inExclusiveRange(formerX, start),
      );
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(selected(3)).dx, formerX);
      expect(top(), expanded);
      await tester.tap(row(3));
      await tester.pumpAndSettle();
      await tester.tap(remove(1));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(
        top(),
        reduced ? equals(initial) : inExclusiveRange(initial, expanded),
      );
      await tester.pumpAndSettle();
      expect(top(), initial);
      expect(focus.hasFocus, isTrue);
      expect(tester.widget<TextField>(field).controller!.text, '커먼');
      expect(find.byIcon(Icons.check_circle), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('중간·마지막 친구의 연속 해제와 재선택도 중복 없이 마지막 순서를 보낸다', (tester) async {
    final repository = _RecordingFriendRepository();
    final harness = _friendAddRemoteRouterApp(
      userRepository: _StaticUserRepository([
        for (final id in ['a', 'b', 'c']) UserProfile(id: id, name: '친구 $id'),
      ]),
      friendRepository: repository,
      placeCode: 'place',
    );
    addTearDown(harness.router.dispose);
    await tester.pumpWidget(harness.app);
    await tester.enterText(find.byType(TextField), '친구');
    await tester.pumpAndSettle();
    final selected = <String>{};
    for (final id in ['a', 'b', 'c', 'b', 'c', 'b', 'a', 'a']) {
      if (!selected.add(id)) selected.remove(id);
      await tester.tap(find.byKey(ValueKey(id)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 35));
      expect(
        find.byKey(ValueKey('selected-friend-$id')),
        selected.contains(id) ? findsOneWidget : findsNothing,
      );
    }
    await tester.pumpAndSettle();
    final b = find.byKey(const ValueKey('selected-friend-b'));
    final a = find.byKey(const ValueKey('selected-friend-a'));
    expect(tester.getTopLeft(b).dx, lessThan(tester.getTopLeft(a).dx));
    expect(find.byKey(const ValueKey('selected-friend-c')), findsNothing);
    expect(repository.sendCalls, 0);
    await tester.tap(find.text('완료'));
    await tester.pumpAndSettle();
    expect(repository.latestRequest?.receiverNanoIds, ['b', 'a']);
    expect(repository.sendCalls, 1);
  });

  testWidgets('작은 화면의 긴 이름과 사진 오류에서도 가로 스크롤한 친구를 해제할 수 있다', (tester) async {
    await configureTextLayout(tester, scale: 2);
    final peers = [
      for (var i = 0; i < 5; i++)
        UserProfile(
          id: 'u$i',
          name: '매우긴닉네임의친구$i',
          imgUrl: 'https://example.invalid/user-$i.png',
        ),
    ];
    await tester.pumpWidget(_friendAddRemoteApp(_StaticUserRepository(peers)));
    final field = find.byType(TextField);
    await tester.enterText(field, '친구');
    await tester.pumpAndSettle();
    for (final peer in peers) {
      final candidate = find.byKey(ValueKey(peer.id));
      await tester.ensureVisible(candidate);
      await tester.pumpAndSettle();
      await tester.tap(candidate);
      await tester.pumpAndSettle();
    }
    final list = find.byType(AnimatedList);
    await tester.drag(list, const Offset(-380, 0));
    await tester.pumpAndSettle();
    final last = find.byKey(const ValueKey('selected-friend-remove-u4'));
    expect(last.hitTestable(), findsOneWidget);
    final scroll = Scrollable.of(tester.element(last)).position;
    expect(scroll.pixels, greaterThan(0));
    final offset = scroll.pixels;
    await tester.enterText(field, '친구4');
    await tester.pumpAndSettle();
    expect(scroll.pixels, offset);
    expect(
      tester
          .getRect(list)
          .contains(tester.getTopRight(last) - const Offset(1, -1)),
      isTrue,
    );
    await tester.tap(last);
    await tester.pumpAndSettle();
    expect(last, findsNothing);
    expect(scroll.pixels, greaterThan(0));
    expect(tester.widget<TextField>(field).controller!.text, '친구4');
    expect(tester.takeException(), isNull);
  });

  testWidgets('선택된 친구 마크 삭제 버튼으로 선택을 해제한다', (WidgetTester tester) async {
    await tester.pumpWidget(_friendAddApp());

    await tester.enterText(find.byType(TextField), '커먼');
    await tester.pumpAndSettle();

    await tester.tap(find.text('커먼일뻔'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('selected-friend-friend-3')),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.check_circle), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('selected-friend-remove-friend-3')),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('selected-friend-friend-3')),
      findsNothing,
    );
    expect(find.byIcon(Icons.check_circle), findsNothing);
    expect(find.byIcon(Icons.radio_button_unchecked), findsNWidgets(5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('remote 검색 중에는 로딩 안내를 표시한다', (WidgetTester tester) async {
    await tester.pumpWidget(_friendAddRemoteApp(_PendingUserRepository()));

    await tester.enterText(find.byType(TextField), '커먼');
    await tester.pump();

    expect(find.text('사용자를 검색하고 있어요'), findsOneWidget);
    expect(find.text('커먼맘'), findsNothing);
  });

  testWidgets('remote 검색 결과가 없으면 empty 안내를 표시한다', (WidgetTester tester) async {
    await tester.pumpWidget(
      _friendAddRemoteApp(_StaticUserRepository(const [])),
    );

    await tester.enterText(find.byType(TextField), '없는친구');
    await tester.pumpAndSettle();

    expect(find.text('검색 결과가 없어요'), findsOneWidget);
    expect(find.text('다른 닉네임으로 검색해 주세요'), findsOneWidget);
  });

  testWidgets('remote 검색 실패는 재시도 후 결과를 표시한다', (WidgetTester tester) async {
    final repository = _RetryUserRepository();

    await tester.pumpWidget(_friendAddRemoteApp(repository));

    await tester.enterText(find.byType(TextField), '커먼');
    await tester.pump();
    await tester.pump();

    expect(find.text('사용자 검색에 실패했어요'), findsOneWidget);
    expect(find.text('다시 시도'), findsOneWidget);

    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();

    expect(repository.searchCalls, 2);
    expect(find.text('커먼맘'), findsOneWidget);
    expect(find.text('사용자 검색에 실패했어요'), findsNothing);
  });

  testWidgets('remote 검색 결과를 선택할 수 있다', (WidgetTester tester) async {
    await tester.pumpWidget(
      _friendAddRemoteApp(
        _StaticUserRepository(const [UserProfile(id: 'user-1', name: '커먼맘')]),
      ),
    );

    await tester.enterText(find.byType(TextField), '커먼');
    await tester.pumpAndSettle();
    await tester.tap(find.text('커먼맘'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('selected-friend-user-1')),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
  });

  testWidgets('계정이 바뀌면 친구 검색 입력과 선택을 지우고 새 검색어만 조회한다', (tester) async {
    final repository = _KeywordUserRepository();
    await tester.pumpWidget(_friendAddRemoteApp(repository));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(PlaceFriendAddPage)),
      listen: false,
    );
    final field = find.byType(TextField);
    await tester.enterText(field, '민지');
    await tester.pumpAndSettle();
    await tester.tap(find.text('민지의 정원'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(repository.queries, ['민지']);

    container.read(userDataSessionProvider.notifier).start();
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, isEmpty);
    expect(find.text('민지의 정원'), findsNothing);
    expect(find.byIcon(Icons.check_circle), findsNothing);

    await tester.enterText(field, '지수');
    await tester.pumpAndSettle();
    expect(repository.queries, ['민지', '지수']);
    expect(find.text('지수의 정원'), findsOneWidget);
    expect(find.text('민지의 정원'), findsNothing);
  });

  for (final action in ['완료', '후보 선택', '검색']) {
    testWidgets('계정 교체 직후 이전 친구 추가 화면의 $action 콜백을 무시한다', (tester) async {
      final users = _KeywordUserRepository();
      final invitations = _RecordingFriendRepository();
      final harness = _friendAddRemoteRouterApp(
        userRepository: users,
        friendRepository: invitations,
        placeCode: 'old-place',
      );
      addTearDown(harness.router.dispose);
      await tester.pumpWidget(harness.app);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(PlaceFriendAddPage)),
        listen: false,
      );
      final field = find.byType(TextField);
      await tester.enterText(field, '민지');
      await tester.pumpAndSettle();
      await tester.tap(find.text('민지의 정원'));
      await tester.pumpAndSettle();
      await tester.enterText(field, '서윤');
      await tester.pumpAndSettle();
      expect(find.text('민지의 정원'), findsOneWidget);
      expect(find.text('서윤의 정원'), findsOneWidget);
      final complete = tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, '완료'))
          .onPressed!;
      final candidates = tester.widget<PlaceFriendCandidateList>(
        find.byType(PlaceFriendCandidateList),
      );
      final search = tester.widget<TextField>(field).onChanged!;

      // 계정 교체 직후 아직 이전 프레임의 버튼과 입력 콜백이 남아 있다.
      container.read(userDataSessionProvider.notifier).start();
      switch (action) {
        case '완료':
          complete();
        case '후보 선택':
          candidates.onToggle!(candidates.friends.single);
        case '검색':
          search('서윤이');
      }
      await tester.pumpAndSettle();

      expect(invitations.sendCalls, 0);
      expect(users.queries, ['민지', '서윤']);
      expect(find.byType(PlaceFriendAddPage), findsOneWidget);
      expect(tester.widget<TextField>(field).controller!.text, isEmpty);
      expect(find.text('민지의 정원'), findsNothing);
      expect(find.text('서윤의 정원'), findsNothing);
      expect(find.byType(PlaceFriendCandidateList), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
    });
  }

  for (final failFirst in [false, true]) {
    testWidgets(
      failFirst
          ? '친구 요청 실패 안내가 떠 있어도 선택을 유지하고 즉시 재시도한다'
          : '완료하면 선택한 친구 ID와 장소 코드로 요청하고 홈으로 이동한다',
      (WidgetTester tester) async {
        final repository = _RecordingFriendRepository()..failFirst = failFirst;
        final harness = _friendAddRemoteRouterApp(
          userRepository: _StaticUserRepository(const [
            UserProfile(id: 'user-1', name: '커먼맘'),
          ]),
          friendRepository: repository,
          placeCode: 'place-code',
        );
        addTearDown(harness.router.dispose);
        await tester.pumpWidget(harness.app);

        await tester.enterText(find.byType(TextField), '커먼');
        await tester.pumpAndSettle();
        await tester.tap(find.text('커먼맘'));
        await tester.pumpAndSettle();
        final button = find.widgetWithText(FilledButton, '완료');
        await tester.tap(button);
        await tester.pumpAndSettle();

        expect(repository.sendCalls, 1);
        expect(repository.latestRequest?.receiverNanoIds, ['user-1']);
        expect(repository.latestRequest?.placeCode, 'place-code');
        if (failFirst) {
          expect(find.text('친구 요청을 보내지 못했어요'), findsOneWidget);
          expect(
            find.byKey(const ValueKey('selected-friend-user-1')),
            findsOneWidget,
          );
          await tapRetryDuringSnackBar(tester, button);
          expect(repository.sendCalls, 2);
          expect(find.byType(SnackBar), findsNothing);
          expect(repository.latestRequest?.receiverNanoIds, ['user-1']);
          expect(repository.latestRequest?.placeCode, 'place-code');
        }
        expect(find.text('홈 완료'), findsOneWidget);
      },
    );
  }

  testWidgets('건너뛰기는 선택 항목을 전송하지 않고 홈으로 이동한다', (WidgetTester tester) async {
    final repository = _RecordingFriendRepository();
    final harness = _friendAddRemoteRouterApp(
      userRepository: _StaticUserRepository(const [
        UserProfile(id: 'user-1', name: '커먼맘'),
      ]),
      friendRepository: repository,
      placeCode: 'place-code',
    );
    addTearDown(harness.router.dispose);
    await tester.pumpWidget(harness.app);

    await tester.enterText(find.byType(TextField), '커먼');
    await tester.pumpAndSettle();
    await tester.tap(find.text('커먼맘'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('건너뛰기'));
    await tester.pumpAndSettle();

    expect(repository.latestRequest, isNull);
    expect(find.text('홈 완료'), findsOneWidget);
  });

  testWidgets('친구 요청을 보내는 동안 뒤로가기와 취소·건너뛰기를 막는다', (tester) async {
    final pending = Completer<void>();
    final dio = Dio();
    addTearDown(dio.close);
    var requests = 0;
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          requests++;
          await pending.future;
          handler.resolve(
            Response<Object?>(requestOptions: options, statusCode: 200),
          );
        },
      ),
    );
    final harness = _friendAddRemoteRouterApp(
      userRepository: _StaticUserRepository(const [
        UserProfile(id: 'user-1', name: '커먼맘'),
      ]),
      friendRepository: FriendRepository(FriendRemoteDataSource(dio)),
      placeCode: 'place-code',
    );
    addTearDown(harness.router.dispose);
    await tester.pumpWidget(harness.app);
    await tester.enterText(find.byType(TextField), '커먼');
    await tester.pumpAndSettle();
    await tester.tap(find.text('커먼맘'));
    await tester.pumpAndSettle();
    final candidate = tester.widget<PlaceFriendCandidateList>(
      find.byType(PlaceFriendCandidateList),
    );
    final remove = tester
        .widget<IconButton>(
          find.byKey(const ValueKey('selected-friend-remove-user-1')),
        )
        .onPressed!;
    await tester.tap(find.text('완료'));
    await tester.pump(Duration.zero);
    candidate.onToggle!(candidate.friends.single);
    remove();
    await tester.pump();
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
    expect(
      find.byKey(const ValueKey('selected-friend-user-1')),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(requests, 1);
    expect(find.byIcon(Icons.arrow_back_ios_new), findsNothing);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.tap(find.text('취소'));
    expect(find.text('건너뛰기').hitTestable(), findsNothing);
    await tester.tapAt(tester.getCenter(find.text('건너뛰기')));
    await tester.pump();
    expect(harness.router.state.uri.path, '/friends');
    pending.complete();
    await tester.pumpAndSettle();
    expect(requests, 1);
    expect(find.text('홈 완료'), findsOneWidget);
  });

  for (final failFirst in [false, true]) {
    testWidgets(
      failFirst
          ? '초대 실패 안내를 알림으로 연 상세에 띄우지 않고 복귀 후 같은 친구에게 재시도할 수 있다'
          : '초대 성공 시 알림으로 연 상세를 유지하고 복귀하면 중복 전송 없이 홈으로 이동한다',
      (tester) async {
        final pending = Completer<void>();
        final repository = _RecordingFriendRepository()
          ..firstSend = pending.future
          ..failFirst = failFirst;
        final harness = _friendAddRemoteRouterApp(
          userRepository: _StaticUserRepository(const [
            UserProfile(id: 'user-1', name: '커먼맘'),
          ]),
          friendRepository: repository,
          placeCode: 'place-code',
        );
        addTearDown(harness.router.dispose);
        await tester.pumpWidget(harness.app);
        await tester.enterText(find.byType(TextField), '커먼');
        await tester.pumpAndSettle();
        await tester.tap(find.text('커먼맘'));
        await tester.pumpAndSettle();
        final button = find.widgetWithText(FilledButton, '완료');
        await tester.tap(button);
        await tester.pump();
        expect(repository.sendCalls, 1);
        expect(repository.latestRequest?.receiverNanoIds, ['user-1']);

        unawaited(
          harness.router.push<void>(AppRoutePaths.plantDetailLocation('7')),
        );
        await tester.pumpAndSettle();
        expect(find.text('식물 상세'), findsOneWidget);
        pending.complete();
        await tester.pumpAndSettle();
        expect(find.text('식물 상세'), findsOneWidget);
        expect(find.byType(SnackBar), findsNothing);

        expect(await tester.binding.handlePopRoute(), isTrue);
        await tester.pumpAndSettle();
        expect(repository.sendCalls, 1);
        if (failFirst) {
          expect(
            find.byKey(const ValueKey('selected-friend-user-1')),
            findsOneWidget,
          );
          await tester.tap(button);
          await tester.pumpAndSettle();
          expect(repository.sendCalls, 2);
          expect(repository.latestRequest?.receiverNanoIds, ['user-1']);
          expect(repository.latestRequest?.placeCode, 'place-code');
        }
        expect(find.text('홈 완료'), findsOneWidget);
        expect(find.byType(SnackBar), findsNothing);
      },
    );
  }
}

Widget _friendAddApp() {
  return const ProviderScope(child: MaterialApp(home: PlaceFriendAddPage()));
}

Widget _friendAddRemoteApp(UserRepository repository) {
  return ProviderScope(
    overrides: [
      authenticatedUserDataSession,
      useRemoteApiProvider.overrideWithValue(true),
      userRepositoryProvider.overrideWithValue(repository),
    ],
    child: const MaterialApp(home: PlaceFriendAddPage()),
  );
}

({GoRouter router, Widget app}) _friendAddRemoteRouterApp({
  required UserRepository userRepository,
  required FriendRepository friendRepository,
  required String? placeCode,
}) {
  final router = GoRouter(
    initialLocation: '/friends',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const Scaffold(body: Text('홈 완료')),
      ),
      GoRoute(
        path: '/friends',
        builder: (context, state) => PlaceFriendAddPage(placeCode: placeCode),
      ),
      GoRoute(
        path: AppRoutePaths.plantDetail,
        builder: (context, state) => const Scaffold(body: Text('식물 상세')),
      ),
    ],
  );

  return (
    router: router,
    app: ProviderScope(
      overrides: [
        authenticatedUserDataSession,
        useRemoteApiProvider.overrideWithValue(true),
        userRepositoryProvider.overrideWithValue(userRepository),
        friendRepositoryProvider.overrideWithValue(friendRepository),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
}

class _KeywordUserRepository extends Fake implements UserRepository {
  final queries = <String>[];

  @override
  Future<List<UserProfile>> searchUsers(String keyword) async {
    queries.add(keyword);
    return [UserProfile(id: 'user-$keyword', name: '$keyword의 정원')];
  }
}

class _PendingUserRepository extends UserRepository {
  _PendingUserRepository() : super(UserRemoteDataSource(Dio()));

  final Completer<List<UserProfile>> _completer =
      Completer<List<UserProfile>>();

  @override
  Future<List<UserProfile>> searchUsers(String keyword) {
    return _completer.future;
  }
}

class _StaticUserRepository extends UserRepository {
  _StaticUserRepository(this.users) : super(UserRemoteDataSource(Dio()));

  final List<UserProfile> users;

  @override
  Future<List<UserProfile>> searchUsers(String keyword) async {
    return users;
  }
}

class _RetryUserRepository extends UserRepository {
  _RetryUserRepository() : super(UserRemoteDataSource(Dio()));

  int searchCalls = 0;

  @override
  Future<List<UserProfile>> searchUsers(String keyword) async {
    searchCalls++;

    if (searchCalls == 1) {
      throw StateError('network');
    }

    return const [UserProfile(id: 'user-1', name: '커먼맘')];
  }
}

class _RecordingFriendRepository extends FriendRepository {
  _RecordingFriendRepository() : super(FriendRemoteDataSource(Dio()));

  Future<void>? firstSend;
  bool failFirst = false;
  int sendCalls = 0;
  SendFriendRequest? latestRequest;

  @override
  Future<void> sendRequest(SendFriendRequest request) async {
    latestRequest = request;
    sendCalls++;
    if (sendCalls == 1 && firstSend != null) await firstSend;
    if (failFirst && sendCalls == 1) throw StateError('친구 요청 실패');
  }
}
