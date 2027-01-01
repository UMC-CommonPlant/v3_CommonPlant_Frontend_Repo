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

  bool get isActive =>
      _ref.context.mounted &&
      identical(_session, _ref.read(userDataSessionProvider)) &&
      _route?.isActive != false;

  // 알림이 여러 번 쌓이면 새 폼도 최상단에 보이지 않을 수 있다.
  Iterable<ValueKey<String>> _reopenedPages(
    GoRouter router,
    GoRouterState page,
  ) sync* {
    for (final match
        in router.routerDelegate.currentConfiguration.matches.reversed) {
      if (match.pageKey == page.pageKey) break;
      if (match is ImperativeRouteMatch && match.matches.uri == page.uri) {
        yield match.pageKey;
      }
    }
  }

  bool get willCloseForm {
    if (!isActive) return false;
    final page = _page;
    final router = GoRouter.maybeOf(_ref.context);
    return page == null ||
        router == null ||
        _reopenedPages(router, page).isEmpty;
  }

  /// 이미 열린 초안과 입력을 공유하는 중첩 폼은 기본적으로 다시 읽지 않는다.
  Future<bool> canPresent({
    String? allowedPath,
    VoidCallback? onReopen,
    bool includeNestedForms = false,
  }) async {
    if (!isActive) return false;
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
    // 같은 페이지가 알림 등에 가렸다 돌아올 때는 작성 중인 초안을 유지한다.
    final visited = _reopenedPages(router, page).toSet();
    void refreshReopenedPage() {
      if (onReopen == null || !isActive) return;
      final next = router.state;
      if (next.pageKey == page.pageKey ||
          next.uri != page.uri ||
          !visited.add(next.pageKey)) {
        return;
      }
      if (includeNestedForms ||
          !_reopenedPages(router, page).any((key) => key != next.pageKey)) {
        onReopen();
      }
    }

    final ready = Completer<void>();
    final delegate = router.routerDelegate;
    void onChange() {
      refreshReopenedPage();
      // delegate 변경 뒤 Navigator가 새 페이지 목록을 반영하는 프레임까지 기다린다.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!ready.isCompleted && (!isActive || !covered())) ready.complete();
      });
    }

    delegate.addListener(onChange);
    try {
      await Future.any([ready.future, route.popped]);
      return isActive && !covered() && canResume();
    } finally {
      delegate.removeListener(onChange);
    }
  }
}
