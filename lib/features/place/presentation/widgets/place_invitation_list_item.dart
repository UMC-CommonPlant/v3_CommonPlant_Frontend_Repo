import 'package:commonplant_frontend/core/theme/app_colors.dart';
import 'package:commonplant_frontend/core/theme/app_motion.dart';
import 'package:commonplant_frontend/core/theme/app_radius.dart';
import 'package:commonplant_frontend/core/theme/app_sizes.dart';
import 'package:commonplant_frontend/core/theme/app_spacing.dart';
import 'package:commonplant_frontend/core/theme/app_text_styles.dart';
import 'package:commonplant_frontend/features/place/presentation/models/place_invitation.dart';
import 'package:flutter/material.dart';

const double _invitationContentGap = 14;
const double _invitationButtonGap = 8;

class PlaceInvitationListItem extends StatelessWidget {
  const PlaceInvitationListItem({
    super.key,
    required this.invitation,
    required this.result,
    required this.onAccept,
    required this.onDelete,
    this.isSubmitting = false,
  });

  final PlaceInvitation invitation;
  final PlaceInvitationResult? result;
  final VoidCallback onAccept;
  final VoidCallback onDelete;
  final bool isSubmitting;

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.durationOf(context, AppMotion.fast);
    final actions = _InvitationActions(
      invitation: invitation,
      result: result,
      isSubmitting: isSubmitting,
      onAccept: onAccept,
      onDelete: onDelete,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _InvitationAvatar(invitation: invitation),
        const SizedBox(width: _invitationContentGap),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                invitation.inviterName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.size16Bold.copyWith(
                  color: AppColors.textHeadline,
                ),
              ),
              const SizedBox(height: AppSpacing.x4),
              if (duration == Duration.zero)
                actions
              else
                AnimatedSize(
                  alignment: Alignment.topLeft,
                  duration: duration,
                  curve: AppMotion.standardCurve,
                  child: actions,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _InvitationAvatar extends StatelessWidget {
  const _InvitationAvatar({required this.invitation});

  final PlaceInvitation invitation;

  @override
  Widget build(BuildContext context) {
    final imageUrl = invitation.avatarImageUrl?.trim();

    return Semantics(
      label: '${invitation.inviterName} 프로필 사진',
      image: true,
      child: ClipOval(
        child: imageUrl == null || imageUrl.isEmpty
            ? _buildAssetImage()
            : Image.network(
                imageUrl,
                width: AppSizes.placeInvitationAvatarSize,
                height: AppSizes.placeInvitationAvatarSize,
                fit: BoxFit.cover,
                alignment: invitation.avatarAlignment,
                errorBuilder: (context, error, stackTrace) =>
                    _buildAssetImage(),
              ),
      ),
    );
  }

  Widget _buildAssetImage() {
    return Image.asset(
      invitation.avatarAsset,
      width: AppSizes.placeInvitationAvatarSize,
      height: AppSizes.placeInvitationAvatarSize,
      fit: BoxFit.cover,
      alignment: invitation.avatarAlignment,
    );
  }
}

class _InvitationPlaceLine extends StatelessWidget {
  const _InvitationPlaceLine({required this.invitation});

  final PlaceInvitation invitation;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.x4,
      runSpacing: AppSpacing.x4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          invitation.placeName,
          style: AppTextStyles.size14Bold.copyWith(color: AppColors.textStrong),
        ),
        Text(
          invitation.address,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.size12Medium.copyWith(color: AppColors.textBody),
        ),
      ],
    );
  }
}

class _InvitationResultText extends StatelessWidget {
  const _InvitationResultText({required this.invitation, required this.result});

  final PlaceInvitation invitation;
  final PlaceInvitationResult result;

  @override
  Widget build(BuildContext context) {
    final message = switch (result) {
      PlaceInvitationResult.accepted => '${invitation.placeName}에서 함께 해보세요:)',
      PlaceInvitationResult.deleted => '요청 삭제됨',
    };

    final color = switch (result) {
      PlaceInvitationResult.accepted => AppColors.brandStrong,
      PlaceInvitationResult.deleted => AppColors.textStrong,
    };

    return Semantics(
      liveRegion: true,
      label: result == PlaceInvitationResult.deleted
          ? '${invitation.placeName} $message'
          : message,
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        duration: AppMotion.durationOf(context, AppMotion.fast),
        curve: AppMotion.standardCurve,
        tween: Tween(begin: 0, end: 1),
        builder: (_, opacity, child) => Opacity(opacity: opacity, child: child),
        child: Text(
          message,
          style: AppTextStyles.size14Medium.copyWith(color: color),
        ),
      ),
    );
  }
}

class _InvitationActions extends StatelessWidget {
  const _InvitationActions({
    required this.invitation,
    required this.result,
    required this.isSubmitting,
    required this.onAccept,
    required this.onDelete,
  });

  final PlaceInvitation invitation;
  final PlaceInvitationResult? result;
  final bool isSubmitting;
  final VoidCallback onAccept;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final buttonWidth = ((constraints.maxWidth - _invitationButtonGap) / 2)
            .clamp(
              AppSizes.placeInvitationActionButtonMinWidth,
              AppSizes.placeInvitationActionButtonMaxWidth,
            )
            .toDouble();
        final width = buttonWidth * 2 + _invitationButtonGap;
        final resolved = result;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (resolved == null) ...[
              _InvitationPlaceLine(invitation: invitation),
              const SizedBox(height: _invitationButtonGap),
            ],
            SizedBox(
              key: ValueKey('invitation-actions-${invitation.id}'),
              width: width,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: AppSizes.placeInvitationActionButtonHeight,
                ),
                child: resolved != null
                    ? _InvitationResultText(
                        invitation: invitation,
                        result: resolved,
                      )
                    : isSubmitting
                    ? _InvitationProgress(invitation: invitation)
                    : Row(
                        children: [
                          _InvitationActionButton(
                            label: '확인',
                            semanticsLabel: '${invitation.placeName} 확인',
                            backgroundColor: AppColors.brandPrimary,
                            foregroundColor: AppColors.white,
                            onPressed: onAccept,
                            width: buttonWidth,
                          ),
                          const SizedBox(width: _invitationButtonGap),
                          _InvitationActionButton(
                            label: '삭제',
                            semanticsLabel: '${invitation.placeName} 삭제',
                            backgroundColor: AppColors.borderDefault,
                            foregroundColor: AppColors.textStrong,
                            onPressed: onDelete,
                            width: buttonWidth,
                          ),
                        ],
                      ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _InvitationProgress extends StatelessWidget {
  const _InvitationProgress({required this.invitation});

  final PlaceInvitation invitation;

  @override
  Widget build(BuildContext context) {
    const height = AppSizes.placeInvitationActionButtonHeight;
    final duration = AppMotion.durationOf(context, AppMotion.fast);
    return Semantics(
      label: '${invitation.placeName} 요청 처리 중',
      liveRegion: true,
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, constraints) => Center(
          child: TweenAnimationBuilder<double>(
            duration: duration,
            curve: AppMotion.standardCurve,
            tween: Tween(begin: 0, end: 1),
            builder: (context, progress, child) => Container(
              width: height + (constraints.maxWidth - height) * (1 - progress),
              height: height,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.brandPrimary,
                borderRadius: BorderRadius.circular(
                  AppRadius.small + (height / 2 - AppRadius.small) * progress,
                ),
              ),
              child: Opacity(opacity: progress, child: child),
            ),
            child: SizedBox.square(
              dimension: AppSizes.iconSmall,
              child: duration == Duration.zero
                  ? const Icon(
                      Icons.hourglass_empty,
                      color: AppColors.white,
                      size: AppSizes.iconSmall,
                    )
                  : const CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.white,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InvitationActionButton extends StatelessWidget {
  const _InvitationActionButton({
    required this.label,
    required this.semanticsLabel,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.onPressed,
    required this.width,
  });

  final String label;
  final String semanticsLabel;
  final Color backgroundColor;
  final Color foregroundColor;
  final VoidCallback onPressed;
  final double width;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticsLabel,
      button: true,
      container: true,
      child: ExcludeSemantics(
        child: Material(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(AppRadius.small),
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(AppRadius.small),
            child: SizedBox(
              width: width,
              height: AppSizes.placeInvitationActionButtonHeight,
              child: Center(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.size14Bold.copyWith(
                    color: foregroundColor,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
