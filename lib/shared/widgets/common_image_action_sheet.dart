import 'package:commonplant_frontend/core/theme/app_spacing.dart';
import 'package:commonplant_frontend/core/theme/app_text_styles.dart';
import 'package:commonplant_frontend/core/theme/app_theme_tokens.dart';
import 'package:commonplant_frontend/shared/widgets/common_button.dart';
import 'package:flutter/material.dart';

enum CommonImageSheetAction { selectFromAlbum, resetToDefault }

class CommonImageActionSheet extends StatelessWidget {
  const CommonImageActionSheet({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final tokens =
        Theme.of(context).extension<AppThemeTokens>() ?? AppThemeTokens.light;

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: AppSpacing.x12),
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: AppTextStyles.size20Medium.copyWith(
                color: tokens.textStrong,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.x16),
            CommonButton(
              label: '앨범에서 사진 선택',
              onPressed: () => Navigator.of(
                context,
              ).pop(CommonImageSheetAction.selectFromAlbum),
            ),
            const SizedBox(height: AppSpacing.x8),
            CommonButton.secondary(
              label: '기본 이미지로 변경',
              onPressed: () => Navigator.of(
                context,
              ).pop(CommonImageSheetAction.resetToDefault),
            ),
            const SizedBox(height: AppSpacing.x8),
            CommonButton.text(
              label: '취소',
              foregroundColor: tokens.textSecondary,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}
