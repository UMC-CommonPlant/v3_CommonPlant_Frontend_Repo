import 'dart:math' as math;

import 'package:commonplant_frontend/core/assets/app_icon_assets.dart';
import 'package:commonplant_frontend/core/theme/app_colors.dart';
import 'package:commonplant_frontend/core/theme/app_motion.dart';
import 'package:commonplant_frontend/core/theme/app_sizes.dart';
import 'package:commonplant_frontend/core/theme/app_spacing.dart';
import 'package:commonplant_frontend/core/theme/app_text_styles.dart';
import 'package:commonplant_frontend/features/place/presentation/models/place_friend_profile.dart';
import 'package:commonplant_frontend/features/place/presentation/widgets/place_friend_avatar.dart';
import 'package:commonplant_frontend/shared/widgets/common_svg_icon.dart';
import 'package:flutter/material.dart';

const double placeFriendSelectedMarkWidth = 56;
const double placeFriendSelectedMarkHeight = 56;
const double placeFriendSelectedAvatarSize = 36;
const double placeFriendSelectedDeleteSize = 18;

class PlaceSelectedFriendMarkStrip extends StatelessWidget {
  const PlaceSelectedFriendMarkStrip({
    super.key,
    required this.friends,
    required this.onRemove,
    this.padding = const EdgeInsets.fromLTRB(
      AppSpacing.x20,
      AppSpacing.x16,
      AppSpacing.x20,
      AppSpacing.x8,
    ),
    this.animateSelection = false,
    this.height = placeFriendSelectedMarkHeight,
    this.separatorWidth = AppSpacing.x12,
  });

  final List<PlaceFriendProfile> friends;
  final ValueChanged<PlaceFriendProfile> onRemove;
  final EdgeInsetsGeometry padding;
  final double height;
  final double separatorWidth;
  final bool animateSelection;

  @override
  Widget build(BuildContext context) {
    const style = AppTextStyles.size12Medium;
    final fontSize = MediaQuery.textScalerOf(context).scale(style.fontSize!);
    final lineHeight = (fontSize * style.height!).ceilToDouble();
    final markWidth =
        placeFriendSelectedMarkWidth *
        math.max(1.0, fontSize / style.fontSize!);

    final duration = AppMotion.durationOf(context, AppMotion.fast);
    final animate = animateSelection && duration != Duration.zero;
    if (!animate && friends.isEmpty) return const SizedBox.shrink();
    // 프로필과 여백을 같은 항목으로 묶어 연속 해제 중에도 인덱스가 일치하게 한다.
    final insets = padding.resolve(Directionality.of(context));
    final strip = Padding(
      padding: animate
          ? insets.copyWith(
              left: math.max(0, insets.left - separatorWidth / 2),
              right: math.max(0, insets.right - separatorWidth / 2),
            )
          : insets,
      child: SizedBox(
        width: double.infinity,
        height: math.max(height, placeFriendAvatarSize + lineHeight),
        child: animate
            ? _AnimatedFriendMarks(
                friends: friends,
                width: markWidth,
                gap: separatorWidth,
                onRemove: onRemove,
                duration: duration,
              )
            : ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.zero,
                itemCount: friends.length,
                separatorBuilder: (context, index) =>
                    SizedBox(width: separatorWidth),
                itemBuilder: (context, index) {
                  final friend = friends[index];
                  return _SelectedFriendMark(
                    key: ValueKey('selected-friend-${friend.id}'),
                    friend: friend,
                    width: markWidth,
                    onRemove: () => onRemove(friend),
                  );
                },
              ),
      ),
    );
    if (!animate) return strip;
    final target = friends.isEmpty ? 0.0 : 1.0;
    return TweenAnimationBuilder<double>(
      duration: duration,
      curve: AppMotion.standardCurve,
      tween: Tween(begin: target, end: target),
      builder: (_, height, child) => ClipRect(
        child: Align(
          heightFactor: height,
          alignment: Alignment.topLeft,
          child: child,
        ),
      ),
      child: strip,
    );
  }
}

class _AnimatedFriendMarks extends StatefulWidget {
  const _AnimatedFriendMarks({
    required this.friends,
    required this.width,
    required this.gap,
    required this.onRemove,
    required this.duration,
  });

  final List<PlaceFriendProfile> friends;
  final double width;
  final double gap;
  final ValueChanged<PlaceFriendProfile> onRemove;
  final Duration duration;

  @override
  State<_AnimatedFriendMarks> createState() => _AnimatedFriendMarksState();
}

class _AnimatedFriendMarksState extends State<_AnimatedFriendMarks> {
  final _list = GlobalKey<AnimatedListState>();

  @override
  void didUpdateWidget(_AnimatedFriendMarks oldWidget) {
    super.didUpdateWidget(oldWidget);
    final list = _list.currentState!;
    final previous = oldWidget.friends.toList();
    final selected = widget.friends.map((friend) => friend.id).toSet();

    void remove(int index) {
      final friend = previous.removeAt(index);
      list.removeItem(
        index,
        (_, animation) => ExcludeSemantics(
          child: IgnorePointer(child: _mark(friend, animation, leaving: true)),
        ),
        duration: widget.duration,
      );
    }

    for (var i = previous.length - 1; i >= 0; i--) {
      if (!selected.contains(previous[i].id)) remove(i);
    }
    for (final (i, friend) in widget.friends.indexed) {
      if (i < previous.length && previous[i].id == friend.id) continue;
      // 한 프레임 안에 해제했다 다시 선택하면 같은 ID가 마지막으로 이동한다.
      final oldIndex = previous.indexWhere((item) => item.id == friend.id);
      if (oldIndex >= 0) remove(oldIndex);
      previous.insert(i, friend);
      list.insertItem(i, duration: widget.duration);
    }
  }

  Widget _mark(
    PlaceFriendProfile friend,
    Animation<double> animation, {
    bool leaving = false,
  }) {
    final progress = animation.drive(
      CurveTween(
        curve: leaving
            ? AppMotion.standardCurve.flipped
            : AppMotion.standardCurve,
      ),
    );
    return SizeTransition(
      axis: Axis.horizontal,
      axisAlignment: -1,
      sizeFactor: progress,
      child: FadeTransition(
        opacity: progress,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: widget.gap / 2),
          child: _SelectedFriendMark(
            key: leaving ? null : ValueKey('selected-friend-${friend.id}'),
            friend: friend,
            width: widget.width,
            onRemove: leaving ? null : () => widget.onRemove(friend),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AnimatedList(
    key: _list,
    initialItemCount: widget.friends.length,
    padding: EdgeInsets.zero,
    scrollDirection: Axis.horizontal,
    itemBuilder: (_, index, animation) =>
        _mark(widget.friends[index], animation),
  );
}

class _SelectedFriendMark extends StatelessWidget {
  const _SelectedFriendMark({
    super.key,
    required this.friend,
    required this.width,
    required this.onRemove,
  });

  final PlaceFriendProfile friend;
  final double width;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: '선택된 친구 ${friend.name}',
      child: SizedBox(
        width: width,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: placeFriendSelectedMarkWidth,
              height: placeFriendAvatarSize,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: AppSpacing.x10,
                    top: AppSpacing.x4,
                    child: PlaceFriendAvatar(
                      friend: friend,
                      dimension: placeFriendSelectedAvatarSize,
                    ),
                  ),
                  Positioned(
                    top: 0,
                    right: 0,
                    child: _SelectedFriendRemoveButton(
                      friendId: friend.id,
                      friendName: friend.name,
                      onPressed: onRemove,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              friend.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: AppTextStyles.size12Medium.copyWith(
                color: AppColors.iconInactive,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SelectedFriendRemoveButton extends StatelessWidget {
  const _SelectedFriendRemoveButton({
    required this.friendId,
    required this.friendName,
    required this.onPressed,
  });

  final String friendId;
  final String friendName;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: AppSizes.iconButtonSize,
      child: IconButton(
        key: onPressed == null
            ? null
            : ValueKey('selected-friend-remove-$friendId'),
        alignment: Alignment.topRight,
        onPressed: onPressed,
        tooltip: '$friendName 선택 해제',
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints.tightFor(
          width: AppSizes.iconButtonSize,
          height: AppSizes.iconButtonSize,
        ),
        style: IconButton.styleFrom(
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        icon: const CommonSvgIcon(
          AppIconAssets.delete,
          width: placeFriendSelectedDeleteSize,
          height: placeFriendSelectedDeleteSize,
          color: AppColors.textBody,
          semanticsLabel: '선택 친구 삭제',
        ),
      ),
    );
  }
}
