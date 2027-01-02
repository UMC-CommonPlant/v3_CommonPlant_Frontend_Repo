import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

final localNowProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// 장소와 식물 상세가 같은 현지 자정을 사용한다.
final localDayProvider = Provider.autoDispose<DateTime>((ref) {
  final clock = ref.watch(localNowProvider);
  final now = clock();
  final midnight = DateTime(now.year, now.month, now.day + 1);
  var timer = Timer(midnight.difference(now), ref.invalidateSelf);

  // 마지막 화면이 닫히면 즉시 멈춘다. 일시 정지 중 자정이 지났을 수도 있다.
  ref.onCancel(() => timer.cancel());
  ref.onResume(() {
    timer = Timer(midnight.difference(clock()), ref.invalidateSelf);
  });
  ref.onDispose(() => timer.cancel());
  return DateTime(now.year, now.month, now.day);
});
