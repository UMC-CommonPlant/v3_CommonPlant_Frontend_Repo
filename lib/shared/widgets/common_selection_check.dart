import 'package:commonplant_frontend/core/theme/app_colors.dart';
import 'package:commonplant_frontend/core/theme/app_motion.dart';
import 'package:commonplant_frontend/core/theme/app_sizes.dart';
import 'package:flutter/material.dart';

/// 처음부터 선택된 항목은 바로 표시하고, 선택으로 바뀔 때만 체크를 그린다.
/// 접근성 상태와 터치 영역은 이 아이콘을 포함하는 행이 소유한다.
class CommonSelectionCheck extends StatelessWidget {
  const CommonSelectionCheck({
    super.key,
    required this.checked,
    this.filled = false,
    this.animate = true,
  });

  final bool checked;
  final bool filled;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.durationOf(context, AppMotion.fast);
    if (!animate || duration == Duration.zero) return _icon(1);
    final target = checked ? 1.0 : 0.0;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: target, end: target),
      duration: checked ? duration : Duration.zero,
      curve: AppMotion.standardCurve,
      builder: (_, progress, _) => _icon(progress),
    );
  }

  Widget _icon(double progress) {
    if (!filled && (!checked || progress == 1)) {
      return Icon(
        checked ? Icons.check_circle : Icons.radio_button_unchecked,
        size: AppSizes.iconMedium,
        color: checked ? AppColors.brandAccent : AppColors.textDisabled,
      );
    }
    const mark = Icon(
      Icons.check_rounded,
      size: AppSizes.iconSmall,
      color: AppColors.white,
    );
    final reveal = checked && progress < 1;
    return SizedBox.square(
      dimension: AppSizes.iconMedium,
      child: Center(
        child: Container(
          width: filled ? AppSizes.iconMedium : AppSizes.iconSmall,
          height: filled ? AppSizes.iconMedium : AppSizes.iconSmall,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: checked ? AppColors.brandAccent : AppColors.textDisabled,
          ),
          child: reveal
              ? ClipRect(clipper: _CheckClipper(progress), child: mark)
              : mark,
        ),
      ),
    );
  }
}

class _CheckClipper extends CustomClipper<Rect> {
  const _CheckClipper(this.progress);
  final double progress;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width * progress, size.height);

  @override
  bool shouldReclip(_CheckClipper oldClipper) =>
      oldClipper.progress != progress;
}
