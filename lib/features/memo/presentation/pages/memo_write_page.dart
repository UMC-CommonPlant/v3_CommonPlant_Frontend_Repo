import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/core/assets/app_image_assets.dart';
import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/theme/app_colors.dart';
import 'package:commonplant_frontend/core/theme/app_radius.dart';
import 'package:commonplant_frontend/core/theme/app_sizes.dart';
import 'package:commonplant_frontend/core/theme/app_spacing.dart';
import 'package:commonplant_frontend/core/theme/app_text_styles.dart';
import 'package:commonplant_frontend/features/memo/presentation/providers/memo_list_provider.dart';
import 'package:commonplant_frontend/features/memo/presentation/providers/memo_write_controller.dart';
import 'package:commonplant_frontend/features/memo/presentation/providers/memo_write_state.dart';
import 'package:commonplant_frontend/features/memo/presentation/widgets/memo_content_field.dart';
import 'package:commonplant_frontend/shared/widgets/common_button.dart';
import 'package:commonplant_frontend/shared/widgets/common_photo_add_button.dart';
import 'package:commonplant_frontend/shared/widgets/common_scaffold.dart';
import 'package:commonplant_frontend/shared/widgets/common_snack_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class MemoWritePage extends ConsumerWidget {
  const MemoWritePage({super.key, required this.plantId, this.memoId});

  final String plantId;
  final String? memoId;
  MemoTarget get _target => (plantId: plantId, memoId: memoId);

  Future<void> _submit(BuildContext context, WidgetRef ref) async {
    final provider = memoWriteControllerProvider(_target);
    final didSubmit = await ref.read(provider.notifier).submit();
    if (!context.mounted) return;

    if (didSubmit) {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(AppRoutePaths.memoListLocation(plantId));
      }
      return;
    }

    final errorMessage = ref.read(provider).errorMessage;
    if (errorMessage != null) {
      showCommonSnackBar(context, errorMessage);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = memoWriteControllerProvider(_target);
    final state = ref.watch(provider);
    final controller = ref.read(provider.notifier);

    final title = memoId == null ? '메모 작성' : '메모 수정';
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
            TextButton(onPressed: controller.retry, child: const Text('다시 시도')),
          ],
        ),
      );
    }
    final remote = ref.watch(useRemoteApiProvider);
    return PopScope(
      canPop: !state.isSubmitting,
      child: Scaffold(
        backgroundColor: AppColors.white,
        body: SafeArea(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
            child: Column(
              children: [
                CommonNavigationBar(
                  title: title,
                  showBackButton: !state.isSubmitting,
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
                        if (!remote) ...[
                          const Text('연습용 메모는 앱을 종료하면 사라져요.'),
                          _MemoPhotoSection(
                            state: state,
                            onAddPhoto: controller.selectPhoto,
                            onRemovePhoto: controller.removePhoto,
                          ),
                          const SizedBox(height: AppSpacing.x32),
                        ] else if (state.hasPhoto) ...[
                          if (state.imageUrl case final url?)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: _MemoSelectedPhoto(
                                image: NetworkImage(url),
                              ),
                            ),
                          Text(
                            state.missingImageKey
                                ? '기존 사진 정보를 확인할 수 없어 수정할 수 없어요. 메모를 다시 열어 주세요.'
                                : '기존 사진은 그대로 유지돼요.',
                          ),
                          const SizedBox(height: AppSpacing.x16),
                        ],
                        if (state.content.trim().length >
                            memoWriteMaxContentLength)
                          const Text('이모지를 포함한 메모 내용이 너무 길어요.'),
                        MemoContentField(
                          content: state.content,
                          enabled: !state.isSubmitting,
                          maxLength: memoWriteMaxContentLength,
                          onChanged: controller.updateContent,
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.x20,
                    0,
                    AppSpacing.x20,
                    AppSpacing.x16,
                  ),
                  child: CommonButton(
                    label: '완료',
                    isLoading: state.isSubmitting,
                    onPressed: state.canSubmit
                        ? () => _submit(context, ref)
                        : null,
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
    required this.onAddPhoto,
    required this.onRemovePhoto,
  });

  final MemoWriteState state;
  final VoidCallback onAddPhoto;
  final VoidCallback onRemovePhoto;

  @override
  Widget build(BuildContext context) {
    final hasPhoto = state.hasPhoto;
    return SizedBox(
      height: AppSizes.photoAddButtonSize + AppSpacing.x4,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.x4),
            child: CommonPhotoAddButton(
              currentCount: hasPhoto ? 1 : 0,
              maxCount: memoWriteMaxPhotoCount,
              backgroundColor: hasPhoto ? AppColors.surfaceDisabled : null,
              onTap: hasPhoto || state.isSubmitting ? null : onAddPhoto,
            ),
          ),
          if (hasPhoto) ...[
            const SizedBox(width: AppSpacing.x16),
            _MemoSelectedPhoto(
              onRemove: state.isSubmitting ? null : onRemovePhoto,
              image: AssetImage(
                state.imageAsset ?? AppImageAssets.placeDetailMonstera,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MemoSelectedPhoto extends StatelessWidget {
  const _MemoSelectedPhoto({this.onRemove, required this.image});
  final ImageProvider<Object> image;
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
              child: Image(
                image: image,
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
