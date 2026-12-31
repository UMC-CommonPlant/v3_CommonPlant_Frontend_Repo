import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/app/router/submission_route.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/core/theme/app_radius.dart';
import 'package:commonplant_frontend/core/theme/app_theme_tokens.dart';
import 'package:commonplant_frontend/features/place/presentation/models/address_search_result.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_form_controller.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_form_state.dart';
import 'package:commonplant_frontend/features/place/presentation/widgets/place_form_scaffold.dart';
import 'package:commonplant_frontend/features/place/presentation/widgets/place_form_status_scaffold.dart';
import 'package:commonplant_frontend/shared/forms/session_callbacks.dart';
import 'package:commonplant_frontend/shared/widgets/common_form_image_field.dart';
import 'package:commonplant_frontend/shared/widgets/common_image_action_sheet.dart';
import 'package:commonplant_frontend/shared/widgets/common_snack_bar.dart';
import 'package:commonplant_frontend/shared/widgets/common_submission_guard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class PlaceFormPage extends ConsumerWidget {
  const PlaceFormPage({super.key, this.placeId});

  final String? placeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formState = ref.watch(placeFormControllerProvider(placeId));

    final page = switch (formState.loadStatus) {
      PlaceFormLoadStatus.loading => const PlaceFormStatusScaffold(
        title: '장소 정보를 불러오고 있어요',
        message: '장소 수정 정보를 준비하고 있어요',
        isLoading: true,
      ),
      PlaceFormLoadStatus.failure => PlaceFormStatusScaffold(
        title: '장소 정보를 불러오지 못했어요',
        message: '잠시 후 다시 시도해 주세요',
        actionLabel: '다시 시도',
        onAction: () =>
            ref.read(placeFormControllerProvider(placeId).notifier).retryLoad(),
      ),
      PlaceFormLoadStatus.notFound => const PlaceFormStatusScaffold(
        title: '장소 정보를 찾을 수 없어요',
        message: '다시 장소 목록에서 선택해 주세요',
      ),
      PlaceFormLoadStatus.ready => _buildForm(context, ref, formState),
    };
    return CommonSubmissionGuard(
      isSubmitting: formState.isSubmitting,
      child: page,
    );
  }

  Widget _buildForm(
    BuildContext context,
    WidgetRef ref,
    PlaceFormState formState,
  ) {
    final controller = ref.read(placeFormControllerProvider(placeId).notifier);

    final callbacks = SessionCallbacks(ref);
    final onAddressTap = callbacks.action(
      () => controller.applyAddressSelection(_searchAddress(context)),
    );
    final imageField = CommonFormImageField(
      imageProvider: _imagePreview(formState),
      isPicking: formState.isPickingImage,
      onPick: formState.isSubmitting || formState.isPickingImage
          ? null
          : callbacks.action(() => _chooseImage(context, ref)),
    );

    if (!formState.isEdit) {
      return PlaceCreateScaffold(
        imageField: imageField,
        name: formState.currentName,
        address: formState.currentAddress,
        nameErrorMessage: formState.nameErrorMessage,
        addressErrorMessage: formState.addressErrorMessage,
        canSubmit: formState.canSubmit,
        isSubmitting: formState.isSubmitting,
        onNameChanged: callbacks.change(controller.updateName),
        onImageTap: () {},
        onAddressTap: onAddressTap,
        onAddressClear: callbacks.action(controller.clearAddress),
        onNext: callbacks.action(() => _submit(context, ref)),
      );
    }

    return PlaceEditScaffold(
      imageField: imageField,
      name: formState.currentName,
      address: formState.currentAddress,
      nameErrorMessage: formState.nameErrorMessage,
      addressErrorMessage: formState.addressErrorMessage,
      canSubmit: formState.canSubmit,
      isSubmitting: formState.isSubmitting,
      onNameChanged: callbacks.change(controller.updateName),
      onImageTap: () {},
      onAddressTap: onAddressTap,
      onAddressClear: callbacks.action(controller.clearAddress),
      onComplete: callbacks.action(() => _submit(context, ref)),
    );
  }

  Future<AddressSearchResult?> _searchAddress(BuildContext context) async {
    final result = await context.push<AddressSearchResult>(
      AppRoutePaths.addressSearch,
    );
    return context.mounted ? result : null;
  }

  ImageProvider<Object>? _imagePreview(PlaceFormState state) {
    if (state.useDefaultImage) return null;
    final bytes = state.selectedImage?.bytes ?? state.initialImageBytes;
    if (bytes != null) return MemoryImage(bytes);
    final url = state.initialImageUrl?.trim();
    return url == null || url.isEmpty ? null : NetworkImage(url);
  }

  Future<void> _chooseImage(BuildContext context, WidgetRef ref) async {
    final session = ref.read(userDataSessionProvider);
    FocusManager.instance.primaryFocus?.unfocus();
    final tokens =
        Theme.of(context).extension<AppThemeTokens>() ?? AppThemeTokens.light;
    final action = await showModalBottomSheet<CommonImageSheetAction>(
      context: context,
      backgroundColor: tokens.surfaceBase,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.large),
        ),
      ),
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => const CommonImageActionSheet(title: '장소 사진 설정'),
    );
    if (!context.mounted ||
        !identical(session, ref.read(userDataSessionProvider))) {
      return;
    }

    switch (action) {
      case CommonImageSheetAction.selectFromAlbum:
        await _pickImage(context, ref);
      case CommonImageSheetAction.resetToDefault:
        ref
            .read(placeFormControllerProvider(placeId).notifier)
            .selectDefaultImage();
      case null:
        return;
    }
  }

  Future<void> _pickImage(BuildContext context, WidgetRef ref) async {
    final message = await ref
        .read(placeFormControllerProvider(placeId).notifier)
        .selectImage();
    if (context.mounted && message != null) {
      showCommonSnackBar(context, message);
    }
  }

  Future<void> _submit(BuildContext context, WidgetRef ref) async {
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    final submission = SubmissionRoute(ref);
    final provider = placeFormControllerProvider(placeId);
    final controller = ref.read(provider.notifier);
    final result = await controller.submit(
      willClose: () => submission.willCloseForm,
    );

    final canPresent = await submission.canPresent(
      includeAlreadyOpen: false,
      allowedPath: AppRoutePaths.addressSearch,
      onReopen: result != null && placeId != null ? controller.retryLoad : null,
    );
    if (!canPresent || !context.mounted) {
      return;
    }

    switch (result?.destination) {
      case PlaceFormSubmitDestination.home:
        context.go(AppRoutePaths.home);
      case PlaceFormSubmitDestination.friendAdd:
        // 제출 중 다시 연 주소 검색이 남아 있으면 먼저 닫고 원래 폼을 교체한다.
        final router = GoRouter.of(context);
        if (router.state.uri.path == AppRoutePaths.addressSearch &&
            router.canPop()) {
          router.pop();
        }
        // 생성이 끝난 폼으로 돌아가 같은 장소를 다시 만들지 않는다.
        context.pushReplacement(
          AppRoutePaths.placeFriendAddLocation(result!.placeCode),
        );
      case null:
        final errorMessage = ref.read(provider).submitState.errorMessage;

        if (errorMessage != null) {
          showCommonSnackBar(context, errorMessage);
        }
    }
  }
}
