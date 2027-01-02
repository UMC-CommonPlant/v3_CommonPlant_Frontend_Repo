import 'dart:convert';

import 'package:commonplant_frontend/core/network/api_response.dart';
import 'package:commonplant_frontend/core/network/auth_interceptor.dart';
import 'package:commonplant_frontend/features/login/data/dtos/auth_requests.dart';
import 'package:dio/dio.dart';

class AuthRemoteDataSource {
  const AuthRemoteDataSource(this._dio);

  final Dio _dio;

  Future<Object?> login(LoginRequest request) =>
      apiResponse(_dio.post<Object?>('/auth/login', data: request.toJson()));

  Future<Object?> refresh(RefreshRequest request) => apiResponse(
    _dio.post<Object?>(
      '/auth/refresh',
      data: request.toJson(),
      options: Options(
        contentType: Headers.jsonContentType,
        extra: const {skipAccessTokenExtraKey: true},
      ),
    ),
  );

  Future<Object?> register(RegisterRequest request, {MultipartFile? image}) =>
      apiResponse(
        _dio.post<Object?>(
          '/auth/register',
          data: FormData.fromMap({
            'register': MultipartFile.fromString(
              jsonEncode(request.toJson()),
              contentType: DioMediaType('application', 'json'),
            ),
            if (image != null) 'image': image,
          }),
        ),
      );
}
