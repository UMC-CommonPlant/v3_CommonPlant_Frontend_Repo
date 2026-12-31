import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/network/confirmed_response.dart';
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

enum _AccountCheck { none, pending, stillActive }

class UserAccountController extends Notifier<FormSubmitState> {
  UserAccountController({Future<void> Function(Duration)? waitForRetry})
    : _waitForRetry = waitForRetry ?? Future<void>.delayed;

  final Future<void> Function(Duration) _waitForRetry;
  static const _maxDeletionAttempts = 3;

  bool _hasLeftAllPlaces = false;
  var _accountCheck = _AccountCheck.none;

  @override
  FormSubmitState build() {
    if (ref.watch(useRemoteApiProvider)) ref.watch(userDataSessionProvider);
    _hasLeftAllPlaces = false;
    _accountCheck = _AccountCheck.none;
    return const FormSubmitState.idle();
  }

  Future<bool> logout() async {
    return _run(
      action: (_, _) async => true,
      onFailure: (error) =>
          FormSubmitState.failureFrom(error, fallbackMessage: '로그아웃하지 못했어요'),
    );
  }

  Future<bool> deleteAccount({bool isRetry = false}) async {
    return _run(
      action: (requestRef, session) async {
        if (!requestRef.read(useRemoteApiProvider)) return true;
        if (!session.isActive) {
          throw const ApiException(
            message: sessionExpiredMessage,
            statusCode: 401,
            code: 'A009',
            kind: ApiFailureKind.unauthenticated,
          );
        }

        // 설정 화면도 이 컨트롤러를 구독한다. 재진입 사이에 장소가 바뀔 수 있다.
        if (!isRetry) _hasLeftAllPlaces = false;
        if (!_hasLeftAllPlaces) {
          if (_accountCheck != _AccountCheck.none) {
            final active = await _checkAccount(
              requestRef.read(userRepositoryProvider),
            );
            if (!isCurrentUserDataSession(requestRef, session)) return false;
            if (!active) return true;
            _accountCheck = _AccountCheck.none;
          }
          final canContinue = await _leavePlaces(requestRef, session);
          if (!canContinue || !isCurrentUserDataSession(requestRef, session)) {
            return false;
          }
          _hasLeftAllPlaces = true;
        }

        try {
          await _deleteAccountWithRetry(requestRef, session);
        } on ApiException catch (error) {
          if (!_isDeletedAccount(error)) rethrow;
        }
        return true;
      },
      onFailure: (error) {
        if (_hasLeftAllPlaces || _accountCheck != _AccountCheck.none) {
          final message = switch (_accountCheck) {
            _AccountCheck.pending => '계정 탈퇴 결과를 확인하지 못했어요. 다시 시도해 주세요.',
            _AccountCheck.stillActive => '계정이 아직 남아 있어요. 다시 시도해 주세요.',
            _AccountCheck.none => apiUserMessage(
              error,
              fallback: '계정 탈퇴를 완료하지 못했어요.',
            ),
          };
          return FormSubmitState.failure(
            _hasLeftAllPlaces ? '모든 장소에서 나갔어요. $message' : message,
          );
        }
        return FormSubmitState.failureFrom(
          error,
          fallbackMessage: '장소에서 나가기를 완료하지 못했어요. 다시 시도해 주세요.',
        );
      },
    );
  }

  Future<bool> _leavePlaces(Ref requestRef, UserDataSession session) async {
    // 전송을 마친 장소 정리 결과는 반영하지만, 마지막 구독이 끊기면 계정 삭제로 넘어가지 않는다.
    final pending = requestRef.keepAlive();
    var interrupted = false;
    final stop = requestRef.onCancel(() => interrupted = true);
    try {
      await requestRef.read(placeRepositoryProvider).leaveAllPlaces();
      if (!isCurrentUserDataSession(requestRef, session)) return false;
      _refreshPlaceData(requestRef);
      return !interrupted;
    } on ApiException catch (error) {
      if (error.isWriteUnconfirmed &&
          isCurrentUserDataSession(requestRef, session)) {
        _refreshPlaceData(requestRef);
      }
      rethrow;
    } finally {
      stop();
      pending.close();
    }
  }

  // 계정 삭제나 상태 확인에서만 U101을 탈퇴 완료로 해석한다.
  bool _isDeletedAccount(ApiException error) =>
      error.statusCode == 404 && error.code == 'U101';

  Future<bool> _checkAccount(UserRepository repository) async {
    _accountCheck = _AccountCheck.pending;
    try {
      await repository.verifyActiveAccount();
      return true;
    } on ApiException catch (error) {
      if (_isDeletedAccount(error)) return false;
      rethrow;
    }
  }

  Future<void> _deleteAccountWithRetry(
    Ref requestRef,
    UserDataSession session,
  ) async {
    final repository = requestRef.read(userRepositoryProvider);

    for (var attempt = 1; attempt <= _maxDeletionAttempts; attempt++) {
      if (attempt > 1) {
        await _waitForRetry(Duration(milliseconds: 500 * (attempt - 1)));
      }
      if (!isCurrentUserDataSession(requestRef, session)) return;

      try {
        if (_accountCheck != _AccountCheck.none) {
          final active = await _checkAccount(repository);
          if (!active || !isCurrentUserDataSession(requestRef, session)) return;
          _accountCheck = _AccountCheck.none;
        }

        // 이미 전송한 탈퇴가 확정되면 화면이 닫혀도 해당 세션은 종료한다.
        // 장소 정리나 재시도 대기까지 화면 수명을 연장하지 않는다.
        final pending = requestRef.keepAlive();
        try {
          await repository.deleteMe();
        } finally {
          pending.close();
        }
        return;
      } on UnconfirmedResponseException {
        if (!isCurrentUserDataSession(requestRef, session)) return;
        if (requestRef.isPaused) rethrow;
        // 조회 자체가 불확실하면 중단한다. 비정상 삭제 응답은 조회만 한 번 한다.
        if (_accountCheck == _AccountCheck.pending) rethrow;
        final active = await _checkAccount(repository);
        if (!active || !isCurrentUserDataSession(requestRef, session)) return;
        _accountCheck = _AccountCheck.stillActive;
        rethrow;
      } on ApiException catch (error) {
        if (!isCurrentUserDataSession(requestRef, session)) return;
        if (requestRef.isPaused) rethrow;
        final isTransient =
            error.kind == ApiFailureKind.timeout ||
            error.kind == ApiFailureKind.network ||
            const {408, 500, 502, 503, 504}.contains(error.statusCode);
        if (!isTransient) rethrow;

        _accountCheck = _AccountCheck.pending;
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
    required Future<bool> Function(Ref, UserDataSession) action,
    required FormSubmitState Function(Object) onFailure,
  }) async {
    if (state.isSubmitting) {
      return false;
    }

    final requestRef = ref;
    final session = ref.read(userDataSessionProvider);
    state = const FormSubmitState.submitting();

    try {
      final completed = await action(requestRef, session);
      if (!isCurrentUserDataSession(requestRef, session)) return false;
      state = const FormSubmitState.idle();
      if (!completed) return false;
      await ref.read(authSessionControllerProvider.notifier).clearSession();

      return true;
    } catch (error) {
      if (!isCurrentUserDataSession(requestRef, session)) return false;
      state = onFailure(error);

      return false;
    }
  }
}
