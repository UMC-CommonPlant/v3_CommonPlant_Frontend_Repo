import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/app/router/submission_route.dart';
import 'package:commonplant_frontend/core/assets/app_image_assets.dart';
import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/config/image_upload_limits.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/core/theme/app_colors.dart';
import 'package:commonplant_frontend/core/theme/app_radius.dart';
import 'package:commonplant_frontend/core/theme/app_sizes.dart';
import 'package:commonplant_frontend/core/theme/app_spacing.dart';
import 'package:commonplant_frontend/core/theme/app_text_styles.dart';
import 'package:commonplant_frontend/features/memo/presentation/providers/memo_list_provider.dart';
import 'package:commonplant_frontend/features/memo/presentation/providers/memo_write_controller.dart';
import 'package:commonplant_frontend/features/memo/presentation/providers/memo_write_state.dart';
import 'package:commonplant_frontend/features/memo/presentation/widgets/memo_content_field.dart';
import 'package:commonplant_frontend/features/memo/presentation/widgets/memo_photo_change_notice.dart';
import 'package:commonplant_frontend/shared/forms/session_callbacks.dart';
import 'package:commonplant_frontend/shared/widgets/common_button.dart';
import 'package:commonplant_frontend/shared/widgets/common_dialog.dart';
import 'package:commonplant_frontend/shared/widgets/common_form_bottom_bar.dart';
import 'package:commonplant_frontend/shared/widgets/common_photo_add_button.dart';
import 'package:commonplant_frontend/shared/widgets/common_scaffold.dart';
import 'package:commonplant_frontend/shared/widgets/common_snack_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class MemoWritePage extends ConsumerStatefulWidget {
  const MemoWritePage({super.key, required this.plantId, this.memoId});

  final String plantId;
  final String? memoId;

  @override
  ConsumerState<MemoWritePage> createState() => _MemoWritePageState();
}

class _MemoWritePageState extends ConsumerState<MemoWritePage> {
  MemoTarget get _target => (plantId: widget.plantId, memoId: widget.memoId);

  @override
  void initState() {
    super.initState();
    // 제출한 페이지가 교체되어도 저장 이후 새로 열린 폼은 이전 완료와 분리한다.
    final provider = memoWriteControllerProvider(_target);
    final initial = ref.read(provider);
    if (initial.submitStatus != MemoWriteSubmitStatus.success) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && identical(initial, ref.read(provider))) {
        ref.read(provider.notifier).reopenAfterSave();
      }
    });
  }

  Future<void> _submit() async {
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    final provider = memoWriteControllerProvider(_target);
    final submission = SubmissionRoute(ref);
    final didSubmit = await ref.read(provider.notifier).submit();
    if (!didSubmit) return;
    final returned = await submission.canPresent();
    // 새 초안이 기존 성공 상태를 대체해도 저장을 마친 원래 폼은 닫는다.
    if (returned &&
        mounted &&
        ref.read(provider).submitStatus != MemoWriteSubmitStatus.success) {
      _leave(context);
    }
  }

  void _leave(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutePaths.memoListLocation(widget.plantId));
    }
  }

  Future<void> _requestExit() async {
    if (ModalRoute.isCurrentOf(context) == false) return;
    final state = ref.read(memoWriteControllerProvider(_target));
    if (state.isSubmitting || state.isPicking) return;
    if (!state.hasUnsavedChanges) {
      _leave(context);
      return;
    }
    final session = ref.read(userDataSessionProvider);
    FocusScope.of(context).unfocus();
    final discard = await showCommonDialog<bool>(
      context: context,
      child: Builder(
        builder: (dialogContext) => CommonDialogCard(
          title: '작성을 그만둘까요?',
          message: '저장하지 않은 글과 사진 변경 사항이 사라져요.',
          actions: [
            CommonDialogActionButton(
              label: '나가기',
              onPressed: () => Navigator.of(dialogContext).pop(true),
            ),
            CommonDialogActionButton.confirm(
              label: '계속 작성',
              onPressed: () => Navigator.of(dialogContext).pop(false),
            ),
          ],
        ),
      ),
    );
    if (discard == true &&
        mounted &&
        identical(session, ref.read(userDataSessionProvider)) &&
        ModalRoute.isCurrentOf(context) == true) {
      // 아래에 같은 대상의 완료된 폼이 남아 있어도 폐기한 글과 첨부를 지운다.
      ref.invalidate(memoWriteControllerProvider(_target));
      _leave(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = memoWriteControllerProvider(_target);
    final callbacks = SessionCallbacks(ref);
    final state = ref.watch(provider);
    final controller = ref.read(provider.notifier);

    // 제출한 화면이 교체되어도 같은 초안을 보여 주는 현재 폼에서 결과를 처리한다.
    final errorMessage = state.errorMessage;
    if ((state.submitStatus == MemoWriteSubmitStatus.success ||
            errorMessage != null) &&
        ModalRoute.isCurrentOf(context) == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted &&
            ModalRoute.isCurrentOf(context) == true &&
            identical(state, ref.read(provider))) {
          if (errorMessage == null) {
            _leave(context);
          } else {
            controller.acknowledgeSubmitError();
            showCommonSnackBar(context, errorMessage);
          }
        }
      });
    }

    final title = widget.memoId == null ? '메모 작성' : '메모 수정';
    if (state.isLoading) {
      return CommonScaffold(
        title: title,
        child: const Center(child: CircularProgressIndicator()),
      );
    }
    if (state.loadFailed) {
      return CommonScaffold(
        title: title,
        child: Column(
          children: [
            const Text('수정할 메모를 불러올 수 없어요. 본인이 작성한 메모인지 확인해 주세요.'),
            TextButton(
              onPressed: callbacks.action(controller.retry),
              child: const Text('다시 시도'),
            ),
          ],
        ),
      );
    }
    final remote = ref.watch(useRemoteApiProvider);
    return PopScope(
      canPop:
          !state.isSubmitting && !state.isPicking && !state.hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && callbacks.isCurrent) _requestExit();
      },
      child: Scaffold(
        backgroundColor: AppColors.white,
        bottomNavigationBar: CommonFormBottomBar(
          child: CommonButton(
            label: '완료',
            isLoading: state.isSubmitting,
            onPressed: state.canSubmit ? callbacks.action(_submit) : null,
          ),
        ),
        body: SafeArea(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
            child: Column(
              children: [
                CommonNavigationBar(
                  title: title,
                  showBackButton: !state.isSubmitting,
                  onBackPressed: callbacks.action(_requestExit),
                  titleStyle: AppTextStyles.size18Medium.copyWith(
                    color: AppColors.textStrong,
                    fontWeight: FontWeight.w700,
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
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!remote) const Text('연습용 메모는 앱을 종료하면 사라져요.'),
                        _MemoPhotoSection(
                          key: ValueKey((_target, callbacks.session)),
                          state: state,
                          remote: remote,
                          onAddPhoto: callbacks.action(() async {
                            final error = await controller.selectPhoto();
                            if (error != null &&
                                context.mounted &&
                                callbacks.isCurrent) {
                              showCommonSnackBar(context, error);
                            }
                          }),
                          onRemovePhoto: callbacks.action(
                            controller.removePhoto,
                          ),
                          onRestorePhoto: callbacks.action(
                            controller.restorePhoto,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.x32),
                        if (state.content.trim().length >
                            memoWriteMaxContentLength)
                          const Text('이모지를 포함한 메모 내용이 너무 길어요.'),
                        MemoContentField(
                          content: state.content,
                          enabled: !state.isSubmitting,
                          maxLength: memoWriteMaxContentLength,
                          onChanged: callbacks.change(controller.updateContent),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MemoPhotoSection extends StatelessWidget {
  const _MemoPhotoSection({
    required this.state,
    required this.remote,
    required this.onAddPhoto,
    required this.onRemovePhoto,
    required this.onRestorePhoto,
    super.key,
  });

  final MemoWriteState state;
  final bool remote;
  final VoidCallback onAddPhoto;
  final VoidCallback onRemovePhoto;
  final VoidCallback onRestorePhoto;

  String get _photoMessage {
    if (state.missingImageKey) {
      return '기존 사진을 유지할 수 없어요. 다시 열거나 사진을 교체·삭제해 주세요.';
    }
    if (state.keepsOriginal) return '기존 사진은 그대로 유지돼요.';
    return state.hasPhoto ? '완료를 누르면 기존 사진이 교체돼요.' : '완료를 누르면 기존 사진이 삭제돼요.';
  }

  ImageProvider<Object>? get _preview {
    if (!remote) {
      return AssetImage(state.imageAsset ?? AppImageAssets.placeDetailMonstera);
    }
    if (state.selectedImage case final image?) return MemoryImage(image.bytes);
    if (state.imageUrl case final url?) return NetworkImage(url);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final enabled = state.canEdit;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.x16,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (!remote || !state.hasPhoto)
              Padding(
                // 미리보기 위 삭제 버튼의 여백을 유지한다.
                padding: EdgeInsets.only(
                  top: remote && state.hasOriginalPhoto ? AppSpacing.x4 : 0,
                ),
                child: CommonPhotoAddButton(
                  currentCount: state.hasPhoto ? 1 : 0,
                  maxCount: memoWriteMaxPhotoCount,
                  backgroundColor: state.hasPhoto
                      ? AppColors.surfaceDisabled
                      : null,
                  onTap: enabled && !state.hasPhoto ? onAddPhoto : null,
                ),
              ),
            if (state.hasPhoto)
              _MemoSelectedPhoto(
                onRemove: enabled ? onRemovePhoto : null,
                image: _preview,
              ),
            if (remote && state.hasPhoto)
              TextButton(
                onPressed: enabled ? onAddPhoto : null,
                child: const Text('사진 교체'),
              ),
            if (state.isPicking)
              const CircularProgressIndicator(semanticsLabel: '사진 불러오는 중'),
          ],
        ),
        if (remote) ...[
          const SizedBox(height: AppSpacing.x8),
          Text(
            '사진은 최대 ${imageMaxSizeMb}MB까지 업로드할 수 있어요.',
            style: AppTextStyles.size12Medium.copyWith(
              color: AppColors.textHint,
            ),
          ),
          if (state.hasOriginalPhoto)
            MemoPhotoChangeNotice(
              message: _photoMessage,
              showRestore: state.canRestorePhoto,
              onRestore: enabled ? onRestorePhoto : null,
            ),
        ],
      ],
    );
  }
}

class _MemoSelectedPhoto extends StatelessWidget {
  const _MemoSelectedPhoto({this.onRemove, required this.image});
  final ImageProvider<Object>? image;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: AppSizes.photoAddButtonSize + AppSpacing.x10,
      height: AppSizes.photoAddButtonSize + AppSpacing.x4,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            top: AppSpacing.x4,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.small),
              child: image == null
                  ? const SizedBox.square(
                      dimension: AppSizes.photoAddButtonSize,
                      child: Icon(
                        Icons.broken_image,
                        semanticLabel: '기존 사진을 불러오지 못했어요',
                      ),
                    )
                  : Image(
                      image: image!,
                      errorBuilder: (_, _, _) => const Icon(Icons.broken_image),
                      width: AppSizes.photoAddButtonSize,
                      height: AppSizes.photoAddButtonSize,
                      fit: BoxFit.cover,
                      semanticLabel: '첨부된 메모 사진',
                    ),
            ),
          ),
          if (onRemove != null)
            Positioned(
              right: 0,
              top: 0,
              child: SizedBox.square(
                dimension: AppSizes.iconMedium,
                child: IconButton(
                  tooltip: '첨부 사진 삭제',
                  onPressed: onRemove,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: AppSizes.iconMedium,
                    height: AppSizes.iconMedium,
                  ),
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.textBody,
                    foregroundColor: AppColors.white,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.close, size: AppSizes.iconSmall),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
