import 'dart:typed_data';

import 'package:commonplant_frontend/shared/forms/pending_creation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late PendingCreation pending;
  setUp(() => pending = PendingCreation());

  test('같은 폼의 동일 제출만 키를 재사용한다', () {
    final fields = ['a', 'b'];
    final key = pending.keyFor(fields);
    expect(key, matches(RegExp(r'^[0-9a-f]{32}$')));
    fields.clear();
    expect(pending.keyFor(['a', 'b']), key);
    expect(PendingCreation().keyFor(['a', 'b']), isNot(key));
    pending.clear();
    expect(pending.keyFor(['a', 'b']), isNot(key));
  });

  test('입력을 바꿔 제출하면 원래 값으로 돌아가도 새 요청이다', () {
    final first = pending.keyFor(['ab', 'c', null]);
    final second = pending.keyFor(['a', 'bc', null]);
    expect(second, isNot(first));
    expect(pending.keyFor(['ab', 'c', null]), isNot(first));
  });

  test('사진은 파일 객체가 달라도 형식과 내용이 같으면 같은 요청이다', () {
    String send(int byte, [String mime = 'image/png']) => pending.keyFor([
      '기록',
      mime,
    ], imageBytes: Uint8List.fromList([byte]).asUnmodifiableView());
    final key = send(1);
    expect(send(1), key);
    final changed = send(2);
    expect(changed, isNot(key));
    final jpeg = send(2, 'image/jpeg');
    expect(jpeg, isNot(changed));
    expect(pending.keyFor(['기록']), isNot(jpeg));
  });
}
