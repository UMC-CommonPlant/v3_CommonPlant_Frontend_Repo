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
import '../../../helpers/text_layout.dart';
import '../../../helpers/user_data_session.dart';

Future<void> _selectView(WidgetTester tester, String label) async {
  await tester.tap(find.byTooltip('메모 보기 선택'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('제목 메뉴에서 현재 보기를 확인하고 취소하면 첫 메모 위치가 그대로다', (tester) async {
    configureTestViewport(tester, TestViewports.reference);
    tester.view.padding = const FakeViewPadding(top: 44, bottom: 34);
    addTearDown(tester.view.resetPadding);
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: MemoListPage(plantId: 'plant-1')),
      ),
    );
    await tester.pumpAndSettle();

    final title = find.text('Memo');
    final firstAvatar = find.byType(ClipOval).first;
    expect(
      tester.getCenter(title).dx,
      closeTo(TestViewports.reference.width / 2, 0.5),
    );
    expect(
      tester.getTopLeft(find.byIcon(Icons.keyboard_arrow_down)).dx,
      greaterThanOrEqualTo(tester.getTopRight(title).dx),
    );
    expect(find.text('성장 기록'), findsNothing);
    final firstTop = tester.getTopLeft(firstAvatar).dy;
    expect(firstTop, closeTo(44 + 56 + 16, 0.5));

    await tester.tap(title);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.keyboard_arrow_up), findsOneWidget);
    expect(find.text('성장 기록'), findsOneWidget);
    expect(
      tester.getCenter(find.byIcon(Icons.check)).dy,
      closeTo(tester.getCenter(find.text('전체 메모')).dy, 0.5),
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('전체 메모'), findsNothing);
    expect(find.byIcon(Icons.keyboard_arrow_down), findsOneWidget);
    expect(tester.getTopLeft(firstAvatar).dy, firstTop);
  });

  testWidgets('좁은 화면에서 두 보기 모두 마지막 날짜를 작성 버튼 위로 스크롤할 수 있다', (tester) async {
    await configureTextLayout(tester, scale: 2);
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: MemoListPage(plantId: 'plant-1')),
      ),
    );
    await tester.pumpAndSettle();

    final firstAvatar = find.byType(ClipOval).first;
    final firstTop = tester.getTopLeft(firstAvatar).dy;
    for (final growth in [false, true]) {
      if (growth) {
        await _selectView(tester, '성장 기록');
        expect(find.text('성장 기록'), findsOneWidget);
        expect(find.text('2022년 11월').hitTestable(), findsOneWidget);
        expect(find.text('오늘도 맑음'), findsNothing);
      }
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -4000),
      );
      await tester.pumpAndSettle();
      final date = find.text(growth ? '작성일 2022.11.20' : '2022.11.20').last;
      expect(date.hitTestable(), findsOneWidget);
      expect(
        tester.getBottomLeft(date).dy,
        lessThan(tester.getTopLeft(find.byType(FloatingActionButton)).dy),
      );
      expect(tester.takeException(), isNull);
    }
    await _selectView(tester, '전체 메모');
    expect(tester.getTopLeft(firstAvatar).dy, firstTop);
  });

  testWidgets('빈 목록에서도 성장 기록을 선택하고 다시 전체 메모로 돌아간다', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: MemoListPage(plantId: 'empty')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('아직 작성된 메모가 없어요'), findsOneWidget);
    await _selectView(tester, '성장 기록');
    expect(find.text('첫 사진으로 성장을 기록해 보세요'), findsOneWidget);
    await tester.tap(find.text('성장 기록'));
    await tester.pumpAndSettle();
    expect(
      tester.getCenter(find.byIcon(Icons.check)).dy,
      greaterThan(tester.getCenter(find.text('전체 메모')).dy),
    );
    await tester.tap(find.text('전체 메모'));
    await tester.pumpAndSettle();
    expect(find.text('Memo'), findsOneWidget);
    expect(find.text('아직 작성된 메모가 없어요'), findsOneWidget);
  });

  testWidgets('사진 기록은 작성 시각순으로 표시하고 보기를 바꿔도 원본 순서와 조회 횟수를 유지한다', (
    tester,
  ) async {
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
    await _selectView(tester, '성장 기록');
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

    await _selectView(tester, '전체 메모');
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
    await _selectView(tester, '성장 기록');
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
    await _selectView(tester, '전체 메모');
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
