import 'dart:convert';

import 'package:commonplant_frontend/core/network/api_response.dart';
import 'package:commonplant_frontend/core/network/idempotency.dart';
import 'package:commonplant_frontend/features/plant/data/dtos/plant_requests.dart';
import 'package:dio/dio.dart';

abstract interface class PlantRemoteDataSource {
  Future<Object?> getPlants({int page = 0, int size = 20});

  Future<void> createPlant(
    CreatePlantRequest request, {
    String? idempotencyKey,
    MultipartFile? image,
  });

  Future<Object?> getPlant({required String plantId});

  Future<Object?> getPlantEditInfo({required String plantId});

  Future<void> updatePlant({
    required String plantId,
    required String placeCode,
    required UpdatePlantRequest request,
    MultipartFile? image,
  });

  Future<void> deletePlant({
    required String plantId,
    required String placeCode,
  });
}

class DioPlantRemoteDataSource implements PlantRemoteDataSource {
  const DioPlantRemoteDataSource(this._dio);

  final Dio _dio;

  @override
  Future<Object?> getPlants({int page = 0, int size = 20}) => apiResponse(
    _dio.get<Object?>('/plants', queryParameters: {'page': page, 'size': size}),
  );

  @override
  Future<void> createPlant(
    CreatePlantRequest request, {
    String? idempotencyKey,
    MultipartFile? image,
  }) => apiResponse(
    _dio.post<Object?>(
      '/plants',
      options: Options(headers: idempotencyHeaders(idempotencyKey)),
      data: FormData.fromMap({
        'plant': MultipartFile.fromString(
          jsonEncode(request.toJson()),
          contentType: DioMediaType('application', 'json'),
        ),
        if (image != null) 'image': image,
      }),
    ),
  );

  @override
  Future<Object?> getPlant({required String plantId}) =>
      apiResponse(_dio.get<Object?>('/plants/$plantId'));

  @override
  Future<Object?> getPlantEditInfo({required String plantId}) =>
      apiResponse(_dio.get<Object?>('/plants/$plantId/edit'));

  @override
  Future<void> updatePlant({
    required String plantId,
    required String placeCode,
    required UpdatePlantRequest request,
    MultipartFile? image,
  }) => apiResponse(
    _dio.put<Object?>(
      '/plants/$plantId',
      queryParameters: {'placeCode': placeCode},
      data: FormData.fromMap({
        'plant': MultipartFile.fromString(
          jsonEncode(request.toJson()),
          contentType: DioMediaType('application', 'json'),
        ),
        if (image != null) 'image': image,
      }),
    ),
  );

  @override
  Future<void> deletePlant({
    required String plantId,
    required String placeCode,
  }) => apiResponse(
    _dio.delete<Object?>(
      '/plants/$plantId',
      queryParameters: {'placeCode': placeCode},
    ),
  );
}
