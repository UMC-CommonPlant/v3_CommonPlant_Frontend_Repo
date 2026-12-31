import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/memo/presentation/providers/memo_list_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum MemoView { all, growth }

final memoViewProvider = NotifierProvider.autoDispose
    .family<MemoViewController, MemoView, String>(MemoViewController.new);

class MemoViewController extends Notifier<MemoView> {
  MemoViewController(String plantId);

  @override
  MemoView build() {
    ref.watch(userDataSessionProvider);
    return MemoView.all;
  }

  void select(MemoView view) => state = view;
}

// 전체 페이지 조회 결과를 공유한다. 사진이 없는 첫 페이지만으로 빈 상태를 결정하지 않는다.
final visibleMemosProvider = Provider.autoDispose
    .family<AsyncValue<List<MemoItem>>, String>((ref, plantId) {
      final feed = ref.watch(memoFeedProvider(plantId)).unwrapPrevious();
      return ref.watch(memoViewProvider(plantId)) == MemoView.growth
          ? feed.whenData(growthTimeline)
          : feed;
    });

List<MemoItem> growthTimeline(List<MemoItem> items) {
  final photos = items.indexed.where((entry) => entry.$2.hasPhoto).toList();
  photos.sort((a, b) {
    final first = a.$2.createdAt;
    final second = b.$2.createdAt;
    if (first == null && second != null) return 1;
    if (second == null && first != null) return -1;
    if (first != null && second != null) {
      final order = second.compareTo(first);
      if (order != 0) return order;
    }
    return a.$1.compareTo(b.$1);
  });
  return List.unmodifiable(photos.map((entry) => entry.$2));
}
