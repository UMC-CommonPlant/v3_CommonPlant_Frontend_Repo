import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/network/api_response_parser.dart';
import 'package:commonplant_frontend/features/friend/domain/entities/friend_invitation.dart';

List<FriendInvitation> friendInvitationsFromResponse(Object? data) {
  final response = jsonObjectFromResponse(data, context: '친구 요청 목록 조회');
  final result = response['result'];

  if (result is! JsonMap) {
    throw const ApiException(message: '친구 요청 목록 result가 응답에 없습니다.');
  }

  final requests = result['requests'];

  if (requests is! List) {
    throw const ApiException(message: '친구 요청 목록이 목록 형식이 아닙니다.');
  }

  return [
    for (final (index, request) in requests.indexed)
      friendInvitationFromJson(
        _requireJsonMap(request, context: '친구 요청 ${index + 1}번째 항목'),
      ),
  ];
}

FriendInvitation friendInvitationFromJson(JsonMap json) {
  final id = readOptionalInt(json, const ['friendId']);

  if (id == null) {
    throw const ApiException(message: '친구 요청 ID 필드가 응답에 없습니다: friendId');
  }

  return FriendInvitation(
    id: id,
    senderName: readRequiredString(json, const ['senderName'], '친구 요청 발신자 이름'),
    senderImageUrl: _senderImageUrl(json),
    placeCode: readRequiredString(json, const ['placeCode'], '친구 요청 장소 코드'),
    placeName: readRequiredString(json, const ['placeName'], '친구 요청 장소 이름'),
    placeAddress: readRequiredString(json, const [
      'placeAddress',
    ], '친구 요청 장소 주소'),
    status: readRequiredString(json, const ['status'], '친구 요청 상태'),
  );
}

String? _senderImageUrl(JsonMap json) {
  final url = readNonBlankString(json, const ['senderImgUrl']);
  if (url == null) return null;

  // 저장 키만 내려오면 공개 주소를 알 수 없으므로 기본 프로필을 사용한다.
  final uri = Uri.tryParse(url);
  if (uri == null || uri.host.isEmpty) return null;
  return uri.scheme == 'https' || uri.scheme == 'http' ? url : null;
}

JsonMap _requireJsonMap(Object? value, {required String context}) {
  if (value is JsonMap) {
    return value;
  }

  throw ApiException(message: '$context 응답이 JSON object 형식이 아닙니다.');
}
