import 'package:commonplant_frontend/core/theme/app_colors.dart';
import 'package:commonplant_frontend/core/theme/app_motion.dart';
import 'package:commonplant_frontend/core/theme/app_radius.dart';
import 'package:commonplant_frontend/core/theme/app_sizes.dart';
import 'package:commonplant_frontend/core/theme/app_spacing.dart';
import 'package:commonplant_frontend/core/theme/app_text_styles.dart';
import 'package:commonplant_frontend/features/memo/presentation/providers/memo_growth_provider.dart';
import 'package:flutter/material.dart';

class MemoViewSelector extends StatefulWidget {
  const MemoViewSelector({
    super.key,
    required this.title,
    required this.view,
    required this.sideWidth,
    required this.onSelected,
  });

  final String title;
  final MemoView view;
  final double sideWidth;
  final ValueChanged<MemoView> onSelected;

  @override
  State<MemoViewSelector> createState() => _MemoViewSelectorState();
}

class _MemoViewSelectorState extends State<MemoViewSelector> {
  static const double _menuWidth = 172;
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    // 제목과 메뉴를 화면 가운데 맞추고 양옆의 뒤로가기와 작성 영역을 확보한다.
    final width = (MediaQuery.sizeOf(context).width - widget.sideWidth * 2)
        .clamp(0.0, _menuWidth);
    final color = _open ? AppColors.brandStrong : AppColors.textStrong;
    final duration = AppMotion.durationOf(context, AppMotion.fast);
    return PopupMenuButton<MemoView>(
      popUpAnimationStyle: duration == Duration.zero
          ? AnimationStyle.noAnimation
          : null,
      tooltip: '메모 보기 선택',
      position: PopupMenuPosition.under,
      constraints: BoxConstraints.tightFor(width: width),
      color: AppColors.surfaceBase,
      menuPadding: const EdgeInsets.symmetric(vertical: AppSpacing.x4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.dialog),
      ),
      onOpened: () => setState(() => _open = true),
      onCanceled: () => setState(() => _open = false),
      onSelected: (view) {
        setState(() => _open = false);
        widget.onSelected(view);
      },
      itemBuilder: (_) => _open
          ? const []
          : [
              _option(MemoView.all, '전체 메모'),
              const PopupMenuDivider(
                height: 1,
                color: AppColors.surfaceDisabled,
              ),
              _option(MemoView.growth, '성장 기록'),
            ],
      child: Semantics(
        button: true,
        expanded: _open,
        label: widget.view == MemoView.all ? '전체 메모' : '성장 기록',
        excludeSemantics: true,
        child: SizedBox(
          width: width,
          height: kMinInteractiveDimension,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(width: AppSizes.iconSmall),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    widget.title,
                    style: AppTextStyles.size18Medium.copyWith(
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                ),
              ),
              _arrow(duration, color),
            ],
          ),
        ),
      ),
    );
  }

  Widget _arrow(Duration duration, Color color) {
    Widget icon(IconData data) =>
        Icon(data, size: AppSizes.iconSmall, color: color);
    if (duration == Duration.zero) {
      return icon(_open ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down);
    }

    // 같은 두 아이콘의 투명도만 반대로 바꿔 빠르게 다시 열어도 잔상이 쌓이지 않는다.
    final target = _open ? 1.0 : 0.0;
    return TweenAnimationBuilder<double>(
      duration: duration,
      curve: AppMotion.standardCurve,
      tween: Tween(begin: target, end: target),
      builder: (_, progress, _) => Stack(
        alignment: Alignment.center,
        children: [
          if (progress < 1)
            Opacity(
              opacity: 1 - progress,
              child: icon(Icons.keyboard_arrow_down),
            ),
          if (progress > 0)
            Opacity(opacity: progress, child: icon(Icons.keyboard_arrow_up)),
        ],
      ),
    );
  }

  PopupMenuItem<MemoView> _option(MemoView view, String label) {
    final selected = view == widget.view;
    return PopupMenuItem(
      value: view,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x16),
      child: Semantics(
        selected: selected,
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: selected
                    ? AppTextStyles.size14Bold.copyWith(
                        color: AppColors.brandStrong,
                      )
                    : AppTextStyles.size14Medium.copyWith(
                        color: AppColors.textStrong,
                      ),
              ),
            ),
            if (selected)
              const Icon(
                Icons.check,
                size: AppSizes.iconSmall,
                color: AppColors.brandStrong,
              ),
          ],
        ),
      ),
    );
  }
}
