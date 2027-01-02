import 'dart:async';

import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/place/presentation/fixtures/place_friend_fixture.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_friend_selection_controller.dart';
import 'package:commonplant_frontend/features/user/data/datasources/user_remote_data_source.dart';
import 'package:commonplant_frontend/features/user/data/repositories/user_repository.dart';
import 'package:commonplant_frontend/features/user/domain/entities/user_profile.dart';
import 'package:commonplant_frontend/features/user/presentation/providers/user_search_provider.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/user_data_session.dart';

void main() {
  test('local 검색어에 맞는 Place friend 목록을 보여준다', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    container
        .read(placeFriendSelectionControllerProvider.notifier)
        .updateQuery('커먼맘');

    final searchState = container.read(placeFriendSearchProvider);
    expect(searchState.result.requireValue, hasLength(1));
    expect(searchState.result.requireValue.single.name, '커먼맘');
    expect(searchState.showEmptyState, isFalse);
  });

  test('친구 profile을 선택하고 다시 누르면 해제한다', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final controller = container.read(
      placeFriendSelectionControllerProvider.notifier,
    );
    final friend = placeFriendFixture.first;

    controller.toggle(friend);
    expect(
      container.read(placeFriendSelectionControllerProvider).selectedIds,
      contains(friend.id),
    );

    controller.toggle(friend);
    expect(
      container.read(placeFriendSelectionControllerProvider).selectedIds,
      isEmpty,
    );
  });

  test('친구 검색어가 바뀌면 이전 요청을 구독 해제하고 늦은 응답은 무시한다', () async {
    final repository = _PendingUserRepository();
    final container = ProviderContainer(
      overrides: [
        authenticatedUserDataSession,
        useRemoteApiProvider.overrideWithValue(true),
        userRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);
    final search = container.listen(placeFriendSearchProvider, (_, _) {});
    final controller = container.read(
      placeFriendSelectionControllerProvider.notifier,
    );
    controller.updateQuery(' 커먼 ');
    expect(search.read().result.isLoading, isTrue);
    controller.updateQuery('커먼맘');
    expect(search.read().result.isLoading, isTrue);
    await container.pump();
    final session = container.read(userDataSessionProvider);
    final previousRequest = userSearchProvider((
      keyword: '커먼',
      session: session,
    ));
    final currentRequest = userSearchProvider((
      keyword: '커먼맘',
      session: session,
    ));
    expect(repository.requests.keys, ['커먼', '커먼맘']);
    expect(container.exists(previousRequest), isFalse);
    expect(container.exists(currentRequest), isTrue);

    repository.requests['커먼맘']!.complete(const [
      UserProfile(id: 'new', name: '커먼맘'),
    ]);
    await container.read(currentRequest.future);
    final current = search.read().result.requireValue.single;
    expect(current.id, 'new');
    controller.toggle(current);
    repository.requests['커먼']!.complete(const [
      UserProfile(id: 'old', name: '커먼 파파'),
    ]);
    await container.pump();
    expect(search.read().result.requireValue.single.id, 'new');
    expect(container.exists(previousRequest), isFalse);

    controller.updateQuery(' ');
    await container.pump();
    expect(search.read().result.requireValue, isEmpty);
    expect(container.exists(currentRequest), isFalse);
    expect(container.read(placeFriendSelectionControllerProvider).selectedIds, {
      'new',
    });
    search.close();
    await container.pump();
    expect(container.exists(placeFriendSelectionControllerProvider), isFalse);
  });

  test('remote User 결과를 Place friend profile로 변환한다', () async {
    final repository = _StaticUserRepository(const [
      UserProfile(
        id: 'user-1',
        name: '커먼맘',
        imgUrl: 'https://example.com/profile.png',
      ),
    ]);
    final container = ProviderContainer(
      overrides: [
        authenticatedUserDataSession,
        useRemoteApiProvider.overrideWithValue(true),
        userRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);
    final subscription = container.listen(placeFriendSearchProvider, (_, _) {});
    addTearDown(subscription.close);

    container
        .read(placeFriendSelectionControllerProvider.notifier)
        .updateQuery('커먼');
    await container.read(
      userSearchProvider((
        keyword: '커먼',
        session: container.read(userDataSessionProvider),
      )).future,
    );

    final searchState = container.read(placeFriendSearchProvider);
    expect(searchState.showEmptyState, isTrue);
    final profile = searchState.result.requireValue.single;
    expect(profile.id, 'user-1');
    expect(profile.imageUrl, 'https://example.com/profile.png');
    container
        .read(placeFriendSelectionControllerProvider.notifier)
        .toggle(profile);
    expect(
      container
          .read(placeFriendSelectionControllerProvider)
          .selectedFriendsById['user-1']
          ?.imageUrl,
      profile.imageUrl,
    );
    expect(searchState.result.requireValue.single.name, '커먼맘');
  });
}

class _PendingUserRepository extends Fake implements UserRepository {
  final requests = <String, Completer<List<UserProfile>>>{};

  @override
  Future<List<UserProfile>> searchUsers(String keyword) {
    final response = Completer<List<UserProfile>>();
    requests[keyword] = response;
    return response.future;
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
