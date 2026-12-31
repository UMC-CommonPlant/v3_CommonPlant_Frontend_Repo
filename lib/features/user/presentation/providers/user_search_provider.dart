import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/user/data/repositories/user_repository.dart';
import 'package:commonplant_frontend/features/user/domain/entities/user_profile.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef UserSearchKey = ({String keyword, UserDataSession session});

final userSearchProvider = FutureProvider.autoDispose
    .family<List<UserProfile>, UserSearchKey>((ref, request) {
      final normalizedKeyword = request.keyword.trim();

      if (normalizedKeyword.isEmpty) {
        return const <UserProfile>[];
      }

      // 구독 해제보다 세션 변경이 먼저 전파돼도 이전 검색어를 새 계정에서 전송하지 않는다.
      if (!identical(requireUserDataSession(ref), request.session)) {
        return const <UserProfile>[];
      }
      return ref.watch(userRepositoryProvider).searchUsers(normalizedKeyword);
    }, retry: (retryCount, error) => null);
