import 'package:commonplant_frontend/features/friend/data/dtos/friend_requests.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SendFriendRequest', () {
    test('receiverNanoId 배열과 placeCode를 JSON으로 직렬화한다', () {
      final request = SendFriendRequest(
        receiverNanoIds: const ['nano-2', 'nano-3'],
        placeCode: 'aBcDeF',
      );

      expect(request.toJson(), {
        'receiverNanoId': ['nano-2', 'nano-3'],
        'placeCode': 'aBcDeF',
      });
    });
  });

  group('FriendDecisionRequest', () {
    test('friendId를 JSON으로 직렬화한다', () {
      const request = FriendDecisionRequest(friendId: 1);

      expect(request.toJson(), {'friendId': 1});
    });
  });
}
