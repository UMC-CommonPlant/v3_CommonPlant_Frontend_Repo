import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/image/data/gateways/image_selection_gateway.dart';
import 'package:commonplant_frontend/features/image/data/models/selected_image.dart';
import 'package:commonplant_frontend/features/login/data/dtos/auth_requests.dart';
import 'package:commonplant_frontend/features/login/data/dtos/auth_result.dart';
import 'package:commonplant_frontend/features/login/data/repositories/auth_repository.dart';
import 'package:commonplant_frontend/features/login/presentation/providers/auth_session_controller.dart';
import 'package:commonplant_frontend/features/login/presentation/providers/auth_session_state.dart';
import 'package:commonplant_frontend/features/login/presentation/providers/profile_setup_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const String profileSetupSubmitFailureMessage = '프로필 설정에 실패했어요';

final profileSetupControllerProvider =
    NotifierProvider.autoDispose<ProfileSetupController, ProfileSetupState>(
      ProfileSetupController.new,
    );

class ProfileSetupController extends Notifier<ProfileSetupState> {
  int _imageGeneration = 0;

  @override
  ProfileSetupState build() {
    _imageGeneration++;
    final session = ref.watch(useRemoteApiProvider)
        ? ref.watch(authSessionControllerProvider).unwrapPrevious().value
        : ref.read(authSessionControllerProvider).value;

    if (session case AuthSessionState(
      status: AuthSessionStatus.signupRequired,
      :final suggestedName,
      :final suggestedImgUrl,
    )) {
      return ProfileSetupState.initial(
        nickname: suggestedName ?? '',
        profileImageUrl: suggestedImgUrl,
      );
    }

    return const ProfileSetupState.initial();
  }

  void updateNickname(String nickname) {
    if (state.requiresNewSession) return;
    state = state.copyWith(
      nickname: nickname,
      submitStatus: state.isSubmitting
          ? state.submitStatus
          : ProfileSetupSubmitStatus.idle,
      clearErrorMessage: true,
      clearNicknameErrorMessage: true,
    );
  }

  void resetProfileImage() => clearSelectedImage();

  void toggleAgeConfirmed() {
    if (state.isSubmitting || state.requiresNewSession) return;
    state = state.copyWith(isAgeConfirmed: !state.isAgeConfirmed);
  }

  void setPrivacyTermsAccepted(bool isAccepted) {
    if (state.isSubmitting || state.requiresNewSession) return;
    state = state.copyWith(isPrivacyTermsAccepted: isAccepted);
  }

  void togglePrivacyTermsAccepted() {
    setPrivacyTermsAccepted(!state.isPrivacyTermsAccepted);
  }

  Future<String?> selectImage() async {
    if (!state.canChangeImage) return null;
    final requestRef = ref;
    final generation = _imageGeneration;
    final session = ref.read(userDataSessionProvider);
    bool isCurrent() =>
        requestRef.mounted &&
        generation == _imageGeneration &&
        isCurrentUserDataSession(requestRef, session);
    state = state.copyWith(
      isPickingImage: true,
      submitStatus: ProfileSetupSubmitStatus.idle,
      clearErrorMessage: true,
    );
    try {
      final image = await ref.read(imageSelectionGatewayProvider).pickImage();
      if (isCurrent() && image != null) {
        state = state.copyWith(
          selectedImage: image,
          hasImage: true,
          clearProfileImageUrl: true,
        );
      }
    } catch (error) {
      if (!isCurrent()) return null;
      final message = error is ImageSelectionException
          ? error.message
          : imageSelectionFailureMessage;
      state = state.copyWith(errorMessage: message);
      return message;
    } finally {
      if (isCurrent()) state = state.copyWith(isPickingImage: false);
    }
    return null;
  }

  void clearSelectedImage() {
    if (!state.canChangeImage) return;
    state = state.copyWith(
      clearSelectedImage: true,
      submitStatus: ProfileSetupSubmitStatus.idle,
      clearErrorMessage: true,
      hasImage: false,
      clearProfileImageUrl: true,
    );
  }

  Future<bool> submit({Future<void> Function()? action}) async {
    if (!state.canSubmit) {
      return false;
    }

    final requestRef = ref;
    final dataSession = ref.read(userDataSessionProvider);
    final nickname = state.nickname.trim();
    final image = state.selectedImage;
    state = state.copyWith(
      submitStatus: ProfileSetupSubmitStatus.submitting,
      clearErrorMessage: true,
    );

    try {
      if (action != null) {
        await action();
      } else if (ref.read(useRemoteApiProvider)) {
        return await _register(requestRef, dataSession, nickname, image);
      }
      if (!isCurrentUserDataSession(requestRef, dataSession)) return false;
      state = state.copyWith(submitStatus: ProfileSetupSubmitStatus.success);
      return true;
    } catch (error) {
      if (!isCurrentUserDataSession(requestRef, dataSession)) return false;
      final recovery = _signupRecovery(error);
      final fields = recovery == null && error is ApiException
          ? error.fieldErrorMessages
          : null;
      final nameError = fields?['name'] ?? fields?['nickname'];
      final showMessage =
          nameError == null &&
          (recovery == null || recovery == ProfileSetupRecovery.retry);
      state = state.copyWith(
        submitStatus: ProfileSetupSubmitStatus.failure,
        recovery: recovery,
        errorMessage: showMessage
            ? apiUserMessage(error, fallback: profileSetupSubmitFailureMessage)
            : null,
        // 제출 이후 고친 닉네임에는 이전 값에 대한 오류를 표시하지 않는다.
        nicknameErrorMessage: state.nickname.trim() == nickname
            ? nameError
            : null,
      );
      return false;
    }
  }

  Future<bool> _register(
    Ref requestRef,
    UserDataSession dataSession,
    String nickname,
    SelectedImage? image,
  ) async {
    final session = await ref.read(authSessionControllerProvider.future);
    if (!isCurrentUserDataSession(requestRef, dataSession)) return false;
    final signupToken = session.signupToken;

    if (!session.isSignupRequired || signupToken == null) {
      throw StateError('회원가입 세션이 없습니다.');
    }

    final result = await ref
        .read(authRepositoryProvider)
        .register(
          RegisterRequest(signupToken: signupToken, name: nickname),
          image: image?.toMultipartFile(),
        );

    if (!isCurrentUserDataSession(requestRef, dataSession)) return false;
    if (result is! AuthenticatedResult) {
      throw StateError('회원가입 후 인증 결과가 없습니다.');
    }

    state = state.copyWith(submitStatus: ProfileSetupSubmitStatus.success);
    ref.read(authSessionControllerProvider.notifier).applyAuthResult(result);
    return true;
  }
}

ProfileSetupRecovery? _signupRecovery(Object error) => switch (error) {
  ApiException(statusCode: 409, code: 'A011') =>
    ProfileSetupRecovery.alreadyRegistered,
  ApiException(statusCode: 401, code: 'A004') => ProfileSetupRecovery.expired,
  ApiException(statusCode: 401, code: 'A003' || 'A013') =>
    ProfileSetupRecovery.invalid,
  ApiException(statusCode: (>= 500 && < 600)?) ||
  ApiException(
    kind: ApiFailureKind.timeout ||
        ApiFailureKind.network ||
        ApiFailureKind.server,
  ) => ProfileSetupRecovery.retry,
  _ => null,
};
