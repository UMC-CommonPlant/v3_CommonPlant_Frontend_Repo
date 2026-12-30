import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

/// 폼의 마지막 생성 요청만 기억한다. 응답을 받지 못해도 다음 제출에서
/// 전송 값이 같으면 키를 재사용하고, 성공하거나 폼이 초기화되면 비운다.
class PendingCreation {
  static final _random = Random.secure();

  String? _key;
  List<String?>? _fields;
  Uint8List? _imageBytes;

  /// [fields]에는 전송할 사진 형식을 포함하고 [imageBytes]는 불변 초안을 사용한다.
  String keyFor(List<String?> fields, {Uint8List? imageBytes}) {
    final key = _key;
    if (key != null &&
        listEquals(_fields, fields) &&
        listEquals(_imageBytes, imageBytes)) {
      return key;
    }

    _fields = List.unmodifiable(fields);
    _imageBytes = imageBytes;
    return _key = List.generate(
      16,
      (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  void clear() {
    _key = null;
    _fields = null;
    _imageBytes = null;
  }
}
