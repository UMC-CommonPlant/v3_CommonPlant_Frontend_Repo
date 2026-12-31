import 'dart:typed_data';

import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/network/confirmed_response.dart';
import 'package:commonplant_frontend/features/user/data/datasources/user_remote_data_source.dart';
import 'package:commonplant_frontend/features/user/data/dtos/user_requests.dart';
import 'package:commonplant_frontend/features/user/data/repositories/user_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UserRemoteDataSource', () {
    test('내 정보 조회는 GET /users로 요청한다', () async {
      final adapter = _CapturingAdapter();
      final dataSource = UserRemoteDataSource(_dioWith(adapter));

      await dataSource.getMe();

      expect(adapter.latestOptions.method, 'GET');
      expect(adapter.latestOptions.path, '/users');
    });

    test('사용자 검색은 keyword path를 인코딩해 요청한다', () async {
      final adapter = _CapturingAdapter();
      final dataSource = UserRemoteDataSource(_dioWith(adapter));

      await dataSource.searchUsers('커먼 식집사');

      expect(adapter.latestOptions.method, 'GET');
      expect(
        adapter.latestOptions.path,
        '/users/%EC%BB%A4%EB%A8%BC%20%EC%8B%9D%EC%A7%91%EC%82%AC',
      );
    });

    test('내 정보 수정은 multipart PUT /users로 요청한다', () async {
      final adapter = _CapturingAdapter();
      final dataSource = UserRemoteDataSource(_dioWith(adapter));

      await dataSource.updateMe(const UpdateUserRequest(name: '커먼'));

      expect(adapter.latestOptions.method, 'PUT');
      expect(adapter.latestOptions.path, '/users');
      expect(
        adapter.latestOptions.contentType,
        startsWith('multipart/form-data'),
      );
    });

    test('회원 탈퇴는 DELETE /users로 요청한다', () async {
      final adapter = _CapturingAdapter(
        body:
            '{"success":true,"status":200,"message":"deleteUser","result":null}',
      );
      final dataSource = UserRemoteDataSource(_dioWith(adapter));

      await dataSource.deleteMe();

      expect(adapter.latestOptions.method, 'DELETE');
      expect(adapter.latestOptions.path, '/users');
    });

    for (final (status, code) in [
      (401, 'A004'),
      (404, 'U101'),
      (409, 'U104'),
    ]) {
      test('회원 탈퇴 $status $code는 기존 API 오류를 그대로 전달한다', () async {
        final adapter = _CapturingAdapter(
          body: '{"code":"$code"}',
          status: status,
        );
        final source = UserRemoteDataSource(_dioWith(adapter));
        await expectLater(
          source.deleteMe(),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'status', status)
                .having((e) => e.code, 'code', code),
          ),
        );
      });
    }

    for (final body in [
      '{"success":false,"result":{"id":"u","name":"사용자"}}',
      '{"result":{"id":"u","name":"사용자"}}',
      '{"success":true,"result":null}',
      '{"success":true,"result":{"id":false,"name":"사용자"}}',
      '{"success":true,"result":{"id":"  ","name":"사용자"}}',
      '{"success":true,"result":{"id":"u","name":42}}',
      '{"success":true,"result":{"id":"u","name":" "}}',
    ]) {
      test('탈퇴 재확인에서 올바른 사용자 응답만 활성 상태로 인정한다 $body', () async {
        final source = UserRemoteDataSource(
          _dioWith(_CapturingAdapter(body: body)),
        );
        await expectLater(
          UserRepository(source).verifyActiveAccount(),
          throwsA(isA<UnconfirmedResponseException>()),
        );
      });
    }
  });
}

Dio _dioWith(HttpClientAdapter adapter) {
  return Dio(BaseOptions(baseUrl: 'https://example.com'))
    ..httpClientAdapter = adapter;
}

class _CapturingAdapter implements HttpClientAdapter {
  _CapturingAdapter({this.body = '{}', this.status = 200});

  final String body;
  final int status;
  late RequestOptions latestOptions;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    latestOptions = options;

    return ResponseBody.fromString(
      body,
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}
