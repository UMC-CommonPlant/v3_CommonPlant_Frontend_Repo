import 'package:flutter/widgets.dart';

/// 시스템 대화상자에 의한 잠깐의 포커스 변경은 제외하고 배경에서 돌아올 때만 알린다.
class VisibleResumeListener extends StatefulWidget {
  const VisibleResumeListener({
    super.key,
    required this.onResume,
    required this.child,
  });

  final VoidCallback onResume;
  final Widget child;

  @override
  State<VisibleResumeListener> createState() => _VisibleResumeListenerState();
}

class _VisibleResumeListenerState extends State<VisibleResumeListener> {
  late final AppLifecycleListener _listener;
  bool _wasHidden = false;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(onStateChange: _onStateChange);
  }

  void _onStateChange(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _wasHidden = true;
    } else if (state == AppLifecycleState.resumed && _wasHidden) {
      _wasHidden = false;
      // ShellRoute 내부에서 현재 route라도 상위 Navigator가 가릴 수 있다.
      if (TickerMode.of(context) && ModalRoute.isCurrentOf(context) != false) {
        widget.onResume();
      }
    }
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
