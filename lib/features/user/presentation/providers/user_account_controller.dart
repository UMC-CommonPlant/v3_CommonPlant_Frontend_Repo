import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/login/presentation/providers/auth_session_controller.dart';
import 'package:commonplant_frontend/features/place/place_feature_provider.dart';
import 'package:commonplant_frontend/features/place/place_repository_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/friend_management_members_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_detail_remote_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_list_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_detail_remote_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_form_edit_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_list_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_place_code_provider.dart';
import 'package:commonplant_frontend/features/user/data/repositories/user_repository.dart';
import 'package:commonplant_frontend/shared/forms/form_submit_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final userAccountControllerProvider =
    NotifierProvider.autoDispose<UserAccountController, FormSubmitState>(
      UserAccountController.new,
    );

class UserAccountController extends Notifier<FormSubmitState> {
  static const _maxDeletionAttempts = 3;

  bool _hasLeftAllPlaces = false;
  bool _needsAccountStatusCheck = false;

  @override
  FormSubmitState build() {
    if (ref.watch(useRemoteApiProvider)) ref.watch(userDataSessionProvider);
    _hasLeftAllPlaces = false;
    _needsAccountStatusCheck = false;
    return const FormSubmitState.idle();
  }

  Future<bool> logout() async {
    return _run(
      action: (_, _) async {},
      onFailure: (error) =>
          FormSubmitState.failureFrom(error, fallbackMessage: '로그아웃하지 못했어요'),
    );
  }

  Future<bool> deleteAccount() async {
    return _run(
      action: (requestRef, session) async {
        if (!requestRef.read(useRemoteApiProvider)) return;
        if (!session.isActive) {
          throw const ApiException(
            message: sessionExpiredMessage,
            statusCode: 401,
            code: 'A009',
            kind: ApiFailureKind.unauthenticated,
          );
        }

        if (!_hasLeftAllPlaces) {
          await requestRef.read(placeRepositoryProvider).leaveAllPlaces();
          if (!isCurrentUserDataSession(requestRef, session)) return;
          _hasLeftAllPlaces = true;
          _refreshPlaceData(requestRef);
        }

        await _deleteAccountWithRetry(requestRef, session);
      },
      onFailure: (error) {
        if (_hasLeftAllPlaces) {
          final message = _needsAccountStatusCheck
              ? '계정 탈퇴 결과를 확인하지 못했어요. 다시 시도해 주세요.'
              : apiUserMessage(error, fallback: '계정 탈퇴를 완료하지 못했어요.');
          return FormSubmitState.failure('모든 장소에서 나갔어요. $message');
        }
        return FormSubmitState.failureFrom(
          error,
          fallbackMessage: '장소에서 나가기를 완료하지 못했어요. 다시 시도해 주세요.',
        );
      },
    );
  }

  Future<void> _deleteAccountWithRetry(
    Ref requestRef,
    UserDataSession session,
  ) async {
    final repository = requestRef.read(userRepositoryProvider);

    for (var attempt = 1; attempt <= _maxDeletionAttempts; attempt++) {
      if (attempt > 1) {
        await Future<void>.delayed(Duration(milliseconds: 500 * (attempt - 1)));
      }
      if (!isCurrentUserDataSession(requestRef, session)) return;

      try {
        if (_needsAccountStatusCheck) {
          await repository.fetchMe();
          if (!isCurrentUserDataSession(requestRef, session)) return;
          _needsAccountStatusCheck = false;
        }

        await repository.deleteMe();
        return;
      } on ApiException catch (error) {
        if (!isCurrentUserDataSession(requestRef, session)) return;
        // 유효한 세션에서 현재 사용자를 찾지 못하면 이미 비활성 상태다.
        if (error.statusCode == 404 && error.code == 'U101') return;

        final isTransient =
            error.kind == ApiFailureKind.timeout ||
            error.kind == ApiFailureKind.network ||
            const {408, 500, 502, 503, 504}.contains(error.statusCode);
        if (!isTransient) rethrow;

        _needsAccountStatusCheck = true;
        if (attempt == _maxDeletionAttempts) rethrow;
      }
    }
  }

  void _refreshPlaceData(Ref requestRef) {
    requestRef.invalidate(remotePlaceListProvider);
    requestRef.invalidate(userPlaceSummariesProvider);
    requestRef.invalidate(placeDetailProvider);
    requestRef.invalidate(placeSummaryProvider);
    requestRef.invalidate(remoteFriendManagementMembersProvider);
    requestRef.invalidate(remotePlantListProvider);
    requestRef.invalidate(remotePlantDetailProvider);
    requestRef.invalidate(remotePlantEditInfoProvider);
    requestRef.invalidate(remotePlantPlaceCodeProvider);
  }

  Future<bool> _run({
    required Future<void> Function(Ref, UserDataSession) action,
    required FormSubmitState Function(Object) onFailure,
  }) async {
    if (state.isSubmitting) {
      return false;
    }

    final requestRef = ref;
    final session = ref.read(userDataSessionProvider);
    state = const FormSubmitState.submitting();

    try {
      await action(requestRef, session);
      if (!isCurrentUserDataSession(requestRef, session)) return false;
      state = const FormSubmitState.idle();
      await ref.read(authSessionControllerProvider.notifier).clearSession();

      return true;
    } catch (error) {
      if (!isCurrentUserDataSession(requestRef, session)) return false;
      state = onFailure(error);

      return false;
    }
  }
}
