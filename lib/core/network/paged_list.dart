import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/network/api_response_parser.dart';

/// 첫 응답의 전체 건수를 기준으로 조회 범위를 고정한다.
/// 페이지 정보가 없는 이전 형식은 단일 응답으로 처리한다.
Future<List<T>> fetchPagedList<T>({
  required Future<Object?> Function(int page) fetch,
  required List<T> Function(Object? data) parse,
  required String Function(T item) idOf,
  required String context,
  int startPage = 0,
  int size = 20,
}) async {
  if (startPage < 0 || size <= 0) {
    throw ApiException(message: '$context 요청 범위가 올바르지 않습니다.');
  }
  final items = <String, T>{};
  int? firstTotal;
  int? firstPageSize;
  for (var page = startPage; ; page++) {
    final data = decodeResponseData(await fetch(page));
    final batch = parse(data);
    final result = data is List
        ? null
        : unwrapJsonObject(data, context: context);
    final content = result?['content'];
    final info = content is JsonMap ? content : result;
    final total = _pageInt(info, 'totalCount', context);
    final current = _pageInt(info, 'page', context);
    final pageSize = _pageInt(info, 'size', context) ?? firstPageSize ?? size;
    if ((current != null && current != page) ||
        pageSize <= 0 ||
        (firstPageSize != null && firstPageSize != pageSize) ||
        (firstTotal != null && total == null) ||
        (total != null && batch.isEmpty && total > page * pageSize)) {
      throw ApiException(message: '$context 페이지 정보가 올바르지 않습니다.');
    }
    final before = items.length;
    for (final item in batch) {
      items[idOf(item)] = item;
    }
    if (batch.isEmpty) break;
    if (items.length == before) {
      throw ApiException(message: '$context 페이지가 반복되었습니다.');
    }
    if (total == null) break;
    firstPageSize ??= pageSize;
    firstTotal ??= total;
    final nextOffset = (page + 1) * pageSize;
    if (nextOffset >= firstTotal || nextOffset >= total) break;
  }
  return List.unmodifiable(items.values);
}

// 생략된 페이지 정보만 구형 응답으로 인정한다. 소수를 잘라 쓰면 항목을 건너뛸 수 있다.
int? _pageInt(JsonMap? info, String key, String context) {
  if (info == null || !info.containsKey(key)) return null;
  final value = switch (info[key]) {
    final int number => number,
    final String text => int.tryParse(text, radix: 10),
    _ => null,
  };
  if (value == null || value < 0) {
    throw ApiException(message: '$context $key 값이 올바르지 않습니다.');
  }
  return value;
}
