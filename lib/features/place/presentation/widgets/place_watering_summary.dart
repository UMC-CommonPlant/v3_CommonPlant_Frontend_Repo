import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/core/theme/app_colors.dart';
import 'package:commonplant_frontend/core/theme/app_text_styles.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_plant_watering_controller.dart';
import 'package:commonplant_frontend/shared/widgets/common_count_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef _Scope = ({String placeId, UserDataSession session, String today});
typedef _Reading = ({_Scope scope, int count});

class PlaceWateringSummary extends ConsumerWidget {
  const PlaceWateringSummary({
    super.key,
    required this.placeId,
    required this.watered,
    required this.total,
  });

  final String placeId;
  final int watered;
  final int total;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = (
      placeId: placeId,
      session: ref.watch(userDataSessionProvider),
      today: ref.watch(wateringTodayProvider),
    );
    // 원격 재조회로 목록이 사라져도 현재 경로의 마지막 집계 하나만 보존한다.
    final storage = PageStorage.maybeOf(context);
    final previous =
        storage?.readState(context, identifier: PlaceWateringSummary)
            as _Reading?;
    final current = (scope: scope, count: watered);
    if (previous != current) {
      storage?.writeState(context, current, identifier: PlaceWateringSummary);
    }

    return CommonCountText(
      key: ValueKey(scope),
      previousValue: previous?.scope == scope ? previous?.count : null,
      value: watered,
      prefix: '오늘 물줌 ',
      suffix: '/$total',
      style: AppTextStyles.size14Medium.copyWith(color: AppColors.textStrong),
      digitStyle: AppTextStyles.size14Bold.copyWith(
        color: AppColors.brandStrong,
      ),
      semanticsLabel: '전체 식물 $total개 중 오늘 물준 식물 $watered개',
    );
  }
}
