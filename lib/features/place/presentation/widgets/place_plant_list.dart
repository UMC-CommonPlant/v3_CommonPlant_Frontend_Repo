import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/core/theme/app_colors.dart';
import 'package:commonplant_frontend/core/theme/app_radius.dart';
import 'package:commonplant_frontend/core/theme/app_spacing.dart';
import 'package:commonplant_frontend/core/theme/app_text_styles.dart';
import 'package:commonplant_frontend/features/place/presentation/models/place_detail_view_data.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_plant_list_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_plant_options_controller.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_plant_watering_controller.dart';
import 'package:commonplant_frontend/features/place/presentation/widgets/place_plant_controls.dart';
import 'package:commonplant_frontend/shared/widgets/common_plant_card.dart';
import 'package:commonplant_frontend/shared/widgets/common_snack_bar.dart';
import 'package:commonplant_frontend/shared/widgets/common_watering_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class PlacePlantList extends ConsumerWidget {
  const PlacePlantList({
    super.key,
    required this.placeId,
    required this.plants,
  });

  final String placeId;
  final List<PlaceDetailPlantItem> plants;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(
      placePlantOverviewProvider((placeId: placeId, plants: plants)),
    );
    final optionsProvider = placePlantOptionsProvider(placeId);
    final options = ref.watch(optionsProvider);
    final controller = ref.read(optionsProvider.notifier);
    final rows = options.apply(overview.rows);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.x20,
        AppSpacing.x24,
        AppSpacing.x20,
        120,
      ),
      child: Column(
        children: [
          _WateringSummary(
            total: overview.rows.length,
            watered: overview.wateredCount,
          ),
          if (overview.rows.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.x8),
            PlacePlantControls(
              options: options,
              resultCount: rows.length,
              onSort: controller.changeSort,
              onFilter: controller.filterUnrecorded,
            ),
          ],
          const SizedBox(height: AppSpacing.x16),
          if (rows.isEmpty && overview.rows.isNotEmpty) ...[
            const Text('모든 식물에 물주기 기록이 있어요.'),
            TextButton(
              onPressed: () => controller.filterUnrecorded(false),
              child: const Text('필터 해제'),
            ),
          ] else if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.x32),
              child: Text(
                '등록된 식물이 없어요',
                style: AppTextStyles.size16Medium.copyWith(
                  color: AppColors.textBody,
                ),
              ),
            ),
          for (final row in rows) ...[
            _PlacePlantTile(
              key: ValueKey(row.plant.id),
              placeId: placeId,
              row: row,
              today: overview.today,
            ),
            if (row != rows.last) const SizedBox(height: AppSpacing.x16),
          ],
        ],
      ),
    );
  }
}

class _WateringSummary extends StatelessWidget {
  const _WateringSummary({required this.total, required this.watered});
  final int total;
  final int watered;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.x16,
        vertical: AppSpacing.x12,
      ),
      decoration: BoxDecoration(
        color: AppColors.brandSoft,
        borderRadius: BorderRadius.circular(AppRadius.medium),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpacing.x8,
        runSpacing: AppSpacing.x4,
        children: [
          Text(
            '전체 식물 $total개',
            style: AppTextStyles.size14Medium.copyWith(
              color: AppColors.textStrong,
            ),
          ),
          Text(
            '오늘 물준 식물 $watered개',
            style: AppTextStyles.size16Bold.copyWith(
              color: AppColors.textHeadline,
            ),
          ),
        ],
      ),
    );
  }
}

class _PlacePlantTile extends ConsumerWidget {
  const _PlacePlantTile({
    super.key,
    required this.placeId,
    required this.row,
    required this.today,
  });

  final String placeId;
  final PlacePlantRow row;
  final String today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plant = row.plant;
    final provider = placePlantWateringControllerProvider((
      placeId: placeId,
      plantId: plant.id,
    ));
    final watering = plant.canWater ? ref.watch(provider) : null;
    final localDate = row.localDate;
    final wateredToday = row.lastWateredDate == today;

    return CommonPlacePlantCard(
      width: double.infinity,
      name: plant.name,
      species: plant.species,
      description: plant.description,
      imageProvider: _imageProvider(plant),
      action: watering == null || wateredToday
          ? null
          : CommonWateringButton(
              onPressed: watering.isSaving
                  ? null
                  : () async {
                      final session = ref.read(userDataSessionProvider);
                      final message = await ref
                          .read(provider.notifier)
                          .recordWatering(displayedImageUrl: plant.imageUrl);
                      if (message != null &&
                          context.mounted &&
                          ModalRoute.isCurrentOf(context) != false &&
                          identical(
                            session,
                            ref.read(userDataSessionProvider),
                          )) {
                        showCommonSnackBar(context, message);
                      }
                    },
            ),
      trailing: _PlantDueInfo(
        dDayLabel: localDate == null ? plant.dDayLabel : '마지막 물주기',
        dateLabel: localDate?.replaceAll('-', '.') ?? plant.dateLabel,
        isPrimary: plant.canWater,
      ),
      onTap: () {
        // 물주기 안내가 다음 화면의 하단 버튼을 가리지 않도록 닫는다.
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        context.push(
          AppRoutePaths.plantDetailLocation(plant.id, placeId: placeId),
        );
      },
    );
  }

  ImageProvider<Object>? _imageProvider(PlaceDetailPlantItem plant) {
    final imageUrl = plant.imageUrl?.trim();
    if (imageUrl != null && imageUrl.isNotEmpty) {
      return NetworkImage(imageUrl);
    }

    final imageAsset = plant.imageAsset;
    if (imageAsset != null) {
      return AssetImage(imageAsset);
    }

    return null;
  }
}

class _PlantDueInfo extends StatelessWidget {
  const _PlantDueInfo({
    required this.dDayLabel,
    required this.dateLabel,
    required this.isPrimary,
  });

  final String? dDayLabel;
  final String? dateLabel;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (dDayLabel case final label?)
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: AppTextStyles.size16Bold.copyWith(
                color: isPrimary
                    ? AppColors.brandPrimary
                    : AppColors.iconInactive,
              ),
            ),
          ),
        if (dateLabel case final label?)
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: AppTextStyles.size12Medium.copyWith(
                color: AppColors.textBody,
              ),
            ),
          ),
      ],
    );
  }
}
