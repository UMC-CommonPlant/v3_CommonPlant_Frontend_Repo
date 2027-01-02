import 'dart:async';

import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/core/theme/app_colors.dart';
import 'package:commonplant_frontend/core/theme/app_motion.dart';
import 'package:commonplant_frontend/core/theme/app_sizes.dart';
import 'package:commonplant_frontend/core/theme/app_spacing.dart';
import 'package:commonplant_frontend/core/theme/app_text_styles.dart';
import 'package:commonplant_frontend/features/place/presentation/models/place_invitation.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_invitation_controller.dart';
import 'package:commonplant_frontend/features/place/presentation/widgets/place_invitation_list_item.dart';
import 'package:commonplant_frontend/shared/widgets/common_button.dart';
import 'package:commonplant_frontend/shared/widgets/common_scaffold.dart';
import 'package:commonplant_frontend/shared/widgets/common_submission_guard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const double _invitationItemGap = 24;

class PlaceInvitationsPage extends ConsumerWidget {
  const PlaceInvitationsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final invitations = ref.watch(placeInvitationsProvider);
    final state = ref.watch(placeInvitationControllerProvider);
    final usesRemoteApi = ref.watch(useRemoteApiProvider);

    final page = CommonScaffold(
      title: '장소 친구 요청',
      navigationTitleStyle: AppTextStyles.size18Medium.copyWith(
        color: AppColors.textStrong,
        fontWeight: FontWeight.w700,
      ),
      child: _InvitationContent(
        key: ValueKey((ref.watch(userDataSessionProvider), usesRemoteApi)),
        invitations: invitations,
        state: state,
        usesRemoteApi: usesRemoteApi,
      ),
    );
    return CommonSubmissionGuard(
      isSubmitting: state.submittingIds.isNotEmpty,
      child: page,
    );
  }
}

class _InvitationContent extends ConsumerStatefulWidget {
  const _InvitationContent({
    super.key,
    required this.invitations,
    required this.state,
    required this.usesRemoteApi,
  });

  final AsyncValue<List<PlaceInvitation>> invitations;
  final PlaceInvitationState state;
  final bool usesRemoteApi;

  @override
  ConsumerState<_InvitationContent> createState() => _InvitationContentState();
}

class _InvitationContentState extends ConsumerState<_InvitationContent> {
  // 처리 직후 목록과 배지는 바로 갱신하고, 이 화면에서 확인한 결과만 잠시 남긴다.
  final _showingResult = <String, Timer>{};
  List<PlaceInvitation> _rows = [];

  @override
  void initState() {
    super.initState();
    _updateRows();
  }

  @override
  void didUpdateWidget(_InvitationContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateRows(previous: oldWidget.state);
  }

  void _updateRows({PlaceInvitationState? previous}) {
    final incoming = widget.invitations.asData?.value;
    if (!widget.usesRemoteApi) {
      _rows = incoming ?? [];
      return;
    }
    if (widget.invitations.hasError) {
      _clearResults();
      _rows = [];
      return;
    }
    final state = widget.state;
    final confirmed = _rows.indexed
        .where((entry) => state.resultFor(entry.$2.id) != null)
        .toList();
    for (final (_, item) in confirmed) {
      if (previous?.resultFor(item.id) != null) continue;
      _showingResult[item.id] = Timer(const Duration(milliseconds: 1500), () {
        final immediate = MediaQuery.disableAnimationsOf(context);
        setState(() {
          _showingResult.remove(item.id);
          if (immediate) _rows.removeWhere((row) => row.id == item.id);
        });
      });
    }
    if (incoming == null) {
      // 다른 행을 처리하는 도중에도 확인된 요청만 조작 불가능한 결과로 보존한다.
      if (confirmed.isEmpty) {
        _rows = [];
      } else if (state.actionErrorMessage != null) {
        _rows = [for (final (_, item) in confirmed) item];
      }
      return;
    }
    final next = incoming
        .where((item) => state.resultFor(item.id) == null)
        .toList();
    for (final (index, item) in confirmed) {
      next.insert(index.clamp(0, next.length), item);
    }
    _rows = next;
  }

  void _clearResults() {
    for (final timer in _showingResult.values) {
      timer.cancel();
    }
    _showingResult.clear();
  }

  @override
  void dispose() {
    _clearResults();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final invitations = _rows;
    final state = widget.state;
    if (widget.invitations.hasError) {
      return _InvitationStatus(
        title: '친구 요청을 불러오지 못했어요',
        message: '잠시 후 다시 시도해 주세요',
        actionLabel: '다시 시도',
        onAction: () => ref.invalidate(remotePlaceInvitationsProvider),
      );
    }
    if (invitations.isEmpty && widget.invitations.isLoading) {
      return const _InvitationStatus(
        title: '친구 요청을 불러오고 있어요',
        message: '받은 장소 요청을 확인하고 있어요',
        isLoading: true,
      );
    }
    if (invitations.isEmpty) {
      return _InvitationStatus(
        title: '받은 장소 요청이 없어요',
        message: state.actionErrorMessage ?? '새로운 요청이 오면 이곳에서 확인할 수 있어요',
      );
    }

    final session = ref.watch(userDataSessionProvider);
    final controller = ref.read(placeInvitationControllerProvider.notifier);
    bool closing(String id) =>
        widget.usesRemoteApi &&
        state.resultFor(id) != null &&
        !_showingResult.containsKey(id);
    void respond(PlaceInvitation invitation, {required bool accept}) {
      if (!ref.isCurrentSession(session)) return;
      final action = accept ? controller.accept : controller.delete;
      unawaited(
        action(
          invitation.id,
          friendId: widget.usesRemoteApi ? invitation.friendId : null,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (state.actionErrorMessage case final errorMessage?) ...[
          Text(
            errorMessage,
            style: AppTextStyles.size14Medium.copyWith(color: AppColors.danger),
          ),
          const SizedBox(height: AppSpacing.x16),
        ],
        for (final (index, invitation) in invitations.indexed)
          TweenAnimationBuilder<double>(
            key: ValueKey(invitation.id),
            duration: AppMotion.durationOf(context, AppMotion.fast),
            curve: AppMotion.standardCurve,
            tween: Tween(begin: 1, end: closing(invitation.id) ? 0 : 1),
            onEnd: () {
              if (!closing(invitation.id)) return;
              setState(
                () => _rows.removeWhere((row) => row.id == invitation.id),
              );
            },
            builder: (_, height, child) => ClipRect(
              child: Align(
                alignment: Alignment.topLeft,
                heightFactor: height,
                child: child,
              ),
            ),
            child: Padding(
              padding: EdgeInsets.only(
                bottom: index == invitations.length - 1
                    ? 0
                    : _invitationItemGap,
              ),
              child: PlaceInvitationListItem(
                invitation: invitation,
                result: state.resultFor(invitation.id),
                isSubmitting: state.isSubmitting(invitation.id),
                onAccept: () => respond(invitation, accept: true),
                onDelete: () => respond(invitation, accept: false),
              ),
            ),
          ),
      ],
    );
  }
}

class _InvitationStatus extends StatelessWidget {
  const _InvitationStatus({
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.isLoading = false,
  });

  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: AppSizes.mobileWidth,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isLoading) ...[
              const CircularProgressIndicator(color: AppColors.brandPrimary),
              const SizedBox(height: AppSpacing.x20),
            ],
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
              CommonButton.secondary(
                label: actionLabel!,
                onPressed: onAction,
                size: CommonButtonSize.small,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
