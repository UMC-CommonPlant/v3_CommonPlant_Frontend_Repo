class SendFriendRequest {
  const SendFriendRequest({
    required this.receiverNanoIds,
    required this.placeCode,
  });

  final List<String> receiverNanoIds;
  final String placeCode;

  Map<String, Object?> toJson() {
    return {'receiverNanoId': receiverNanoIds, 'placeCode': placeCode};
  }
}

class FriendDecisionRequest {
  const FriendDecisionRequest({required this.friendId});

  final int friendId;

  Map<String, Object?> toJson() {
    return {'friendId': friendId};
  }
}
