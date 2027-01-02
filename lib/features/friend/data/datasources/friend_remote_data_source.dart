import 'package:commonplant_frontend/core/network/api_response.dart';
import 'package:commonplant_frontend/core/network/idempotency.dart';
import 'package:commonplant_frontend/features/friend/data/dtos/friend_requests.dart';
import 'package:dio/dio.dart';

class FriendRemoteDataSource {
  const FriendRemoteDataSource(this._dio);

  final Dio _dio;

  Future<Object?> getRequestsRaw() =>
      apiResponse(_dio.get<Object?>('/friends/requests'));

  Future<void> sendRequest(
    SendFriendRequest request, {
    String? idempotencyKey,
  }) => apiResponse(
    _dio.post<Object?>(
      '/friends/request',
      options: Options(headers: idempotencyHeaders(idempotencyKey)),
      data: request.toJson(),
    ),
  );

  Future<void> acceptRequest(FriendDecisionRequest request) => apiResponse(
    _dio.post<Object?>('/friends/accept', data: request.toJson()),
  );

  Future<void> declineRequest(FriendDecisionRequest request) => apiResponse(
    _dio.post<Object?>('/friends/decline', data: request.toJson()),
  );

  Future<void> deleteRequest(FriendDecisionRequest request) =>
      apiResponse(_dio.delete<Object?>('/friends/request/${request.friendId}'));
}
