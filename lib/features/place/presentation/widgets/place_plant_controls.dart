import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/core/theme/app_colors.dart';
import 'package:commonplant_frontend/core/theme/app_sizes.dart';
import 'package:commonplant_frontend/core/theme/app_spacing.dart';
import 'package:commonplant_frontend/core/theme/app_text_styles.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_plant_list_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_plant_options_controller.dart';
import 'package:commonplant_frontend/features/place/presentation/widgets/place_plant_options_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class PlacePlantControls extends ConsumerWidget {
  const PlacePlantControls({
    super.key,
    required this.source,
    required this.options,
    required this.total,
    required this.watered,
    required this.resultCount,
  });

  final PlacePlantSource source;
  String get placeId => source.placeId;
  final PlacePlantOptions options;
  final int total;
  final int watered;
  final int resultCount;

  Future<void> _openOptions(BuildContext context, WidgetRef ref) async {
    final session = ref.read(userDataSessionProvider);
    final selected = await showPlacePlantOptionsSheet(context, source);
    if (selected == null ||
        !context.mounted ||
        !identical(session, ref.read(userDataSessionProvider))) {
      return;
    }
    ref.read(placePlantOptionsProvider(placeId).notifier).replace(selected);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(placePlantOptionsProvider(placeId).notifier);
    final sorted = options.sort != PlacePlantSort.original;
    final hasOptions = sorted || options.unrecordedOnly;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSizes.mediumButtonHeight),
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.x8,
              children: [
                Text.rich(
                  TextSpan(
                    text: '오늘 물줌 ',
                    style: AppTextStyles.size14Medium.copyWith(
                      color: AppColors.textStrong,
                    ),
                    children: [
                      TextSpan(
                        text: '$watered',
                        style: AppTextStyles.size14Bold.copyWith(
                          color: AppColors.brandStrong,
                        ),
                      ),
                      TextSpan(
                        text: '/$total',
                        style: AppTextStyles.size14Medium,
                      ),
                    ],
                  ),
                  semanticsLabel: '전체 식물 $total개 중 오늘 물준 식물 $watered개',
                ),
                if (total > 0 && hasOptions)
                  Wrap(
                    spacing: AppSpacing.x8,
                    children: [
                      if (sorted)
                        _ClearCondition(
                          label: options.sort.label,
                          tooltip: '정렬 해제',
                          onPressed: () =>
                              controller.changeSort(PlacePlantSort.original),
                        ),
                      if (options.unrecordedOnly)
                        _ClearCondition(
                          label: '기록 없음 $resultCount개',
                          tooltip: '기록 없음 필터 해제',
                          onPressed: () => controller.filterUnrecorded(false),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          if (total > 0)
            IconButton(
              tooltip: '정렬 및 필터',
              onPressed: () => _openOptions(context, ref),
              icon: const Icon(Icons.tune),
              color: hasOptions ? AppColors.brandStrong : AppColors.textStrong,
              iconSize: AppSizes.iconSmall,
              alignment: Alignment.centerRight,
              padding: EdgeInsets.zero,
              style: IconButton.styleFrom(
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
        ],
      ),
    );
  }
}

class _ClearCondition extends StatelessWidget {
  const _ClearCondition({
    required this.label,
    required this.tooltip,
    required this.onPressed,
  });

  final String label;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSizes.mediumButtonHeight,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  style: AppTextStyles.size12Medium.copyWith(
                    color: AppColors.brandStrong,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.x4),
              const Icon(
                Icons.close,
                size: AppSizes.textFieldClearIconSize,
                color: AppColors.brandStrong,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
