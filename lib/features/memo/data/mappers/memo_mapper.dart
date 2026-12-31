import 'package:commonplant_frontend/core/network/api_calendar_date.dart';
import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/network/api_response_parser.dart';
import 'package:commonplant_frontend/features/memo/domain/entities/plant_memo.dart';

List<PlantMemo> memosFromResponse(Object? data) => [
  for (final item in jsonListFromResponse(data, context: '메모 목록'))
    memoFromJson(item),
];

PlantMemo memoFromJson(JsonMap item) {
  final id = readRequiredString(item, const ['memoId'], '메모 번호');
  final number = int.tryParse(id, radix: 10);
  final writer = item['writer'];
  final mine = item['mine'];
  final rawDate = readRequiredString(item, const ['createdAt'], '메모 작성 시각');
  // 날짜 자동 이월만 차단하고 실제 작성 시각과 오프셋은 유지한다.
  final date = parseApiCalendarDate(rawDate) == null
      ? null
      : DateTime.tryParse(rawDate.trim());
  if (writer is! JsonMap ||
      mine is! bool ||
      date == null ||
      number == null ||
      number <= 0 ||
      number.toString() != id) {
    throw const ApiException(message: '메모 응답을 확인할 수 없습니다.');
  }
  return PlantMemo(
    id: id,
    createdAt: date,
    mine: mine,
    author: readRequiredString(writer, const ['name'], '메모 작성자'),
    content: readRequiredString(item, const ['content'], '메모 내용'),
    avatarUrl: _nonBlank(writer['imageUrl']),
    imageUrl: _nonBlank(item['imageUrl']),
    imageKey: _nonBlank(item['imageKey']),
  );
}

String? _nonBlank(Object? value) =>
    value is String && value.trim().isNotEmpty ? value.trim() : null;
