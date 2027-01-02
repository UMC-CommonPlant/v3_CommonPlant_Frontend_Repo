import 'package:commonplant_frontend/core/theme/app_motion.dart';
import 'package:commonplant_frontend/core/theme/app_spacing.dart';
import 'package:flutter/material.dart';

/// 원본이 있는 메모의 저장 안내와 복구 동작만 전환한다.
/// 사진 미리보기와 본문 입력란은 전환 대상에 포함하지 않는다.
class MemoPhotoChangeNotice extends StatelessWidget {
  const MemoPhotoChangeNotice({
    required this.message,
    required this.showRestore,
    required this.onRestore,
    super.key,
  });

  final String message;
  final bool showRestore;
  final VoidCallback? onRestore;

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.durationOf(context, AppMotion.fast);
    final reduced = duration == Duration.zero;
    final notice = Text(message, key: ValueKey(message));
    final target = showRestore ? 1.0 : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          label: message,
          liveRegion: true,
          excludeSemantics: true,
          child: reduced
              ? notice
              : AnimatedSize(
                  duration: duration,
                  curve: AppMotion.standardCurve,
                  alignment: AlignmentDirectional.topStart,
                  child: AnimatedSwitcher(
                    duration: duration,
                    switchInCurve: AppMotion.standardCurve,
                    switchOutCurve: AppMotion.standardCurve.flipped,
                    layoutBuilder: (current, outgoing) => Stack(
                      alignment: AlignmentDirectional.topStart,
                      children: [
                        if (outgoing.isNotEmpty) outgoing.last,
                        if (current != null) current,
                      ],
                    ),
                    child: notice,
                  ),
                ),
        ),
        if (!reduced)
          TweenAnimationBuilder<double>(
            duration: duration,
            curve: AppMotion.standardCurve,
            tween: Tween(begin: target, end: target),
            builder: (_, progress, child) => progress == 0
                ? const SizedBox.shrink()
                : ClipRect(
                    child: Align(
                      alignment: AlignmentDirectional.topStart,
                      heightFactor: progress,
                      child: child,
                    ),
                  ),
            child: ExcludeSemantics(
              excluding: !showRestore,
              child: IgnorePointer(ignoring: !showRestore, child: _restore()),
            ),
          )
        else if (showRestore)
          _restore(),
      ],
    );
  }

  Widget _restore() => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.x4),
    child: TextButton(
      onPressed: showRestore ? onRestore : null,
      child: const Text('원본으로 되돌리기'),
    ),
  );
}
