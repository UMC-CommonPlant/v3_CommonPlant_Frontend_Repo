import 'dart:async';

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
    VoidCallback? onPressed,
    this.isSaving = false,
    this.width = AppSizes.wateringButtonWidth,
    this.height = AppSizes.wateringButtonHeight,
  }) : onPressed = isSaving ? null : onPressed;

  final VoidCallback? onPressed;
  final bool isSaving;
  final double width;
  final double height;

  @override
  State<CommonWateringButton> createState() => _CommonWateringButtonState();
}

class _CommonWateringButtonState extends State<CommonWateringButton> {
  static const _progressDelay = Duration(milliseconds: 300);

  PointerDownEvent? _press;
  Timer? _progressTimer;
  bool _showProgress = false;

  @override
  void initState() {
    super.initState();
    _syncProgress();
  }

  @override
  void didUpdateWidget(CommonWateringButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onPressed == null) _press = null;
    if (widget.isSaving != oldWidget.isSaving) _syncProgress();
  }

  @override
  void dispose() {
    _progressTimer?.cancel();
    super.dispose();
  }

  void _syncProgress() {
    _progressTimer?.cancel();
    _showProgress = false;
    if (widget.isSaving) {
      _progressTimer = Timer(_progressDelay, () {
        setState(() => _showProgress = true);
      });
    }
  }

  void _release(PointerEvent event) {
    if (_press?.pointer == event.pointer) setState(() => _press = null);
  }

  @override
  Widget build(BuildContext context) {
    final tokens =
        Theme.of(context).extension<AppThemeTokens>() ?? AppThemeTokens.light;
    final duration = AppMotion.durationOf(context, AppMotion.fast);
    final reduceMotion = duration == Duration.zero;
    final canScale = widget.onPressed != null && !reduceMotion;
    final slop = MediaQuery.gestureSettingsOf(context).touchSlop ?? kTouchSlop;
    final button = FilledButton(
      onPressed: widget.onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: tokens.brandStrong,
        disabledBackgroundColor: widget.isSaving
            ? tokens.brandStrong
            : tokens.surfaceDisabled,
        foregroundColor: tokens.onBrand,
        elevation: 0,
        padding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.medium),
        ),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Semantics(
        label: widget.isSaving ? '물주기 기록 저장 중' : '물주기',
        liveRegion: widget.isSaving,
        excludeSemantics: true,
        child: _icon(tokens, reduceMotion),
      ),
    );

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
          child: button,
        ),
      ),
    );
  }

  Widget _icon(AppThemeTokens tokens, bool reduceMotion) {
    if (!_showProgress) {
      return const CommonSvgIcon(AppIconAssets.watering, width: 32, height: 25);
    }
    if (reduceMotion) {
      return Icon(
        Icons.hourglass_top_rounded,
        size: AppSizes.iconSmall,
        color: tokens.onBrand,
      );
    }
    return SizedBox.square(
      dimension: AppSizes.iconSmall,
      child: CircularProgressIndicator(
        strokeWidth: 2,
        strokeCap: StrokeCap.round,
        color: tokens.onBrand,
        backgroundColor: tokens.onBrand.withValues(alpha: 0.36),
      ),
    );
  }
}
