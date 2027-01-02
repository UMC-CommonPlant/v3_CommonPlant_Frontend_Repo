import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/image/data/gateways/image_selection_gateway.dart';
import 'package:commonplant_frontend/features/user/data/dtos/user_requests.dart';
import 'package:commonplant_frontend/features/user/data/repositories/user_repository.dart';
import 'package:commonplant_frontend/features/user/domain/entities/user_profile.dart';
import 'package:commonplant_frontend/features/user/presentation/providers/current_user_provider.dart';
import 'package:commonplant_frontend/features/user/presentation/providers/user_profile_edit_state.dart';
import 'package:commonplant_frontend/shared/forms/form_submit_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final userProfileEditControllerProvider = NotifierProvider.autoDispose
    .family<
      UserProfileEditController,
      UserProfileEditState,
      UserProfileEditArgs
    >(UserProfileEditController.new);

// 프로필 조회가 폐기된 동안에도 진행 중인 저장끼리는 제출 순서를 공유한다.
final _saveOrderProvider = Provider.autoDispose((ref) {
  ref.watch(userDataSessionProvider);
  return _SaveOrder();
});

class _SaveOrder {
  int submitted = 0;
  int applied = 0;
}

class UserProfileEditController extends Notifier<UserProfileEditState> {
  UserProfileEditController(this.args);

  final UserProfileEditArgs args;
  UserDataSession? _initialSession;
  late _SaveOrder _order;

  int _imageGeneration = 0;

  @override
  UserProfileEditState build() {
    _imageGeneration++;
    _order = ref.watch(_saveOrderProvider);
    if (ref.watch(useRemoteApiProvider)) {
      final session = ref.watch(userDataSessionProvider);
      _initialSession ??= session;
      if (!identical(_initialSession, session)) {
        return const UserProfileEditState(
          initialName: '',
          currentName: '',
          submitState: FormSubmitState.idle(),
        );
      }
    }
    return UserProfileEditState.initial(args.user);
  }

  void syncSavedProfile(UserProfile user) {
    final name = user.name.trim();
    if (user.id != args.user.id || state.initialName == name) return;
    // 먼저 연 폼의 저장이 끝나도 새 폼에서 입력한 이름과 선택한 사진은 유지한다.
    state = state.copyWith(
      initialName: name,
      currentName: state.currentName == state.initialName ? name : null,
    );
  }

  void updateName(String name) {
    state = state.copyWith(
      currentName: name,
      submitState: state.isSubmitting
          ? state.submitState
          : const FormSubmitState.idle(),
    );
  }

  Future<String?> selectImage() async {
    if (state.isSubmitting || state.isPickingImage) return null;
    final requestRef = ref;
    final generation = _imageGeneration;
    final session = ref.read(userDataSessionProvider);
    bool isCurrent() =>
        requestRef.mounted &&
        generation == _imageGeneration &&
        isCurrentUserDataSession(requestRef, session);
    state = state.copyWith(
      isPickingImage: true,
      submitState: const FormSubmitState.idle(),
    );
    try {
      final image = await ref.read(imageSelectionGatewayProvider).pickImage();
      if (isCurrent() && image != null) {
        state = state.copyWith(selectedImage: image);
      }
    } catch (error) {
      if (!isCurrent()) return null;
      final message = imageSelectionUserMessage(error);
      state = state.copyWith(submitState: FormSubmitState.failure(message));
      return message;
    } finally {
      if (isCurrent()) state = state.copyWith(isPickingImage: false);
    }
    return null;
  }

  void clearSelectedImage() {
    if (state.isSubmitting || state.isPickingImage) return;
    state = state.copyWith(
      clearSelectedImage: true,
      submitState: const FormSubmitState.idle(),
    );
  }

  Future<bool> submit() async {
    if (!state.canSubmit) {
      return false;
    }

    final requestRef = ref;
    final session = ref.read(userDataSessionProvider);
    if (ref.read(useRemoteApiProvider) &&
        (!session.isActive || !identical(_initialSession, session))) {
      return false;
    }
    final submittedName = state.normalizedName;
    final order = ++_order.submitted;
    final pending = ref.read(useRemoteApiProvider)
        ? requestRef.keepAlive()
        : null;
    state = state.copyWith(submitState: const FormSubmitState.submitting());

    try {
      final updatedUser = await _updateUser(submittedName);
      if (!isCurrentUserDataSession(requestRef, session)) return false;
      if (updatedUser.id != args.user.id) {
        throw const ApiException(message: '회원 정보 수정 응답을 확인할 수 없습니다.');
      }
      state = state.copyWith(
        clearSelectedImage: true,
        initialName: updatedUser.name.trim(),
        currentName: updatedUser.name.trim(),
        submitState: const FormSubmitState.idle(),
      );
      if (order > _order.applied) {
        _order.applied = order;
        if (ref.exists(currentUserProvider)) {
          ref.read(currentUserProvider.notifier).replace(updatedUser);
        }
      }

      return true;
    } catch (error) {
      if (!isCurrentUserDataSession(requestRef, session)) return false;
      state = state.copyWith(
        submitState: FormSubmitState.failureFrom(
          error,
          fallbackMessage: '회원 정보를 수정하지 못했어요',
          changedFields: {if (state.normalizedName != submittedName) 'name'},
        ),
      );

      return false;
    } finally {
      pending?.close();
    }
  }

  Future<UserProfile> _updateUser(String name) async {
    if (!ref.read(useRemoteApiProvider)) {
      return args.user.copyWith(name: name);
    }

    return ref
        .read(userRepositoryProvider)
        .updateMe(
          UpdateUserRequest(name: name),
          image: state.selectedImage?.toMultipartFile(),
        );
  }
}
