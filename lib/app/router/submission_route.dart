import 'dart:async';

import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// 저장 결과로 다른 화면을 닫거나 그 위에 오류를 표시하지 않는다.
/// 데이터 갱신은 즉시 진행하고 이동과 안내만 제출한 페이지의 복귀를 기다린다.
class SubmissionRoute {
  SubmissionRoute(WidgetRef ref)
    : _ref = ref,
      _session = ref.read(userDataSessionProvider),
      _page = GoRouter.maybeOf(ref.context)?.state,
      _route = ModalRoute.of(ref.context);

  final WidgetRef _ref;
  final UserDataSession _session;
  final GoRouterState? _page;
  final ModalRoute<Object?>? _route;

  bool get _active =>
      _ref.context.mounted &&
      identical(_session, _ref.read(userDataSessionProvider)) &&
      _route?.isActive != false;

  Future<bool> canPresent({String? allowedPath}) async {
    if (!_active) return false;
    final route = _route;
    final page = _page;
    final router = GoRouter.maybeOf(_ref.context);
    if (router == null || route == null || page == null) {
      return route?.isCurrent != false;
    }

    // push와 응답이 같은 프레임에 오면 ModalRoute는 아직 이전 화면을 가리킨다.
    bool covered() =>
        router.state.pageKey != page.pageKey &&
        router.state.uri.path != allowedPath;
    bool canResume() =>
        router.state.uri == page.uri || router.state.uri.path == allowedPath;

    if (!covered()) return canResume();
    final ready = Completer<void>();
    final delegate = router.routerDelegate;
    void onChange() {
      // delegate 변경 뒤 Navigator가 새 페이지 목록을 반영하는 프레임까지 기다린다.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!ready.isCompleted && (!_active || !covered())) ready.complete();
      });
    }

    delegate.addListener(onChange);
    try {
      await Future.any([ready.future, route.popped]);
      return _active && !covered() && canResume();
    } finally {
      delegate.removeListener(onChange);
    }
  }
}
