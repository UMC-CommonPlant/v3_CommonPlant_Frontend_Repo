import 'package:commonplant_frontend/core/network/api_client.dart';
import 'package:commonplant_frontend/core/network/api_response_parser.dart';
import 'package:commonplant_frontend/core/network/confirmed_response.dart';
import 'package:commonplant_frontend/features/user/data/datasources/user_remote_data_source.dart';
import 'package:commonplant_frontend/features/user/data/dtos/user_requests.dart';
import 'package:commonplant_frontend/features/user/data/mappers/user_mapper.dart';
import 'package:commonplant_frontend/features/user/domain/entities/user_profile.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final userRemoteDataSourceProvider = Provider<UserRemoteDataSource>((ref) {
  return UserRemoteDataSource(ref.watch(dioProvider));
});

final userRepositoryProvider = Provider<UserRepository>((ref) {
  return UserRepository(ref.watch(userRemoteDataSourceProvider));
});

class UserRepository {
  const UserRepository(this._remoteDataSource);

  final UserRemoteDataSource _remoteDataSource;

  Future<UserProfile> fetchMe() async {
    final data = await _remoteDataSource.getMe();
    final object = unwrapJsonObject(data, context: '내 정보 조회');

    return userProfileFromJson(object);
  }

  Future<List<UserProfile>> searchUsers(String keyword) async {
    final data = await _remoteDataSource.searchUsers(keyword);
    final items = jsonListFromResponse(data, context: '사용자 검색');

    return [for (final item in items) userProfileFromJson(item)];
  }

  Future<UserProfile> updateMe(
    UpdateUserRequest request, {
    MultipartFile? image,
  }) async {
    final data = await _remoteDataSource.updateMe(request, image: image);
    final object = unwrapJsonObject(data, context: '내 정보 수정');

    return userProfileFromJson(object);
  }

  Future<void> deleteMe() => _remoteDataSource.deleteMe();

  // 삭제 재시도 전에는 일반 프로필 조회의 호환 필드나 타입 변환을 사용하지 않는다.
  Future<void> verifyActiveAccount() async {
    final user = await _remoteDataSource.getWithdrawalUser();
    if (user is! JsonMap ||
        readNonBlankString(user, const ['id']) == null ||
        readNonBlankString(user, const ['name']) == null) {
      throw const UnconfirmedResponseException();
    }
  }
}
