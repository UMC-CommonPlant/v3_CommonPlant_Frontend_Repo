import 'dart:convert';

import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/network/api_response_parser.dart';
import 'package:dio/dio.dart';

/// 서버가 요청을 처리했는지 알 수 없다. 성공 처리나 자동 재전송 전에 확인이 필요하다.
class UnconfirmedResponseException extends ApiException {
  const UnconfirmedResponseException() : super(message: '요청 결과를 확인하지 못했어요.');
}

/// 후속 작업에 명시적인 성공 확인이 필요한 JsonResponse에만 사용한다.
Future<Object?> confirmedResult(Future<Response<Object?>> request) async {
  try {
    final response = await request;
    final types = response.headers[Headers.contentTypeHeader];
    if (response.statusCode != 200 ||
        (types != null &&
            (types.length != 1 || !Transformer.isJsonMimeType(types.single)))) {
      throw const UnconfirmedResponseException();
    }

    // Content-Type이 없으면 Dio가 JSON을 문자열로 전달할 수 있다.
    final data = response.data;
    final body = types == null && data is String ? jsonDecode(data) : data;
    if (body is! JsonMap ||
        !_hasSuccessFlag(body) ||
        body['code'] != null ||
        body['errorCode'] != null ||
        body['error'] != null ||
        body['errors'] != null ||
        (body.containsKey('status') && body['status'] != 200) ||
        !body.containsKey('result')) {
      throw const UnconfirmedResponseException();
    }
    return body['result'];
  } on FormatException {
    throw const UnconfirmedResponseException();
  } on DioException catch (error) {
    // Dio가 응답을 읽거나 JSON을 디코딩하다 중단되면 HTTP 상태도 유실될 수 있다.
    if (error.type == DioExceptionType.unknown && error.response == null) {
      throw const UnconfirmedResponseException();
    }
    throw ApiException.fromDio(error);
  }
}

bool _hasSuccessFlag(JsonMap body) {
  final flags = const ['success', 'isSuccess'].where(body.containsKey);
  return flags.isNotEmpty && flags.every((key) => body[key] == true);
}

Future<void> confirmEmptyResult(Future<Response<Object?>> request) async {
  if (await confirmedResult(request) != null) {
    throw const UnconfirmedResponseException();
  }
}
