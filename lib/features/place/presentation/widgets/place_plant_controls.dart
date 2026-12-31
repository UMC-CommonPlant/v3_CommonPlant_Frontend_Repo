import 'package:commonplant_frontend/core/theme/app_colors.dart';
import 'package:commonplant_frontend/core/theme/app_spacing.dart';
import 'package:commonplant_frontend/core/theme/app_text_styles.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_plant_options_controller.dart';
import 'package:flutter/material.dart';

class PlacePlantControls extends StatelessWidget {
  const PlacePlantControls({
    super.key,
    required this.options,
    required this.resultCount,
    required this.onSort,
    required this.onFilter,
  });

  final PlacePlantOptions options;
  final int resultCount;
  final ValueChanged<PlacePlantSort> onSort;
  final ValueChanged<bool> onFilter;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpacing.x8,
        children: [
          PopupMenuButton<PlacePlantSort>(
            tooltip: '식물 정렬',
            initialValue: options.sort,
            onSelected: onSort,
            itemBuilder: (_) => [
              for (final sort in PlacePlantSort.values)
                PopupMenuItem(value: sort, child: Text(sort.label)),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.x12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      options.sort.label,
                      style: AppTextStyles.size14Medium.copyWith(
                        color: AppColors.textStrong,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.arrow_drop_down,
                    color: AppColors.textStrong,
                  ),
                ],
              ),
            ),
          ),
          FilterChip(
            label: Text(
              options.unrecordedOnly
                  ? '물주기 기록 없음 · $resultCount개'
                  : '물주기 기록 없음',
            ),
            selected: options.unrecordedOnly,
            selectedColor: AppColors.brandSoft,
            checkmarkColor: AppColors.brandStrong,
            onSelected: onFilter,
          ),
        ],
      ),
    );
  }
}
