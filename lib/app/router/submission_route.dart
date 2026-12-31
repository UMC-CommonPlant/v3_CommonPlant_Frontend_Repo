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

  /// [onReopen]은 이미 열려 있던 같은 편집 화면도 한 번 갱신한다.
  /// [onNewDraft]는 응답 이후 같은 경로를 다시 열 때마다 호출한다.
  Future<bool> canPresent({
    String? allowedPath,
    VoidCallback? onReopen,
    VoidCallback? onNewDraft,
  }) async {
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
    // 가려진 편집이 아직 구독 중일 때 같은 대상을 새로 열면 저장 전 초안을 재사용하지 않는다.
    void refreshReopenedPage({bool initial = false}) {
      if (_active &&
          router.state.pageKey != page.pageKey &&
          router.state.uri == page.uri) {
        onReopen?.call();
        onReopen = null;
        if (!initial) onNewDraft?.call();
      }
    }

    refreshReopenedPage(initial: true);
    final ready = Completer<void>();
    final delegate = router.routerDelegate;
    void onChange() {
      refreshReopenedPage();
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
