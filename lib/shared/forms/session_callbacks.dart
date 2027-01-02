import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 빌드한 계정에서만 폼 입력과 동작을 받는다. 비동기 응답은 Controller가 별도로 확인한다.
class SessionCallbacks {
  SessionCallbacks(WidgetRef ref)
    : _ref = ref,
      session = ref.watch(userDataSessionProvider);

  final WidgetRef _ref;
  final UserDataSession session;

  bool get isCurrent => _ref.isCurrentSession(session);

  VoidCallback action(VoidCallback callback) => () {
    if (isCurrent) callback();
  };

  ValueChanged<T> change<T>(ValueChanged<T> callback) => (value) {
    if (isCurrent) callback(value);
  };
}
