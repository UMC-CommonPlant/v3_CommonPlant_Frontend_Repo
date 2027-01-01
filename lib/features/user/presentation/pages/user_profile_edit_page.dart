import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/app/router/submission_route.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/core/theme/app_colors.dart';
import 'package:commonplant_frontend/core/theme/app_spacing.dart';
import 'package:commonplant_frontend/core/theme/app_text_styles.dart';
import 'package:commonplant_frontend/features/user/domain/entities/user_profile.dart';
import 'package:commonplant_frontend/features/user/presentation/providers/current_user_provider.dart';
import 'package:commonplant_frontend/features/user/presentation/providers/user_profile_edit_controller.dart';
import 'package:commonplant_frontend/features/user/presentation/providers/user_profile_edit_state.dart';
import 'package:commonplant_frontend/features/user/presentation/widgets/user_profile_name_field.dart';
import 'package:commonplant_frontend/shared/forms/session_callbacks.dart';
import 'package:commonplant_frontend/shared/widgets/common_button.dart';
import 'package:commonplant_frontend/shared/widgets/common_form_bottom_bar.dart';
import 'package:commonplant_frontend/shared/widgets/common_form_image_field.dart';
import 'package:commonplant_frontend/shared/widgets/common_scaffold.dart';
import 'package:commonplant_frontend/shared/widgets/common_snack_bar.dart';
import 'package:commonplant_frontend/shared/widgets/common_submission_guard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class UserProfileEditPage extends ConsumerWidget {
  const UserProfileEditPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentUser = ref.watch(currentUserProvider).unwrapPrevious();

    return currentUser.when(
      data: (user) => _UserProfileEditForm(
        key: ValueKey((ref.watch(userDataSessionProvider), user.id)),
        user: user,
      ),
      error: (error, stackTrace) => CommonScaffold(
        title: '회원 정보 수정',
        navigationTitleStyle: AppTextStyles.size18Medium.copyWith(
          color: AppColors.textHeadline,
        ),
        child: _ProfileEditStatus(
          message: '회원 정보를 불러오지 못했어요',
          actionLabel: '다시 시도',
          onAction: () => ref.invalidate(currentUserProvider),
        ),
      ),
      loading: () => const CommonScaffold(
        title: '회원 정보 수정',
        navigationTitleStyle: AppTextStyles.size18Medium,
        child: _ProfileEditStatus(message: '회원 정보를 불러오고 있어요', isLoading: true),
      ),
    );
  }
}

class _UserProfileEditForm extends ConsumerStatefulWidget {
  const _UserProfileEditForm({super.key, required this.user});

  final UserProfile user;

  @override
  ConsumerState<_UserProfileEditForm> createState() =>
      _UserProfileEditFormState();
}

class _UserProfileEditFormState extends ConsumerState<_UserProfileEditForm> {
  late final _args = UserProfileEditArgs(user: widget.user);

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final callbacks = SessionCallbacks(ref);
    final formState = ref.watch(userProfileEditControllerProvider(_args));
    final controller = ref.read(
      userProfileEditControllerProvider(_args).notifier,
    );
    ref.listen(currentUserProvider, (_, next) {
      final saved = next.unwrapPrevious().asData?.value;
      if (saved != null && callbacks.isCurrent) {
        controller.syncSavedProfile(saved);
      }
    });

    final page = Scaffold(
      backgroundColor: AppColors.canvas,
      resizeToAvoidBottomInset: true,
      bottomNavigationBar: CommonFormBottomBar(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.x20,
          AppSpacing.x12,
          AppSpacing.x20,
          AppSpacing.x40,
        ),
        child: CommonButton(
          label: '수정 완료',
          fullWidth: true,
          isLoading: formState.isSubmitting,
          onPressed: formState.canSubmit
              ? callbacks.action(() => _submit(context, ref))
              : null,
        ),
      ),
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: SafeArea(
          child: Column(
            children: [
              CommonNavigationBar(
                title: '회원 정보 수정',
                titleStyle: AppTextStyles.size18Medium.copyWith(
                  color: AppColors.textHeadline,
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.x20,
                    AppSpacing.x24,
                    AppSpacing.x20,
                    AppSpacing.x24,
                  ),
                  child: Column(
                    children: [
                      CommonFormImageField(
                        isCircular: true,
                        imageProvider: formState.selectedImage != null
                            ? MemoryImage(formState.selectedImage!.bytes)
                            : (user.imgUrl?.trim().isNotEmpty ?? false)
                            ? NetworkImage(user.imgUrl!)
                            : null,
                        isPicking: formState.isPickingImage,
                        onPick:
                            formState.isSubmitting || formState.isPickingImage
                            ? null
                            : callbacks.action(() => _pickImage(context, ref)),
                        onReset:
                            formState.selectedImage != null &&
                                !formState.isSubmitting &&
                                !formState.isPickingImage
                            ? callbacks.action(controller.clearSelectedImage)
                            : null,
                      ),
                      const SizedBox(height: AppSpacing.x16),
                      UserProfileNameField(
                        name: formState.currentName,
                        serverErrorMessage: formState.nameErrorMessage,
                        onChanged: callbacks.change(controller.updateName),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return CommonSubmissionGuard(
      isSubmitting: formState.isSubmitting,
      child: page,
    );
  }

  Future<void> _pickImage(BuildContext context, WidgetRef ref) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final message = await ref
        .read(userProfileEditControllerProvider(_args).notifier)
        .selectImage();
    if (context.mounted && message != null) {
      showCommonSnackBar(context, message);
    }
  }

  Future<void> _submit(BuildContext context, WidgetRef ref) async {
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    final submission = SubmissionRoute(ref);
    final provider = userProfileEditControllerProvider(_args);
    final succeeded = await ref.read(provider.notifier).submit();

    if (!await submission.canPresent() || !context.mounted) {
      return;
    }

    if (succeeded) {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(AppRoutePaths.userProfile);
      }
      return;
    }

    final message = ref.read(provider).submitState.errorMessage;
    if (message != null) {
      showCommonSnackBar(context, message);
    }
  }
}

class _ProfileEditStatus extends StatelessWidget {
  const _ProfileEditStatus({
    required this.message,
    this.isLoading = false,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final bool isLoading;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (isLoading) ...[
            const CircularProgressIndicator(color: AppColors.brandPrimary),
            const SizedBox(height: AppSpacing.x16),
          ],
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTextStyles.size16Medium,
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: AppSpacing.x16),
            CommonButton.secondary(
              label: actionLabel!,
              size: CommonButtonSize.medium,
              onPressed: onAction,
            ),
          ],
        ],
      ),
    );
  }
}
