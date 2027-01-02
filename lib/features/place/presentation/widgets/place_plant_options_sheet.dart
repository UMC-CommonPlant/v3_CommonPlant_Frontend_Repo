import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/core/theme/app_colors.dart';
import 'package:commonplant_frontend/core/theme/app_radius.dart';
import 'package:commonplant_frontend/core/theme/app_sizes.dart';
import 'package:commonplant_frontend/core/theme/app_spacing.dart';
import 'package:commonplant_frontend/core/theme/app_text_styles.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_plant_list_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_plant_options_controller.dart';
import 'package:commonplant_frontend/shared/widgets/common_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Future<void> showPlacePlantOptionsSheet(
  BuildContext context,
  PlacePlantSource source,
  UserDataSession session,
) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.surfaceBase,
    barrierColor: AppColors.textHeadline.withValues(alpha: 0.38),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppRadius.large),
      ),
    ),
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) =>
        _PlacePlantOptionsSheet(source: source, session: session),
  );
}

class _PlacePlantOptionsSheet extends ConsumerWidget {
  const _PlacePlantOptionsSheet({required this.source, required this.session});

  final PlacePlantSource source;
  final UserDataSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final route = ModalRoute.of(context);
    ref.listen(userDataSessionProvider, (_, _) {
      if (route?.isCurrent == true) Navigator.of(context).pop();
    });
    final provider = placePlantDraftProvider(source.placeId);
    final draft = ref.watch(provider);
    final controller = ref.read(provider.notifier);
    final count = ref.watch(placePlantDraftCountProvider(source));
    final reset = CommonButton.neutral(
      label: '초기화',
      horizontalPadding: AppSpacing.x4,
      backgroundColor: AppColors.surfaceAlt,
      onPressed: controller.reset,
    );
    final apply = CommonButton(
      key: const ValueKey('plant-options-apply'),
      label: count == null ? '적용' : '$count개 보기',
      horizontalPadding: AppSpacing.x4,
      onPressed: () {
        if (route?.isCurrent != true) return;
        // 상세가 재생성된 경우에도 이 시트가 열린 계정과 장소에만 적용한다.
        if (ref.isCurrentSession(session)) {
          ref
              .read(placePlantOptionsProvider(source.placeId).notifier)
              .replace(ref.read(provider));
        }
        Navigator.of(context).pop();
      },
    );
    final largeText =
        MediaQuery.textScalerOf(
          context,
        ).scale(AppTextStyles.size16Medium.fontSize!) >=
        AppTextStyles.size24Medium.fontSize!;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.x20,
        AppSpacing.x10,
        AppSpacing.x20,
        MediaQuery.paddingOf(context).bottom + AppSpacing.x16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '정렬 및 필터',
                  style: AppTextStyles.size18Medium.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: '닫기',
                icon: const Icon(Icons.close, size: AppSizes.iconSmall),
                color: AppColors.textStrong,
                padding: EdgeInsets.zero,
                alignment: Alignment.centerRight,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.x8),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('정렬', style: AppTextStyles.size12Medium),
                  const SizedBox(height: AppSpacing.x4),
                  for (final sort in PlacePlantSort.values)
                    _SortOption(
                      sort: sort,
                      selected: draft.sort == sort,
                      onTap: () => controller.changeSort(sort),
                    ),
                  const Divider(
                    height: AppSpacing.x20,
                    color: AppColors.borderSubtle,
                  ),
                  _UnrecordedFilter(
                    enabled: draft.unrecordedOnly,
                    onChanged: controller.filterUnrecorded,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.x16),
          if (largeText) ...[
            reset,
            const SizedBox(height: AppSpacing.x8),
            apply,
          ] else
            Row(
              children: [
                Expanded(child: reset),
                const SizedBox(width: AppSpacing.x8),
                Expanded(flex: 2, child: apply),
              ],
            ),
        ],
      ),
    );
  }
}

class _SortOption extends StatelessWidget {
  const _SortOption({
    required this.sort,
    required this.selected,
    required this.onTap,
  });

  final PlacePlantSort sort;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.x12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  sort.label,
                  style: selected
                      ? AppTextStyles.size16Bold.copyWith(
                          color: AppColors.brandStrong,
                        )
                      : AppTextStyles.size16Medium.copyWith(
                          color: AppColors.textStrong,
                        ),
                ),
              ),
              if (selected)
                const Icon(
                  Icons.check,
                  color: AppColors.brandStrong,
                  size: AppSizes.iconSmall,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UnrecordedFilter extends StatelessWidget {
  const _UnrecordedFilter({required this.enabled, required this.onChanged});

  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: InkWell(
        onTap: () => onChanged(!enabled),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '물주기 기록 없음',
                style: AppTextStyles.size16Medium.copyWith(
                  color: AppColors.textStrong,
                ),
              ),
            ),
            Transform.scale(
              scale: 0.8,
              alignment: Alignment.centerRight,
              transformHitTests: false,
              child: Switch(
                value: enabled,
                activeTrackColor: AppColors.brandStrong,
                inactiveTrackColor: AppColors.textDisabled,
                trackOutlineWidth: const WidgetStatePropertyAll(0),
                thumbColor: const WidgetStatePropertyAll(AppColors.surfaceBase),
                onChanged: onChanged,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
