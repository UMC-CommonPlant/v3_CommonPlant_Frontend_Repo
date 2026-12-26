import 'package:commonplant_frontend/core/theme/app_colors.dart';
import 'package:commonplant_frontend/core/theme/app_sizes.dart';
import 'package:commonplant_frontend/core/theme/app_spacing.dart';
import 'package:commonplant_frontend/core/theme/app_text_styles.dart';
import 'package:flutter/material.dart';

class PlantWateringDateField extends StatelessWidget {
  const PlantWateringDateField({
    required this.lastWateredDate,
    required this.onTap,
    this.errorText,
    super.key,
  });

  final String? lastWateredDate;
  final VoidCallback onTap;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          button: true,
          label: '마지막으로 물 준 날짜 선택',
          child: InkWell(
            onTap: onTap,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: errorText == null
                        ? AppColorPrimitives.grayGray2
                        : AppColors.danger,
                  ),
                ),
              ),
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(
                  minHeight: AppSizes.addressOrPlaceFieldHeight,
                ),
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.x8),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  runAlignment: WrapAlignment.center,
                  spacing: AppSpacing.x12,
                  runSpacing: AppSpacing.x8,
                  children: [
                    const _WateringDateLabel(),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.surfaceDisabled,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: AppSpacing.x8,
                        ),
                        child: Text(
                          _displayDate(lastWateredDate),
                          style: AppTextStyles.size18Medium.copyWith(
                            color: lastWateredDate == null
                                ? AppColors.textBody
                                : AppColors.textStrong,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.x4),
        Text(
          errorText ?? '선택하지 않을 시, 등록일을 기준으로 설정합니다',
          style: AppTextStyles.size12Medium.copyWith(
            color: errorText == null ? AppColors.brandStrong : AppColors.danger,
          ),
        ),
      ],
    );
  }
}

class _WateringDateLabel extends StatelessWidget {
  const _WateringDateLabel();

  @override
  Widget build(BuildContext context) {
    const label = '마지막으로 물 준 날짜';
    final style = AppTextStyles.size18Medium.copyWith(
      color: AppColors.textStrong,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = TextPainter.computeWidth(
          text: TextSpan(text: label, style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        );
        // 한 줄에 들어가지 않으면 '날짜'가 중간에서 잘리지 않도록 구절로 나눈다.
        return Text(
          width > constraints.maxWidth ? '마지막으로\n물 준 날짜' : label,
          semanticsLabel: label,
          style: style,
        );
      },
    );
  }
}

String _displayDate(String? date) {
  if (date == null) {
    return '날짜 선택';
  }

  final parts = date.split('-');

  if (parts.length != 3) {
    return date;
  }

  return '${parts[0]}. ${parts[1]}. ${parts[2]}';
}
