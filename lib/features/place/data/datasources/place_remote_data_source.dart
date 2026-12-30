import 'dart:convert';

import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/network/idempotency.dart';
import 'package:commonplant_frontend/features/place/data/dtos/place_requests.dart';
import 'package:dio/dio.dart';

abstract interface class PlaceRemoteDataSource {
  Future<Object?> getMyGarden();

  Future<Object?> getUserPlaces();

  Future<Object?> getPlace(String code);

  Future<Object?> getPlaceMembers(String code);

  Future<void> changePlaceOwner({
    required String code,
    required String targetNanoId,
  });

  Future<Object?> createPlace(
    CreatePlaceRequest request, {
    String? idempotencyKey,
    MultipartFile? image,
  });

  Future<Object?> updatePlace({
    required String code,
    required UpdatePlaceRequest request,
    MultipartFile? image,
  });

  Future<void> deletePlace(String code);

  Future<void> leavePlace(String code);

  Future<void> leaveAllPlaces();
}

class DioPlaceRemoteDataSource implements PlaceRemoteDataSource {
  const DioPlaceRemoteDataSource(this._dio);

  final Dio _dio;

  @override
  Future<Object?> getMyGarden() async {
    try {
      final response = await _dio.get<Object?>('/place/myGarden');

      return response.data;
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  @override
  Future<Object?> getUserPlaces() async {
    try {
      final response = await _dio.get<Object?>('/place/user');

      return response.data;
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  @override
  Future<Object?> getPlace(String code) async {
    try {
      final response = await _dio.get<Object?>('/place/$code');

      return response.data;
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  @override
  Future<Object?> getPlaceMembers(String code) async {
    try {
      final response = await _dio.get<Object?>(
        '/place/${Uri.encodeComponent(code)}/members',
      );

      return response.data;
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  @override
  Future<void> changePlaceOwner({
    required String code,
    required String targetNanoId,
  }) async {
    try {
      await _dio.put<Object?>(
        '/place/${Uri.encodeComponent(code)}/owner/${Uri.encodeComponent(targetNanoId)}',
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  @override
  Future<Object?> createPlace(
    CreatePlaceRequest request, {
    String? idempotencyKey,
    MultipartFile? image,
  }) async {
    try {
      final response = await _dio.post<Object?>(
        '/place/create',
        options: Options(headers: idempotencyHeaders(idempotencyKey)),
        data: FormData.fromMap({
          'place': MultipartFile.fromString(
            jsonEncode(request.toJson()),
            contentType: DioMediaType('application', 'json'),
          ),
          if (image != null) 'image': image,
        }),
      );

      return response.data;
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  @override
  Future<Object?> updatePlace({
    required String code,
    required UpdatePlaceRequest request,
    MultipartFile? image,
  }) async {
    try {
      final response = await _dio.put<Object?>(
        '/place/update/$code',
        data: FormData.fromMap({
          'place': MultipartFile.fromString(
            jsonEncode(request.toJson()),
            contentType: DioMediaType('application', 'json'),
          ),
          if (image != null) 'image': image,
        }),
      );

      return response.data;
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  @override
  Future<void> deletePlace(String code) async {
    try {
      await _dio.delete<Object?>('/place/delete/$code');
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  @override
  Future<void> leavePlace(String code) async {
    try {
      await _dio.delete<Object?>('/place/leave/${Uri.encodeComponent(code)}');
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  @override
  Future<void> leaveAllPlaces() async {
    try {
      await _dio.delete<Object?>('/place/leave');
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }
}
