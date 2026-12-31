import 'dart:typed_data';

import 'package:commonplant_frontend/features/friend/data/datasources/friend_remote_data_source.dart';
import 'package:commonplant_frontend/features/friend/data/dtos/friend_requests.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FriendRemoteDataSource', () {
    test('친구 요청 목록은 GET /friends/requests로 요청한다', () async {
      final adapter = _CapturingAdapter();
      final dataSource = FriendRemoteDataSource(_dioWith(adapter));

      await dataSource.getRequestsRaw();

      expect(adapter.latestOptions.method, 'GET');
      expect(adapter.latestOptions.path, '/friends/requests');
    });

    test('친구 요청 전송은 POST /friends/request로 요청한다', () async {
      final adapter = _CapturingAdapter();
      final dataSource = FriendRemoteDataSource(_dioWith(adapter));

      await dataSource.sendRequest(
        SendFriendRequest(
          receiverNanoIds: const ['nano-2'],
          placeCode: 'aBcDeF',
        ),
      );

      expect(adapter.latestOptions.method, 'POST');
      expect(adapter.latestOptions.path, '/friends/request');
    });

    test('친구 요청 수락은 POST /friends/accept로 요청한다', () async {
      final adapter = _CapturingAdapter();
      final dataSource = FriendRemoteDataSource(_dioWith(adapter));

      await dataSource.acceptRequest(const FriendDecisionRequest(friendId: 1));

      expect(adapter.latestOptions.method, 'POST');
      expect(adapter.latestOptions.path, '/friends/accept');
    });

    test('친구 요청 거절은 POST /friends/decline으로 요청한다', () async {
      final adapter = _CapturingAdapter();
      final dataSource = FriendRemoteDataSource(_dioWith(adapter));

      await dataSource.declineRequest(const FriendDecisionRequest(friendId: 1));

      expect(adapter.latestOptions.method, 'POST');
      expect(adapter.latestOptions.path, '/friends/decline');
    });

    test('받은 친구 요청 삭제는 본문 없이 요청 ID를 경로에 담는다', () async {
      final adapter = _CapturingAdapter();
      final dataSource = FriendRemoteDataSource(_dioWith(adapter));

      await dataSource.deleteRequest(const FriendDecisionRequest(friendId: 41));

      expect(adapter.latestOptions.method, 'DELETE');
      expect(adapter.latestOptions.path, '/friends/request/41');
      expect(adapter.latestOptions.data, isNull);
    });
  });
}

Dio _dioWith(HttpClientAdapter adapter) {
  return Dio(BaseOptions(baseUrl: 'https://example.com'))
    ..httpClientAdapter = adapter;
}

class _CapturingAdapter implements HttpClientAdapter {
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
      '{}',
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}
