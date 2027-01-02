import 'dart:async';

import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/app/router/submission_route.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/core/theme/app_colors.dart';
import 'package:commonplant_frontend/core/theme/app_spacing.dart';
import 'package:commonplant_frontend/core/theme/app_text_styles.dart';
import 'package:commonplant_frontend/features/plant/presentation/models/plant_detail_view_data.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_delete_controller.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_detail_view_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/widgets/plant_care_summary.dart';
import 'package:commonplant_frontend/features/plant/presentation/widgets/plant_delete_dialog.dart';
import 'package:commonplant_frontend/features/plant/presentation/widgets/plant_detail_content_width.dart';
import 'package:commonplant_frontend/features/plant/presentation/widgets/plant_detail_menu_button.dart';
import 'package:commonplant_frontend/features/plant/presentation/widgets/plant_hero.dart';
import 'package:commonplant_frontend/features/plant/presentation/widgets/plant_info_section.dart';
import 'package:commonplant_frontend/features/plant/presentation/widgets/plant_memo_preview_section.dart';
import 'package:commonplant_frontend/features/plant/presentation/widgets/plant_photo_link.dart';
import 'package:commonplant_frontend/features/plant/presentation/widgets/plant_state_view.dart';
import 'package:commonplant_frontend/shared/widgets/common_button.dart';
import 'package:commonplant_frontend/shared/widgets/common_scaffold.dart';
import 'package:commonplant_frontend/shared/widgets/common_snack_bar.dart';
import 'package:commonplant_frontend/shared/widgets/common_submission_guard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class PlantDetailPage extends ConsumerWidget {
  const PlantDetailPage({
    super.key,
    required this.plantId,
    this.placeId,
    this.photoLink,
  });

  final PlantPhotoLink? photoLink;

  final String plantId;
  final String? placeId;

  void _showDeleteDialog(
    BuildContext context,
    WidgetRef ref,
    String? placeCode,
    UserDataSession session,
  ) {
    final navigator = Navigator.of(context);
    final isDeleting = ref.read(plantDeleteControllerProvider).isSubmitting;

    unawaited(
      showPlantDeleteDialog(
        context: context,
        isDeleting: isDeleting,
        onConfirm: () {
          navigator.pop();
          if (!context.mounted ||
              !identical(ref.read(userDataSessionProvider), session)) {
            return;
          }
          unawaited(_handleDeleteResult(context, ref, placeCode));
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final request = (plantId: plantId, placeCode: placeId);
    final detailState = ref.watch(plantDetailViewProvider(request));
    final session = ref.watch(userDataSessionProvider);
    final candidate = photoLink?.ready;
    final link =
        candidate != null &&
            candidate.plantId == plantId &&
            candidate.placeId == placeId &&
            identical(candidate.session, session) &&
            !MediaQuery.disableAnimationsOf(context)
        ? candidate
        : null;
    void retry() => ref.read(retryPlantDetailProvider)(request);

    final page = detailState.when(
      data: (detail) {
        if (detail == null) {
          return const PlantStateScaffold(
            title: 'My plant',
            statusTitle: '식물 정보를 찾을 수 없어요',
            message: '다시 식물 목록에서 선택해 주세요',
          );
        }

        return _buildScaffold(context, ref, detail, retry, link);
      },
      error: (error, stackTrace) => PlantStateScaffold(
        title: 'My plant',
        statusTitle: '식물 정보를 불러오지 못했어요',
        message: '잠시 후 다시 시도해 주세요',
        actionLabel: '다시 시도',
        onAction: retry,
      ),
      loading: () => PlantStateScaffold(
        preview: link == null ? null : PlantPhotoPreview(link: link),
        title: 'My plant',
        statusTitle: '식물 정보를 불러오고 있어요',
        message: '식물 상세 정보를 준비하고 있어요',
        isLoading: true,
      ),
    );
    return CommonSubmissionGuard.blocking(
      isSubmitting: ref.watch(plantDeleteControllerProvider).isSubmitting,
      progressLabel: '식물 삭제 중',
      child: page,
    );
  }

  Future<void> _handleDeleteResult(
    BuildContext context,
    WidgetRef ref,
    String? placeCode,
  ) async {
    final submission = SubmissionRoute(ref);
    final didDelete = await ref
        .read(plantDeleteControllerProvider.notifier)
        .delete(
          plantId: plantId,
          placeCode: placeCode,
          detailClosed: ModalRoute.of(context)?.completed,
        );

    // 같은 식물 알림이어도 그 아래에 다른 화면의 초안이 있을 수 있다.
    if (!await submission.canPresent() || !context.mounted) {
      return;
    }

    if (didDelete) {
      _closeDeletedPlant(GoRouter.of(context));
      return;
    }

    final errorMessage = ref.read(plantDeleteControllerProvider).errorMessage;

    if (errorMessage == null) {
      return;
    }

    showCommonSnackBar(context, errorMessage);
  }

  void _closeDeletedPlant(GoRouter router) {
    final pages = router.routerDelegate.currentConfiguration.matches
        .whereType<RouteMatch>()
        .toList();
    final memo = AppRoutePaths.memoWriteLocation(plantId);
    final hasOtherMemo = pages.any(
      (page) =>
          page.route.name == AppRouteNames.memoWrite &&
          page.matchedLocation != memo,
    );
    if (!hasOtherMemo) {
      router.go(AppRoutePaths.home);
      return;
    }

    // 알림이 반복되어도 삭제된 식물의 연속된 화면만 닫고 다른 식물의 초안은 남긴다.
    final deleted = {
      AppRoutePaths.plantDetailLocation(plantId),
      AppRoutePaths.plantEditLocation(plantId),
      AppRoutePaths.memoListLocation(plantId),
      memo,
    };
    for (final page in pages.reversed) {
      if (!deleted.contains(page.matchedLocation) || !router.canPop()) break;
      router.pop();
    }
  }

  Widget _buildScaffold(
    BuildContext context,
    WidgetRef ref,
    PlantDetailViewData detail,
    VoidCallback onRetry,
    PlantPhotoLink? link,
  ) {
    final session = ref.watch(userDataSessionProvider);
    bool isCurrentSession() =>
        context.mounted &&
        identical(ref.read(userDataSessionProvider), session);

    return CommonScaffold(
      title: 'My plant',
      navigationTitleStyle: AppTextStyles.size18Medium.copyWith(
        color: AppColors.textStrong,
        fontWeight: FontWeight.w700,
      ),
      trailing: PlantDetailMenuButton(
        onEdit: () {
          if (!isCurrentSession()) return;
          context.push(
            AppRoutePaths.plantEditLocation(plantId, placeId: detail.placeCode),
          );
        },
        onDelete: () {
          if (!isCurrentSession()) return;
          _showDeleteDialog(context, ref, detail.placeCode, session);
        },
      ),
      bodyPadding: EdgeInsets.zero,
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (detail.hasLookupFailure)
              PlantDetailContentWidth(
                child: _LookupRetry(detail: detail, onRetry: onRetry),
              ),
            PlantDetailContentWidth(
              child: PlantHero(
                photoLink: link,
                placeName: detail.placeName,
                name: detail.name,
                species: detail.species,
                imageUrl: detail.imageUrl,
                imageAsset: detail.imageAsset,
              ),
            ),
            PlantCareSummary(
              name: detail.name,
              daysTogether: detail.daysTogether,
              dDayLabel: detail.dDayLabel,
              startDate: detail.startDate,
              lastWateredDate: detail.lastWateredDate,
            ),
            PlantMemoPreviewSection(
              plantId: plantId,
              representativeMemo: detail.representativeMemo,
              supportsActions: detail.supportsMemoActions,
            ),
            PlantInfoSection(
              wateringCycleLabel: detail.wateringCycleLabel,
              plantInfo: detail.plantInfo,
            ),
            const SizedBox(height: 82),
          ],
        ),
      ),
    );
  }
}

class _LookupRetry extends StatelessWidget {
  const _LookupRetry({required this.detail, required this.onRetry});

  final PlantDetailViewData detail;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final message = switch ((
      detail.nameLookupFailed,
      detail.placeLookupFailed,
    )) {
      (true, true) => '식물 이름과 장소 정보를 불러오지 못했어요',
      (true, false) => '식물 이름을 불러오지 못했어요',
      _ => '장소 정보를 불러오지 못했어요',
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTextStyles.size14Medium.copyWith(
              color: AppColors.textBody,
            ),
          ),
          CommonButton.text(
            label: '다시 시도',
            onPressed: onRetry,
            size: CommonButtonSize.medium,
            foregroundColor: AppColors.brandStrong,
          ),
        ],
      ),
    );
  }
}
