import 'package:commonplant_frontend/core/theme/app_colors.dart';
import 'package:commonplant_frontend/core/theme/app_radius.dart';
import 'package:commonplant_frontend/core/theme/app_spacing.dart';
import 'package:commonplant_frontend/core/theme/app_text_styles.dart';
import 'package:commonplant_frontend/features/memo/presentation/providers/memo_growth_provider.dart';
import 'package:flutter/material.dart';

class MemoViewSelector extends StatelessWidget {
  const MemoViewSelector({
    super.key,
    required this.view,
    required this.onSelected,
  });

  final MemoView view;
  final ValueChanged<MemoView> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.x20,
        AppSpacing.x8,
        AppSpacing.x20,
        AppSpacing.x16,
      ),
      padding: const EdgeInsets.all(AppSpacing.x4),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(AppRadius.medium),
      ),
      child: Row(
        children: [
          for (final choice in MemoView.values)
            Expanded(
              child: Semantics(
                selected: view == choice,
                child: TextButton(
                  onPressed: () => onSelected(choice),
                  style: TextButton.styleFrom(
                    backgroundColor: view == choice
                        ? AppColors.white
                        : AppColors.surfaceAlt,
                    foregroundColor: view == choice
                        ? AppColors.textHeadline
                        : AppColors.textHint,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.medium),
                    ),
                    textStyle: view == choice
                        ? AppTextStyles.size14Bold
                        : AppTextStyles.size14Medium,
                  ),
                  child: Text(
                    choice == MemoView.all ? '전체 메모' : '성장 기록',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
