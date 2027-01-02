import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/place/domain/entities/place_detail.dart';
import 'package:commonplant_frontend/features/place/domain/entities/place_summary.dart';
import 'package:commonplant_frontend/features/place/place_repository_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final placeDetailProvider = FutureProvider.family<PlaceDetail, String>((
  ref,
  code,
) {
  requireUserDataSession(ref);
  return ref.watch(placeRepositoryProvider).fetchPlaceDetail(code);
}, retry: (retryCount, error) => null);

// 편집을 다시 열면 공동 관리자가 변경한 대표 사진을 다시 확인한다.
final placeSummaryProvider = FutureProvider.autoDispose
    .family<PlaceSummary, String>((ref, code) {
      requireUserDataSession(ref);
      return ref.watch(placeRepositoryProvider).fetchPlace(code);
    }, retry: (retryCount, error) => null);
