import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/network/api_response_parser.dart';
import 'package:commonplant_frontend/features/plant/data/datasources/plant_remote_data_source.dart';
import 'package:commonplant_frontend/features/plant/data/dtos/plant_requests.dart';
import 'package:commonplant_frontend/features/plant/data/mappers/plant_mapper.dart';
import 'package:commonplant_frontend/features/plant/domain/entities/plant_detail.dart';
import 'package:commonplant_frontend/features/plant/domain/entities/plant_summary.dart';
import 'package:commonplant_frontend/features/plant/domain/repositories/plant_repository.dart';
import 'package:commonplant_frontend/features/plant/plant_detail_lookup.dart';
import 'package:dio/dio.dart';

class PlantRepositoryImpl implements PlantRepository {
  const PlantRepositoryImpl(this._remoteDataSource);

  final PlantRemoteDataSource _remoteDataSource;

  @override
  Future<List<PlantSummary>> fetchPlants({int page = 0, int size = 20}) {
    return plantSummariesFromPages(
      startPage: page,
      size: size,
      fetch: (index) => _remoteDataSource.getPlants(page: index, size: size),
    );
  }

  @override
  Future<void> createPlant({
    String? idempotencyKey,
    required String placeCode,
    required String nickname,
    String? scientificNameKo,
    String? scientificNameEn,
    String? lastWateredDate,
    String? description,
    MultipartFile? image,
  }) {
    final request = CreatePlantRequest(
      placeCode: placeCode,
      nickname: nickname,
      scientificNameKo: scientificNameKo,
      scientificNameEn: scientificNameEn,
      lastWateredDate: lastWateredDate,
      description: description,
    );

    return _remoteDataSource.createPlant(
      request,
      image: image,
      idempotencyKey: idempotencyKey,
    );
  }

  @override
  Future<PlantDetail> fetchPlant({required String plantId}) async {
    final data = await _remoteDataSource.getPlant(plantId: plantId);

    final json = unwrapJsonObject(data, context: '식물 상세 조회');
    final responseId = plantIdFromJson(json, expectedId: plantId);
    // 상세 응답은 애칭을 생략할 수 있다. 같은 식물로 확인될 때만 보충한다.
    String? nickname;
    var nameLookupFailed = false;
    if (responseId != null && plantDisplayNameFromJson(json) == null) {
      try {
        nickname = (await fetchPlantEditInfo(plantId: plantId)).name;
      } on ApiException catch (error) {
        if (!canSkipPlantDetailLookup(error)) {
          rethrow;
        }
        nickname = '이름을 불러오지 못한 식물';
        nameLookupFailed = true;
      }
    }
    return plantDetailFromJson(
      json,
      fallbackId: plantId,
      fallbackName: nickname,
      nameLookupFailed: nameLookupFailed,
    );
  }

  @override
  Future<PlantEditInfo> fetchPlantEditInfo({required String plantId}) async {
    final data = await _remoteDataSource.getPlantEditInfo(plantId: plantId);

    return plantEditInfoFromResponse(data, expectedId: plantId);
  }

  @override
  Future<void> updatePlant({
    required String plantId,
    required String placeCode,
    String? imageKey,
    String? nickname,
    String? lastWateredDate,
    MultipartFile? image,
  }) {
    final request = UpdatePlantRequest(
      imageKey: imageKey,
      nickname: nickname,
      lastWateredDate: lastWateredDate,
    );

    return _remoteDataSource.updatePlant(
      plantId: plantId,
      placeCode: placeCode,
      request: request,
      image: image,
    );
  }

  @override
  Future<void> deletePlant({
    required String plantId,
    required String placeCode,
  }) {
    return _remoteDataSource.deletePlant(
      plantId: plantId,
      placeCode: placeCode,
    );
  }
}
