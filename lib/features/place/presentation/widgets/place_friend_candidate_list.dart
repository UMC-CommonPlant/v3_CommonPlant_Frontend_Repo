import 'package:commonplant_frontend/core/theme/app_colors.dart';
import 'package:commonplant_frontend/core/theme/app_spacing.dart';
import 'package:commonplant_frontend/core/theme/app_text_styles.dart';
import 'package:commonplant_frontend/features/place/presentation/models/place_friend_profile.dart';
import 'package:commonplant_frontend/features/place/presentation/widgets/place_friend_avatar.dart';
import 'package:commonplant_frontend/shared/widgets/common_selection_check.dart';
import 'package:flutter/material.dart';

const double placeFriendResultTileHeight = 56;

class PlaceFriendCandidateList extends StatelessWidget {
  const PlaceFriendCandidateList({
    super.key,
    required this.friends,
    required this.selectedIds,
    required this.onToggle,
    this.trailingBuilder,
    this.animateSelection = false,
    this.topPadding = AppSpacing.x8,
    this.bottomPadding = AppSpacing.x24,
  });

  final List<PlaceFriendProfile> friends;
  final Set<String> selectedIds;
  final ValueChanged<PlaceFriendProfile>? onToggle;
  final Widget? Function(PlaceFriendProfile)? trailingBuilder;
  final bool animateSelection;
  final double topPadding;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    if (friends.isEmpty) {
      return const SizedBox.shrink();
    }

    return ListView.builder(
      padding: EdgeInsets.only(top: topPadding, bottom: bottomPadding),
      itemExtent: placeFriendResultTileHeight,
      itemCount: friends.length,
      itemBuilder: (context, index) {
        final friend = friends[index];
        final isSelected = selectedIds.contains(friend.id);

        return _FriendCandidateTile(
          key: ValueKey(friend.id),
          animateSelection: animateSelection,
          friend: friend,
          isSelected: isSelected,
          onTap: onToggle == null ? null : () => onToggle!(friend),
          trailing: trailingBuilder?.call(friend),
        );
      },
    );
  }
}

class _FriendCandidateTile extends StatelessWidget {
  const _FriendCandidateTile({
    super.key,
    required this.animateSelection,
    required this.friend,
    required this.isSelected,
    required this.onTap,
    this.trailing,
  });

  final PlaceFriendProfile friend;
  final bool isSelected;
  final bool animateSelection;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: onTap != null,
      button: onTap != null,
      selected: onTap == null ? null : isSelected,
      onTap: onTap,
      label: onTap == null
          ? friend.name
          : '${friend.name} ${isSelected ? '선택됨' : '선택 안됨'}',
      child: InkWell(
        excludeFromSemantics: onTap != null,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.x20,
            vertical: AppSpacing.x8,
          ),
          child: Row(
            children: [
              ExcludeSemantics(
                excluding: onTap != null,
                child: PlaceFriendAvatar(friend: friend),
              ),
              const SizedBox(width: AppSpacing.x16),
              Expanded(
                child: ExcludeSemantics(
                  excluding: onTap != null,
                  child: Text(
                    friend.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.size16Medium.copyWith(
                      color: AppColors.textStrong,
                    ),
                  ),
                ),
              ),
              if (friend.isOwner == true) ...[
                const SizedBox(width: AppSpacing.x8),
                Text(
                  '팀짱',
                  style: AppTextStyles.size12Medium.copyWith(
                    color: AppColors.brandStrong,
                  ),
                ),
              ],
              if (trailing != null) ...[
                const SizedBox(width: AppSpacing.x8),
                trailing!,
              ],
              if (onTap != null) ...[
                const SizedBox(width: AppSpacing.x16),
                CommonSelectionCheck(
                  checked: isSelected,
                  animate: animateSelection,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
