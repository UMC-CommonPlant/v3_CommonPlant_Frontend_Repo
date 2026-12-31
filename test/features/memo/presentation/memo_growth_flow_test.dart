import 'package:commonplant_frontend/app/router/app_router.dart';
import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/features/memo/domain/entities/plant_memo.dart';
import 'package:commonplant_frontend/features/memo/domain/repositories/memo_repository.dart';
import 'package:commonplant_frontend/features/memo/memo_repository_provider.dart';
import 'package:commonplant_frontend/features/memo/presentation/pages/memo_list_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_app.dart';
import '../../../helpers/test_viewport.dart';
import '../../../helpers/user_data_session.dart';

void main() {
  testWidgets('사진 기록은 작성 시각순으로 표시하고 탭을 바꿔도 원본 순서와 조회 횟수를 유지한다', (tester) async {
    configureTestViewport(tester, TestViewports.reference);
    final repository = _MemoRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          memoRepositoryProvider.overrideWithValue(repository),
        ],
        child: const MaterialApp(home: MemoListPage(plantId: '7')),
      ),
    );
    await tester.pumpAndSettle();

    final earlier = find.text('새 잎이 보인다');
    final later = find.text('잎이 펼쳐졌다');
    final textOnly = find.text('물을 줬다');
    await tester.tap(find.text('성장 기록'));
    await tester.pumpAndSettle();
    expect(textOnly, findsNothing);
    expect(
      tester.getTopLeft(later).dy,
      lessThan(tester.getTopLeft(earlier).dy),
    );
    expect(find.text('2026년 12월'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('1')),
        matching: find.text('사진을 불러오지 못했어요.'),
      ),
      findsOneWidget,
    );
    expect(find.byTooltip('메모 메뉴 열기'), findsOneWidget);

    await tester.tap(find.text('전체 메모'));
    await tester.pumpAndSettle();
    expect(textOnly, findsOneWidget);
    expect(
      tester.getTopLeft(earlier).dy,
      lessThan(tester.getTopLeft(later).dy),
    );
    expect(repository.reads, 1);
  });

  testWidgets('성장 기록에서 마지막 사진을 지우면 빈 안내가 나타나고 전체 메모에 글이 남는다', (tester) async {
    configureTestViewport(tester, TestViewports.compactWidth);
    final router = createAppRouter(
      initialLocation: AppRoutePaths.memoListLocation('my-plant'),
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(buildCommonPlantRouterTestApp(router));
    await tester.pumpAndSettle();

    await tester.tap(find.text('작성하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('사진 추가'));
    await tester.enterText(find.byType(TextField), '분갈이를 했다');
    await tester.pumpAndSettle();
    await tester.tap(find.text('완료'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('성장 기록'));
    await tester.pumpAndSettle();
    expect(find.text('분갈이를 했다'), findsOneWidget);

    await tester.tap(find.byTooltip('메모 메뉴 열기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('수정하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('첨부 사진 삭제'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('완료'));
    await tester.pumpAndSettle();
    expect(find.text('첫 사진으로 성장을 기록해 보세요'), findsOneWidget);
    expect(find.text('분갈이를 했다'), findsNothing);
    await tester.tap(find.text('전체 메모'));
    await tester.pumpAndSettle();
    expect(find.text('분갈이를 했다'), findsOneWidget);
  });
}

class _MemoRepository extends Fake implements MemoRepository {
  int reads = 0;

  @override
  Future<List<PlantMemo>> fetchMemos(String plantId) async {
    reads++;
    return [
      PlantMemo(
        id: '3',
        author: '수아',
        content: '새 잎이 보인다',
        createdAt: DateTime(2026, 12, 30, 9),
        mine: false,
        imageUrl: 'https://example.invalid/photo.png',
      ),
      PlantMemo(
        id: '2',
        author: '지수',
        content: '물을 줬다',
        createdAt: DateTime(2026, 12, 31),
        mine: true,
      ),
      PlantMemo(
        id: '1',
        author: '지수',
        content: '잎이 펼쳐졌다',
        createdAt: DateTime(2026, 12, 30, 15),
        mine: true,
        imageKey: 'leaf',
      ),
    ];
  }
}
