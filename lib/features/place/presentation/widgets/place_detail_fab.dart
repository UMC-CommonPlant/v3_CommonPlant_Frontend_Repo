import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/core/assets/app_icon_assets.dart';
import 'package:commonplant_frontend/core/theme/app_colors.dart';
import 'package:commonplant_frontend/core/theme/app_sizes.dart';
import 'package:commonplant_frontend/shared/widgets/common_fab.dart';
import 'package:commonplant_frontend/shared/widgets/common_svg_icon.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class PlaceDetailFab extends StatelessWidget {
  const PlaceDetailFab({
    super.key,
    required this.placeId,
    required this.canEditPlace,
    this.removalLabel = '장소 나가기',
    this.onRemove,
    this.onLeave,
  });

  final String placeId;
  final bool canEditPlace;
  final String removalLabel;
  final VoidCallback? onRemove;
  final VoidCallback? onLeave;

  @override
  Widget build(BuildContext context) {
    return CommonFabDial(
      actions: [
        CommonFabDialAction(
          label: '식물 추가하기',
          icon: const CommonSvgIcon(
            AppIconAssets.addPlant,
            width: AppSizes.iconMedium,
            height: AppSizes.iconMedium,
            color: AppColors.textStrong,
            semanticsLabel: '식물 추가',
          ),
          onPressed: () => context.push(
            Uri(
              path: AppRoutePaths.plantSearch,
              queryParameters: {'placeId': placeId},
            ).toString(),
          ),
        ),
        if (canEditPlace)
          CommonFabDialAction(
            label: '장소 수정하기',
            icon: const CommonSvgIcon(
              AppIconAssets.edit,
              width: AppSizes.iconMedium,
              height: AppSizes.iconMedium,
              color: AppColors.textStrong,
              semanticsLabel: '장소 수정',
            ),
            onPressed: () =>
                context.push(AppRoutePaths.placeEditLocation(placeId)),
          ),
        if (onRemove case final onRemove?)
          CommonFabDialAction(
            label: removalLabel,
            icon: CommonSvgIcon(
              AppIconAssets.exit,
              width: AppSizes.iconMedium,
              height: AppSizes.iconMedium,
              color: AppColors.textStrong,
              semanticsLabel: removalLabel,
            ),
            onPressed: onRemove,
          ),
        if (onLeave case final onLeave?)
          CommonFabDialAction(
            label: '장소 나가기',
            icon: const CommonSvgIcon(
              AppIconAssets.exit,
              width: AppSizes.iconMedium,
              height: AppSizes.iconMedium,
              color: AppColors.textStrong,
              semanticsLabel: '장소 나가기',
            ),
            onPressed: onLeave,
          ),
      ],
      child: const CommonSvgIcon(
        AppIconAssets.shape,
        width: 5,
        height: 25,
        semanticsLabel: '장소 상세 메뉴',
      ),
    );
  }
}
