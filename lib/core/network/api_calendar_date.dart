// 서버의 날짜, LocalDateTime, 시차가 포함된 ISO 시각을 허용한다.
final _calendarDate = RegExp(
  r'^(\d{4})-(\d{2})-(\d{2})'
  r'(?:[T ](?:[01]\d|2[0-3]):?[0-5]\d'
  r'(?::?[0-5]\d(?:[.,]\d+)?)?'
  r'(?: ?(?:[zZ]|[+-](?:[01]\d|2[0-3])(?::?[0-5]\d)?))?)?$',
);

/// 응답에 적힌 달력일을 반환한다. UTC 자정은 일광 절약 시간과 무관하게
/// 날짜 차이를 계산하기 위한 기준이므로 실제 작성 시각으로 사용하지 않는다.
DateTime? parseApiCalendarDate(String? raw) {
  if (raw == null) return null;
  final match = _calendarDate.firstMatch(raw.trim());
  if (match == null) return null;

  final year = int.parse(match[1]!);
  final month = int.parse(match[2]!);
  final day = int.parse(match[3]!);
  final date = DateTime.utc(year, month, day);
  if (date.year != year || date.month != month || date.day != day) {
    return null;
  }
  return date;
}

/// 표시와 LocalDate 요청에 사용할 원본 달력일(yyyy-MM-dd).
String? apiCalendarDay(String? value) =>
    parseApiCalendarDate(value)?.toIso8601String().substring(0, 10);
