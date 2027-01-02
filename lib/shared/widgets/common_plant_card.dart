import 'package:commonplant_frontend/core/assets/app_icon_assets.dart';
import 'package:commonplant_frontend/core/theme/app_colors.dart';
import 'package:commonplant_frontend/core/theme/app_radius.dart';
import 'package:commonplant_frontend/core/theme/app_sizes.dart';
import 'package:commonplant_frontend/core/theme/app_spacing.dart';
import 'package:commonplant_frontend/core/theme/app_text_styles.dart';
import 'package:commonplant_frontend/core/theme/app_theme_tokens.dart';
import 'package:commonplant_frontend/shared/widgets/common_card_image.dart';
import 'package:commonplant_frontend/shared/widgets/common_svg_icon.dart';
import 'package:flutter/material.dart';

const double _placePlantCardDetailsMinWidth = 156;

class CommonPlantCard extends StatelessWidget {
  const CommonPlantCard({
    super.key,
    this.title,
    this.imageProvider,
    this.loadedImageBuilder,
    this.onTap,
    this.width = AppSizes.plantCardWidth,
    this.height = AppSizes.plantCardHeight,
    this.placeholder,
  });

  final String? title;
  final ImageProvider<Object>? imageProvider;
  final Widget Function(Widget)? loadedImageBuilder;
  final VoidCallback? onTap;
  final double width;
  final double height;
  final Widget? placeholder;

  // 가로 목록의 높이를 정할 때도 사진과 별개로 애칭 한 줄을 확보한다.
  static double heightWithTitle(BuildContext context) {
    const style = AppTextStyles.size14Medium;
    final fontSize = MediaQuery.textScalerOf(context).scale(style.fontSize!);
    return AppSizes.plantCardHeight +
        AppSpacing.x4 +
        (fontSize * style.height!).ceilToDouble();
  }

  @override
  Widget build(BuildContext context) {
    final tokens =
        Theme.of(context).extension<AppThemeTokens>() ?? AppThemeTokens.light;

    final card = SizedBox(
      width: width,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.medium),
            child: SizedBox(
              height: height,
              child: ColoredBox(
                color: tokens.surfaceMuted,
                child: ExcludeSemantics(
                  excluding: title != null,
                  child: CommonCardImage(
                    image: imageProvider,
                    loadedImageBuilder: loadedImageBuilder,
                    placeholder: Center(
                      child:
                          placeholder ??
                          const CommonSvgIcon(
                            AppIconAssets.plantEmpty,
                            height: AppSizes.plantEmptyIconHeight,
                            semanticsLabel: '식물 기본 이미지',
                          ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (title case final label?) ...[
            const SizedBox(height: AppSpacing.x4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.size14Medium.copyWith(
                fontWeight: FontWeight.w600,
                color: AppColors.textStrong,
              ),
            ),
          ],
        ],
      ),
    );

    if (onTap == null) {
      return card;
    }

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.medium),
      child: card,
    );
  }
}

class CommonPlacePlantCard extends StatelessWidget {
  const CommonPlacePlantCard({
    super.key,
    required this.name,
    required this.species,
    required this.description,
    this.imageProvider,
    this.loadedImageBuilder,
    this.action,
    this.dDayLabel,
    this.dateLabel,
    this.trailing,
    this.onTap,
    this.placeholder,
    this.width = AppSizes.placePlantCardWidth,
    this.height = AppSizes.placePlantCardHeight,
  });

  final String name;
  final String species;
  final String description;
  final ImageProvider<Object>? imageProvider;
  final Widget Function(Widget)? loadedImageBuilder;
  final Widget? action;
  final String? dDayLabel;
  final String? dateLabel;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Widget? placeholder;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final tokens =
        Theme.of(context).extension<AppThemeTokens>() ?? AppThemeTokens.light;

    final expandedText =
        MediaQuery.textScalerOf(
          context,
        ).scale(AppTextStyles.size12Medium.fontSize!) >=
        AppTextStyles.size14Medium.fontSize!;
    final content = DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.surfaceBase,
        borderRadius: BorderRadius.circular(AppRadius.medium),
        border: Border.all(color: tokens.borderSubtle),
        boxShadow: [
          BoxShadow(
            color: AppColors.textBody.withValues(alpha: 0.25),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Container(
        width: width,
        constraints: BoxConstraints(minHeight: height),
        padding: const EdgeInsets.all(AppSizes.placePlantCardPadding),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final availableImageWidth =
                constraints.maxWidth -
                AppSpacing.x8 -
                _placePlantCardDetailsMinWidth;
            final imageWidth = availableImageWidth
                .clamp(
                  AppSizes.placePlantCardImageMinSize,
                  AppSizes.placePlantCardImageMaxWidth,
                )
                .toDouble();
            final imageHeight = imageWidth
                .clamp(
                  AppSizes.placePlantCardImageMinSize,
                  AppSizes.placePlantCardImageMaxHeight,
                )
                .toDouble();

            final footer = _buildFooter();
            final summary = Row(
              children: [
                Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.medium),
                    child: SizedBox(
                      key: const ValueKey('place-plant-card-thumbnail'),
                      width: imageWidth,
                      height: imageHeight,
                      child: ColoredBox(
                        color: tokens.surfaceMuted,
                        child: CommonCardImage(
                          image: imageProvider,
                          loadedImageBuilder: loadedImageBuilder,
                          placeholder:
                              placeholder ??
                              ColoredBox(
                                color: tokens.surfaceAlt,
                                child: const Center(
                                  child: CommonSvgIcon(
                                    AppIconAssets.plantEmpty,
                                    height: AppSizes.plantEmptyIconHeight,
                                    semanticsLabel: '식물 기본 이미지',
                                  ),
                                ),
                              ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.x8),
                Expanded(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: expandedText ? 0 : constraints.minHeight,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.size16Bold.copyWith(
                                color: AppColors.textBody,
                              ),
                            ),
                            Text(
                              species,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.size12Medium.copyWith(
                                color: AppColors.textBody,
                              ),
                            ),
                            Text(
                              description,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.size12Medium.copyWith(
                                color: AppColors.textBody,
                              ),
                            ),
                          ],
                        ),
                        if (!expandedText) footer,
                      ],
                    ),
                  ),
                ),
              ],
            );

            return expandedText
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: AppSpacing.x8,
                    children: [summary, footer],
                  )
                : summary;
          },
        ),
      ),
    );

    if (onTap == null) {
      return content;
    }

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.medium),
      child: content,
    );
  }

  Widget _buildFooter() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (action != null) ...[action!, const SizedBox(width: AppSpacing.x8)],
        Expanded(
          child: Align(
            alignment: Alignment.bottomRight,
            child:
                trailing ??
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (dDayLabel != null)
                      Text(
                        dDayLabel!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.size16Medium.copyWith(
                          color: AppColors.brandPrimary,
                        ),
                      ),
                    if (dateLabel != null)
                      Text(
                        dateLabel!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.size12Medium.copyWith(
                          color: AppColors.textBody,
                        ),
                      ),
                  ],
                ),
          ),
        ),
      ],
    );
  }
}
