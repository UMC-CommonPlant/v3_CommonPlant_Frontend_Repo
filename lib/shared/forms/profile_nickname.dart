const int _profileNicknameMinLength = 2;
const int profileNicknameMaxLength = 10;

final _unsupportedNicknameCharacter = RegExp(r'[^a-zA-Z가-힣 \t\n\x0B\f\r]');

String? validateProfileNickname(String value) {
  final nickname = value.trim();
  if (nickname.length < _profileNicknameMinLength ||
      nickname.length > profileNicknameMaxLength) {
    return '$_profileNicknameMinLength~$profileNicknameMaxLength자의 닉네임으로 입력해 주세요';
  }
  if (_unsupportedNicknameCharacter.hasMatch(nickname)) {
    return '닉네임은 한글, 영문, 공백만 사용할 수 있어요';
  }
  return null;
}
