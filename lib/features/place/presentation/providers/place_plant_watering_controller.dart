import 'dart:async';

import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_detail_remote_provider.dart';
import 'package:commonplant_frontend/features/plant/plant_repository_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_detail_remote_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_form_edit_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_list_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef PlacePlantWateringTarget = ({String placeId, String plantId});
typedef PlacePlantWateringState = ({bool isSaving, String? localDate});

final wateringNowProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

// 모든 카드가 기기 현지 자정에 같은 날짜로 전환한다.
final wateringTodayProvider = Provider.autoDispose<String>((ref) {
  final now = ref.watch(wateringNowProvider)();
  final midnight = DateTime(now.year, now.month, now.day + 1);
  final timer = Timer(midnight.difference(now), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return now.toIso8601String().split('T').first;
});

final placePlantWateringControllerProvider = NotifierProvider.autoDispose
    .family<
      PlacePlantWateringController,
      PlacePlantWateringState,
      PlacePlantWateringTarget
    >(PlacePlantWateringController.new);

class PlacePlantWateringController extends Notifier<PlacePlantWateringState> {
  PlacePlantWateringController(this.target);

  final PlacePlantWateringTarget target;

  @override
  PlacePlantWateringState build() {
    ref.watch(userDataSessionProvider);
    return (isSaving: false, localDate: null);
  }

  Future<String?> recordWatering({
    required String? displayedImageUrl,
    void Function()? onRecorded,
  }) async {
    if (state.isSaving) return null;

    final date = ref.read(wateringTodayProvider);
    const successMessage = '오늘 물주기를 기록했어요.';
    if (!ref.read(useRemoteApiProvider)) {
      // 샘플 기록을 앱 실행 중 다른 화면에 다녀와도 유지한다.
      if (state.localDate == null) ref.keepAlive();
      state = (isSaving: false, localDate: date);
      onRecorded?.call();
      return successMessage;
    }

    final requestRef = ref;
    final session = requestRef.read(userDataSessionProvider);
    if (!session.isActive) return sessionExpiredMessage;

    final pending = requestRef.keepAlive();
    state = (isSaving: true, localDate: null);

    try {
      final repository = requestRef.read(plantRepositoryProvider);
      final editInfo = await repository.fetchPlantEditInfo(
        plantId: target.plantId,
      );
      if (!isCurrentUserDataSession(requestRef, session)) return null;

      if (editInfo.lastWateredDate?.trim().split('T').first != date) {
        final imageKey = editInfo.imageKey?.trim();
        final hasImage =
            (editInfo.imageUrl?.trim().isNotEmpty ?? false) ||
            (displayedImageUrl?.trim().isNotEmpty ?? false);
        // 사진이 있는 식물에서 키를 생략하면 식물 수정 API가 사진을 지운다.
        if (hasImage && (imageKey == null || imageKey.isEmpty)) {
          return '기존 식물 사진을 확인할 수 없어요. 장소를 다시 열고 시도해 주세요.';
        }

        await repository.updatePlant(
          plantId: target.plantId,
          placeCode: target.placeId,
          imageKey: imageKey == '' ? null : imageKey,
          lastWateredDate: date,
        );
      }
      if (!isCurrentUserDataSession(requestRef, session)) return null;

      requestRef.invalidate(placeDetailProvider(target.placeId));
      requestRef.invalidate(remotePlantDetailProvider(target.plantId));
      requestRef.invalidate(remotePlantEditInfoProvider(target.plantId));
      requestRef.invalidate(remotePlantListProvider);
    } catch (error) {
      if (!isCurrentUserDataSession(requestRef, session)) return null;
      return apiUserMessage(error, fallback: '물주기를 기록하지 못했어요. 다시 시도해 주세요.');
    } finally {
      if (isCurrentUserDataSession(requestRef, session)) {
        state = (isSaving: false, localDate: null);
      }
      pending.close();
    }
    onRecorded?.call();
    return successMessage;
  }
}
