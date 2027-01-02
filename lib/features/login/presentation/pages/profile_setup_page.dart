import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/login/presentation/providers/auth_session_controller.dart';
import 'package:commonplant_frontend/features/login/presentation/providers/profile_setup_controller.dart';
import 'package:commonplant_frontend/features/login/presentation/widgets/profile_setup_layout.dart';
import 'package:commonplant_frontend/features/login/presentation/widgets/signup_dialogs.dart';
import 'package:commonplant_frontend/shared/forms/session_callbacks.dart';
import 'package:commonplant_frontend/shared/widgets/common_form_image_field.dart';
import 'package:commonplant_frontend/shared/widgets/common_snack_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class ProfileSetupPage extends ConsumerWidget {
  const ProfileSetupPage({super.key});

  Future<void> _pickImage(BuildContext context, WidgetRef ref) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final message = await ref
        .read(profileSetupControllerProvider.notifier)
        .selectImage();
    if (context.mounted && message != null) {
      showCommonSnackBar(context, message);
    }
  }

  Future<void> _goBack(BuildContext context, WidgetRef ref) async {
    if (ModalRoute.isCurrentOf(context) != true) return;
    final state = ref.read(profileSetupControllerProvider);
    if (state.isSubmitting || state.isPickingImage) return;

    final session = ref.read(userDataSessionProvider);
    FocusManager.instance.primaryFocus?.unfocus();
    if (state.hasEdits &&
        await confirmSignupCancellation(context) != SignupAction.leave) {
      return;
    }
    if (!context.mounted) return;
    if (ref.read(useRemoteApiProvider)) {
      await ref
          .read(authSessionControllerProvider.notifier)
          .cancelSignup(session);
    } else if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutePaths.login);
    }
  }

  void _openTerms(BuildContext context) {
    context.push(AppRoutePaths.terms);
  }

  void _handleTermsCheck(BuildContext context, WidgetRef ref, bool isAccepted) {
    if (isAccepted) {
      ref
          .read(profileSetupControllerProvider.notifier)
          .setPrivacyTermsAccepted(false);
      return;
    }

    _openTerms(context);
  }

  Future<void> _handleComplete(BuildContext context, WidgetRef ref) async {
    if (ModalRoute.isCurrentOf(context) != true) return;
    final session = ref.read(userDataSessionProvider);
    while (ref.read(profileSetupControllerProvider).canSubmit) {
      FocusManager.instance.primaryFocus?.unfocus();
      final didSubmit = await ref
          .read(profileSetupControllerProvider.notifier)
          .submit();
      if (!context.mounted) return;
      if (didSubmit) {
        context.go(AppRoutePaths.home);
        return;
      }
      if (ref.read(userDataSessionProvider) != session) return;

      final state = ref.read(profileSetupControllerProvider);
      final recovery = state.recovery;
      if (recovery == null) {
        if (state.errorMessage case final message?) {
          showCommonSnackBar(context, message);
        }
        return;
      }

      final action = await showSignupRecoveryDialog(
        context,
        recovery,
        errorMessage: state.errorMessage,
      );
      if (!context.mounted || ref.read(userDataSessionProvider) != session) {
        return;
      }
      if (action == SignupAction.retry) continue;
      if (action == SignupAction.leave) {
        if (state.requiresNewSession) {
          await ref
              .read(authSessionControllerProvider.notifier)
              .cancelSignup(session);
        } else {
          await _goBack(context, ref);
        }
      }
      return;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final callbacks = SessionCallbacks(ref);
    final state = ref.watch(profileSetupControllerProvider);
    final controller = ref.read(profileSetupControllerProvider.notifier);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && callbacks.isCurrent) _goBack(context, ref);
      },
      child: ProfileSetupLayout(
        imageField: CommonFormImageField(
          key: const ValueKey('profileAvatar'),
          isCircular: true,
          imageProvider: state.selectedImage == null
              ? null
              : MemoryImage(state.selectedImage!.bytes),
          isPicking: state.isPickingImage,
          onPick: state.canChangeImage
              ? callbacks.action(() => _pickImage(context, ref))
              : null,
          onReset: state.selectedImage != null && state.canChangeImage
              ? callbacks.action(controller.clearSelectedImage)
              : null,
        ),
        nickname: state.nickname,
        nicknameErrorMessage: state.nicknameErrorMessage,
        hasImage: state.hasImage,
        profileImageUrl: state.profileImageUrl,
        isAgeConfirmed: state.isAgeConfirmed,
        isTermsAccepted: state.isPrivacyTermsAccepted,
        isCompleteEnabled: state.canSubmit,
        isSubmitting: state.isSubmitting,
        onBack: callbacks.action(() => _goBack(context, ref)),
        onImagePressed: callbacks.action(() => _pickImage(context, ref)),
        onNicknameChanged: callbacks.change(controller.updateNickname),
        onAgeCheckPressed: state.isSubmitting
            ? null
            : callbacks.action(controller.toggleAgeConfirmed),
        onTermsPressed: state.isSubmitting
            ? null
            : callbacks.action(
                () => _handleTermsCheck(
                  context,
                  ref,
                  state.isPrivacyTermsAccepted,
                ),
              ),
        onTermsViewPressed: state.isSubmitting
            ? null
            : callbacks.action(() => _openTerms(context)),
        onComplete: () async {
          if (callbacks.isCurrent) await _handleComplete(context, ref);
        },
      ),
    );
  }
}
