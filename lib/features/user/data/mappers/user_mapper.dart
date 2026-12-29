import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/network/api_response_parser.dart';
import 'package:commonplant_frontend/features/user/domain/entities/user_profile.dart';

// 검색 결과의 id는 친구 요청의 수신자로 사용하므로 다른 필드나 타입으로 대체하지 않는다.
UserProfile searchedUserFromJson(JsonMap json) {
  final id = readNonBlankString(json, const ['id']);
  if (id == null) {
    throw const ApiException(message: '검색한 사용자의 ID를 확인할 수 없습니다.');
  }
  return _profile(json, id);
}

UserProfile userProfileFromJson(JsonMap json) {
  final id = readRequiredString(json, const [
    'id',
    'userId',
    'nanoId',
  ], '사용자 ID');
  return _profile(json, id);
}

UserProfile _profile(JsonMap json, String id) {
  return UserProfile(
    id: id,
    name: readRequiredString(json, const ['name'], '사용자 이름'),
    email: readOptionalString(json, const ['email']),
    provider: readOptionalString(json, const ['provider']),
    imgUrl: readOptionalString(json, const ['imgUrl', 'imageUrl']),
    introduction: readOptionalString(json, const ['introduction']),
  );
}
