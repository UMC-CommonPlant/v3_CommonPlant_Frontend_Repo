import 'dart:async';

import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/app/router/submission_route.dart';
import 'package:commonplant_frontend/core/assets/app_icon_assets.dart';
import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/core/theme/app_colors.dart';
import 'package:commonplant_frontend/core/theme/app_sizes.dart';
import 'package:commonplant_frontend/core/theme/app_spacing.dart';
import 'package:commonplant_frontend/core/theme/app_text_styles.dart';
import 'package:commonplant_frontend/features/place/presentation/models/place_detail_role.dart';
import 'package:commonplant_frontend/features/place/presentation/models/place_detail_view_data.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_detail_view_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_exit_controller.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_plant_options_controller.dart';
import 'package:commonplant_frontend/features/place/presentation/widgets/place_detail_fab.dart';
import 'package:commonplant_frontend/features/place/presentation/widgets/place_detail_header.dart';
import 'package:commonplant_frontend/features/place/presentation/widgets/place_exit_dialog.dart';
import 'package:commonplant_frontend/features/place/presentation/widgets/place_plant_list.dart';
import 'package:commonplant_frontend/shared/widgets/common_button.dart';
import 'package:commonplant_frontend/shared/widgets/common_scaffold.dart';
import 'package:commonplant_frontend/shared/widgets/common_snack_bar.dart';
import 'package:commonplant_frontend/shared/widgets/common_submission_guard.dart';
import 'package:commonplant_frontend/shared/widgets/common_svg_icon.dart';
import 'package:commonplant_frontend/shared/widgets/visible_resume_listener.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class PlaceDetailPage extends ConsumerWidget {
  const PlaceDetailPage({super.key, required this.placeId, this.role});

  final String placeId;
  final PlaceDetailRole? role;

  PlaceDetailViewRequest get _request => (placeId: placeId, role: role);

  void _showExitDialog(
    BuildContext context,
    WidgetRef ref, {
    required PlaceRemovalMode mode,
  }) {
    final isExiting = ref.read(placeExitControllerProvider).isSubmitting;
    final session = ref.read(userDataSessionProvider);

    unawaited(
      showPlaceExitDialog(
        context: context,
        isExiting: isExiting,
        mode: mode,
        showLeavePolicy: ref.read(useRemoteApiProvider),
        onConfirm: () {
          if (!ref.isCurrentSession(session)) return;
          unawaited(_handleExitResult(context, ref, mode));
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final request = _request;
    // 재조회 도중 목록이 로딩 화면으로 바뀌어도 이 장소의 정렬과 필터를 유지한다.
    ref.watch(placePlantOptionsProvider(placeId).notifier);
    final detailState = ref.watch(placeDetailViewProvider(request));

    final page = detailState.when(
      data: (detail) {
        if (detail == null) {
          return _buildStatusScaffold(
            context,
            const _PlaceDetailStatusView(
              icon: AppIconAssets.placeEmpty,
              title: '장소 정보를 찾을 수 없어요',
              message: '다시 장소 목록에서 선택해 주세요',
              semanticsLabel: '장소 정보 없음',
            ),
          );
        }

        return _buildScaffold(context, ref, detail);
      },
      error: (error, stackTrace) {
        return _buildStatusScaffold(
          context,
          _PlaceDetailStatusView(
            icon: AppIconAssets.placeEmpty,
            title: '장소 정보를 불러오지 못했어요',
            message: '잠시 후 다시 시도해 주세요',
            semanticsLabel: '장소 정보 오류',
            actionLabel: '다시 시도',
            onAction: () => invalidatePlaceDetailView(ref, request),
          ),
        );
      },
      loading: () {
        return _buildStatusScaffold(
          context,
          const _PlaceDetailStatusView(
            title: '장소 정보를 불러오고 있어요',
            message: '장소와 식물 정보를 준비하고 있어요',
            isLoading: true,
          ),
        );
      },
    );
    return VisibleResumeListener(
      onResume: () => refreshPlaceOnResume(ref, placeId),
      child: CommonSubmissionGuard.blocking(
        isSubmitting: ref.watch(placeExitControllerProvider).isSubmitting,
        progressLabel: '장소 변경 중',
        child: page,
      ),
    );
  }

  Future<void> _handleExitResult(
    BuildContext context,
    WidgetRef ref,
    PlaceRemovalMode mode,
  ) async {
    final submission = SubmissionRoute(ref);
    final controller = ref.read(placeExitControllerProvider.notifier);
    final detailClosed = ModalRoute.of(context)?.completed;
    final didExit = await (mode == PlaceRemovalMode.leave
        ? controller.leave(placeId, detailClosed: detailClosed)
        : controller.exit(placeId, detailClosed: detailClosed));

    if (!await submission.canPresent() || !context.mounted) {
      return;
    }

    if (didExit) {
      context.go(AppRoutePaths.home);
      return;
    }

    final errorMessage = ref.read(placeExitControllerProvider).errorMessage;

    if (errorMessage == null) {
      return;
    }

    showCommonSnackBar(context, errorMessage);
  }

  Widget _buildScaffold(
    BuildContext context,
    WidgetRef ref,
    PlaceDetailViewData detail,
  ) {
    final usesRemoteApi = ref.watch(useRemoteApiProvider);
    final session = ref.watch(userDataSessionProvider);
    void confirmRemoval(PlaceRemovalMode mode) {
      if (ref.isCurrentSession(session)) {
        _showExitDialog(context, ref, mode: mode);
      }
    }

    final isOwner = detail.role == PlaceDetailRole.leader;
    final isExiting = ref.watch(placeExitControllerProvider).isSubmitting;
    final removalMode = usesRemoteApi && isOwner
        ? PlaceRemovalMode.delete
        : PlaceRemovalMode.leave;

    return CommonScaffold(
      title: 'My place',
      navigationTitleStyle: AppTextStyles.size18Medium.copyWith(
        color: AppColors.textStrong,
        fontWeight: FontWeight.w700,
      ),
      bodyPadding: EdgeInsets.zero,
      floatingActionButton: PlaceDetailFab(
        placeId: placeId,
        canEditPlace: isOwner,
        removalLabel: removalMode == PlaceRemovalMode.delete
            ? '장소 삭제하기'
            : '장소 나가기',
        onRemove: !isExiting ? () => confirmRemoval(removalMode) : null,
        onLeave: usesRemoteApi && isOwner && !isExiting
            ? () => confirmRemoval(PlaceRemovalMode.leave)
            : null,
      ),
      child: SizedBox(
        width: double.infinity,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppSizes.mobileWidth),
            child: Column(
              children: [
                PlaceDetailHeader(
                  placeId: placeId,
                  name: detail.name,
                  address: detail.address,
                  friends: detail.friends,
                ),
                PlacePlantList(
                  placeId: placeId,
                  plants: detail.plants,
                  detailRequest: _request,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusScaffold(BuildContext context, Widget child) {
    return CommonScaffold(
      title: 'My place',
      navigationTitleStyle: AppTextStyles.size18Medium.copyWith(
        color: AppColors.textStrong,
        fontWeight: FontWeight.w700,
      ),
      bodyPadding: EdgeInsets.zero,
      child: SizedBox(
        width: double.infinity,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppSizes.mobileWidth),
            child: SizedBox(height: AppSizes.mobileWidth, child: child),
          ),
        ),
      ),
    );
  }
}

class _PlaceDetailStatusView extends StatelessWidget {
  const _PlaceDetailStatusView({
    required this.title,
    required this.message,
    this.icon,
    this.semanticsLabel,
    this.actionLabel,
    this.onAction,
    this.isLoading = false,
  });

  final String title;
  final String message;
  final String? icon;
  final String? semanticsLabel;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isLoading)
              SizedBox.square(
                dimension: AppSizes.iconLarge,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    AppColors.brandStrong,
                  ),
                ),
              )
            else if (icon case final icon?)
              CommonSvgIcon(
                icon,
                width: AppSizes.iconLarge,
                height: AppSizes.iconLarge,
                color: AppColors.iconInactive,
                semanticsLabel: semanticsLabel,
              ),
            const SizedBox(height: AppSpacing.x16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTextStyles.size18Medium.copyWith(
                color: AppColors.textStrong,
              ),
            ),
            const SizedBox(height: AppSpacing.x8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTextStyles.size14Medium.copyWith(
                color: AppColors.textBody,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: AppSpacing.x24),
              SizedBox(
                width: AppSizes.smallButtonWidth,
                child: CommonButton.secondary(
                  label: actionLabel!,
                  size: CommonButtonSize.medium,
                  onPressed: onAction,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
