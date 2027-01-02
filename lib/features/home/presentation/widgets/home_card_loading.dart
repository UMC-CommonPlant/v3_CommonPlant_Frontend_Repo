import 'package:commonplant_frontend/core/theme/app_colors.dart';
import 'package:commonplant_frontend/core/theme/app_motion.dart';
import 'package:commonplant_frontend/core/theme/app_radius.dart';
import 'package:commonplant_frontend/core/theme/app_sizes.dart';
import 'package:commonplant_frontend/core/theme/app_spacing.dart';
import 'package:commonplant_frontend/shared/widgets/common_plant_card.dart';
import 'package:flutter/material.dart';

/// 최초 응답만 카드와 교차 전환하고, 재시도와 검색은 기존 목록 상태를 따른다.
class HomeCardLoading extends StatefulWidget {
  const HomeCardLoading({
    super.key,
    required this.isPlant,
    required this.loading,
    required this.hasCards,
    required this.child,
  });

  final bool isPlant;
  final bool loading;
  final bool hasCards;
  final Widget child;

  @override
  State<HomeCardLoading> createState() => _HomeCardLoadingState();
}

class _HomeCardLoadingState extends State<HomeCardLoading> {
  bool _initial = true;

  @override
  void didUpdateWidget(HomeCardLoading oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.loading) _initial = false;
  }

  @override
  Widget build(BuildContext context) {
    final waiting = _initial && widget.loading;
    final duration = AppMotion.durationOf(context, AppMotion.fast);
    final content = waiting
        ? ExcludeSemantics(
            child: IgnorePointer(child: _SkeletonRow(isPlant: widget.isPlant)),
          )
        : KeyedSubtree(child: widget.child);
    return Semantics(
      container: waiting,
      liveRegion: waiting,
      label: waiting
          ? (widget.isPlant ? '식물 목록 불러오는 중' : '장소 목록 불러오는 중')
          : null,
      child: AnimatedSwitcher(
        duration: widget.hasCards ? duration : Duration.zero,
        reverseDuration: duration,
        switchInCurve: AppMotion.standardCurve,
        transitionBuilder: _fade,
        layoutBuilder: (child, previous) => Stack(
          alignment: AlignmentDirectional.topStart,
          children: [
            if (widget.hasCards && duration != Duration.zero) ...previous,
            if (child != null) child,
          ],
        ),
        child: content,
      ),
    );
  }

  static Widget _fade(Widget child, Animation<double> animation) =>
      FadeTransition(
        opacity: animation,
        alwaysIncludeSemantics: true,
        child: child,
      );
}

class _SkeletonRow extends StatelessWidget {
  const _SkeletonRow({required this.isPlant});

  final bool isPlant;

  @override
  Widget build(BuildContext context) {
    final width = isPlant ? AppSizes.plantCardWidth : AppSizes.placeCardWidth;
    final height = isPlant
        ? CommonPlantCard.heightWithTitle(context)
        : AppSizes.placeCardHeight;
    const gap = AppSpacing.x12;
    final row = SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (_, constraints) => ListView.builder(
          itemCount: (constraints.maxWidth / (width + gap)).ceil(),
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          cacheExtent: 0,
          itemExtent: width + gap,
          itemBuilder: (_, index) => Padding(
            padding: const EdgeInsetsDirectional.only(end: gap),
            child: _SkeletonCard(
              key: ValueKey(
                'home-${isPlant ? 'plant' : 'place'}-skeleton-$index',
              ),
              isPlant: isPlant,
            ),
          ),
        ),
      ),
    );
    if (MediaQuery.disableAnimationsOf(context)) return row;
    // 천천히 한 번만 밝기를 바꿔 오래 기다릴 때도 계속 움직이지 않게 한다.
    return TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 1200),
      curve: Curves.easeInOut,
      tween: Tween(begin: 0, end: 1),
      builder: (_, value, child) =>
          Opacity(opacity: 0.75 + (value - 0.5).abs() * 0.5, child: child),
      child: row,
    );
  }
}

class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard({super.key, required this.isPlant});

  final bool isPlant;

  @override
  Widget build(BuildContext context) {
    final line = FractionallySizedBox(
      widthFactor: 0.6,
      child: Container(
        height: AppSpacing.x12,
        decoration: BoxDecoration(
          color: isPlant ? AppColors.surfaceMuted : AppColors.surfaceDisabled,
          borderRadius: BorderRadius.circular(AppRadius.small),
        ),
      ),
    );
    final photo = Container(
      height: isPlant ? AppSizes.plantCardHeight : AppSizes.placeCardHeight,
      alignment: AlignmentDirectional.bottomStart,
      padding: const EdgeInsets.all(AppSpacing.x16),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(AppRadius.medium),
      ),
      child: isPlant ? null : line,
    );
    if (!isPlant) return photo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        photo,
        const SizedBox(height: AppSpacing.x4),
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: line,
          ),
        ),
      ],
    );
  }
}
