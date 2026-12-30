import 'dart:convert';

import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/network/idempotency.dart';
import 'package:dio/dio.dart';

class MemoRemoteDataSource {
  const MemoRemoteDataSource(this._dio);
  final Dio _dio;

  String _path(String plantId, [String? memoId]) {
    final ids = [plantId, if (memoId != null) memoId];
    if (ids.any((id) => !RegExp(r'^[1-9][0-9]*$').hasMatch(id))) {
      throw const ApiException(message: '식물 또는 메모 번호를 확인해 주세요.');
    }
    return '/memo/${ids.join('/')}';
  }

  Future<Object?> _request(
    String method,
    String path, {
    Map<String, Object>? query,
    FormData? body,
    String? idempotencyKey,
  }) async {
    try {
      final response = await _dio.request<Object?>(
        path,
        options: Options(
          method: method,
          headers: idempotencyHeaders(idempotencyKey),
        ),
        queryParameters: query,
        data: body,
      );
      final payload = response.data;
      if (payload is Map &&
          (payload['success'] == false || payload['isSuccess'] == false)) {
        throw const ApiException(message: '메모 요청을 완료하지 못했어요.');
      }
      return payload;
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<Object?> list(String plantId, int page, int size) =>
      _request('GET', _path(plantId), query: {'page': page, 'size': size});
  Future<Object?> detail(String plantId, String memoId) =>
      _request('GET', _path(plantId, memoId));
  Future<void> save({
    String? idempotencyKey,
    required String plantId,
    String? memoId,
    required String content,
    String? imageKey,
    MultipartFile? image,
  }) async {
    final json = {
      'content': content,
      if (memoId != null && image == null && imageKey != null)
        'imageKey': imageKey,
    };
    await _request(
      memoId == null ? 'POST' : 'PUT',
      _path(plantId, memoId),
      idempotencyKey: memoId == null ? idempotencyKey : null,
      body: FormData.fromMap({
        'memo': MultipartFile.fromString(
          jsonEncode(json),
          contentType: DioMediaType('application', 'json'),
        ),
        if (image != null) 'image': image,
      }),
    );
  }

  Future<void> delete(String plantId, String memoId) async {
    await _request('DELETE', _path(plantId, memoId));
  }
}
