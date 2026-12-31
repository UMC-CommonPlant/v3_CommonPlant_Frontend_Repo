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

    final users = await container.read(userSearchProvider('  ').future);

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

    final users = await container.read(userSearchProvider(' 커먼 ').future);

    expect(repository.searchCalls, 1);
    expect(repository.lastKeyword, '커먼');
    expect(users.map((user) => user.name), ['커먼맘', '커먼 파파']);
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

      final provider = userSearchProvider('커먼');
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
