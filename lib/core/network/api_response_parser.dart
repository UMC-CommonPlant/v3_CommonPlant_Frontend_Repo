import 'dart:convert';

import 'package:commonplant_frontend/core/network/api_exception.dart';

// Swagger response wrappers are still being finalized; keep this parser broad
// and move domain-specific interpretation into feature mappers.
typedef JsonMap = Map<String, Object?>;

JsonMap jsonObjectFromResponse(Object? data, {required String context}) {
  final normalized = decodeResponseData(data);

  if (normalized is JsonMap) {
    return normalized;
  }

  throw ApiException(message: '$context 응답이 JSON object 형식이 아닙니다.');
}

List<JsonMap> jsonListFromResponse(Object? data, {required String context}) {
  final normalized = decodeResponseData(data);
  final list = _findJsonList(_unwrapData(normalized), context: context);

  if (list != null) {
    return list;
  }

  throw ApiException(message: '$context 응답에서 목록 데이터를 찾을 수 없습니다.');
}

JsonMap unwrapJsonObject(Object? data, {required String context}) {
  final object = jsonObjectFromResponse(data, context: context);
  final unwrapped = _unwrapData(object);

  if (unwrapped is JsonMap) {
    return unwrapped;
  }

  return object;
}

String readRequiredString(JsonMap json, List<String> keys, String context) {
  final value = readOptionalString(json, keys);

  if (value != null && value.isNotEmpty) {
    return value;
  }

  throw ApiException(message: '$context 필드가 응답에 없습니다: ${keys.join(', ')}');
}

String? readOptionalString(JsonMap json, List<String> keys) {
  for (final key in keys) {
    final value = json[key];

    if (value == null) {
      continue;
    }

    if (value is String) {
      return value;
    }

    if (value is num || value is bool) {
      return value.toString();
    }
  }

  return null;
}

/// 다른 응답과 연결할 때는 서로 다른 ID나 잘못된 타입을 묵인하지 않는다.
String? readConsistentId(JsonMap json, List<String> keys) {
  String? id;
  for (final key in keys) {
    final value = json[key];
    if (value == null) continue;
    if (value is! String && value is! int) {
      throw ApiException(message: '$key 식별자 형식이 잘못되었습니다.');
    }
    final current = value.toString().trim();
    if (current.isEmpty || (id != null && id != current)) {
      throw ApiException(message: '$key 식별자를 확인할 수 없습니다.');
    }
    id = current;
  }
  return id;
}

String? readNonBlankString(JsonMap json, List<String> keys) {
  for (final key in keys) {
    final value = json[key];
    if (value is String && value.trim().isNotEmpty) return value.trim();
  }
  return null;
}

int? readOptionalInt(JsonMap json, List<String> keys) {
  for (final key in keys) {
    final value = json[key];

    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    if (value is String) {
      return int.tryParse(value);
    }
  }

  return null;
}

bool? readOptionalBool(JsonMap json, List<String> keys) {
  for (final key in keys) {
    final value = json[key];

    if (value is bool) {
      return value;
    }

    if (value is String) {
      final normalized = value.toLowerCase();
      if (normalized == 'true') {
        return true;
      }
      if (normalized == 'false') {
        return false;
      }
    }
  }

  return null;
}

Object? decodeResponseData(Object? data) {
  if (data is String && data.isNotEmpty) {
    try {
      return jsonDecode(data);
    } on FormatException {
      // FormatException.source에는 사용자 입력이 포함된 본문 전체가 남는다.
      throw const ApiException(message: '응답의 JSON 형식이 올바르지 않습니다.');
    }
  }

  return data;
}

Object? _unwrapData(Object? data) {
  if (data is! JsonMap) {
    return data;
  }

  for (final key in const ['data', 'result', 'payload', 'body']) {
    final value = data[key];
    if (value != null) {
      return value;
    }
  }

  return data;
}

List<JsonMap>? _findJsonList(Object? data, {required String context}) {
  if (data is List) {
    return [
      for (final (index, item) in data.indexed)
        if (item is JsonMap)
          item
        else
          throw ApiException(
            message: '$context 응답 목록 ${index + 1}번째 항목이 JSON object 형식이 아닙니다.',
          ),
    ];
  }

  if (data is! JsonMap) {
    return null;
  }

  for (final key in const ['items', 'content', 'list', 'places', 'plants']) {
    final list = _findJsonList(data[key], context: context);
    if (list != null) {
      return list;
    }
  }

  return null;
}
