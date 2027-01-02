import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/core/assets/app_icon_assets.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/core/theme/app_colors.dart';
import 'package:commonplant_frontend/core/theme/app_sizes.dart';
import 'package:commonplant_frontend/core/theme/app_spacing.dart';
import 'package:commonplant_frontend/core/theme/app_text_styles.dart';
import 'package:commonplant_frontend/features/home/presentation/providers/home_plant_search.dart';
import 'package:commonplant_frontend/features/home/presentation/widgets/home_card_loading.dart';
import 'package:commonplant_frontend/features/home/presentation/widgets/home_sections.dart';
import 'package:commonplant_frontend/features/place/place_feature_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_invitation_controller.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_list_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_list_provider.dart';
import 'package:commonplant_frontend/shared/widgets/common_button.dart';
import 'package:commonplant_frontend/shared/widgets/common_place_card.dart';
import 'package:commonplant_frontend/shared/widgets/common_plant_card.dart';
import 'package:commonplant_frontend/shared/widgets/common_search_text_field.dart';
import 'package:commonplant_frontend/shared/widgets/visible_resume_listener.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

const double _homeSectionContentGap = 26;

class HomeBody extends ConsumerWidget {
  const HomeBody({super.key, this.keyboardOpen = false});

  final bool keyboardOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(userDataSessionProvider);
    final placesAsync = ref.watch(placeSummariesProvider);
    final plantsAsync = ref.watch(plantSummariesProvider);
    final invitationCountAsync = ref.watch(placeInvitationRequestCountProvider);
    final hasPlaces = placesAsync.asData?.value.isNotEmpty ?? false;
    final hasPlants = plantsAsync.asData?.value.isNotEmpty ?? false;

    // 목록 갱신 중에는 검색어를 유지하고, 식물이 없다고 확인되면 검색을 닫는다.
    final query = plantsAsync.asData?.value.isEmpty == true
        ? null
        : ref.watch(homePlantQueryProvider);
    final searching = keyboardOpen && query != null;
    final aboveSearch = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSizes.smallButtonHeight,
          ),
          child: HomeSectionHeader(
            title: 'My place',
            reserveAdd: placesAsync.isLoading,
            addSemanticsLabel: '장소 추가',
            action: invitationCountAsync.when(
              skipLoadingOnRefresh: false,
              data: (count) => count > 0
                  ? HomePlaceRequestButton(
                      count: count,
                      onPressed: () =>
                          context.push(AppRoutePaths.placeInvitations),
                    )
                  : null,
              loading: HomePlaceRequestButton.loading,
              error: (_, _) => HomePlaceRequestButton.error(
                onRetry: () => ref.invalidate(remotePlaceInvitationsProvider),
              ),
            ),
            onAddPressed: hasPlaces
                ? () => context.push(AppRoutePaths.placeCreate)
                : null,
          ),
        ),
        const SizedBox(height: _homeSectionContentGap),
        HomeCardLoading(
          key: ValueKey(session),
          isPlant: false,
          loading: placesAsync.isLoading,
          hasCards: hasPlaces,
          child: placesAsync.when(
            loading: () => const _HomeListStatus(
              height: AppSizes.placeAddTileHeight,
              child: CircularProgressIndicator(
                color: AppColors.brandPrimary,
                semanticsLabel: '장소 목록 불러오는 중',
              ),
            ),
            error: (_, _) => _HomeListError(
              height: AppSizes.placeAddTileHeight,
              message: '장소 목록을 불러오지 못했어요.',
              onRetry: () => ref.invalidate(userPlaceSummariesProvider),
            ),
            data: (places) => _buildPlaces(context, places),
          ),
        ),
        const SizedBox(height: AppSpacing.x32),
      ],
    );

    return VisibleResumeListener(
      onResume: () => refreshInvitationsOnResume(ref),
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: searching
            ? const EdgeInsets.symmetric(vertical: AppSpacing.x8)
            : const EdgeInsets.only(top: AppSpacing.x24, bottom: 120),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 검색 중에도 장소 목록의 가로 스크롤 위치를 유지한다.
              Offstage(offstage: searching, child: aboveSearch),
              if (query != null) ...[
                _HomePlantSearchField(
                  initialQuery: query,
                  onChanged: ref
                      .read(homePlantQueryProvider.notifier)
                      .updateQuery,
                  onCancel: ref.read(homePlantQueryProvider.notifier).cancel,
                ),
                const SizedBox(height: AppSpacing.x10),
              ] else ...[
                HomeSectionHeader(
                  title: 'My plant',
                  reserveAdd: plantsAsync.isLoading,
                  addSemanticsLabel: '식물 추가',
                  action: hasPlants
                      ? HomePlantSearchButton(
                          onPressed: ref
                              .read(homePlantQueryProvider.notifier)
                              .open,
                        )
                      : plantsAsync.isLoading
                      ? const SizedBox(
                          width: AppSpacing.x40,
                          height: AppSpacing.x32,
                        )
                      : null,
                  onAddPressed: hasPlants
                      ? () => context.push(AppRoutePaths.plantSearch)
                      : null,
                ),
                const SizedBox(height: _homeSectionContentGap),
              ],
              HomeCardLoading(
                key: ValueKey(session),
                isPlant: true,
                loading: plantsAsync.isLoading,
                hasCards: hasPlants,
                child: plantsAsync.when(
                  loading: () => const _HomeListStatus(
                    height: AppSizes.plantCardHeight,
                    child: CircularProgressIndicator(
                      color: AppColors.brandPrimary,
                      semanticsLabel: '식물 목록 불러오는 중',
                    ),
                  ),
                  error: (_, _) => _HomeListError(
                    height: AppSizes.plantCardHeight,
                    message: '식물 목록을 불러오지 못했어요.',
                    onRetry: () => ref.invalidate(remotePlantListProvider),
                  ),
                  data: (plants) =>
                      _buildPlants(context, plants, hasPlaces, query ?? ''),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPlaces(BuildContext context, List<PlaceSummary> places) {
    return SizedBox(
      height: AppSizes.placeAddTileHeight,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: places.isEmpty ? 1 : places.length,
        itemExtent: places.isEmpty
            ? AppSizes.placeAddTileWidth
            : AppSizes.placeCardWidth + AppSpacing.x12,
        itemBuilder: (_, index) {
          if (places.isEmpty) {
            return HomeAddTile(
              label: '장소 추가하기',
              width: AppSizes.placeAddTileWidth,
              height: AppSizes.placeAddTileHeight,
              borderColor: AppColors.brandStrong,
              foregroundColor: AppColors.brandPrimary,
              iconAsset: AppIconAssets.plusGreen,
              onTap: () => context.push(AppRoutePaths.placeCreate),
            );
          }

          final place = places[index];
          return Padding(
            padding: const EdgeInsetsDirectional.only(end: AppSpacing.x12),
            child: CommonPlaceCard(
              title: place.name,
              imageProvider: place.localImageBytes != null
                  ? MemoryImage(place.localImageBytes!)
                  : place.imageUrl == null
                  ? null
                  : NetworkImage(place.imageUrl!),
              onTap: () =>
                  context.push(AppRoutePaths.placeDetailLocation(place.id)),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPlants(
    BuildContext context,
    List<PlantSummary> plants,
    bool hasPlaces,
    String query,
  ) {
    if (plants.isEmpty) {
      return HomeAddTile(
        label: '식물 추가하기',
        width: AppSizes.plantAddTileWidth,
        height: AppSizes.plantAddTileHeight,
        borderColor: hasPlaces ? AppColors.brandStrong : AppColors.textDisabled,
        foregroundColor: hasPlaces
            ? AppColors.brandPrimary
            : AppColors.textDisabled,
        backgroundColor: hasPlaces
            ? AppColors.white
            : AppColors.surfaceDisabled,
        iconAsset: hasPlaces ? AppIconAssets.plusGreen : AppIconAssets.plusGray,
        onTap: hasPlaces ? () => context.push(AppRoutePaths.plantSearch) : null,
      );
    }

    final matches = matchingHomePlants(plants, query);
    if (matches.isEmpty) {
      return _HomeListStatus(
        height: AppSizes.plantCardHeight,
        child: Semantics(
          liveRegion: true,
          child: Text(
            '애칭과 일치하는 식물이 없어요.',
            textAlign: TextAlign.center,
            style: AppTextStyles.size14Medium.copyWith(
              color: AppColors.textBody,
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: CommonPlantCard.heightWithTitle(context),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: matches.length,
        itemExtent: AppSizes.plantCardWidth + AppSpacing.x12,
        itemBuilder: (_, index) {
          final plant = matches[index];
          return Padding(
            padding: const EdgeInsetsDirectional.only(end: AppSpacing.x12),
            child: Semantics(
              button: true,
              child: CommonPlantCard(
                key: ValueKey(plant.id),
                title: plant.name,
                imageProvider: plant.imageUrl == null
                    ? null
                    : NetworkImage(plant.imageUrl!),
                onTap: () {
                  FocusScope.of(context).unfocus();
                  context.push(
                    AppRoutePaths.plantDetailLocation(
                      plant.id,
                      placeId: plant.placeId,
                    ),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}

class _HomePlantSearchField extends StatefulWidget {
  const _HomePlantSearchField({
    required this.initialQuery,
    required this.onChanged,
    required this.onCancel,
  });

  final VoidCallback onCancel;
  final String initialQuery;
  final ValueChanged<String> onChanged;

  @override
  State<_HomePlantSearchField> createState() => _HomePlantSearchFieldState();
}

class _HomePlantSearchFieldState extends State<_HomePlantSearchField> {
  late final _controller = TextEditingController(text: widget.initialQuery);
  late final _focusNode = FocusNode()..requestFocus();

  @override
  void dispose() {
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: AppSizes.buttonHeight,
            child: CommonSearchTextField(
              controller: _controller,
              focusNode: _focusNode,
              hintText: '애칭 검색',
              onChanged: widget.onChanged,
              iconTextSpacing: AppSpacing.x10,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.x8),
        TextButton(
          onPressed: () {
            _focusNode.unfocus();
            widget.onCancel();
          },
          style: TextButton.styleFrom(
            minimumSize: const Size(AppSpacing.x40, AppSizes.buttonHeight),
            padding: EdgeInsets.zero,
            foregroundColor: AppColors.brandStrong,
            textStyle: AppTextStyles.size16Medium,
          ),
          child: const Text('취소'),
        ),
      ],
    );
  }
}

class _HomeListStatus extends StatelessWidget {
  const _HomeListStatus({required this.height, required this.child});

  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(minHeight: height),
      alignment: Alignment.center,
      child: child,
    );
  }
}

class _HomeListError extends StatelessWidget {
  const _HomeListError({
    required this.height,
    required this.message,
    required this.onRetry,
  });

  final double height;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return _HomeListStatus(
      height: height,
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
