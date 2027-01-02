import 'dart:convert';

import 'package:commonplant_frontend/core/network/api_response.dart';
import 'package:commonplant_frontend/core/network/confirmed_response.dart';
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
  Future<Object?> getMyGarden() =>
      apiResponse(_dio.get<Object?>('/place/myGarden'));

  @override
  Future<Object?> getUserPlaces() =>
      apiResponse(_dio.get<Object?>('/place/user'));

  @override
  Future<Object?> getPlace(String code) =>
      apiResponse(_dio.get<Object?>('/place/${Uri.encodeComponent(code)}'));

  @override
  Future<Object?> getPlaceMembers(String code) => apiResponse(
    _dio.get<Object?>('/place/${Uri.encodeComponent(code)}/members'),
  );

  @override
  Future<void> changePlaceOwner({
    required String code,
    required String targetNanoId,
  }) => apiResponse(
    _dio.put<Object?>(
      '/place/${Uri.encodeComponent(code)}/owner/${Uri.encodeComponent(targetNanoId)}',
    ),
  );

  @override
  Future<Object?> createPlace(
    CreatePlaceRequest request, {
    String? idempotencyKey,
    MultipartFile? image,
  }) => apiResponse(
    _dio.post<Object?>(
      '/place/create',
      options: Options(headers: idempotencyHeaders(idempotencyKey)),
      data: FormData.fromMap({
        'place': MultipartFile.fromString(
          jsonEncode(request.toJson()),
          contentType: DioMediaType('application', 'json'),
        ),
        if (image != null) 'image': image,
      }),
    ),
  );

  @override
  Future<Object?> updatePlace({
    required String code,
    required UpdatePlaceRequest request,
    MultipartFile? image,
  }) => apiResponse(
    _dio.put<Object?>(
      '/place/update/${Uri.encodeComponent(code)}',
      data: FormData.fromMap({
        'place': MultipartFile.fromString(
          jsonEncode(request.toJson()),
          contentType: DioMediaType('application', 'json'),
        ),
        if (image != null) 'image': image,
      }),
    ),
  );

  @override
  Future<void> deletePlace(String code) => apiResponse(
    _dio.delete<Object?>('/place/delete/${Uri.encodeComponent(code)}'),
  );

  @override
  Future<void> leavePlace(String code) => apiResponse(
    _dio.delete<Object?>('/place/leave/${Uri.encodeComponent(code)}'),
  );

  @override
  Future<void> leaveAllPlaces() =>
      confirmEmptyResult(_dio.delete<Object?>('/place/leave'));
}
