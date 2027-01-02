import 'dart:convert';

import 'package:commonplant_frontend/core/network/api_response.dart';
import 'package:commonplant_frontend/core/network/confirmed_response.dart';
import 'package:commonplant_frontend/features/user/data/dtos/user_requests.dart';
import 'package:dio/dio.dart';

class UserRemoteDataSource {
  const UserRemoteDataSource(this._dio);

  final Dio _dio;

  Future<Object?> getMe() => apiResponse(_dio.get<Object?>('/users'));

  Future<Object?> searchUsers(String keyword) =>
      apiResponse(_dio.get<Object?>('/users/${Uri.encodeComponent(keyword)}'));

  Future<Object?> updateMe(UpdateUserRequest request, {MultipartFile? image}) =>
      apiResponse(
        _dio.put<Object?>(
          '/users',
          data: FormData.fromMap({
            'user': MultipartFile.fromString(
              jsonEncode(request.toJson()),
              contentType: DioMediaType('application', 'json'),
            ),
            if (image != null) 'image': image,
          }),
        ),
      );

  Future<void> deleteMe() => confirmEmptyResult(_dio.delete<Object?>('/users'));

  Future<Object?> getWithdrawalUser() =>
      confirmedResult(_dio.get<Object?>('/users'));
}
