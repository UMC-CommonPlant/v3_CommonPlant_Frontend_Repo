import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/core/theme/app_colors.dart';
import 'package:commonplant_frontend/core/theme/app_sizes.dart';
import 'package:commonplant_frontend/core/theme/app_spacing.dart';
import 'package:commonplant_frontend/core/theme/app_text_styles.dart';
import 'package:commonplant_frontend/features/memo/presentation/providers/memo_delete_controller.dart';
import 'package:commonplant_frontend/features/memo/presentation/providers/memo_growth_provider.dart';
import 'package:commonplant_frontend/features/memo/presentation/providers/memo_list_provider.dart';
import 'package:commonplant_frontend/features/memo/presentation/widgets/memo_delete_dialog.dart';
import 'package:commonplant_frontend/features/memo/presentation/widgets/memo_empty_view.dart';
import 'package:commonplant_frontend/features/memo/presentation/widgets/memo_list_content.dart';
import 'package:commonplant_frontend/features/memo/presentation/widgets/memo_view_selector.dart';
import 'package:commonplant_frontend/shared/widgets/common_dialog.dart';
import 'package:commonplant_frontend/shared/widgets/common_edit_delete_popup.dart';
import 'package:commonplant_frontend/shared/widgets/common_scaffold.dart';
import 'package:commonplant_frontend/shared/widgets/common_snack_bar.dart';
import 'package:commonplant_frontend/shared/widgets/common_submission_guard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class MemoListPage extends ConsumerWidget {
  const MemoListPage({super.key, required this.plantId});

  final String plantId;

  static const double _writeActionWidth = AppSpacing.x20 * 4;
  static const double _actionPopupTopAdjustment = 50;

  void _openWritePage(BuildContext context, {String? memoId}) {
    context.push(AppRoutePaths.memoWriteLocation(plantId, memoId: memoId));
  }

  void _showActionPopup({
    required BuildContext context,
    required WidgetRef ref,
    required MemoItem memo,
    required BuildContext anchorContext,
    required UserDataSession session,
  }) {
    bool isCurrentSession() =>
        context.mounted &&
        identical(ref.read(userDataSessionProvider), session);

    if (!isCurrentSession() || !anchorContext.mounted) return;
    final anchorRenderObject = anchorContext.findRenderObject();
    final overlayRenderObject = Overlay.maybeOf(
      context,
    )?.context.findRenderObject();

    if (anchorRenderObject is! RenderBox || overlayRenderObject is! RenderBox) {
      return;
    }

    final anchorOffset = anchorRenderObject.localToGlobal(
      Offset.zero,
      ancestor: overlayRenderObject,
    );
    final anchorSize = anchorRenderObject.size;

    showDialog<void>(
      context: context,
      barrierColor: commonDialogBarrierColor,
      builder: (dialogContext) {
        void closePopup() => Navigator.of(dialogContext).pop();

        return LayoutBuilder(
          builder: (layoutContext, constraints) {
            final popupLeft =
                (anchorOffset.dx +
                        anchorSize.width -
                        AppSizes.editDeletePopupWidth)
                    .clamp(
                      AppSpacing.x8,
                      constraints.maxWidth -
                          AppSizes.editDeletePopupWidth -
                          AppSpacing.x8,
                    )
                    .toDouble();
            final popupTop =
                (anchorOffset.dy +
                        anchorSize.height +
                        AppSpacing.x4 -
                        _actionPopupTopAdjustment)
                    .clamp(
                      AppSpacing.x8,
                      constraints.maxHeight -
                          AppSizes.editDeletePopupHeight -
                          AppSpacing.x8,
                    )
                    .toDouble();

            return Stack(
              children: [
                Positioned(
                  top: popupTop,
                  left: popupLeft,
                  child: CommonEditDeletePopup(
                    onEdit: () {
                      closePopup();
                      if (!isCurrentSession()) return;
                      _openWritePage(context, memoId: memo.id);
                    },
                    onDelete: () {
                      closePopup();
                      if (!isCurrentSession()) return;
                      _showDeleteDialog(
                        context: context,
                        ref: ref,
                        memo: memo,
                        session: session,
                      );
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showDeleteDialog({
    required BuildContext context,
    required WidgetRef ref,
    required MemoItem memo,
    required UserDataSession session,
  }) {
    final navigator = Navigator.of(context);

    showCommonDialog<void>(
      context: context,
      child: MemoDeleteDialog(
        onCancel: navigator.pop,
        onDelete: () {
          navigator.pop();
          if (!context.mounted ||
              !identical(ref.read(userDataSessionProvider), session)) {
            return;
          }
          ref
              .read(memoDeleteControllerProvider(plantId).notifier)
              .remove(memo.id);
        },
      ),
    );
  }

  Widget _buildWriteAction(BuildContext context) {
    return SizedBox(
      width: _writeActionWidth,
      child: TextButton(
        onPressed: () => _openWritePage(context),
        style: TextButton.styleFrom(
          foregroundColor: AppColors.brandStrong,
          padding: EdgeInsets.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          textStyle: AppTextStyles.size14Medium,
        ),
        child: const FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('작성하기', maxLines: 1),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(userDataSessionProvider);
    final view = ref.watch(memoViewProvider(plantId));
    final growth = view == MemoView.growth;
    final feed = ref.watch(visibleMemosProvider(plantId));
    final deleting = ref
        .watch(memoDeleteControllerProvider(plantId))
        .isSubmitting;
    ref.listen(memoDeleteControllerProvider(plantId), (_, next) {
      if (next.errorMessage case final message?) {
        showCommonSnackBar(context, message);
      }
    });

    final title = growth ? '성장 기록' : 'Memo';
    final page = CommonScaffold(
      key: ValueKey((plantId, session)),
      // 보기 전환 시 메뉴는 유지하고 본문만 처음으로 돌린다.
      bodyKey: ValueKey(view),
      title: title,
      navigationTitle: MemoViewSelector(
        title: title,
        view: view,
        sideWidth: _writeActionWidth,
        onSelected: ref.read(memoViewProvider(plantId).notifier).select,
      ),
      bodyPadding: const EdgeInsets.only(
        bottom: AppSizes.fabSize + AppSpacing.x16,
      ),
      trailingWidth: _writeActionWidth,
      trailing: _buildWriteAction(context),
      floatingActionButton: FloatingActionButton(
        tooltip: '메모 작성',
        onPressed: () => _openWritePage(context),
        elevation: 0,
        backgroundColor: AppColors.brandStrong,
        foregroundColor: AppColors.white,
        shape: const CircleBorder(),
        child: const Icon(Icons.add, size: AppSizes.iconLarge),
      ),
      child: feed.when(
        loading: () => const Center(
          child: CircularProgressIndicator(semanticsLabel: '메모 목록 불러오는 중'),
        ),
        error: (_, _) => Center(
          child: Column(
            children: [
              const Text('메모를 불러오지 못했어요.'),
              TextButton(
                onPressed: () => ref.invalidate(memoFeedProvider(plantId)),
                child: const Text('다시 시도'),
              ),
            ],
          ),
        ),
        data: (memos) => memos.isEmpty
            ? MemoEmptyView(growth: growth)
            : MemoListContent(
                memos: memos,
                growth: growth,
                onOpenMenu: (memo, anchorContext) {
                  if (deleting || !memo.mine) return;
                  _showActionPopup(
                    context: context,
                    ref: ref,
                    memo: memo,
                    anchorContext: anchorContext,
                    session: session,
                  );
                },
              ),
      ),
    );
    return CommonSubmissionGuard.blocking(
      isSubmitting: deleting,
      progressLabel: '메모 삭제 중',
      child: page,
    );
  }
}
