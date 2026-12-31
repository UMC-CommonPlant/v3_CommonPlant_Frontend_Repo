import 'package:commonplant_frontend/features/friend/data/datasources/friend_remote_data_source.dart';
import 'package:commonplant_frontend/features/friend/data/dtos/friend_requests.dart';
import 'package:commonplant_frontend/features/friend/data/repositories/friend_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FriendRepository', () {
    test('친구 요청 목록 응답을 typed entity로 변환한다', () async {
      final dataSource = _RecordingFriendRemoteDataSource(
        requestsRawResponse: const {
          'success': true,
          'result': {
            'requests': [
              {
                'friendId': 1,
                'senderName': '커먼맘',
                'senderImgUrl': null,
                'placeCode': 'place-code',
                'placeName': '거실 정원',
                'placeAddress': '서울시 노원구',
                'status': 'PENDING',
              },
            ],
          },
        },
      );
      final repository = FriendRepository(dataSource);

      final response = await repository.fetchRequests();

      expect(response, hasLength(1));
      expect(response.single.id, 1);
      expect(response.single.senderName, '커먼맘');
      expect(response.single.placeCode, 'place-code');
    });

    test('친구 요청 전송은 datasource에 request를 위임한다', () async {
      final dataSource = _RecordingFriendRemoteDataSource();
      final repository = FriendRepository(dataSource);
      final request = SendFriendRequest(
        receiverNanoIds: const ['nano-2'],
        placeCode: 'aBcDeF',
      );

      await expectLater(repository.sendRequest(request), completes);

      expect(dataSource.latestSendRequest, same(request));
    });

    test('친구 요청 수락과 거절은 datasource에 request를 위임한다', () async {
      final dataSource = _RecordingFriendRemoteDataSource();
      final repository = FriendRepository(dataSource);
      const request = FriendDecisionRequest(friendId: 1);

      await expectLater(repository.acceptRequest(request), completes);
      await expectLater(repository.declineRequest(request), completes);

      expect(dataSource.latestAcceptRequest, same(request));
      expect(dataSource.latestDeclineRequest, same(request));
    });

    test('받은 친구 요청 삭제는 거절과 구별해 datasource에 위임한다', () async {
      final dataSource = _RecordingFriendRemoteDataSource();
      final repository = FriendRepository(dataSource);
      const request = FriendDecisionRequest(friendId: 41);

      await repository.deleteRequest(request);

      expect(dataSource.latestDeleteRequest, same(request));
      expect(dataSource.latestDeclineRequest, isNull);
    });
  });
}

class _RecordingFriendRemoteDataSource extends FriendRemoteDataSource {
  _RecordingFriendRemoteDataSource({this.requestsRawResponse}) : super(Dio());

  final Object? requestsRawResponse;
  SendFriendRequest? latestSendRequest;
  FriendDecisionRequest? latestAcceptRequest;
  FriendDecisionRequest? latestDeclineRequest;
  FriendDecisionRequest? latestDeleteRequest;

  @override
  Future<Object?> getRequestsRaw() async {
    return requestsRawResponse;
  }

  @override
  Future<void> sendRequest(
    SendFriendRequest request, {
    String? idempotencyKey,
  }) async {
    latestSendRequest = request;
  }

  @override
  Future<void> acceptRequest(FriendDecisionRequest request) async {
    latestAcceptRequest = request;
  }

  @override
  Future<void> declineRequest(FriendDecisionRequest request) async {
    latestDeclineRequest = request;
  }

  @override
  Future<void> deleteRequest(FriendDecisionRequest request) async {
    latestDeleteRequest = request;
  }
}
