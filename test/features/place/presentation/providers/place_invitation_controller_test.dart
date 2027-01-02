import 'dart:async';

import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/friend/data/datasources/friend_remote_data_source.dart';
import 'package:commonplant_frontend/features/friend/data/dtos/friend_requests.dart';
import 'package:commonplant_frontend/features/friend/data/repositories/friend_repository.dart';
import 'package:commonplant_frontend/features/friend/domain/entities/friend_invitation.dart';
import 'package:commonplant_frontend/features/home/presentation/widgets/home_body.dart';
import 'package:commonplant_frontend/features/place/domain/entities/place_summary.dart';
import 'package:commonplant_frontend/features/place/place_feature_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/models/place_invitation.dart';
import 'package:commonplant_frontend/features/place/presentation/pages/place_invitations_page.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_invitation_controller.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_list_provider.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../../helpers/app_lifecycle.dart';
import '../../../../helpers/test_viewport.dart';
import '../../../../helpers/user_data_session.dart';

void main() {
  test('요청 수는 요청 목록의 loading 상태를 보존한다', () {
    final container = ProviderContainer(
      overrides: [
        placeInvitationsProvider.overrideWithValue(
          const AsyncLoading<List<PlaceInvitation>>(),
        ),
      ],
    );
    addTearDown(container.dispose);

    final count = container.read(placeInvitationRequestCountProvider);

    expect(count.isLoading, isTrue);
    expect(count.value, isNull);
  });

  test('요청 수는 요청 목록의 error 상태를 정상 0건으로 바꾸지 않는다', () {
    final error = StateError('요청 조회 실패');
    final container = ProviderContainer(
      overrides: [
        placeInvitationsProvider.overrideWithValue(
          AsyncError<List<PlaceInvitation>>(error, StackTrace.empty),
        ),
      ],
    );
    addTearDown(container.dispose);

    final count = container.read(placeInvitationRequestCountProvider);

    expect(count.hasError, isTrue);
    expect(count.error, same(error));
    expect(count.value, isNull);
  });

  test('fixture 초대를 수락하면 결과와 미처리 요청 수를 갱신한다', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await container
        .read(placeInvitationControllerProvider.notifier)
        .accept('invite-1');

    expect(
      container.read(placeInvitationControllerProvider).resultFor('invite-1'),
      PlaceInvitationResult.accepted,
    );
    expect(container.read(placeInvitationRequestCountProvider).value, 2);
  });

  test('fixture 초대를 삭제하면 deleted 결과를 저장한다', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await container
        .read(placeInvitationControllerProvider.notifier)
        .delete('invite-2');

    expect(
      container.read(placeInvitationControllerProvider).resultFor('invite-2'),
      PlaceInvitationResult.deleted,
    );
  });

  test('원격 요청을 수락하면 요청 PK를 전달하고 목록을 다시 조회한다', () async {
    final dataSource = _FakeFriendRemoteDataSource();
    final container = _remoteContainer(dataSource);
    addTearDown(container.dispose);

    await container.read(userPlaceSummariesProvider.future);
    await container.read(remotePlantListProvider.future);
    await container.read(remotePlaceInvitationsProvider.future);
    final invitation = container
        .read(placeInvitationsProvider)
        .requireValue
        .single;

    await container
        .read(placeInvitationControllerProvider.notifier)
        .accept(invitation.id, friendId: invitation.friendId);
    await container.read(remotePlaceInvitationsProvider.future);

    await container.read(userPlaceSummariesProvider.future);
    await container.read(remotePlantListProvider.future);
    expect([dataSource.placesReads, dataSource.plantReads], [2, 2]);
    expect(dataSource.acceptedFriendId, 41);
    expect(container.read(placeInvitationsProvider).requireValue, isEmpty);
    expect(container.read(placeInvitationRequestCountProvider).value, 0);
  });

  for (final switched in [false, true]) {
    final outcome = switched ? '새 계정의 목록을 유지한다' : '공유 장소와 식물을 갱신한다';
    test('초대 수락 도중 화면이 교체돼도 성공하면 $outcome', () async {
      final source = _FakeFriendRemoteDataSource()
        ..acceptBarrier = Completer<void>();
      final container = _remoteContainer(source);
      addTearDown(container.dispose);
      final provider = placeInvitationControllerProvider;
      final visit = container.listen(provider, (_, _) {});
      final request = (await container.read(
        remotePlaceInvitationsProvider.future,
      )).single;
      final pending = container
          .read(provider.notifier)
          .accept(request.id, friendId: request.friendId);
      expect(source.acceptCalls, 1);
      visit.close();
      await container.pump();
      if (switched) container.read(userDataSessionProvider.notifier).start();

      expect(await container.read(userPlaceSummariesProvider.future), isEmpty);
      expect(await container.read(remotePlantListProvider.future), isEmpty);
      source.acceptBarrier!.complete();
      await pending;
      await container.pump();

      final places = await container.read(userPlaceSummariesProvider.future);
      final plants = await container.read(remotePlantListProvider.future);
      expect(source.acceptCalls, 1);
      expect(source.acceptedFriendId, request.friendId);
      expect([
        source.placesReads,
        source.plantReads,
      ], switched ? [1, 1] : [2, 2]);
      if (switched) {
        expect(places, isEmpty);
        expect(plants, isEmpty);
      } else {
        expect(places.single.id, 'place-code');
        expect(plants.single.placeId, places.single.id);
      }
      expect(container.exists(provider), isFalse);
    });
  }

  test('받은 요청 삭제 후 목록과 배지만 갱신한다', () async {
    final dataSource = _FakeFriendRemoteDataSource();
    final container = _remoteContainer(dataSource);
    addTearDown(container.dispose);

    await container.read(userPlaceSummariesProvider.future);
    await container.read(remotePlantListProvider.future);
    final invitation = (await container.read(
      remotePlaceInvitationsProvider.future,
    )).single;
    expect(container.read(placeInvitationRequestCountProvider).value, 1);

    await container
        .read(placeInvitationControllerProvider.notifier)
        .delete(invitation.id, friendId: invitation.friendId);

    expect(dataSource.deletedFriendId, 41);
    expect(
      await container.read(remotePlaceInvitationsProvider.future),
      isEmpty,
    );
    expect(container.read(placeInvitationRequestCountProvider).value, 0);
    await container.read(userPlaceSummariesProvider.future);
    await container.read(remotePlantListProvider.future);
    expect([dataSource.placesReads, dataSource.plantReads], [1, 1]);
  });

  for (final timedOut in [true, false]) {
    final action = timedOut ? '수락 응답 유실 뒤 직접 재시도' : '이미 사라진 초대 수락';
    test('$action 시 F201이면 성공으로 간주하지 않고 장소·식물을 다시 조회한다', () async {
      final dataSource = _FakeFriendRemoteDataSource(
        timeoutAfterAcceptance: timedOut,
      );
      final container = _remoteContainer(dataSource);
      addTearDown(container.dispose);
      final badge = container.listen(
        placeInvitationRequestCountProvider,
        (_, _) {},
      );
      addTearDown(badge.close);
      final invitation = (await container.read(
        remotePlaceInvitationsProvider.future,
      )).single;
      expect(await container.read(userPlaceSummariesProvider.future), isEmpty);
      expect(await container.read(remotePlantListProvider.future), isEmpty);
      final controller = container.read(
        placeInvitationControllerProvider.notifier,
      );
      Future<void> accept() =>
          controller.accept(invitation.id, friendId: invitation.friendId);

      if (timedOut) {
        // 서버 반영 뒤 응답만 유실된다. 연속 탭과 자동 재전송으로 겹치지 않아야 한다.
        await Future.wait([accept(), accept()]);
        final failed = container.read(placeInvitationControllerProvider);
        expect(dataSource.acceptCalls, 1);
        expect(failed.isSubmitting(invitation.id), isFalse);
        expect(failed.resultFor(invitation.id), isNull);
        expect(failed.actionErrorMessage, '요청 시간이 초과됐어요. 다시 시도해 주세요.');
        expect(badge.read().requireValue, 1);
      } else {
        dataSource._resolved = true;
      }

      await accept();
      expect(dataSource.acceptCalls, timedOut ? 2 : 1);
      expect(
        await container.read(remotePlaceInvitationsProvider.future),
        isEmpty,
      );
      expect(badge.read().requireValue, 0);
      final state = container.read(placeInvitationControllerProvider);
      expect(state.resultFor(invitation.id), isNull);
      expect(state.isSubmitting(invitation.id), isFalse);
      expect(state.actionErrorMessage, '이미 처리되었거나 삭제된 친구 요청이에요');
      final places = await container.read(userPlaceSummariesProvider.future);
      final plants = await container.read(remotePlantListProvider.future);
      expect([dataSource.placesReads, dataSource.plantReads], [2, 2]);
      if (timedOut) {
        expect(places.single.id, 'place-code');
        expect(plants.single.placeId, places.single.id);
      } else {
        expect(places, isEmpty);
        expect(plants, isEmpty);
      }
    });
  }

  for (final timedOut in [true, false]) {
    testWidgets(
      timedOut
          ? '수락 응답 유실 후 재시도 없이 홈에 복귀해도 공유 장소와 식물을 한 번 갱신한다'
          : '수락이 403으로 거절되면 홈에 복귀해도 요청만 다시 확인한다',
      (tester) async {
        configureTestViewport(tester, TestViewports.reference);
        final dataSource = _FakeFriendRemoteDataSource(
          timeoutAfterAcceptance: timedOut,
          rejectAcceptance: !timedOut,
          senderImageUrl: null,
        );
        final container = _remoteContainer(dataSource);
        addTearDown(container.dispose);
        final router = GoRouter(
          routes: [
            GoRoute(
              path: AppRoutePaths.home,
              builder: (_, _) => const Scaffold(body: HomeBody()),
            ),
            GoRoute(
              path: AppRoutePaths.placeInvitations,
              builder: (_, _) => const PlaceInvitationsPage(),
            ),
          ],
        );
        addTearDown(router.dispose);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pumpAndSettle();
        expect([dataSource.placesReads, dataSource.plantReads], [1, 1]);
        expect(find.text('거실 정원'), findsNothing);
        expect(find.text('공유 식물'), findsNothing);

        await tester.tap(find.text('요청 1건'));
        await tester.pumpAndSettle();
        await tester.tap(find.bySemanticsLabel('거실 정원 확인'));
        await tester.pumpAndSettle();
        final failure = timedOut
            ? '요청 시간이 초과됐어요. 다시 시도해 주세요.'
            : '이 작업을 수행할 권한이 없어요.';
        expect(find.text(failure), findsOneWidget);
        expect(find.bySemanticsLabel('거실 정원 확인'), findsOneWidget);
        expect(
          container.read(placeInvitationControllerProvider).results,
          isEmpty,
        );
        expect(await tester.binding.handlePopRoute(), isTrue);
        await tester.pumpAndSettle();
        expect(find.text('요청 1건'), findsOneWidget);

        await resumeFromBackground(tester);
        await tester.pumpAndSettle();
        expect(dataSource.invitationReads, 2);
        expect(dataSource.acceptCalls, 1);
        final pending = container.read(placeInvitationsProvider).requireValue;
        final count = container
            .read(placeInvitationRequestCountProvider)
            .requireValue;
        expect(pending.length, timedOut ? 0 : 1);
        expect(count, pending.length);
        expect(find.text('요청 1건'), timedOut ? findsNothing : findsOneWidget);
        expect(find.text('거실 정원'), timedOut ? findsOneWidget : findsNothing);
        expect(find.text('공유 식물'), timedOut ? findsOneWidget : findsNothing);
        final expectedReads = timedOut ? [2, 2] : [1, 1];
        expect([dataSource.placesReads, dataSource.plantReads], expectedReads);

        await resumeFromBackground(tester);
        await tester.pumpAndSettle();
        expect(dataSource.invitationReads, 3);
        expect(dataSource.acceptCalls, 1);
        expect([dataSource.placesReads, dataSource.plantReads], expectedReads);
      },
    );
  }

  test('이미 사라진 요청 삭제(F201)는 성공 처리 없이 서버 목록과 배지만 갱신한다', () async {
    final dataSource = _FakeFriendRemoteDataSource();
    final container = _remoteContainer(dataSource);
    addTearDown(container.dispose);

    await container.read(userPlaceSummariesProvider.future);
    await container.read(remotePlantListProvider.future);
    final invitation = (await container.read(
      remotePlaceInvitationsProvider.future,
    )).single;
    expect(container.read(placeInvitationRequestCountProvider).value, 1);
    dataSource._resolved = true;

    await container
        .read(placeInvitationControllerProvider.notifier)
        .delete(invitation.id, friendId: invitation.friendId);

    final state = container.read(placeInvitationControllerProvider);
    expect(state.resultFor(invitation.id), isNull);
    expect(state.isSubmitting(invitation.id), isFalse);
    expect(state.actionErrorMessage, '이미 처리되었거나 삭제된 친구 요청이에요');
    expect(
      await container.read(remotePlaceInvitationsProvider.future),
      isEmpty,
    );
    expect(container.read(placeInvitationRequestCountProvider).value, 0);
    await container.read(userPlaceSummariesProvider.future);
    await container.read(remotePlantListProvider.future);
    expect([dataSource.placesReads, dataSource.plantReads], [1, 1]);
  });

  test('받은 요청 삭제 실패는 항목을 유지하고 오류 상태를 저장한다', () async {
    final dataSource = _FakeFriendRemoteDataSource(shouldFailDecision: true);
    final container = _remoteContainer(dataSource);
    addTearDown(container.dispose);

    await container.read(userPlaceSummariesProvider.future);
    await container.read(remotePlantListProvider.future);
    await container.read(remotePlaceInvitationsProvider.future);
    final invitation = container
        .read(placeInvitationsProvider)
        .requireValue
        .single;

    await container
        .read(placeInvitationControllerProvider.notifier)
        .delete(invitation.id, friendId: invitation.friendId);

    final state = container.read(placeInvitationControllerProvider);
    await container.read(userPlaceSummariesProvider.future);
    await container.read(remotePlantListProvider.future);
    expect([dataSource.placesReads, dataSource.plantReads], [1, 1]);
    expect(dataSource.deletedFriendId, 41);
    expect(state.resultFor(invitation.id), isNull);
    expect(state.isSubmitting(invitation.id), isFalse);
    expect(state.actionErrorMessage, '친구 요청을 처리하지 못했어요');
    expect(container.read(placeInvitationRequestCountProvider).value, 1);
  });

  testWidgets('두 행에서 동시에 처리할 때 버튼 너비와 요청별 결과를 유지한다', (tester) async {
    configureTestViewport(tester, TestViewports.compactWidth);
    final repository = _ConcurrentInvitations();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          friendRepositoryProvider.overrideWithValue(repository),
        ],
        child: const MaterialApp(home: PlaceInvitationsPage()),
      ),
    );
    await tester.pumpAndSettle();
    final first = find.byKey(const ValueKey('invitation-actions-41'));
    final second = find.byKey(const ValueKey('invitation-actions-42'));
    final initial = tester.getRect(first);
    final next = tester.getRect(second);
    final badge = ProviderScope.containerOf(
      tester.element(first),
    ).listen(placeInvitationRequestCountProvider, (_, _) {});
    addTearDown(badge.close);
    final accept = tester.getCenter(find.bySemanticsLabel('장소 41 확인'));
    await tester.tapAt(accept);
    await tester.tapAt(accept);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(tester.getRect(first), initial);
    expect(tester.getRect(second), next);
    expect(find.bySemanticsLabel('장소 41 요청 처리 중'), findsOneWidget);
    expect(find.bySemanticsLabel('장소 41 삭제'), findsNothing);
    await tester.tap(find.bySemanticsLabel('장소 42 삭제'));
    await tester.pump();
    expect(repository.calls, [41, 42]);
    expect(badge.read().requireValue, 2);
    expect(find.bySemanticsLabel('장소 42 요청 처리 중'), findsOneWidget);

    repository.deletion.complete();
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.bySemanticsLabel('장소 42 요청 삭제됨'), findsOneWidget);
    expect(find.bySemanticsLabel('장소 41 요청 처리 중'), findsOneWidget);
    expect(tester.getSize(second).width, next.width);
    expect(badge.read().requireValue, 1);
    repository.firstAccept.complete();
    await tester.pumpAndSettle();
    expect(find.text('장소 41에서 함께 해보세요:)'), findsOneWidget);
    expect(find.text('요청 삭제됨'), findsOneWidget);
    expect(badge.read().requireValue, 0);
    expect(tester.getSize(first).width, initial.width);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('받은 장소 요청이 없어요'), findsOneWidget);
    expect(repository.calls, [41, 42]);
  });

  test('동시에 처리한 다른 요청이 성공해도 실패한 초대를 재시도할 때까지 안내가 남는다', () async {
    final repository = _ConcurrentInvitations();
    final container = ProviderContainer(
      overrides: [
        authenticatedUserDataSession,
        useRemoteApiProvider.overrideWithValue(true),
        friendRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);
    final badge = container.listen(
      placeInvitationRequestCountProvider,
      (_, _) {},
    );
    addTearDown(badge.close);
    final invites = await container.read(remotePlaceInvitationsProvider.future);
    expect(badge.read().requireValue, 2);
    final controller = container.read(
      placeInvitationControllerProvider.notifier,
    );
    PlaceInvitationState current() =>
        container.read(placeInvitationControllerProvider);
    Future<void> acceptFirst() =>
        controller.accept(invites.first.id, friendId: invites.first.friendId);

    final accepting = acceptFirst();
    final deleting = controller.delete(
      invites.last.id,
      friendId: invites.last.friendId,
    );
    expect(current().submittingIds, {invites.first.id, invites.last.id});
    repository.firstAccept.completeError(StateError('수락 실패'));
    await accepting;
    expect(current().actionErrorMessage, '친구 요청을 처리하지 못했어요');
    expect(current().submittingIds, {invites.last.id});

    repository.deletion.complete();
    await deleting;
    final remaining = await container.read(
      remotePlaceInvitationsProvider.future,
    );
    expect(remaining.single.id, invites.first.id);
    expect(badge.read().requireValue, 1);
    expect(current().resultFor(invites.last.id), PlaceInvitationResult.deleted);
    expect(current().resultFor(invites.first.id), isNull);
    expect(current().actionErrorMessage, '친구 요청을 처리하지 못했어요');

    await acceptFirst();
    expect(
      await container.read(remotePlaceInvitationsProvider.future),
      isEmpty,
    );
    expect(badge.read().requireValue, 0);
    expect(
      current().resultFor(invites.first.id),
      PlaceInvitationResult.accepted,
    );
    expect(current().actionErrorMessage, isNull);
    expect(current().submittingIds, isEmpty);
  });
}

class _ConcurrentInvitations extends Fake implements FriendRepository {
  final firstAccept = Completer<void>();
  final deletion = Completer<void>();
  final _pendingIds = {41, 42};
  final calls = <int>[];

  @override
  Future<List<FriendInvitation>> fetchRequests() async => [
    for (final id in _pendingIds)
      FriendInvitation(
        id: id,
        senderName: '발신자 $id',
        placeCode: 'place-$id',
        placeName: '장소 $id',
        placeAddress: '서울',
        status: 'PENDING',
      ),
  ];

  @override
  Future<void> acceptRequest(FriendDecisionRequest request) async {
    calls.add(request.friendId);
    if (!firstAccept.isCompleted) await firstAccept.future;
    _pendingIds.remove(request.friendId);
  }

  @override
  Future<void> deleteRequest(FriendDecisionRequest request) async {
    calls.add(request.friendId);
    await deletion.future;
    _pendingIds.remove(request.friendId);
  }
}

ProviderContainer _remoteContainer(_FakeFriendRemoteDataSource dataSource) {
  return ProviderContainer(
    overrides: [
      authenticatedUserDataSession,
      useRemoteApiProvider.overrideWithValue(true),
      friendRemoteDataSourceProvider.overrideWithValue(dataSource),
      userPlaceSummariesProvider.overrideWith((ref) async {
        dataSource.placesReads++;
        return [
          if (dataSource.acceptedFriendId != null)
            const PlaceSummary(id: 'place-code', name: '거실 정원'),
        ];
      }),
      remotePlantListProvider.overrideWith((ref) async {
        dataSource.plantReads++;
        return [
          if (dataSource.acceptedFriendId != null)
            const PlantSummary(
              id: 'plant-id',
              name: '공유 식물',
              placeId: 'place-code',
            ),
        ];
      }),
    ],
  );
}

class _FakeFriendRemoteDataSource extends FriendRemoteDataSource {
  _FakeFriendRemoteDataSource({
    this.shouldFailDecision = false,
    this.timeoutAfterAcceptance = false,
    this.rejectAcceptance = false,
    this.senderImageUrl = 'https://example.com/profile.png',
  }) : super(Dio());

  final bool shouldFailDecision;
  final bool timeoutAfterAcceptance;
  final bool rejectAcceptance;
  final String? senderImageUrl;
  Completer<void>? acceptBarrier;
  int invitationReads = 0;
  int acceptCalls = 0;
  int placesReads = 0, plantReads = 0;
  int? acceptedFriendId;
  int? deletedFriendId;
  bool _resolved = false;

  @override
  Future<Object?> getRequestsRaw() async {
    invitationReads++;
    return {
      'result': {
        'requests': _resolved
            ? <Object?>[]
            : <Object?>[
                {
                  'friendId': 41,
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
    acceptCalls++;
    if (acceptBarrier case final barrier?) await barrier.future;
    if (rejectAcceptance) {
      throw ApiException.fromResponse(null, statusCode: 403);
    }
    _resolve();
    acceptedFriendId = request.friendId;
    if (timeoutAfterAcceptance) {
      throw const ApiException(
        message: 'timeout',
        kind: ApiFailureKind.timeout,
      );
    }
  }

  @override
  Future<void> deleteRequest(FriendDecisionRequest request) async {
    deletedFriendId = request.friendId;
    _resolve();
  }

  void _resolve() {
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

    _resolved = true;
  }
}
