import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/user/data/repositories/user_repository.dart';
import 'package:commonplant_frontend/features/user/domain/entities/user_profile.dart';
import 'package:commonplant_frontend/features/user/presentation/providers/user_search_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/user_data_session.dart';

void main() {
  test('빈 검색어는 repository를 호출하지 않고 빈 목록을 반환한다', () async {
    final repository = _UserSearchRepository();
    final container = ProviderContainer(
      overrides: [
        authenticatedUserDataSession,
        userRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);

    final users = await container.read(
      userSearchProvider((
        keyword: '  ',
        session: container.read(userDataSessionProvider),
      )).future,
    );

    expect(users, isEmpty);
    expect(repository.searchCalls, 0);
  });

  test('검색어가 있으면 UserRepository.searchUsers 결과를 반환한다', () async {
    final repository = _UserSearchRepository(
      users: const [
        UserProfile(id: 'user-1', name: '커먼맘'),
        UserProfile(id: 'user-2', name: '커먼 파파'),
      ],
    );
    final container = ProviderContainer(
      overrides: [
        authenticatedUserDataSession,
        userRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);

    final users = await container.read(
      userSearchProvider((
        keyword: ' 커먼 ',
        session: container.read(userDataSessionProvider),
      )).future,
    );

    expect(repository.searchCalls, 1);
    expect(repository.lastKeyword, '커먼');
    expect(users.map((user) => user.name), ['커먼맘', '커먼 파파']);
  });

  test('계정을 바꾼 직후 같은 검색어를 직접 조회하면 새 계정의 결과를 반환한다', () async {
    final repository = _UserSearchRepository(
      users: const [UserProfile(id: 'A', name: '초록')],
    );
    final container = ProviderContainer.test(
      overrides: [
        authenticatedUserDataSession,
        userRepositoryProvider.overrideWithValue(repository),
      ],
    );
    final query = userSearchProvider((
      keyword: '초록',
      session: container.read(userDataSessionProvider),
    ));
    expect((await container.read(query.future)).single.id, 'A');
    repository.users = const [UserProfile(id: 'B', name: '초록')];
    container.read(userDataSessionProvider.notifier).start();
    expect(await container.read(query.future), isEmpty);
    expect(repository.searchCalls, 1);
    final sameKeyword = userSearchProvider((
      keyword: '초록',
      session: container.read(userDataSessionProvider),
    ));
    expect((await container.read(sameKeyword.future)).single.id, 'B');
    expect(repository.searchCalls, 2);
  });

  for (final fails in [false, true]) {
    test('마지막 구독을 닫으면 검색 ${fails ? '오류' : '결과'}를 버리고 재진입 시 다시 조회한다', () async {
      final repository = _UserSearchRepository(
        users: const [UserProfile(id: 'old', name: '커먼맘')],
      );
      if (fails) repository.error = StateError('조회 실패');
      final container = ProviderContainer(
        overrides: [
          authenticatedUserDataSession,
          userRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);

      final provider = userSearchProvider((
        keyword: '커먼',
        session: container.read(userDataSessionProvider),
      ));
      final first = container.listen(provider, (_, _) {});
      final second = container.listen(provider, (_, _) {});
      if (fails) {
        await expectLater(container.read(provider.future), throwsStateError);
      } else {
        expect((await container.read(provider.future)).single.id, 'old');
      }
      first.close();
      await container.pump();
      expect(repository.searchCalls, 1);
      expect(container.exists(provider), isTrue);
      expect(second.read().hasError, fails);

      second.close();
      await container.pump();
      expect(container.exists(provider), isFalse);
      repository
        ..error = null
        ..users = const [UserProfile(id: 'new', name: '커먼 파파')];
      final reopened = container.listen(provider, (_, _) {});
      addTearDown(reopened.close);
      expect((await container.read(provider.future)).single.id, 'new');
      expect(repository.searchCalls, 2);
    });
  }
}

class _UserSearchRepository extends Fake implements UserRepository {
  _UserSearchRepository({this.users = const []});

  List<UserProfile> users;
  Object? error;
  int searchCalls = 0;
  String? lastKeyword;

  @override
  Future<List<UserProfile>> searchUsers(String keyword) async {
    searchCalls++;
    lastKeyword = keyword;
    if (error case final failure?) throw failure;

    return users;
  }
}
