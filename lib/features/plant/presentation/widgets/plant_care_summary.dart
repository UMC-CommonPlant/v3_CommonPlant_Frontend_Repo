import 'package:commonplant_frontend/core/assets/app_icon_assets.dart';
import 'package:commonplant_frontend/core/theme/app_colors.dart';
import 'package:commonplant_frontend/core/theme/app_sizes.dart';
import 'package:commonplant_frontend/core/theme/app_spacing.dart';
import 'package:commonplant_frontend/core/theme/app_text_styles.dart';
import 'package:commonplant_frontend/features/plant/presentation/widgets/plant_detail_content_width.dart';
import 'package:commonplant_frontend/shared/widgets/common_svg_icon.dart';
import 'package:flutter/material.dart';

const double _plantDateSummaryMinGap = AppSpacing.x8;
const double _plantDateSummaryMaxGap = 34;

class PlantCareSummary extends StatelessWidget {
  const PlantCareSummary({
    super.key,
    required this.name,
    required this.daysTogether,
    required this.dDayLabel,
    required this.startDate,
    required this.lastWateredDate,
  });

  final String name;
  final int? daysTogether;
  final String? dDayLabel;
  final String? startDate;
  final String? lastWateredDate;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PlantDetailSectionDivider(),
        PlantDetailContentWidth(
          child: Column(
            children: [
              const SizedBox(height: AppSpacing.x24),
              _DaysTogetherLabel(name: name, daysTogether: daysTogether),
              const SizedBox(height: AppSpacing.x8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CommonSvgIcon(
                    AppIconAssets.watering,
                    width: 32,
                    height: 25,
                    color: AppColors.brandAccent,
                    semanticsLabel: '물주기',
                  ),
                  const SizedBox(width: AppSpacing.x8),
                  Flexible(
                    child: Text(
                      dDayLabel ?? '물주기 예정 정보 없음',
                      textAlign: TextAlign.center,
                      style: dDayLabel == null
                          ? AppTextStyles.size14Medium.copyWith(
                              color: AppColors.iconInactive,
                            )
                          : AppTextStyles.size24Medium.copyWith(
                              fontSize: 28,
                              height: 36 / 28,
                              color: AppColors.textStrong,
                              fontWeight: FontWeight.w700,
                            ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.x12),
              _PlantDateSummary(
                startDate: startDate,
                lastWateredDate: lastWateredDate,
              ),
              const SizedBox(height: AppSpacing.x24),
            ],
          ),
        ),
      ],
    );
  }
}

class _DaysTogetherLabel extends StatelessWidget {
  const _DaysTogetherLabel({required this.name, required this.daysTogether});

  final String name;
  final int? daysTogether;

  @override
  Widget build(BuildContext context) {
    if (daysTogether == null) {
      return Text(
        '$name와 함께한 기간 정보가 없어요',
        textAlign: TextAlign.center,
        style: AppTextStyles.size16Medium.copyWith(color: AppColors.textBody),
      );
    }

    return RichText(
      textAlign: TextAlign.center,
      text: TextSpan(
        style: AppTextStyles.size16Medium.copyWith(color: AppColors.textBody),
        children: [
          TextSpan(text: '$name와 함께한지 '),
          TextSpan(
            text: '$daysTogether일',
            style: AppTextStyles.size18Medium.copyWith(
              color: AppColors.textStrong,
              fontWeight: FontWeight.w700,
            ),
          ),
          const TextSpan(text: '이 지났어요!'),
        ],
      ),
    );
  }
}

class _PlantDateSummary extends StatelessWidget {
  const _PlantDateSummary({
    required this.startDate,
    required this.lastWateredDate,
  });

  final String? startDate;
  final String? lastWateredDate;

  @override
  Widget build(BuildContext context) {
    final textStyle = AppTextStyles.size14Medium.copyWith(
      color: AppColors.iconInactive,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final widthProgress =
            ((constraints.maxWidth - AppSizes.compactMobileWidth) /
                    (AppSizes.mobileWidth - AppSizes.compactMobileWidth))
                .clamp(0.0, 1.0)
                .toDouble();
        final gap =
            _plantDateSummaryMinGap +
            (_plantDateSummaryMaxGap - _plantDateSummaryMinGap) * widthProgress;

        // 날짜 열의 너비는 유지하고 긴 설명만 같은 행 안에서 줄바꿈한다.
        return IntrinsicWidth(
          child: Table(
            columnWidths: {
              0: const IntrinsicColumnWidth(flex: 1),
              1: FixedColumnWidth(gap),
              2: const IntrinsicColumnWidth(),
            },
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            children: [
              TableRow(
                children: [
                  Text(
                    '처음 함께한 날',
                    textAlign: TextAlign.center,
                    style: textStyle,
                  ),
                  const SizedBox.shrink(
                    key: ValueKey('plant-date-summary-gap'),
                  ),
                  Text(startDate ?? '정보 없음', style: textStyle),
                ],
              ),
              TableRow(
                children: [
                  Text(
                    '마지막으로 물 준 날짜',
                    textAlign: TextAlign.center,
                    style: textStyle,
                  ),
                  const SizedBox.shrink(),
                  Text(lastWateredDate ?? '정보 없음', style: textStyle),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
