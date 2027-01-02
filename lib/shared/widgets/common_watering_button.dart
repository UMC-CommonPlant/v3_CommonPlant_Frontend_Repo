import 'package:commonplant_frontend/core/assets/app_icon_assets.dart';
import 'package:commonplant_frontend/core/theme/app_motion.dart';
import 'package:commonplant_frontend/core/theme/app_radius.dart';
import 'package:commonplant_frontend/core/theme/app_sizes.dart';
import 'package:commonplant_frontend/core/theme/app_theme_tokens.dart';
import 'package:commonplant_frontend/shared/widgets/common_svg_icon.dart';
import 'package:flutter/gestures.dart' show kPrimaryButton, kTouchSlop;
import 'package:flutter/material.dart';

class CommonWateringButton extends StatefulWidget {
  const CommonWateringButton({
    super.key,
    this.onPressed,
    this.width = AppSizes.wateringButtonWidth,
    this.height = AppSizes.wateringButtonHeight,
  });

  final VoidCallback? onPressed;
  final double width;
  final double height;

  @override
  State<CommonWateringButton> createState() => _CommonWateringButtonState();
}

class _CommonWateringButtonState extends State<CommonWateringButton> {
  PointerDownEvent? _press;

  @override
  void didUpdateWidget(CommonWateringButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onPressed == null) _press = null;
  }

  void _release(PointerEvent event) {
    if (_press?.pointer == event.pointer) setState(() => _press = null);
  }

  @override
  Widget build(BuildContext context) {
    final tokens =
        Theme.of(context).extension<AppThemeTokens>() ?? AppThemeTokens.light;
    final duration = AppMotion.durationOf(context, AppMotion.fast);
    final canScale = widget.onPressed != null && duration != Duration.zero;
    final slop = MediaQuery.gestureSettingsOf(context).touchSlop ?? kTouchSlop;

    return SizedBox(
      width: widget.width,
      height: widget.height,
      // 스크롤 안에서도 닿는 즉시 반응하되 탭 판정과 실행은 FilledButton에 맡긴다.
      child: Listener(
        onPointerDown: (event) {
          if (canScale && _press == null && event.buttons == kPrimaryButton) {
            setState(() => _press = event);
          }
        },
        onPointerMove: (event) {
          final press = _press;
          if (press != null &&
              (event.position - press.position).distance > slop) {
            _release(event);
          }
        },
        onPointerUp: _release,
        onPointerCancel: _release,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: canScale && _press != null ? 0.96 : 1.0),
          duration: duration,
          curve: AppMotion.standardCurve,
          builder: (context, scale, child) => Transform.scale(
            scale: scale,
            transformHitTests: false,
            child: child,
          ),
          child: FilledButton(
            onPressed: widget.onPressed,
            style: FilledButton.styleFrom(
              backgroundColor: widget.onPressed == null
                  ? tokens.surfaceDisabled
                  : tokens.brandStrong,
              foregroundColor: tokens.onBrand,
              elevation: 0,
              padding: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.medium),
              ),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const CommonSvgIcon(
              AppIconAssets.watering,
              width: 32,
              height: 25,
              semanticsLabel: '물주기',
            ),
          ),
        ),
      ),
    );
  }
}
