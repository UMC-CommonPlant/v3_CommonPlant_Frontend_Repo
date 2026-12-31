import 'package:commonplant_frontend/core/theme/app_colors.dart';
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
    return PopupMenuButton<MemoView>(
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
      itemBuilder: (_) => [
        _option(MemoView.all, '전체 메모'),
        const PopupMenuDivider(height: 1, color: AppColors.surfaceDisabled),
        _option(MemoView.growth, '성장 기록'),
      ],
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
            Icon(
              _open ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
              size: AppSizes.iconSmall,
              color: color,
            ),
          ],
        ),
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
