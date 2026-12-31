import 'package:commonplant_frontend/core/network/api_calendar_date.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseApiCalendarDate', () {
    test('날짜와 서버 시각을 동일한 달력일로 읽고 시차를 적용하지 않는다', () {
      for (final raw in [
        ' 2024-02-29 ',
        '2024-02-29T09:15',
        '2024-02-29 12:30:00',
        '2024-02-29T17:40:00.387461',
        '2024-02-29T12:00:00Z',
        '2024-02-29T00:01:00+09:00',
        '2024-02-29T23:59:59.123456789-0400',
      ]) {
        expect(
          parseApiCalendarDate(raw),
          DateTime.utc(2024, 2, 29),
          reason: raw,
        );
      }
    });

    test('누락되거나 실제 달력에 없는 날짜를 다른 날짜로 이월하지 않는다', () {
      for (final raw in [
        null,
        '',
        '   ',
        'invalid',
        '2024-02',
        '2025-00-01',
        '2025-13-01',
        '2025-01-00',
        '2025-02-29',
        '2025-04-31T12:00:00',
        '1900-02-29',
      ]) {
        expect(parseApiCalendarDate(raw), isNull, reason: raw);
      }
      expect(parseApiCalendarDate('2000-02-29'), DateTime.utc(2000, 2, 29));
    });

    test('날짜 뒤에 잘못된 시각이나 임의 문자가 있으면 유효한 응답으로 보지 않는다', () {
      for (final raw in [
        '2026-12-311',
        '2026-12-31invalid',
        '2026-12-31T',
        '2026-12-31T25:00:00',
        '2026-12-31T12:60:00',
        '2026-12-31T12:00:60',
        '2026-12-31T12:00:00+09:60',
      ]) {
        expect(parseApiCalendarDate(raw), isNull, reason: raw);
      }
    });
  });
}
