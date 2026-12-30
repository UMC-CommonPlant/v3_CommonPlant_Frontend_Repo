import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/network/api_response_parser.dart';
import 'package:commonplant_frontend/core/network/paged_list.dart';
import 'package:commonplant_frontend/features/memo/data/datasources/memo_remote_data_source.dart';
import 'package:commonplant_frontend/features/memo/data/mappers/memo_mapper.dart';
import 'package:commonplant_frontend/features/memo/domain/entities/plant_memo.dart';
import 'package:commonplant_frontend/features/memo/domain/repositories/memo_repository.dart';
import 'package:dio/dio.dart';

class MemoRepositoryImpl implements MemoRepository {
  const MemoRepositoryImpl(this._source);
  final MemoRemoteDataSource _source;
  @override
  Future<List<PlantMemo>> fetchRecentMemos(String plantId) async {
    return memosFromResponse(await _source.list(plantId, 0, 3));
  }

  @override
  Future<List<PlantMemo>> fetchMemos(String plantId) {
    const size = 20;
    return fetchPagedList<PlantMemo>(
      size: size,
      fetch: (page) => _source.list(plantId, page, size),
      parse: memosFromResponse,
      idOf: (item) => item.id,
      context: '메모 목록',
    );
  }

  @override
  Future<PlantMemo> fetchMemo(String plantId, String memoId) async {
    final raw = await _source.detail(plantId, memoId);
    final memo = memoFromJson(unwrapJsonObject(raw, context: '메모 상세'));
    if (memo.id != memoId) {
      throw const ApiException(message: '요청한 메모와 응답이 다릅니다.');
    }
    return memo;
  }

  @override
  Future<void> saveMemo({
    String? idempotencyKey,
    required String plantId,
    String? memoId,
    required String content,
    String? imageKey,
    MultipartFile? image,
  }) => _source.save(
    idempotencyKey: idempotencyKey,
    plantId: plantId,
    memoId: memoId,
    content: content,
    imageKey: imageKey,
    image: image,
  );

  @override
  Future<void> deleteMemo(String plantId, String memoId) =>
      _source.delete(plantId, memoId);
}
