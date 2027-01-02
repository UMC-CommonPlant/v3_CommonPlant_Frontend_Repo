import 'package:commonplant_frontend/features/plant/domain/entities/plant_detail.dart';
import 'package:commonplant_frontend/features/plant/domain/entities/plant_summary.dart';
import 'package:dio/dio.dart';

abstract interface class PlantRepository {
  /// [page]부터 마지막 페이지까지의 식물을 순서대로 반환한다.
  Future<List<PlantSummary>> fetchPlants({int page = 0, int size = 20});

  Future<void> createPlant({
    String? idempotencyKey,
    MultipartFile? image,
    required String placeCode,
    required String nickname,
    String? scientificNameKo,
    String? scientificNameEn,
    String? lastWateredDate,
    String? description,
  });

  Future<PlantDetail> fetchPlant({required String plantId});

  Future<PlantEditInfo> fetchPlantEditInfo({required String plantId});

  Future<void> updatePlant({
    MultipartFile? image,
    required String plantId,
    required String placeCode,
    String? imageKey,
    String? nickname,
    String? lastWateredDate,
  });

  Future<void> deletePlant({
    required String plantId,
    required String placeCode,
  });
}
