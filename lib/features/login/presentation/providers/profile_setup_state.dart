import 'package:commonplant_frontend/features/image/data/models/selected_image.dart';
import 'package:commonplant_frontend/shared/forms/profile_nickname.dart';

enum ProfileSetupSubmitStatus { idle, submitting, success, failure }

enum ProfileSetupRecovery { retry, alreadyRegistered, expired, invalid }

class ProfileSetupState {
  const ProfileSetupState({
    required this.nickname,
    required this.hasImage,
    required this.profileImageUrl,
    required this.isAgeConfirmed,
    required this.isPrivacyTermsAccepted,
    required this.submitStatus,
    this.selectedImage,
    this.isPickingImage = false,
    this.errorMessage,
    this.nicknameErrorMessage,
    this.recovery,
    String? initialNickname,
    bool? initialHasImage,
  }) : _initialNickname = initialNickname ?? nickname,
       _initialHasImage = initialHasImage ?? hasImage;

  const ProfileSetupState.initial({
    String nickname = '',
    String? profileImageUrl,
  }) : this(
         nickname: nickname,
         hasImage: profileImageUrl != null,
         profileImageUrl: profileImageUrl,
         isAgeConfirmed: false,
         isPrivacyTermsAccepted: false,
         submitStatus: ProfileSetupSubmitStatus.idle,
       );

  final String _initialNickname;
  final bool _initialHasImage;
  final SelectedImage? selectedImage;
  final bool isPickingImage;

  final String nickname;
  final bool hasImage;
  final String? profileImageUrl;
  final bool isAgeConfirmed;
  final bool isPrivacyTermsAccepted;
  final ProfileSetupSubmitStatus submitStatus;
  final String? errorMessage;
  final String? nicknameErrorMessage;
  final ProfileSetupRecovery? recovery;

  bool get hasEdits =>
      nickname != _initialNickname ||
      selectedImage != null ||
      hasImage != _initialHasImage ||
      isAgeConfirmed ||
      isPrivacyTermsAccepted;

  bool get requiresNewSession =>
      recovery != null && recovery != ProfileSetupRecovery.retry;

  bool get hasValidNickname => validateProfileNickname(nickname) == null;

  bool get isSubmitting => submitStatus == ProfileSetupSubmitStatus.submitting;

  bool get canChangeImage =>
      !isSubmitting && !isPickingImage && !requiresNewSession;

  bool get canSubmit =>
      hasValidNickname &&
      nicknameErrorMessage == null &&
      !requiresNewSession &&
      isAgeConfirmed &&
      isPrivacyTermsAccepted &&
      !isSubmitting &&
      !isPickingImage;

  ProfileSetupState copyWith({
    SelectedImage? selectedImage,
    bool clearSelectedImage = false,
    bool? isPickingImage,
    String? nickname,
    bool? hasImage,
    String? profileImageUrl,
    bool? isAgeConfirmed,
    bool? isPrivacyTermsAccepted,
    ProfileSetupSubmitStatus? submitStatus,
    ProfileSetupRecovery? recovery,
    String? errorMessage,
    bool clearErrorMessage = false,
    String? nicknameErrorMessage,
    bool clearNicknameErrorMessage = false,
    bool clearProfileImageUrl = false,
  }) {
    return ProfileSetupState(
      initialNickname: _initialNickname,
      initialHasImage: _initialHasImage,
      selectedImage: clearSelectedImage
          ? null
          : selectedImage ?? this.selectedImage,
      isPickingImage: isPickingImage ?? this.isPickingImage,
      nickname: nickname ?? this.nickname,
      hasImage: hasImage ?? this.hasImage,
      profileImageUrl: clearProfileImageUrl
          ? null
          : profileImageUrl ?? this.profileImageUrl,
      isAgeConfirmed: isAgeConfirmed ?? this.isAgeConfirmed,
      isPrivacyTermsAccepted:
          isPrivacyTermsAccepted ?? this.isPrivacyTermsAccepted,
      submitStatus: submitStatus ?? this.submitStatus,
      recovery: clearErrorMessage ? null : recovery ?? this.recovery,
      errorMessage: clearErrorMessage
          ? null
          : errorMessage ?? this.errorMessage,
      nicknameErrorMessage: clearNicknameErrorMessage
          ? null
          : nicknameErrorMessage ?? this.nicknameErrorMessage,
    );
  }
}
