import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/app/router/submission_route.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_form_controller.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_form_state.dart';
import 'package:commonplant_frontend/features/plant/presentation/widgets/plant_form_scaffold.dart';
import 'package:commonplant_frontend/features/plant/presentation/widgets/plant_state_view.dart';
import 'package:commonplant_frontend/shared/widgets/common_form_image_field.dart';
import 'package:commonplant_frontend/shared/widgets/common_snack_bar.dart';
import 'package:commonplant_frontend/shared/widgets/common_submission_guard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class PlantFormPage extends ConsumerWidget {
  const PlantFormPage({
    super.key,
    this.plantId,
    this.placeId,
    this.initialPlantName,
  });

  final String? plantId;
  final String? placeId;
  final String? initialPlantName;

  PlantFormArgs get _args => PlantFormArgs(
    plantId: plantId,
    placeId: placeId,
    initialPlantName: initialPlantName,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formState = ref.watch(plantFormControllerProvider(_args));
    final title = formState.isEdit ? '식물 수정' : '식물 등록 (2/2)';

    final page = switch (formState.loadStatus) {
      PlantFormLoadStatus.loading => PlantStateScaffold(
        title: title,
        statusTitle: formState.isEdit
            ? '식물 수정 정보를 불러오고 있어요'
            : '등록할 장소를 불러오고 있어요',
        message: formState.isEdit
            ? '식물 이름과 사진 정보를 준비하고 있어요'
            : '소속된 장소 목록을 확인하고 있어요',
        isLoading: true,
      ),
      PlantFormLoadStatus.failure => PlantStateScaffold(
        title: title,
        statusTitle: formState.loadErrorMessage!,
        message: '잠시 후 다시 시도해 주세요',
        actionLabel: '다시 시도',
        onAction: () =>
            ref.read(plantFormControllerProvider(_args).notifier).retryLoad(),
      ),
      PlantFormLoadStatus.empty => PlantStateScaffold(
        title: title,
        statusTitle: '등록할 장소가 없어요',
        message: '홈에서 장소를 먼저 등록해 주세요',
        actionLabel: '홈으로',
        onAction: formState.isSubmitting
            ? null
            : () => context.go(AppRoutePaths.home),
      ),
      PlantFormLoadStatus.notFound => const PlantStateScaffold(
        title: '식물 수정',
        statusTitle: '식물 수정 정보를 찾을 수 없어요',
        message: '다시 식물 상세에서 수정해 주세요',
      ),
      PlantFormLoadStatus.missingPlace => PlantStateScaffold(
        title: '식물 수정',
        statusTitle: '장소 정보를 확인할 수 없어요',
        message: '장소에서 식물을 선택한 뒤 다시 수정해 주세요',
        actionLabel: '홈으로',
        onAction: formState.isSubmitting
            ? null
            : () => context.go(AppRoutePaths.home),
      ),
      PlantFormLoadStatus.ready => _buildForm(context, ref, formState),
    };
    return CommonSubmissionGuard(
      isSubmitting: formState.isSubmitting,
      child: page,
    );
  }

  Widget _buildForm(
    BuildContext context,
    WidgetRef ref,
    PlantFormState formState,
  ) {
    final controller = ref.read(plantFormControllerProvider(_args).notifier);

    if (!formState.isEdit) {
      return PlantCreateScaffold(
        name: formState.currentName,
        nameErrorMessage: formState.nameErrorMessage,
        onNameChanged: controller.updateName,
        imageField: CommonFormImageField(
          isCircular: false,
          imageProvider: formState.selectedImage != null
              ? MemoryImage(formState.selectedImage!.bytes)
              : (formState.initialImageUrl?.trim().isNotEmpty ?? false)
              ? NetworkImage(formState.initialImageUrl!)
              : null,
          isPicking: formState.isPickingImage,
          onPick: formState.isSubmitting || formState.isPickingImage
              ? null
              : () => _pickImage(context, ref),
          onReset:
              formState.selectedImage != null &&
                  !formState.isSubmitting &&
                  !formState.isPickingImage
              ? controller.clearSelectedImage
              : null,
        ),
        places: formState.places,
        selectedPlaceId: formState.selectedPlaceId,
        wateringCycle: formState.wateringCycleInput,
        wateringCycleEnabled:
            formState.wateringCycleSupported && !formState.isSubmitting,
        wateringCycleHelperText: formState.wateringCycleSupported
            ? '물주는 간격을 일 단위로 입력해 주세요 (필수)'
            : '물주기 주기 저장 기능을 준비 중이에요',
        wateringCycleErrorText: formState.wateringCycleErrorText,
        onWateringCycleChanged: controller.updateWateringCycle,
        lastWateredDate: formState.currentLastWateredDate,
        lastWateredDateErrorMessage: formState.lastWateredDateErrorMessage,
        isSubmitting: formState.isSubmitting,
        onPlaceSelected: controller.selectPlace,
        onWateringDateTap: () => _selectLastWateredDate(
          context,
          ref,
          formState.currentLastWateredDate,
        ),
        onCancel: () => _cancelCreate(context, ref),
        onSubmit: formState.canSubmit ? () => _submit(context, ref) : null,
      );
    }

    return PlantEditScaffold(
      imageField: CommonFormImageField(
        isCircular: false,
        imageProvider: formState.selectedImage != null
            ? MemoryImage(formState.selectedImage!.bytes)
            : (formState.initialImageUrl?.trim().isNotEmpty ?? false)
            ? NetworkImage(formState.initialImageUrl!)
            : null,
        isPicking: formState.isPickingImage,
        onPick: formState.isSubmitting || formState.isPickingImage
            ? null
            : () => _pickImage(context, ref),
        onReset:
            formState.selectedImage != null &&
                !formState.isSubmitting &&
                !formState.isPickingImage
            ? controller.clearSelectedImage
            : null,
      ),
      name: formState.currentName,
      wateringCycle: formState.wateringCycleInput,
      wateringCycleEnabled:
          formState.wateringCycleSupported && !formState.isSubmitting,
      wateringCycleHelperText: formState.wateringCycleSupported
          ? '물주는 간격을 일 단위로 입력해 주세요 (필수)'
          : '물주기 주기 저장 기능을 준비 중이에요',
      wateringCycleErrorText: formState.wateringCycleErrorText,
      onWateringCycleChanged: controller.updateWateringCycle,
      lastWateredDate: formState.currentLastWateredDate,
      nameErrorMessage: formState.nameErrorMessage,
      lastWateredDateErrorMessage: formState.lastWateredDateErrorMessage,
      canSubmit: formState.canSubmit,
      isSubmitting: formState.isSubmitting,
      onChanged: controller.updateName,
      onWateringDateTap: () => _selectLastWateredDate(
        context,
        ref,
        formState.currentLastWateredDate,
      ),
      onSubmit: () => _submit(context, ref),
    );
  }

  Future<void> _selectLastWateredDate(
    BuildContext context,
    WidgetRef ref,
    String? currentDate,
  ) async {
    final session = ref.read(userDataSessionProvider);
    final today = DateUtils.dateOnly(DateTime.now());
    final firstDate = DateTime(1900);
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: _clampWateringDatePickerInitialDate(
        currentDate: currentDate,
        firstDate: firstDate,
        lastDate: today,
      ),
      firstDate: firstDate,
      lastDate: today,
    );

    if (selectedDate == null ||
        !context.mounted ||
        !identical(session, ref.read(userDataSessionProvider))) {
      return;
    }

    ref
        .read(plantFormControllerProvider(_args).notifier)
        .updateLastWateredDate(selectedDate);
  }

  void _cancelCreate(BuildContext context, WidgetRef ref) {
    if (ref.read(plantFormControllerProvider(_args)).isSubmitting) return;
    if (context.canPop()) {
      context.pop();
      return;
    }

    context.go(AppRoutePaths.home);
  }

  Future<void> _pickImage(BuildContext context, WidgetRef ref) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final message = await ref
        .read(plantFormControllerProvider(_args).notifier)
        .selectImage();
    if (context.mounted && message != null) {
      showCommonSnackBar(context, message);
    }
  }

  Future<void> _submit(BuildContext context, WidgetRef ref) async {
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    final submission = SubmissionRoute(ref);
    final provider = plantFormControllerProvider(_args);
    final controller = ref.read(provider.notifier);
    final result = await controller.submit(closeOnSuccess: true);

    final canPresent = await submission.canPresent(
      onReopen: result?.plantId == null ? null : controller.retryLoad,
    );
    if (!canPresent || !context.mounted) {
      return;
    }

    switch (result?.destination) {
      case PlantFormSubmitDestination.home:
        context.go(AppRoutePaths.home);
      case PlantFormSubmitDestination.plantDetail:
        final plantId = result?.plantId;

        if (plantId != null) {
          context.go(
            AppRoutePaths.plantDetailLocation(
              plantId,
              placeId: result?.placeId,
            ),
          );
        }
      case null:
        final errorMessage = ref.read(provider).submitState.errorMessage;

        if (errorMessage != null) {
          showCommonSnackBar(context, errorMessage);
        }
    }
  }
}

DateTime _clampWateringDatePickerInitialDate({
  required String? currentDate,
  required DateTime firstDate,
  required DateTime lastDate,
}) {
  final parsedDate = DateTime.tryParse(currentDate ?? '');

  if (parsedDate == null) {
    return lastDate;
  }

  final date = DateUtils.dateOnly(parsedDate);

  if (date.isBefore(firstDate)) {
    return firstDate;
  }

  if (date.isAfter(lastDate)) {
    return lastDate;
  }

  return date;
}
