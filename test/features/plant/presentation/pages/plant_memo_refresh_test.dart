import 'package:commonplant_frontend/app/router/app_router.dart';
import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/features/memo/presentation/providers/memo_list_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/pages/plant_detail_page.dart';
import 'package:commonplant_frontend/shared/widgets/common_memo_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('미리보기를 옆으로 넘긴 후 작성해도 복귀 즉시 새 메모가 맨 앞에 보인다', (tester) async {
    final router = createAppRouter(
      initialLocation: AppRoutePaths.plantDetailLocation('plant-1'),
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [useRemoteApiProvider.overrideWithValue(false)],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    final first = find.byType(CommonMemoCard).first;
    await tester.ensureVisible(first);
    await tester.pumpAndSettle();
    await tester.drag(first, const Offset(-600, 0));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('작성하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('작성하기'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '오늘 새 잎이 났어요');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '완료'));
    await tester.pumpAndSettle();

    expect(find.byType(PlantDetailPage), findsOneWidget);
    expect(find.text('오늘 새 잎이 났어요').hitTestable(), findsOneWidget);
    expect(tester.widget<CommonMemoCard>(first).content, '오늘 새 잎이 났어요');
    expect(tester.takeException(), isNull);
  });

  testWidgets('메모가 없는 식물은 다른 식물의 샘플 없이 작성 버튼을 표시한다', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [useRemoteApiProvider.overrideWithValue(false)],
        child: const MaterialApp(home: PlantDetailPage(plantId: 'plant-2')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CommonMemoCard), findsNothing);
    expect(find.text('아직 작성된 메모가 없어요'), findsOneWidget);
    expect(find.text('작성하기'), findsOneWidget);
  });

  test('최근 3건은 같은 식물의 추가, 수정, 삭제만 반영한다', () async {
    final container = ProviderContainer.test(
      overrides: [useRemoteApiProvider.overrideWithValue(false)],
    );
    final recent = recentMemosProvider('plant-1');
    container.listen(recent, (_, _) {});
    final previous = await container.read(recent.future);
    expect(previous, hasLength(3));
    final list = container.read(memoListProvider.notifier);
    list.addMemo(plantId: 'plant-2', content: '다른 식물');
    expect(await container.read(recent.future), same(previous));
    final memo = list.addMemo(plantId: 'plant-1', content: '추가');
    final updated = await container.read(recent.future);
    expect(updated.map((m) => m.id), [memo.id, previous[0].id, previous[1].id]);
    list.updateMemo(
      plantId: 'plant-1',
      memoId: memo.id,
      content: '수정',
      hasPhoto: true,
    );
    final edited = (await container.read(recent.future)).first;
    expect(edited.content, '수정');
    expect(edited.imageAsset, isNotNull);
    list.deleteMemo(plantId: 'plant-1', memoId: memo.id);
    expect(await container.read(recent.future), previous);
  });
}
