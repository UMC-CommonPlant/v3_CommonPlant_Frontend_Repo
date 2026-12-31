import 'package:commonplant_frontend/core/assets/app_icon_assets.dart';
import 'package:commonplant_frontend/core/theme/app_colors.dart';
import 'package:commonplant_frontend/core/theme/app_radius.dart';
import 'package:commonplant_frontend/core/theme/app_sizes.dart';
import 'package:commonplant_frontend/core/theme/app_spacing.dart';
import 'package:commonplant_frontend/core/theme/app_text_styles.dart';
import 'package:commonplant_frontend/features/memo/presentation/providers/memo_list_provider.dart';
import 'package:commonplant_frontend/shared/widgets/common_svg_icon.dart';
import 'package:flutter/material.dart';

class MemoListContent extends StatelessWidget {
  const MemoListContent({
    super.key,
    required this.memos,
    this.growth = false,
    required this.onOpenMenu,
  });

  final List<MemoItem> memos;
  final bool growth;
  final void Function(MemoItem memo, BuildContext anchorContext) onOpenMenu;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Column(
        children: [
          for (final (index, memo) in memos.indexed) ...[
            // 내 메모의 메뉴 터치 영역에는 아바타 위아래 8씩 이미 포함된다.
            if (!growth && index == 0)
              SizedBox(height: memo.mine ? AppSpacing.x8 : AppSpacing.x16),
            if (growth &&
                (index == 0 || memos[index - 1].monthLabel != memo.monthLabel))
              Semantics(
                header: true,
                child: Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: AppSpacing.x12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.x20,
                    vertical: AppSpacing.x12,
                  ),
                  color: AppColors.brandSoft,
                  child: Text(
                    memo.monthLabel,
                    style: AppTextStyles.size16Bold.copyWith(
                      color: AppColors.textStrong,
                    ),
                  ),
                ),
              ),
            _MemoFeedItem(
              key: ValueKey(memo.id),
              memo: memo,
              growth: growth,
              onOpenMenu: (anchorContext) => onOpenMenu(memo, anchorContext),
            ),
            if (memo != memos.last)
              const ColoredBox(
                color: AppColors.surfaceDisabled,
                child: SizedBox(width: double.infinity, height: AppSpacing.x8),
              ),
          ],
        ],
      ),
    );
  }
}

class _MemoFeedItem extends StatelessWidget {
  const _MemoFeedItem({
    super.key,
    required this.memo,
    required this.growth,
    required this.onOpenMenu,
  });

  final bool growth;

  final MemoItem memo;
  final ValueChanged<BuildContext> onOpenMenu;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.x20,
        0,
        AppSpacing.x20,
        AppSpacing.x20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _MemoAvatar(asset: memo.avatarAsset, url: memo.avatarUrl),
              const SizedBox(width: AppSpacing.x8),
              Expanded(
                child: Text(
                  memo.author,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.size16Medium.copyWith(
                    color: AppColors.textStrong,
                  ),
                ),
              ),
              if (memo.mine)
                Builder(
                  builder: (anchorContext) {
                    return Semantics(
                      button: true,
                      label: '메모 메뉴 열기: ${memo.author}',
                      child: ExcludeSemantics(
                        child: IconButton(
                          tooltip: '메모 메뉴 열기',
                          onPressed: () => onOpenMenu(anchorContext),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(
                            width: AppSizes.iconButtonSize,
                            height: AppSizes.iconButtonSize,
                          ),
                          icon: const Icon(
                            Icons.more_horiz,
                            color: AppColors.textStrong,
                            size: AppSizes.iconMedium,
                          ),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
          if (memo.hasPhoto && memo.imageAsset == null && memo.imageUrl == null)
            const Text('사진을 불러오지 못했어요.')
          else if (memo.hasPhoto) ...[
            const SizedBox(height: AppSpacing.x12),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.small),
              child: AspectRatio(
                aspectRatio: 335 / 207,
                child: Image(
                  image: memo.imageUrl != null
                      ? NetworkImage(memo.imageUrl!)
                      : AssetImage(memo.imageAsset!),
                  errorBuilder: (_, _, _) =>
                      const Center(child: Text('사진을 불러오지 못했어요.')),
                  fit: BoxFit.cover,
                  alignment: memo.imageAlignment,
                  semanticLabel: '${memo.author} 메모 사진',
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.x12),
          Text(
            memo.content,
            style: AppTextStyles.size16Medium.copyWith(
              color: AppColors.textStrong,
            ),
          ),
          const SizedBox(height: AppSpacing.x8),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              growth ? memo.writtenDateLabel : memo.dateLabel,
              style: AppTextStyles.size14Medium.copyWith(
                color: AppColors.iconInactive,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MemoAvatar extends StatelessWidget {
  const _MemoAvatar({this.asset, this.url});
  final String? url;

  final String? asset;

  @override
  Widget build(BuildContext context) {
    return ClipOval(
      child: SizedBox.square(
        dimension: AppSizes.memoAvatarSize,
        child: url != null
            ? Image.network(
                url!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const Icon(Icons.person),
              )
            : asset == null
            ? const ColoredBox(
                color: AppColors.borderDefault,
                child: Center(
                  child: CommonSvgIcon(
                    AppIconAssets.userIllustration,
                    width: AppSizes.iconMedium,
                    height: AppSizes.iconMedium,
                    color: AppColors.white,
                    semanticsLabel: '기본 프로필 이미지',
                  ),
                ),
              )
            : Image.asset(asset!, fit: BoxFit.cover),
      ),
    );
  }
}
