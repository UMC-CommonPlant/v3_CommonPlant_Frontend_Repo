import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/features/memo/data/mappers/memo_mapper.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const item = {
    'memoId': 7,
    'writer': {'name': '기록자'},
    'mine': true,
    'content': '새 잎이 났다.',
    'createdAt': '2024-02-29T15:01:02.123456789',
  };

  test('작성 시각과 소수점 이하 정밀도를 유지하고 빈 사진 필드는 생략한다', () {
    final memo = memoFromJson({...item, 'imageUrl': '  ', 'imageKey': null});
    expect(memo.id, '7');
    expect(memo.createdAt, DateTime(2024, 2, 29, 15, 1, 2, 123, 456));
    expect(memo.imageUrl, isNull);
    expect(memo.imageKey, isNull);
    final offset = memoFromJson({
      ...item,
      'createdAt': '2024-02-29T00:10:00+09:00',
    });
    expect(offset.createdAt, DateTime.utc(2024, 2, 28, 15, 10));
  });

  test('목록에서 상세 경로로 사용할 수 없는 식별자를 거부한다', () {
    for (final id in ['0x10', '01', '+7', ' 7 ', '0', 0, -1, false]) {
      expect(
        () => memoFromJson({...item, 'memoId': id}),
        throwsA(isA<ApiException>()),
        reason: '$id',
      );
    }
  });

  test('불가능한 날짜와 시각을 다음 달 또는 다음 날의 메모로 편입하지 않는다', () {
    for (final date in ['2025-02-29', '2024-04-31T10:00', '2024-12-31T24:00']) {
      expect(
        () => memoFromJson({...item, 'createdAt': date}),
        throwsA(isA<ApiException>()),
        reason: date,
      );
    }
  });
}
