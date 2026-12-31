import 'package:commonplant_frontend/app/common_plant_app.dart';
import 'package:commonplant_frontend/app/router/app_router.dart';
import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/memo/domain/entities/plant_memo.dart';
import 'package:commonplant_frontend/features/memo/domain/repositories/memo_repository.dart';
import 'package:commonplant_frontend/features/memo/memo_repository_provider.dart';
import 'package:commonplant_frontend/features/memo/presentation/pages/memo_list_page.dart';
import 'package:commonplant_frontend/shared/widgets/common_edit_delete_popup.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../../helpers/user_data_session.dart';

void main() {
  testWidgets('메모 목록 기본 화면은 피드형 메모와 작성 액션을 표시한다', (tester) async {
    await tester.pumpWidget(_buildMemoListApp('plant-1'));
    await tester.pumpAndSettle();

    expect(find.text('Memo'), findsOneWidget);
    expect(find.text('작성하기'), findsOneWidget);
    expect(find.byTooltip('메모 작성'), findsOneWidget);
    expect(
      tester.getSize(find.widgetWithText(TextButton, '작성하기')).width,
      greaterThanOrEqualTo(80),
    );
    expect(find.text('커먼플랜트'), findsOneWidget);
    expect(find.text('커먼맘'), findsNWidgets(2));
    expect(find.text('커먼 파파'), findsOneWidget);
    expect(find.textContaining('장마여서 물주는 날짜를 조금 늦춤'), findsOneWidget);
  });

  testWidgets('메모 더보기는 수정삭제 메뉴와 삭제 확인 알럿을 표시한다', (tester) async {
    await tester.pumpWidget(_buildMemoListApp('plant-1'));
    await tester.pumpAndSettle();

    final menuButton = find.bySemanticsLabel('메모 메뉴 열기: 커먼플랜트');

    await tester.tap(menuButton);
    await tester.pumpAndSettle();

    expect(find.text('수정하기'), findsOneWidget);
    expect(find.text('삭제하기'), findsOneWidget);
    expect(
      tester.getTopRight(find.byType(CommonEditDeletePopup)).dx,
      closeTo(tester.getTopRight(menuButton).dx, 1),
    );
    expect(
      tester.getTopLeft(find.byType(CommonEditDeletePopup)).dy,
      closeTo(tester.getBottomLeft(menuButton).dy + 4 - 50, 1),
    );

    await tester.tap(find.text('삭제하기'));
    await tester.pumpAndSettle();

    expect(find.text('게시물 삭제'), findsOneWidget);
    expect(find.text('해당 게시물을 삭제하시겠습니까?'), findsOneWidget);

    await tester.tap(find.text('삭제'));
    await tester.pumpAndSettle();

    expect(find.text('커먼플랜트'), findsNothing);
    expect(find.textContaining('장마여서 물주는 날짜를 조금 늦춤'), findsNothing);
  });

  for (final action in ['수정하기', '삭제하기', '삭제']) {
    testWidgets('세션 전환 전 연 메모 $action 동작은 같은 메모가 다시 보여도 무효다', (tester) async {
      final repository = _SessionMemoRepository();
      await tester.pumpWidget(_remoteMemoListApp(repository));
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(MemoListPage)),
      );
      await tester.tap(find.byTooltip('메모 메뉴 열기'));
      await tester.pumpAndSettle();
      if (action == '삭제') {
        await tester.tap(find.text('삭제하기'));
        await tester.pumpAndSettle();
        expect(find.text('게시물 삭제'), findsOneWidget);
      }

      repository.content = '새 세션의 메모';
      container.read(userDataSessionProvider.notifier).start();
      await tester.pumpAndSettle();
      expect(find.text('새 세션의 메모'), findsOneWidget);
      await tester.tap(find.text(action));
      await tester.pumpAndSettle();
      expect(repository.deleteCalls, 0);
      expect(find.text('메모 편집 화면'), findsNothing);
      expect(find.text('게시물 삭제'), findsNothing);
      expect(find.byTooltip('메모 메뉴 열기').hitTestable(), findsOneWidget);
    });
  }

  testWidgets('메모 작성 완료 후 목록으로 돌아와 입력한 메모를 표시한다', (tester) async {
    final router = createAppRouter(
      initialLocation: AppRoutePaths.memoWriteLocation('local-memo-plant'),
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appRouterProvider.overrideWithValue(router)],
        child: const CommonPlantApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '새 잎이 올라왔다');
    await tester.pump();
    await tester.tap(find.text('완료'));
    await tester.pumpAndSettle();

    expect(find.text('Memo'), findsOneWidget);
    expect(find.text('새 잎이 올라왔다'), findsOneWidget);
  });

  testWidgets('마지막 로컬 메모를 삭제하면 빈 상태를 표시한다', (tester) async {
    final router = createAppRouter(
      initialLocation: AppRoutePaths.memoWriteLocation('single-local-memo'),
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appRouterProvider.overrideWithValue(router)],
        child: const CommonPlantApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '삭제될 메모');
    await tester.pump();
    await tester.tap(find.text('완료'));
    await tester.pumpAndSettle();

    expect(find.text('삭제될 메모'), findsOneWidget);

    await tester.tap(find.byTooltip('메모 메뉴 열기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('삭제하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('삭제'));
    await tester.pumpAndSettle();

    expect(find.text('삭제될 메모'), findsNothing);
    expect(find.text('아직 작성된 메모가 없어요'), findsOneWidget);
    expect(find.text('식물의 변화를 메모로 남겨보세요'), findsOneWidget);
  });
}

Widget _buildMemoListApp(String plantId) {
  return ProviderScope(
    child: MaterialApp(home: MemoListPage(plantId: plantId)),
  );
}

Widget _remoteMemoListApp(MemoRepository repository) {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const MemoListPage(plantId: 'plant-remote'),
      ),
      GoRoute(
        path: AppRoutePaths.memoWrite,
        builder: (_, _) => const Scaffold(body: Text('메모 편집 화면')),
      ),
    ],
  );
  addTearDown(router.dispose);
  return ProviderScope(
    overrides: [
      authenticatedUserDataSession,
      useRemoteApiProvider.overrideWithValue(true),
      memoRepositoryProvider.overrideWithValue(repository),
    ],
    child: MaterialApp.router(routerConfig: router),
  );
}

class _SessionMemoRepository extends Fake implements MemoRepository {
  String content = '이전 세션의 메모';
  int deleteCalls = 0;

  @override
  Future<List<PlantMemo>> fetchMemos(String plantId) async => [
    PlantMemo(
      id: 'memo-1',
      author: '작성자',
      content: content,
      createdAt: DateTime(2026, 1, 1),
      mine: true,
    ),
  ];

  @override
  Future<void> deleteMemo(String plantId, String memoId) async {
    deleteCalls++;
  }
}
