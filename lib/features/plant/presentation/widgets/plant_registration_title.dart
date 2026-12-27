import 'package:commonplant_frontend/core/theme/app_colors.dart';
import 'package:commonplant_frontend/core/theme/app_sizes.dart';
import 'package:commonplant_frontend/core/theme/app_text_styles.dart';
import 'package:flutter/material.dart';

TextStyle plantRegistrationTitleStyle(BuildContext context, String title) {
  final style = AppTextStyles.size18Medium.copyWith(
    color: AppColors.textStrong,
    fontWeight: FontWeight.w700,
  );
  // 뒤로가기와 반대편 여백을 제외한 폭에서만 크기를 판단한다.
  final availableWidth =
      MediaQuery.sizeOf(context).width -
      MediaQuery.paddingOf(context).horizontal -
      2 * AppSizes.navigationBarSideWidth;
  final titleWidth = TextPainter.computeWidth(
    text: TextSpan(text: title, style: style),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  );

  return titleWidth > availableWidth
      ? AppTextStyles.size16Bold.copyWith(color: AppColors.textStrong)
      : style;
}
