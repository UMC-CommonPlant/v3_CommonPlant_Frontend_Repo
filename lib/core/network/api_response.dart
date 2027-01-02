import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/network/api_response_parser.dart';
import 'package:dio/dio.dart';

/// 일반 API는 성공 표시가 없는 기존 응답과 빈 성공 본문도 허용한다.
/// 회원 탈퇴처럼 명시적인 확인이 필요한 요청은 confirmedResult를 사용한다.
Future<Object?> apiResponse(Future<Response<Object?>> request) async {
  try {
    final response = await request;
    var payload = response.data;
    if (payload is String) {
      final body = payload.trimLeft();
      if (body.startsWith('<')) {
        throw const ApiException(message: 'API 응답 형식이 올바르지 않습니다.');
      }
      if (body.startsWith('{') || body.startsWith('[')) {
        payload = decodeResponseData(body);
      }
    }
    if (payload is JsonMap && _reportsFailure(payload)) {
      throw ApiException.fromResponse(payload, statusCode: response.statusCode);
    }
    return payload;
  } on DioException catch (error) {
    throw ApiException.fromDio(error);
  }
}

bool _reportsFailure(JsonMap body) {
  if (body['status'] case final int status when status >= 400) return true;
  for (final key in const ['success', 'isSuccess']) {
    if (body.containsKey(key) && body[key] != true) return true;
  }
  return false;
}
