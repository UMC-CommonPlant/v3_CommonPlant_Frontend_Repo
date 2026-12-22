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
  final items = <String, T>{};
  int? endPage;
  for (var page = startPage; ; page++) {
    final data = await fetch(page);
    final batch = parse(data);
    final result = data is List
        ? null
        : unwrapJsonObject(data, context: context);
    final content = result?['content'];
    final info = content is JsonMap ? content : result;
    final total = info == null
        ? null
        : readOptionalInt(info, const ['totalCount']);
    final current = info == null ? null : readOptionalInt(info, const ['page']);
    final pageSize = info == null
        ? size
        : readOptionalInt(info, const ['size']) ?? size;
    if ((current != null && current != page) ||
        pageSize <= 0 ||
        (total != null && total < 0)) {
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
    endPage ??= (total / pageSize).ceil();
    if (page + 1 >= endPage || (page + 1) * pageSize >= total) break;
  }
  return List.unmodifiable(items.values);
}
