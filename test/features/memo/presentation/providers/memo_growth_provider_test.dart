import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/features/memo/presentation/providers/memo_growth_provider.dart';
import 'package:commonplant_frontend/features/memo/presentation/providers/memo_list_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('월 경계를 구분하고 작성 시각이 같은 사진은 원래 순서를 유지한다', () {
    MemoItem item(String id, DateTime? date) => MemoItem(
      id: id,
      author: '정원',
      content: '기록',
      dateLabel: '',
      createdAt: date,
      imageAsset: 'photo',
    );
    final photos = growthTimeline([
      item('missing', null),
      item('nov', DateTime(2026, 11, 30, 23, 59)),
      item('first', DateTime(2026, 12)),
      item('second', DateTime(2026, 12)),
    ]);
    expect(photos.map((m) => m.id), ['first', 'second', 'nov', 'missing']);
    expect(photos.first.monthLabel, '2026년 12월');
    expect(photos[2].monthLabel, '2026년 11월');
    expect(photos.last.monthLabel, '날짜 정보 없음');
  });

  test('식물별로 선택한 보기와 새 사진·삭제 결과가 섞이지 않는다', () async {
    final container = ProviderContainer.test(
      overrides: [useRemoteApiProvider.overrideWithValue(false)],
    );
    final feed = visibleMemosProvider('a');
    container.listen(feed, (_, _) {});
    final items = container.read(memoListProvider.notifier);
    items.addMemo(plantId: 'b', content: '다른 식물', hasPhoto: true);
    items.addMemo(plantId: 'a', content: '글만');
    final photo = items.addMemo(plantId: 'a', content: '새 잎', hasPhoto: true);
    container.read(memoViewProvider('a').notifier).select(MemoView.growth);
    await container.read(memoFeedProvider('a').future);
    expect(container.read(feed).requireValue.single.id, photo.id);
    expect(container.read(memoViewProvider('b')), MemoView.all);
    items.deleteMemo(plantId: 'a', memoId: photo.id);
    await container.read(memoFeedProvider('a').future);
    expect(container.read(feed).requireValue, isEmpty);
    expect(container.read(memoItemsProvider('b')).single.content, '다른 식물');
  });
}
