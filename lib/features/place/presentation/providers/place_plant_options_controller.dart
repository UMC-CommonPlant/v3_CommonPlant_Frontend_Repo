import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_detail_view_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_plant_list_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum PlacePlantSort {
  original('기본 순서'),
  name('애칭 가나다순'),
  oldest('물주기 오래된순'),
  newest('물주기 최근순');

  const PlacePlantSort(this.label);
  final String label;
}

class PlacePlantOptions {
  const PlacePlantOptions({
    this.sort = PlacePlantSort.original,
    this.unrecordedOnly = false,
  });

  final PlacePlantSort sort;
  final bool unrecordedOnly;

  bool _matches(PlacePlantRow row) =>
      !unrecordedOnly || row.lastWateredDate == null;

  int resultCount(List<PlacePlantRow> rows) =>
      unrecordedOnly ? rows.where(_matches).length : rows.length;

  List<PlacePlantRow> apply(List<PlacePlantRow> rows) {
    if (sort == PlacePlantSort.original && !unrecordedOnly) return rows;
    final matches = rows.indexed.where((pair) => _matches(pair.$2)).toList();
    if (sort != PlacePlantSort.original) {
      matches.sort((a, b) {
        final comparison = _compare(a.$2, b.$2);
        return comparison != 0 ? comparison : a.$1.compareTo(b.$1);
      });
    }
    return [for (final pair in matches) pair.$2];
  }

  int _compare(PlacePlantRow a, PlacePlantRow b) {
    if (sort == PlacePlantSort.oldest || sort == PlacePlantSort.newest) {
      // 등록일은 물주기 기록이 아니다. 어느 방향에서도 기록이 없으면 뒤에 둔다.
      final left = a.lastWateredDate;
      final right = b.lastWateredDate;
      if (left == null && right != null) return 1;
      if (left != null && right == null) return -1;
      if (left != null && right != null) {
        final order = left.compareTo(right);
        if (order != 0) return sort == PlacePlantSort.oldest ? order : -order;
      }
    }
    return a.plant.name.toLowerCase().compareTo(b.plant.name.toLowerCase());
  }
}

final placePlantOptionsProvider = NotifierProvider.autoDispose
    .family<PlacePlantOptionsController, PlacePlantOptions, String>(
      PlacePlantOptionsController.new,
    );

class PlacePlantOptionsController extends Notifier<PlacePlantOptions> {
  PlacePlantOptionsController(this.placeId);
  final String placeId;

  @override
  PlacePlantOptions build() {
    ref.watch(userDataSessionProvider);
    return const PlacePlantOptions();
  }

  void replace(PlacePlantOptions options) => state = options;

  void changeSort(PlacePlantSort sort) {
    state = PlacePlantOptions(sort: sort, unrecordedOnly: state.unrecordedOnly);
  }

  void filterUnrecorded(bool enabled) {
    state = PlacePlantOptions(sort: state.sort, unrecordedOnly: enabled);
  }
}

// 시트가 열려 있는 동안에만 임시 선택을 보관한다. 취소하면 적용된 조건은 그대로다.
final placePlantDraftProvider = NotifierProvider.autoDispose
    .family<PlacePlantDraftController, PlacePlantOptions, String>(
      PlacePlantDraftController.new,
    );

// 시트는 저장 후 재조회로 목록 위젯이 사라져도 열려 있다.
// 같은 상세 요청을 구독해 새 응답과 현재 임시 조건으로만 결과 수를 계산한다.
final placePlantDraftCountProvider = Provider.autoDispose
    .family<int?, PlacePlantSource>((ref, source) {
      final request = source.detailRequest;
      final plants = request == null
          ? source.plants
          : ref.watch(placeDetailViewProvider(request)).asData?.value?.plants;
      if (plants == null) return null;
      final current = (
        placeId: source.placeId,
        plants: plants,
        detailRequest: request,
      );
      final overview = ref.watch(placePlantOverviewProvider(current));
      return ref
          .watch(placePlantDraftProvider(source.placeId))
          .resultCount(overview.rows);
    });

class PlacePlantDraftController extends PlacePlantOptionsController {
  PlacePlantDraftController(super.placeId);

  @override
  PlacePlantOptions build() => ref.watch(placePlantOptionsProvider(placeId));

  void reset() => state = const PlacePlantOptions();
}
