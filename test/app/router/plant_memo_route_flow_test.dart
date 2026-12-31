import 'package:commonplant_frontend/app/router/app_router.dart';
import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_app.dart';

void main() {
  testWidgets('plant search에서 식물 등록 정보 입력으로 이동한다', (WidgetTester tester) async {
    final router = createAppRouter(initialLocation: AppRoutePaths.plantSearch);
    addTearDown(router.dispose);

    await tester.pumpWidget(buildCommonPlantRouterTestApp(router));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '몬스테라');
    await tester.pumpAndSettle();
    await tester.tap(find.text('몬스테라 델리오사'));
    await tester.pumpAndSettle();

    expect(find.text('식물 등록 (2/2)'), findsOneWidget);
    expect(find.text('장소 선택'), findsOneWidget);
    expect(find.text('마지막으로 물 준 날짜'), findsOneWidget);
  });

  testWidgets('plant detail에서 식물 수정, 메모 목록, 메모 작성으로 이동한다', (
    WidgetTester tester,
  ) async {
    final router = createAppRouter(
      initialLocation: AppRoutePaths.plantDetailLocation('plant-1'),
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(buildCommonPlantRouterTestApp(router));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('식물 상세 메뉴'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('수정하기'));
    await tester.pumpAndSettle();

    expect(find.text('식물 수정'), findsOneWidget);
    expect(find.text('몬테'), findsOneWidget);
    expect(find.text('완료'), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.bySemanticsLabel('메모 전체보기'));
    await tester.tap(find.bySemanticsLabel('메모 전체보기'));
    await tester.pumpAndSettle();

    expect(find.text('Memo'), findsOneWidget);
    expect(find.text('커먼플랜트'), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('작성하기'));
    await tester.tap(find.text('작성하기'));
    await tester.pumpAndSettle();

    expect(find.text('메모 내용을 입력해 주세요'), findsOneWidget);
  });

  testWidgets('memo list에서 메모 작성과 삭제 dialog를 표시한다', (
    WidgetTester tester,
  ) async {
    final router = createAppRouter(
      initialLocation: AppRoutePaths.memoListLocation('plant-1'),
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(buildCommonPlantRouterTestApp(router));
    await tester.pumpAndSettle();

    await tester.tap(find.text('작성하기'));
    await tester.pumpAndSettle();

    expect(find.text('메모 작성'), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.more_horiz).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('삭제하기'));
    await tester.pumpAndSettle();

    expect(find.text('게시물 삭제'), findsOneWidget);
  });

  Future<void> openMemoList(WidgetTester tester) async {
    final router = createAppRouter(
      initialLocation: AppRoutePaths.memoListLocation('plant-1'),
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(buildCommonPlantRouterTestApp(router));
    await tester.pumpAndSettle();
  }

  testWidgets('새 메모에서 시스템 뒤로가기를 취소하면 초안을 유지하고 상단에서 나가면 폐기한다', (tester) async {
    await openMemoList(tester);
    await tester.tap(find.text('작성하기'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '새 잎이 자랐어요');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('작성을 그만둘까요?'), findsOneWidget);

    await tester.tap(find.text('계속 작성'));
    await tester.pumpAndSettle();
    expect(find.text('새 잎이 자랐어요'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back_ios_new));
    await tester.pumpAndSettle();
    await tester.tap(find.text('나가기'));
    await tester.pumpAndSettle();
    expect(find.text('Memo'), findsOneWidget);
    expect(find.text('새 잎이 자랐어요'), findsNothing);

    await tester.tap(find.text('작성하기'));
    await tester.pumpAndSettle();
    expect(find.text('메모 내용을 입력해 주세요'), findsOneWidget);
  });

  testWidgets('본문 없이 사진만 추가해도 이탈을 확인하고 사진을 지우면 바로 돌아간다', (tester) async {
    await openMemoList(tester);
    await tester.tap(find.text('작성하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('사진 추가'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_back_ios_new));
    await tester.pumpAndSettle();
    await tester.tap(find.text('계속 작성'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('첨부된 메모 사진'), findsOneWidget);

    await tester.tap(find.byTooltip('첨부 사진 삭제'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('작성을 그만둘까요?'), findsNothing);
    expect(find.text('Memo'), findsOneWidget);
  });

  testWidgets('기존 메모는 본문을 원복하면 바로 나가고 사진 삭제를 폐기하면 원본을 유지한다', (tester) async {
    await openMemoList(tester);
    Future<void> editMemo() async {
      await tester.tap(find.byTooltip('메모 메뉴 열기').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('수정하기'));
      await tester.pumpAndSettle();
      expect(find.text('메모 수정'), findsOneWidget);
    }

    await editMemo();
    final field = find.byType(TextField);
    final original = tester.widget<TextField>(field).controller!.text;
    await tester.enterText(field, '다른 내용');
    await tester.pump();
    await tester.enterText(field, original);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_back_ios_new));
    await tester.pumpAndSettle();
    expect(find.text('Memo'), findsOneWidget);

    await editMemo();
    await tester.tap(find.byTooltip('첨부 사진 삭제'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('나가기'));
    await tester.pumpAndSettle();
    await editMemo();
    expect(find.bySemanticsLabel('첨부된 메모 사진'), findsOneWidget);
    expect(tester.widget<TextField>(field).controller!.text, original);
  });
}
