import 'dart:async';

import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/network/auth_token_store.dart';
import 'package:commonplant_frontend/core/network/confirmed_response.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/login/data/gateways/social_auth_credential_gateway.dart';
import 'package:commonplant_frontend/features/login/presentation/providers/auth_session_controller.dart';
import 'package:commonplant_frontend/features/login/presentation/providers/auth_session_state.dart';
import 'package:commonplant_frontend/features/place/domain/repositories/place_repository.dart';
import 'package:commonplant_frontend/features/place/place_feature_provider.dart';
import 'package:commonplant_frontend/features/place/place_repository_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_list_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_list_provider.dart';
import 'package:commonplant_frontend/features/user/data/repositories/user_repository.dart';
import 'package:commonplant_frontend/features/user/presentation/providers/user_account_controller.dart';
import 'package:commonplant_frontend/features/user/presentation/providers/user_settings_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final failure in [
    const UnconfirmedResponseException(),
    const ApiException(message: '응답 유실', kind: ApiFailureKind.timeout),
  ]) {
    test(
      '전체 장소 나가기 결과가 불분명하면 계정 삭제를 멈추고 홈 캐시를 갱신한다 (${failure.kind})',
      () async {
        final store = _MemoryAuthTokenStore();
        final repository = _RecordingUserRepository();
        final places = _WithdrawalPlaceRepository(leaveError: failure);
        final container = ProviderContainer.test(
          overrides: [
            useRemoteApiProvider.overrideWithValue(true),
            authTokenStoreProvider.overrideWithValue(store),
            userRepositoryProvider.overrideWithValue(repository),
            placeRepositoryProvider.overrideWithValue(places),
            userPlaceSummariesProvider.overrideWith(
              (ref) async => [
                if (places.leaveCalls == 0)
                  const PlaceSummary(id: 'home', name: '집'),
              ],
            ),
            remotePlantListProvider.overrideWith(
              (ref) async => [
                if (places.leaveCalls == 0)
                  const PlantSummary(id: '1', name: '새싹'),
              ],
            ),
          ],
        );
        await container.read(authSessionControllerProvider.future);
        container.listen(userAccountControllerProvider, (_, _) {});
        expect(
          await container.read(userPlaceSummariesProvider.future),
          hasLength(1),
        );
        expect(
          await container.read(remotePlantListProvider.future),
          hasLength(1),
        );

        final action = container.read(userAccountControllerProvider.notifier);
        expect(await action.deleteAccount(), isFalse);
        expect(places.leaveCalls, 1);
        expect(repository.requests, isEmpty);
        expect(store.clearCalls, 0);
        expect(
          await container.read(userPlaceSummariesProvider.future),
          isEmpty,
        );
        expect(await container.read(remotePlantListProvider.future), isEmpty);
        expect(container.read(userAccountControllerProvider).hasError, isTrue);
      },
    );
  }

  testWidgets('탈퇴 기본 대기는 500ms와 1초이며 세 번째 실패 뒤 자동 요청을 멈춘다', (tester) async {
    final repository = _RecordingUserRepository(
      deleteError: const ApiException(message: '서버 오류', statusCode: 503),
    );
    final store = _MemoryAuthTokenStore();
    final container = _container(store, repository);
    addTearDown(container.dispose);
    container.listen(userAccountControllerProvider, (_, _) {});
    await container.read(authSessionControllerProvider.future);
    final result = container
        .read(userAccountControllerProvider.notifier)
        .deleteAccount();
    await tester.pump();
    expect(repository.requests, ['delete']);
    for (final delay in [500, 1000]) {
      final before = repository.requests.toList();
      await tester.pump(Duration(milliseconds: delay - 1));
      expect(repository.requests, before);
      expect(
        container.read(userAccountControllerProvider).isSubmitting,
        isTrue,
      );
      await tester.pump(const Duration(milliseconds: 1));
      expect(repository.requests, [...before, 'get', 'delete']);
    }
    expect(await result, isFalse);
    await tester.pump(const Duration(seconds: 2));
    expect(repository.requests, ['delete', 'get', 'delete', 'get', 'delete']);
    expect(store.clearCalls, 0);
    expect(container.read(userAccountControllerProvider).isSubmitting, isFalse);
  });

  test('로그아웃은 서버 호출 없이 로컬 token과 인증 세션을 제거한다', () async {
    final tokenStore = _MemoryAuthTokenStore();
    final repository = _RecordingUserRepository();
    var socialCleanupCalls = 0;
    final container = _container(
      tokenStore,
      repository,
      cleanupSocialSession: () async => socialCleanupCalls++,
    );
    addTearDown(container.dispose);
    final subscription = container.listen(
      userAccountControllerProvider,
      (_, _) {},
    );
    addTearDown(subscription.close);
    await container.read(authSessionControllerProvider.future);

    final succeeded = await container
        .read(userAccountControllerProvider.notifier)
        .logout();

    expect(succeeded, isTrue);
    expect(repository.requests, isEmpty);
    expect(tokenStore.clearCalls, 1);
    expect(socialCleanupCalls, 1);
    expect(
      container.read(authSessionControllerProvider).requireValue.status,
      AuthSessionStatus.unauthenticated,
    );
  });

  test('회원 탈퇴는 DELETE 요청 성공 후 로컬 세션을 제거한다', () async {
    final tokenStore = _MemoryAuthTokenStore();
    final repository = _RecordingUserRepository();
    final container = _container(tokenStore, repository);
    addTearDown(container.dispose);
    final subscription = container.listen(
      userAccountControllerProvider,
      (_, _) {},
    );
    addTearDown(subscription.close);
    await container.read(authSessionControllerProvider.future);

    final succeeded = await container
        .read(userAccountControllerProvider.notifier)
        .deleteAccount();

    expect(succeeded, isTrue);
    expect(repository.requests, ['delete']);
    expect(tokenStore.clearCalls, 1);
  });

  for (final duringDelete in [false, true]) {
    test(
      duringDelete
          ? '탈퇴 화면 종료 후의 DELETE 시간 초과는 계정 확인과 재전송을 시작하지 않는다'
          : '장소 정리 중 탈퇴 화면이 폐기되면 계정 삭제를 시작하지 않는다',
      () async {
        final response = Completer<void>();
        final repository = _RecordingUserRepository(
          deleteResponse: duringDelete ? response : null,
          deleteError: duringDelete
              ? const ApiException(
                  message: '응답 유실',
                  kind: ApiFailureKind.timeout,
                )
              : null,
        );
        final places = _WithdrawalPlaceRepository(
          leaveResponse: duringDelete ? null : response,
        );
        final store = _MemoryAuthTokenStore();
        final delays = <Duration>[];
        final container = _container(
          store,
          repository,
          places: places,
          retryDelays: delays,
        );
        addTearDown(container.dispose);
        await container.read(authSessionControllerProvider.future);
        final screen = container.listen(
          userAccountControllerProvider,
          (_, _) {},
        );
        final result = container
            .read(userAccountControllerProvider.notifier)
            .deleteAccount();
        await container.pump();
        expect(places.leaveCalls, 1);
        final expected = [if (duringDelete) 'delete'];
        expect(repository.requests, expected);
        screen.close();
        await container.pump();
        response.complete();
        await container.pump();
        expect(await result, isFalse);
        await container.pump();
        expect(repository.requests, expected);
        expect(delays, isEmpty);
        expect(store.clearCalls, 0);
        expect(container.read(userDataSessionProvider).isActive, isTrue);
        expect(container.exists(userAccountControllerProvider), isFalse);
      },
    );
  }

  for (final (outcome, failure, left) in const [
    ('성공', null, true),
    (
      '응답 유실',
      ApiException(message: '시간 초과', kind: ApiFailureKind.timeout),
      true,
    ),
    ('거절', ApiException(message: '권한 없음', statusCode: 403), false),
  ]) {
    for (final switched in [false, true]) {
      test(
        '탈퇴 화면 종료 뒤 장소 나가기 $outcome 시 ${switched ? '새 계정의 목록을 보존한다' : '기존 계정의 소속만 확인한다'}',
        () async {
          final response = Completer<void>();
          final places = _WithdrawalPlaceRepository(
            leaveResponse: response,
            leaveError: failure,
          );
          final store = _MemoryAuthTokenStore();
          final users = _RecordingUserRepository();
          final delays = <Duration>[];
          var placeReads = 0;
          var plantReads = 0;
          var leftA = false;
          final container = ProviderContainer.test(
            overrides: [
              useRemoteApiProvider.overrideWithValue(true),
              authTokenStoreProvider.overrideWithValue(store),
              userRepositoryProvider.overrideWithValue(users),
              placeRepositoryProvider.overrideWithValue(places),
              userAccountControllerProvider.overrideWith(
                () => UserAccountController(
                  waitForRetry: (delay) async => delays.add(delay),
                ),
              ),
              userPlaceSummariesProvider.overrideWith((ref) async {
                final account = requireUserDataSession(ref).generation == 1
                    ? 'A'
                    : 'B';
                placeReads++;
                return [
                  if (account == 'B' || !leftA)
                    PlaceSummary(id: 'place-$account', name: '집'),
                ];
              }),
              remotePlantListProvider.overrideWith((ref) async {
                final account = requireUserDataSession(ref).generation == 1
                    ? 'A'
                    : 'B';
                plantReads++;
                return [
                  if (account == 'B' || !leftA)
                    PlantSummary(
                      id: 'plant-$account',
                      name: '새싹',
                      placeId: 'place-$account',
                    ),
                ];
              }),
            ],
          );
          await container.read(authSessionControllerProvider.future);
          Future<void> checkHome(String? account) async {
            final home = await container.read(
              userPlaceSummariesProvider.future,
            );
            final plants = await container.read(remotePlantListProvider.future);
            expect(home.map((place) => place.id), [
              if (account != null) 'place-$account',
            ]);
            expect(plants.map((plant) => plant.id), [
              if (account != null) 'plant-$account',
            ]);
          }

          await checkHome('A');
          final screen = container.listen(
            userAccountControllerProvider,
            (_, _) {},
          );
          final result = container
              .read(userAccountControllerProvider.notifier)
              .deleteAccount();
          expect(places.leaveCalls, 1);
          screen.close();
          await container.pump();
          if (switched) {
            container.read(userDataSessionProvider.notifier).start();
            await checkHome('B');
          }
          final before = [placeReads, plantReads];
          leftA = left;
          response.complete();
          expect(await result, isFalse);
          await container.pump();
          await checkHome(
            switched
                ? 'B'
                : left
                ? null
                : 'A',
          );
          expect([placeReads, plantReads], !switched && left ? [2, 2] : before);
          expect(places.leaveCalls, 1);
          expect(users.requests, isEmpty);
          expect(delays, isEmpty);
          expect(store.clearCalls, 0);
          expect(container.read(userDataSessionProvider).isActive, isTrue);
          expect(
            container
                .read(authSessionControllerProvider)
                .requireValue
                .isAuthenticated,
            isTrue,
          );
          expect(container.exists(userAccountControllerProvider), isFalse);
        },
      );
    }
  }

  for (final switchAccount in [false, true]) {
    test(
      switchAccount
          ? '마지막 구독 종료 뒤 도착한 탈퇴 성공이 새 계정의 인증 정보를 지우지 않는다'
          : '마지막 구독 종료 뒤에도 이미 전송한 탈퇴 요청의 성공은 로그아웃에 반영한다',
      () async {
        final response = Completer<void>();
        final repository = _RecordingUserRepository(deleteResponse: response);
        final places = _WithdrawalPlaceRepository();
        final store = _MemoryAuthTokenStore();
        var cleanups = 0;
        final container = _container(
          store,
          repository,
          places: places,
          cleanupSocialSession: () async => cleanups++,
        );
        addTearDown(container.dispose);
        await container.read(authSessionControllerProvider.future);
        final screen = container.listen(
          userAccountControllerProvider,
          (_, _) {},
        );
        final result = container
            .read(userAccountControllerProvider.notifier)
            .deleteAccount();
        await repository.deleteStarted.future;
        expect(repository.requests, ['delete']);
        expect(store.clearCalls, 0);
        screen.close();
        await container.pump();

        if (switchAccount) {
          await store.saveTokens(
            accessToken: 'access-B',
            refreshToken: 'refresh-B',
          );
          container.read(userDataSessionProvider.notifier).start();
        }
        response.complete();
        final deleted = await result;
        await container.pump();
        expect(store.clearCalls, switchAccount ? 0 : 1);
        expect(cleanups, switchAccount ? 0 : 1);
        expect(store.accessToken, switchAccount ? 'access-B' : null);
        expect(store.refreshToken, switchAccount ? 'refresh-B' : null);
        expect(container.read(userDataSessionProvider).isActive, switchAccount);
        expect(
          container.read(authSessionControllerProvider).requireValue.status,
          switchAccount
              ? AuthSessionStatus.authenticated
              : AuthSessionStatus.unauthenticated,
        );
        expect(deleted, !switchAccount);
        expect(places.leaveCalls, 1);
        expect(repository.requests, ['delete']);
        expect(container.exists(userAccountControllerProvider), isFalse);
      },
    );
  }

  test('회원 탈퇴 오류는 세션을 유지하고 사용자용 오류를 제공한다', () async {
    final tokenStore = _MemoryAuthTokenStore();
    final repository = _RecordingUserRepository(
      deleteError: StateError('탈퇴 실패'),
    );
    final container = _container(tokenStore, repository);
    addTearDown(container.dispose);
    final subscription = container.listen(
      userAccountControllerProvider,
      (_, _) {},
    );
    addTearDown(subscription.close);
    await container.read(authSessionControllerProvider.future);

    final succeeded = await container
        .read(userAccountControllerProvider.notifier)
        .deleteAccount();

    expect(succeeded, isFalse);
    expect(tokenStore.clearCalls, 0);
    expect(
      container.read(userAccountControllerProvider).errorMessage,
      '모든 장소에서 나갔어요. 계정 탈퇴를 완료하지 못했어요.',
    );
    expect(repository.requests, ['delete']);
    expect(
      container.read(authSessionControllerProvider).requireValue.status,
      AuthSessionStatus.authenticated,
    );
  });

  test('장소 탈퇴가 실패하면 계정 탈퇴와 세션 정리를 시작하지 않는다', () async {
    final tokenStore = _MemoryAuthTokenStore();
    final repository = _RecordingUserRepository();
    final places = _WithdrawalPlaceRepository(leaveError: StateError('장소 오류'));
    final container = _container(tokenStore, repository, places: places);
    addTearDown(container.dispose);
    container.listen(userAccountControllerProvider, (_, _) {});
    await container.read(authSessionControllerProvider.future);

    expect(
      await container
          .read(userAccountControllerProvider.notifier)
          .deleteAccount(),
      isFalse,
    );
    expect(places.leaveCalls, 1);
    expect(repository.requests, isEmpty);
    expect(tokenStore.clearCalls, 0);
  });

  test('응답이 끊긴 뒤 활성 계정이 없으면 DELETE 없이 세션을 정리한다', () async {
    final tokenStore = _MemoryAuthTokenStore();
    final repository = _RecordingUserRepository(
      deleteError: const ApiException(
        message: '응답 없음',
        kind: ApiFailureKind.timeout,
      ),
      fetchError: const ApiException(
        message: '활성 계정 없음',
        kind: ApiFailureKind.notFound,
        statusCode: 404,
        code: 'U101',
      ),
    );
    final container = _container(tokenStore, repository);
    addTearDown(container.dispose);
    container.listen(userAccountControllerProvider, (_, _) {});
    await container.read(authSessionControllerProvider.future);

    expect(
      await container
          .read(userAccountControllerProvider.notifier)
          .deleteAccount(),
      isTrue,
    );
    expect(repository.requests, ['delete', 'get']);
    expect(tokenStore.clearCalls, 1);
  });

  test('삭제 응답이 불확실하고 계정 조회가 503이면 자동으로 삭제를 반복하지 않는다', () async {
    final tokenStore = _MemoryAuthTokenStore();
    final repository = _RecordingUserRepository(
      deleteError: const UnconfirmedResponseException(),
      fetchError: const ApiException(message: '서버 오류', statusCode: 503),
    );
    final container = _container(tokenStore, repository);
    addTearDown(container.dispose);
    container.listen(userAccountControllerProvider, (_, _) {});
    await container.read(authSessionControllerProvider.future);

    final controller = container.read(userAccountControllerProvider.notifier);
    expect(await controller.deleteAccount(), isFalse);
    expect(repository.requests, ['delete', 'get']);
    expect(
      container.read(userAccountControllerProvider).errorMessage,
      contains('계정 탈퇴 결과를 확인하지 못했어요.'),
    );
    expect(tokenStore.clearCalls, 0);
  });

  for (final alreadyDeleted in [false, true]) {
    test('계정 확인 중 재탭과 계정 전환 뒤 도착한 조회 결과를 무시한다 (탈퇴 $alreadyDeleted)', () async {
      final tokenStore = _MemoryAuthTokenStore();
      final verification = Completer<void>();
      final repository = _RecordingUserRepository(
        deleteError: const UnconfirmedResponseException(),
        verification: verification,
      );
      final container = _container(tokenStore, repository);
      addTearDown(container.dispose);
      container.listen(userAccountControllerProvider, (_, _) {});
      await container.read(authSessionControllerProvider.future);

      final controller = container.read(userAccountControllerProvider.notifier);
      final pending = controller.deleteAccount();
      await repository.verificationStarted.future;
      expect(repository.requests, ['delete', 'get']);
      expect(await controller.deleteAccount(), isFalse);

      container.read(userDataSessionProvider.notifier).start();
      if (alreadyDeleted) {
        verification.completeError(
          const ApiException(message: '없음', statusCode: 404, code: 'U101'),
        );
      } else {
        verification.complete();
      }
      expect(await pending, isFalse);
      expect(repository.requests, ['delete', 'get']);
      expect(tokenStore.clearCalls, 0);
      expect(
        container.read(userAccountControllerProvider).errorMessage,
        isNull,
      );
      expect(
        container
            .read(authSessionControllerProvider)
            .requireValue
            .isAuthenticated,
        isTrue,
      );
    });
  }

  for (final (deleted, switched) in [
    (true, false),
    (false, false),
    (true, true),
  ]) {
    test(
      '탈퇴 확인 GET 중 화면 종료 후 동일 세션의 U101만 반영한다 (삭제 $deleted, 계정 변경 $switched)',
      () async {
        final verification = Completer<void>();
        final repository = _RecordingUserRepository(
          deleteError: const ApiException(
            message: '응답 유실',
            kind: ApiFailureKind.timeout,
          ),
          verification: verification,
        );
        final store = _MemoryAuthTokenStore();
        final delays = <Duration>[];
        final container = _container(
          store,
          repository,
          retryDelays: delays,
          cleanupSocialSession: () async {},
        );
        addTearDown(container.dispose);
        await container.read(authSessionControllerProvider.future);
        final screen = container.listen(
          userAccountControllerProvider,
          (_, _) {},
        );
        final result = container
            .read(userAccountControllerProvider.notifier)
            .deleteAccount();
        await repository.verificationStarted.future;
        expect(repository.requests, ['delete', 'get']);
        screen.close();
        await container.pump();
        if (switched) {
          await store.saveTokens(
            accessToken: 'access-B',
            refreshToken: 'refresh-B',
          );
          container.read(userDataSessionProvider.notifier).start();
        }
        final tokensBeforeResponse = (store.accessToken, store.refreshToken);
        if (deleted) {
          verification.completeError(
            const ApiException(message: '없음', statusCode: 404, code: 'U101'),
          );
        } else {
          verification.complete();
        }
        final shouldLogOut = deleted && !switched;
        expect(await result, shouldLogOut);
        await container.pump();
        expect(repository.requests, ['delete', 'get']);
        expect(delays, [const Duration(milliseconds: 500)]);
        expect(store.clearCalls, shouldLogOut ? 1 : 0);
        expect((
          store.accessToken,
          store.refreshToken,
        ), shouldLogOut ? (null, null) : tokensBeforeResponse);
        expect(container.read(userDataSessionProvider).isActive, !shouldLogOut);
        expect(
          container
              .read(authSessionControllerProvider)
              .requireValue
              .isAuthenticated,
          !shouldLogOut,
        );
        expect(container.exists(userAccountControllerProvider), isFalse);
      },
    );
  }

  for (final (status, switched) in [(503, false), (503, true), (403, false)]) {
    test(
      '화면 종료 뒤 도착한 DELETE 오류는 같은 계정의 미확정 결과만 재조회한다 ($status, 계정 변경 $switched)',
      () async {
        final response = Completer<void>();
        final repository = _RecordingUserRepository(
          deleteResponse: response,
          deleteError: ApiException(message: '삭제 실패', statusCode: status),
          fetchError: const ApiException(
            message: '없음',
            statusCode: 404,
            code: 'U101',
          ),
        );
        final store = _MemoryAuthTokenStore();
        final places = _WithdrawalPlaceRepository();
        final delays = <Duration>[];
        final container = _container(
          store,
          repository,
          places: places,
          retryDelays: delays,
          cleanupSocialSession: () async {},
        );
        addTearDown(container.dispose);
        await container.read(authSessionControllerProvider.future);
        final screen = container.listen(
          userAccountControllerProvider,
          (_, _) {},
        );
        final first = container
            .read(userAccountControllerProvider.notifier)
            .deleteAccount();
        await repository.deleteStarted.future;
        screen.close();
        await container.pump();
        response.complete();
        expect(await first, isFalse);
        await container.pump();
        expect(container.exists(userAccountControllerProvider), isFalse);
        expect(repository.requests, ['delete']);
        expect(delays, isEmpty);
        expect(store.clearCalls, 0);

        if (switched) container.read(userDataSessionProvider.notifier).start();
        repository.deleteError = null;
        container.listen(userAccountControllerProvider, (_, _) {});
        expect(
          await container
              .read(userAccountControllerProvider.notifier)
              .deleteAccount(),
          isTrue,
        );
        final needsCheck = status == 503 && !switched;
        expect(repository.requests, ['delete', needsCheck ? 'get' : 'delete']);
        expect(places.leaveCalls, needsCheck ? 1 : 2);
        expect(store.clearCalls, 1);
        expect(container.read(userDataSessionProvider).isActive, isFalse);
      },
    );
  }

  test('알림 설정은 화면 세션의 로컬 상태로 전환한다', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final subscription = container.listen(
      userNotificationSettingProvider,
      (_, _) {},
    );
    addTearDown(subscription.close);

    expect(container.read(userNotificationSettingProvider), isTrue);
    container.read(userNotificationSettingProvider.notifier).setEnabled(false);
    expect(container.read(userNotificationSettingProvider), isFalse);
  });
}

ProviderContainer _container(
  AuthTokenStore tokenStore,
  UserRepository repository, {
  PlaceRepository? places,
  List<Duration>? retryDelays,
  Future<void> Function()? cleanupSocialSession,
}) {
  return ProviderContainer(
    overrides: [
      useRemoteApiProvider.overrideWithValue(true),
      authTokenStoreProvider.overrideWithValue(tokenStore),
      userRepositoryProvider.overrideWithValue(repository),
      placeRepositoryProvider.overrideWithValue(
        places ?? _WithdrawalPlaceRepository(),
      ),
      if (retryDelays != null)
        userAccountControllerProvider.overrideWith(
          () => UserAccountController(
            waitForRetry: (delay) async => retryDelays.add(delay),
          ),
        ),
      if (cleanupSocialSession != null)
        socialAuthSessionCleanupProvider.overrideWithValue(
          cleanupSocialSession,
        ),
    ],
  );
}

class _RecordingUserRepository extends Fake implements UserRepository {
  _RecordingUserRepository({
    this.deleteError,
    this.deleteResponse,
    this.fetchError,
    this.verification,
  });

  Object? deleteError;
  final Completer<void>? deleteResponse;
  final deleteStarted = Completer<void>();
  final Object? fetchError;
  final Completer<void>? verification;
  final verificationStarted = Completer<void>();
  final requests = <String>[];

  @override
  Future<void> deleteMe() async {
    requests.add('delete');
    if (!deleteStarted.isCompleted) deleteStarted.complete();
    if (deleteResponse case final pending?) await pending.future;
    if (deleteError case final error?) throw error;
  }

  @override
  Future<void> verifyActiveAccount() async {
    requests.add('get');
    if (!verificationStarted.isCompleted) verificationStarted.complete();
    if (fetchError case final error?) throw error;
    await verification?.future;
  }
}

class _WithdrawalPlaceRepository extends Fake implements PlaceRepository {
  _WithdrawalPlaceRepository({this.leaveError, this.leaveResponse});

  final Object? leaveError;
  final Completer<void>? leaveResponse;
  int leaveCalls = 0;

  @override
  Future<void> leaveAllPlaces() async {
    leaveCalls++;
    if (leaveResponse case final pending?) await pending.future;
    if (leaveError case final error?) throw error;
  }
}

class _MemoryAuthTokenStore implements AuthTokenStore {
  String? accessToken = 'access-token';
  String? refreshToken = 'refresh-token';
  int clearCalls = 0;

  @override
  Future<void> clear() async {
    clearCalls++;
    accessToken = null;
    refreshToken = null;
  }

  @override
  Future<String?> readAccessToken() async => accessToken;

  @override
  Future<String?> readRefreshToken() async => refreshToken;

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    this.accessToken = accessToken;
    this.refreshToken = refreshToken;
  }
}
