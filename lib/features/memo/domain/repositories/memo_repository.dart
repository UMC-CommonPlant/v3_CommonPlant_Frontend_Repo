import 'package:commonplant_frontend/features/memo/domain/entities/plant_memo.dart';
import 'package:dio/dio.dart';

abstract interface class MemoRepository {
  Future<List<PlantMemo>> fetchRecentMemos(String plantId);
  Future<List<PlantMemo>> fetchMemos(String plantId);
  Future<PlantMemo> fetchMemo(String plantId, String memoId);
  Future<void> saveMemo({
    String? idempotencyKey,
    required String plantId,
    String? memoId,
    required String content,
    String? imageKey,
    MultipartFile? image,
  });
  Future<void> deleteMemo(String plantId, String memoId);
}
