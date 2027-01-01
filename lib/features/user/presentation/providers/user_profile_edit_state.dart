import 'package:commonplant_frontend/features/image/data/models/selected_image.dart';
import 'package:commonplant_frontend/features/user/domain/entities/user_profile.dart';
import 'package:commonplant_frontend/shared/forms/form_submit_state.dart';
import 'package:commonplant_frontend/shared/forms/profile_nickname.dart';

/// 화면마다 한 번 생성한다. 같은 사용자라도 별도로 연 편집은 초안을 공유하지 않는다.
class UserProfileEditArgs {
  const UserProfileEditArgs({required this.user});

  final UserProfile user;
}

class UserProfileEditState {
  const UserProfileEditState({
    required this.initialName,
    required this.currentName,
    required this.submitState,
    this.selectedImage,
    this.isPickingImage = false,
  });

  factory UserProfileEditState.initial(UserProfile user) {
    return UserProfileEditState(
      initialName: user.name.trim(),
      currentName: user.name.trim(),
      submitState: const FormSubmitState.idle(),
    );
  }

  final SelectedImage? selectedImage;
  final bool isPickingImage;

  final String initialName;
  final String currentName;
  final FormSubmitState submitState;

  String get normalizedName => currentName.trim();

  bool get isNameValid {
    return validateProfileNickname(currentName) == null;
  }

  bool get hasChanges => selectedImage != null || normalizedName != initialName;

  bool get isSubmitting => submitState.isSubmitting;

  String? get nameErrorMessage => submitState.fieldError('name');

  bool get canSubmit =>
      isNameValid && hasChanges && !isSubmitting && !isPickingImage;

  UserProfileEditState copyWith({
    SelectedImage? selectedImage,
    bool clearSelectedImage = false,
    bool? isPickingImage,
    String? initialName,
    String? currentName,
    FormSubmitState? submitState,
  }) {
    return UserProfileEditState(
      selectedImage: clearSelectedImage
          ? null
          : selectedImage ?? this.selectedImage,
      isPickingImage: isPickingImage ?? this.isPickingImage,
      initialName: initialName ?? this.initialName,
      currentName: currentName ?? this.currentName,
      submitState: submitState ?? this.submitState,
    );
  }
}
