import 'package:commonplant_frontend/core/theme/app_colors.dart';
import 'package:commonplant_frontend/core/theme/app_radius.dart';
import 'package:commonplant_frontend/core/theme/app_sizes.dart';
import 'package:commonplant_frontend/core/theme/app_spacing.dart';
import 'package:commonplant_frontend/core/theme/app_text_styles.dart';
import 'package:flutter/material.dart';

enum CommonImageSheetAction { selectFromAlbum, resetToDefault }

class CommonImageActionSheet extends StatelessWidget {
  const CommonImageActionSheet({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.dialog),
              child: ColoredBox(
                color: AppColors.white,
                child: Column(
                  children: [
                    _ImageActionSheetTitle(label: title),
                    _ImageActionSheetButton(
                      label: '앨범에서 사진 선택',
                      onTap: () => Navigator.of(
                        context,
                      ).pop(CommonImageSheetAction.selectFromAlbum),
                    ),
                    _ImageActionSheetButton(
                      label: '기본 이미지로 변경',
                      onTap: () => Navigator.of(
                        context,
                      ).pop(CommonImageSheetAction.resetToDefault),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.x12),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.dialog),
              child: ColoredBox(
                color: AppColors.white,
                child: _ImageActionSheetButton(
                  label: '취소',
                  isEmphasized: true,
                  onTap: () => Navigator.of(context).pop(),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.x8),
          ],
        ),
      ),
    );
  }
}

class _ImageActionSheetTitle extends StatelessWidget {
  const _ImageActionSheetTitle({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AppSizes.buttonHeight,
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.size12Medium.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ),
          const _ImageSheetDivider(),
        ],
      ),
    );
  }
}

class _ImageActionSheetButton extends StatelessWidget {
  const _ImageActionSheetButton({
    required this.label,
    required this.onTap,
    this.isEmphasized = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool isEmphasized;

  @override
  Widget build(BuildContext context) {
    final style = isEmphasized
        ? AppTextStyles.size18Medium.copyWith(
            color: AppColors.brandStrong,
            fontWeight: FontWeight.w700,
          )
        : AppTextStyles.size18Medium.copyWith(color: AppColors.brandStrong);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: AppSizes.buttonHeight,
          width: double.infinity,
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: style,
                  ),
                ),
              ),
              if (!isEmphasized) const _ImageSheetDivider(),
            ],
          ),
        ),
      ),
    );
  }
}

class _ImageSheetDivider extends StatelessWidget {
  const _ImageSheetDivider();

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      thickness: 1,
      color: AppColorPrimitives.separatorColors.withValues(alpha: 0.36),
    );
  }
}
