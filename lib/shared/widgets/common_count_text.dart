import 'package:commonplant_frontend/core/theme/app_motion.dart';
import 'package:flutter/material.dart';

/// 같은 문장 안에서 바뀐 십진 자릿수만 교차 페이드한다.
/// 다른 데이터로 전환할 때는 key를 바꾸고, 재조회로 다시 마운트된 경우에만
/// 같은 범위에서 마지막으로 확인한 값을 [previousValue]로 전달한다.
class CommonCountText extends StatefulWidget {
  const CommonCountText({
    super.key,
    required this.value,
    required this.prefix,
    required this.suffix,
    required this.style,
    this.digitStyle,
    this.semanticsLabel,
    this.previousValue,
  }) : assert(value >= 0);

  final int value;
  final int? previousValue;
  final String prefix;
  final String suffix;
  final TextStyle style;
  final TextStyle? digitStyle;
  final String? semanticsLabel;

  @override
  State<CommonCountText> createState() => _CommonCountTextState();
}

class _CommonCountTextState extends State<CommonCountText> {
  late int? _from = widget.previousValue;

  @override
  void didUpdateWidget(CommonCountText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value) _from = oldWidget.value;
  }

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.durationOf(context, AppMotion.fast);
    final from = _from;
    if (duration == Duration.zero || from == null || from == widget.value) {
      _from = null;
      return _text(null, 1);
    }
    return TweenAnimationBuilder<double>(
      key: ValueKey(widget.value),
      duration: duration,
      curve: AppMotion.standardCurve,
      tween: Tween(begin: 0, end: 1),
      onEnd: () => _from = null,
      builder: (_, progress, _) =>
          _text(progress == 1 ? null : '$from', progress),
    );
  }

  Widget _text(String? old, double progress) {
    final digits = '${widget.value}';
    final style = (widget.digitStyle ?? widget.style).copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final length = old != null && old.length > digits.length
        ? old.length
        : digits.length;
    final before = old?.padLeft(length) ?? digits;
    final after = digits.padLeft(length);

    return Semantics(
      label: widget.semanticsLabel ?? '${widget.prefix}$digits${widget.suffix}',
      excludeSemantics: true,
      child: Text.rich(
        TextSpan(
          text: widget.prefix,
          children: [
            for (var i = 0; i < length; i++)
              if (before[i] == after[i])
                TextSpan(text: after[i], style: style)
              else
                WidgetSpan(
                  alignment: PlaceholderAlignment.baseline,
                  baseline: TextBaseline.alphabetic,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (before[i] != ' ')
                        Opacity(
                          opacity: 1 - progress,
                          child: Text(before[i], style: style),
                        ),
                      if (after[i] != ' ')
                        Opacity(
                          opacity: progress,
                          child: Text(after[i], style: style),
                        ),
                    ],
                  ),
                ),
            TextSpan(text: widget.suffix),
          ],
        ),
        style: widget.style,
      ),
    );
  }
}
