import 'dart:async';

import 'package:commonplant_frontend/app/common_plant_app.dart';
import 'package:commonplant_frontend/app/router/app_router.dart';
import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/image/data/gateways/image_selection_gateway.dart';
import 'package:commonplant_frontend/features/image/data/models/selected_image.dart';
import 'package:commonplant_frontend/features/memo/domain/entities/plant_memo.dart';
import 'package:commonplant_frontend/features/memo/domain/repositories/memo_repository.dart';
import 'package:commonplant_frontend/features/memo/memo_repository_provider.dart';
import 'package:commonplant_frontend/features/memo/presentation/providers/memo_delete_controller.dart';
import 'package:commonplant_frontend/features/memo/presentation/providers/memo_list_provider.dart';
import 'package:commonplant_frontend/features/memo/presentation/providers/memo_write_controller.dart';
import 'package:commonplant_frontend/features/memo/presentation/widgets/memo_photo_change_notice.dart';
import 'package:commonplant_frontend/features/onboarding/presentation/providers/onboarding_controller.dart';
import 'package:commonplant_frontend/features/plant/presentation/fixtures/plant_detail_fixture.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_detail_view_provider.dart';
import 'package:commonplant_frontend/shared/widgets/common_photo_add_button.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/form_retry.dart';
import '../../../helpers/image_selection.dart';
import '../../../helpers/test_app.dart';
import '../../../helpers/text_layout.dart';
import '../../../helpers/user_data_session.dart';

void main() {
  testWidgets('메모 작성 실패 안내 중 초안을 바로 다시 저장하고 성공하면 최신 메모를 조회한다', (tester) async {
    final repository = _Repository()..failWrite = true;
    final router = createAppRouter(
      initialLocation: AppRoutePaths.plantDetailLocation('7'),
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(_remotePlantDetailApp(repository, router));
    await tester.pumpAndSettle();
    expect(find.text('나의 기록'), findsOneWidget);
    await tester.ensureVisible(find.text('작성하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('작성하기'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '새로 작성한 기록');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    final button = find.widgetWithText(FilledButton, '완료');
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(repository.writes, 1);
    expect(repository.reads, 1);
    expect(find.text(memoWriteSubmitFailureMessage), findsOneWidget);
    expect(find.text('새로 작성한 기록'), findsOneWidget);
    repository.failWrite = false;
    await tapRetryDuringSnackBar(tester, button);

    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('작성하기'), findsOneWidget);
    expect(find.text('새로 작성한 기록'), findsOneWidget);
    expect(find.text('나의 기록'), findsNothing);
    expect(repository.writes, 2);
    expect(repository.reads, 2);
  });

  Future<void> openMemos(
    WidgetTester tester,
    _Repository repository,
    ImageSelectionGateway gateway, {
    bool edit = true,
  }) async {
    final router = createAppRouter(
      initialLocation: edit
          ? AppRoutePaths.memoWriteLocation('7', memoId: '2')
          : AppRoutePaths.memoListLocation('7'),
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appRouterProvider.overrideWithValue(router),
          onboardingLocalStoreProvider.overrideWithValue(
            TestOnboardingLocalStore(),
          ),
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          memoRepositoryProvider.overrideWithValue(repository),
          imageSelectionGatewayProvider.overrideWithValue(gateway),
        ],
        child: const CommonPlantApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  const keep = '기존 사진은 그대로 유지돼요.';
  const replace = '완료를 누르면 기존 사진이 교체돼요.';
  const remove = '완료를 누르면 기존 사진이 삭제돼요.';
  final restore = find.text('원본으로 되돌리기');
  final change = find.text('사진 교체');
  final clear = find.byTooltip('첨부 사진 삭제');
  final field = find.byType(TextField);
  final notice = find.byType(MemoPhotoChangeNotice);

  for (final reduced in [false, true]) {
    testWidgets('사진 교체·삭제·복구는 최신 안내만 읽고 본문과 커서를 보존한다 (모션 축소 $reduced)', (
      tester,
    ) async {
      await configureTextLayout(tester, scale: 1);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: reduced);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final repo = _Repository();
      await openMemos(
        tester,
        repo,
        FakeImageSelectionGateway(() async => testSelectedImage()),
      );
      expect(find.text(keep), findsOneWidget);
      expect(restore, findsNothing);
      expect(find.byIcon(Icons.broken_image), findsOneWidget);
      const draft = TextEditingValue(
        text: '새 잎을 기다리는 중',
        selection: TextSelection.collapsed(offset: 3),
      );
      await tester.showKeyboard(field);
      tester.testTextInput.updateEditingValue(draft);
      await tester.pumpAndSettle();
      final editable = tester.state<EditableTextState>(
        find.byType(EditableText),
      );
      void expectDraft() {
        expect(
          tester.state<EditableTextState>(find.byType(EditableText)),
          same(editable),
        );
        expect(editable.currentTextEditingValue, draft);
        expect(editable.widget.focusNode.hasFocus, isTrue);
        expect(tester.testTextInput.isVisible, isTrue);
        expect(repo.writes, 0);
      }

      final start = tester.getTopLeft(field).dy;
      await tester.tap(change);
      await tester.pump();
      if (!reduced) await tester.pump(const Duration(milliseconds: 55));
      final opening = tester.getTopLeft(field).dy;
      expect(find.text(keep), reduced ? findsNothing : findsOneWidget);
      expect(find.bySemanticsLabel(keep), findsNothing);
      expect(find.bySemanticsLabel(replace), findsOneWidget);
      expect(find.bySemanticsLabel('첨부된 메모 사진'), findsOneWidget);
      expectDraft();
      await tester.pumpAndSettle();
      final end = tester.getTopLeft(field).dy;
      expect(end, greaterThan(start));
      expect(opening, reduced ? equals(end) : inExclusiveRange(start, end));
      expect(find.semantics.byLabel('원본으로 되돌리기'), findsOne);
      final button = tester.element(restore);
      final bounds = tester.getRect(restore);

      await tester.tap(clear);
      await tester.pump();
      if (!reduced) await tester.pump(const Duration(milliseconds: 55));
      expect(find.bySemanticsLabel(remove), findsOneWidget);
      expect(find.bySemanticsLabel(replace), findsNothing);
      expect(tester.element(restore), same(button));
      expect(tester.getRect(restore), bounds);
      expect(tester.getTopLeft(field).dy, end);
      expectDraft();
      await tester.pumpAndSettle();
      await tester.tap(restore);
      await tester.pump();
      if (!reduced) {
        await tester.pump(const Duration(milliseconds: 55));
        expect(tester.getTopLeft(field).dy, inExclusiveRange(start, end));
        expect(
          tester
              .widget<TextButton>(find.widgetWithText(TextButton, '원본으로 되돌리기'))
              .onPressed,
          isNull,
        );
      } else {
        expect(restore, findsNothing);
        expect(tester.getTopLeft(field).dy, start);
      }
      expect(find.bySemanticsLabel(remove), findsNothing);
      expect(find.bySemanticsLabel(keep), findsOneWidget);
      expect(find.semantics.byLabel('원본으로 되돌리기'), findsNothing);
      expect(restore.hitTestable(), findsNothing);
      expect(find.byIcon(Icons.broken_image), findsOneWidget);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(field).dy, start);
      expect(restore, findsNothing);
      expectDraft();
    });
  }

  testWidgets('사진을 빠르게 여러 번 교체하고 지워도 마지막 안내와 복구 버튼 한 개만 남는다', (tester) async {
    final repo = _Repository();
    await openMemos(
      tester,
      repo,
      FakeImageSelectionGateway(() async => testSelectedImage()),
    );
    for (final target in [change, clear, restore, change, clear]) {
      await tester.tap(target);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 45));
      expect(
        find.descendant(of: notice, matching: find.byType(TextButton)),
        findsOneWidget,
      );
    }
    expect(find.bySemanticsLabel(remove), findsOneWidget);
    expect(find.bySemanticsLabel(keep), findsNothing);
    expect(find.bySemanticsLabel(replace), findsNothing);
    await tester.pumpAndSettle();
    expect(restore, findsOneWidget);
    expect(find.text(keep), findsNothing);
    expect(find.text(replace), findsNothing);
    expect(repo.writes, 0);
  });

  testWidgets('교체 취소와 실패·같은 안내의 재선택은 효과를 반복하지 않고 저장 실패 후에도 초안을 보존한다', (
    tester,
  ) async {
    final repo = _Repository()..failWrite = true;
    var attempt = 0;
    await openMemos(
      tester,
      repo,
      FakeImageSelectionGateway(() async {
        if (++attempt == 1) return null;
        if (attempt == 2) throw const ImageSelectionException('선택 실패');
        return testSelectedImage();
      }),
    );
    void expectStable(String label) {
      final opacity = find.descendant(
        of: notice,
        matching: find.byType(FadeTransition),
      );
      expect(tester.widget<FadeTransition>(opacity).opacity.value, 1);
      expect(find.bySemanticsLabel(label), findsOneWidget);
    }

    expectStable(keep);
    await tester.enterText(field, '사진 초안');
    await tester.pump();
    final original = tester.element(find.text(keep));
    for (var i = 0; i < 2; i++) {
      await tester.tap(change);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expectStable(keep);
      expect(tester.element(find.text(keep)), same(original));
      expect(restore, findsNothing);
      expect(repo.writes, 0);
    }
    expect(find.text('선택 실패'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(change);
    await tester.pumpAndSettle();
    final button = tester.element(restore);
    await tester.tap(change);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expectStable(replace);
    expect(tester.element(restore), same(button));
    expect(repo.writes, 0);

    final submit = find.widgetWithText(FilledButton, '완료');
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(repo.writes, 1);
    expectStable(replace);
    expect(find.text('사진 초안'), findsOneWidget);
    expect(restore.hitTestable(), findsOneWidget);
    expect(find.bySemanticsLabel('첨부된 메모 사진'), findsOneWidget);
    repo.failWrite = false;
    await tapRetryDuringSnackBar(tester, submit);
    expect(repo.writes, 2);
    expect(repo.uploads, hasLength(2));
    expect(repo.key, isNull);
    expect(repo.own, '사진 초안');
  });

  testWidgets('원본 키 누락 안내와 완료 차단은 원본 복구 즉시 돌아온다', (tester) async {
    const error = '기존 사진을 유지할 수 없어요. 다시 열거나 사진을 교체·삭제해 주세요.';
    final repo = _Repository()..missingKey = true;
    await openMemos(
      tester,
      repo,
      FakeImageSelectionGateway(() async => testSelectedImage()),
    );
    final submit = find.widgetWithText(FilledButton, '완료');
    for (final action in [change, clear]) {
      expect(find.bySemanticsLabel(error), findsOneWidget);
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      await tester.tap(action);
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
      expect(find.bySemanticsLabel(error), findsNothing);
      await tester.tap(restore);
      await tester.pump();
      expect(find.bySemanticsLabel(error), findsOneWidget);
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      await tester.pumpAndSettle();
      expect(repo.writes, 0);
    }
  });

  testWidgets('320×640에서 글자 200%와 키보드가 겹쳐도 안내와 되돌리기를 스크롤하고 글을 이어 쓴다', (
    tester,
  ) async {
    await configureTextLayout(tester, scale: 2);
    final repo = _Repository();
    await openMemos(
      tester,
      repo,
      FakeImageSelectionGateway(() async => testSelectedImage()),
    );
    await tester.enterText(field, '메모 수정 중');
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    final submit = find.widgetWithText(FilledButton, '완료');
    expect(tester.getBottomLeft(submit).dy, lessThanOrEqualTo(380));
    for (final (action, message) in [
      (change, replace),
      (clear, remove),
      (restore, keep),
    ]) {
      await tester.ensureVisible(action);
      await tester.pumpAndSettle();
      expect(action.hitTestable(), findsOneWidget);
      await tester.tap(action);
      await tester.pumpAndSettle();
      final text = find.text(message);
      await tester.ensureVisible(text);
      await tester.pumpAndSettle();
      expectFullText(tester, text);
      expect(
        tester.getBottomLeft(text).dy,
        lessThanOrEqualTo(tester.getTopLeft(submit).dy),
      );
      if (message != keep) {
        expectFullText(tester, restore);
        expect(tester.getRect(text).overlaps(tester.getRect(restore)), isFalse);
        expect(tester.getRect(restore).right, lessThanOrEqualTo(300));
      }
      expect(tester.testTextInput.isVisible, isTrue);
      expect(tester.takeException(), isNull);
    }
    await tester.ensureVisible(field);
    await tester.pumpAndSettle();
    expect(field.hitTestable(), findsOneWidget);
    expect(find.text('메모 수정 중'), findsOneWidget);
    tester.testTextInput.enterText('메모 수정 완료');
    await tester.pump();
    expect(find.text('메모 수정 완료'), findsOneWidget);
    expect(repo.writes, 0);
  });

  testWidgets('원격 목록 재시도, 내 메모 수정, 사진 보존, 삭제 및 신규 작성', (tester) async {
    final repository = _Repository()..failRead = true;
    final gateway = FakeImageSelectionGateway(() async => testSelectedImage());
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await openMemos(tester, repository, gateway, edit: false);
    expect(find.text('메모를 불러오지 못했어요.'), findsOneWidget);
    expect(find.text('커먼플랜트'), findsNothing);
    repository.failRead = false;
    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();
    expect(find.text('나의 기록'), findsOneWidget);
    expect(find.text('공유 기록'), findsOneWidget);
    expect(find.byIcon(Icons.more_horiz), findsOneWidget);
    await tester.tap(find.byIcon(Icons.more_horiz));
    await tester.pumpAndSettle();
    await tester.tap(find.text('수정하기'));
    await tester.pumpAndSettle();
    expect(find.text('메모 수정'), findsOneWidget);
    expect(find.text('기존 사진은 그대로 유지돼요.'), findsOneWidget);
    expect(find.byTooltip('첨부 사진 삭제'), findsOneWidget);
    await tester.tap(find.text('사진 교체'));
    await tester.pumpAndSettle();
    expect(find.text('완료를 누르면 기존 사진이 교체돼요.'), findsOneWidget);
    expect(find.bySemanticsLabel('첨부된 메모 사진'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('계속 작성'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('첨부된 메모 사진'), findsOneWidget);
    await tester.tap(find.byTooltip('첨부 사진 삭제'));
    await tester.pumpAndSettle();
    expect(find.text('완료를 누르면 기존 사진이 삭제돼요.'), findsOneWidget);
    expect(repository.writes, 0);
    await tester.tap(find.text('원본으로 되돌리기'));
    await tester.pumpAndSettle();
    expect(find.text('기존 사진은 그대로 유지돼요.'), findsOneWidget);
    expect(find.text('나의 기록'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '새로운 기록');
    await tester.pump();
    repository.failWrite = true;
    final button = find.widgetWithText(FilledButton, '완료');
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(repository.writes, 1);
    expect(find.text(memoWriteSubmitFailureMessage), findsOneWidget);
    expect(find.text('새로운 기록'), findsOneWidget);
    repository.failWrite = false;
    await tapRetryDuringSnackBar(tester, button);
    expect(repository.writes, 2);
    expect(find.byType(SnackBar), findsNothing);
    expect(repository.key, 'original');
    expect(repository.savedId, '2');
    expect(find.text('새로운 기록'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.more_horiz));
    await tester.pumpAndSettle();
    await tester.tap(find.text('삭제하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('삭제'));
    await tester.pumpAndSettle();
    expect(find.text('새로운 기록'), findsNothing);
    expect(find.text('공유 기록'), findsOneWidget);
    expect(find.byIcon(Icons.more_horiz), findsNothing);
    await tester.tap(find.text('작성하기'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('사진 추가'), findsOneWidget);
    await tester.tap(find.byType(CommonPhotoAddButton));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('첨부된 메모 사진'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '새 메모');
    await tester.pump();
    await tester.tap(find.text('완료'));
    await tester.pumpAndSettle();
    expect(repository.savedId, isNull);
    expect(repository.uploads.single.filename, 'photo.png');
    expect(repository.key, isNull);
    expect(find.text('새 메모'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final fails in [false, true]) {
    testWidgets(
      '메모 삭제 중 목록 이탈을 막고 ${fails ? '실패하면 원래 메모를 유지한다' : '성공하면 최근 메모까지 갱신한다'}',
      (tester) async {
        final repository = _Repository()..deleteBarrier = Completer<void>();
        final router = createAppRouter(
          initialLocation: AppRoutePaths.plantDetailLocation('7'),
        );
        addTearDown(router.dispose);
        await tester.pumpWidget(_remotePlantDetailApp(repository, router));
        await tester.pumpAndSettle();
        final all = find.bySemanticsLabel('메모 전체보기');
        await tester.ensureVisible(all);
        await tester.pumpAndSettle();
        await tester.tap(all);
        await tester.pumpAndSettle();
        expect(repository.reads, 2);
        final back = tester.getCenter(find.byIcon(Icons.arrow_back_ios_new));
        final write = tester.getCenter(find.text('작성하기'));
        final fab = tester.getCenter(find.byTooltip('메모 작성'));
        final menu = find.byIcon(Icons.more_horiz);
        await tester.tap(menu);
        await tester.pumpAndSettle();
        await tester.tap(find.text('삭제하기'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('삭제'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(repository.deletes, 1);
        expect(find.text('게시물 삭제'), findsNothing);
        expect(find.bySemanticsLabel('메모 삭제 중'), findsOneWidget);
        expect(find.byIcon(Icons.arrow_back_ios_new), findsNothing);
        for (final target in [tester.getCenter(menu), write, fab, back]) {
          await tester.tapAt(target);
          await tester.pump();
          expect(router.state.uri.path, AppRoutePaths.memoListLocation('7'));
          expect(find.text('수정하기'), findsNothing);
        }
        await tester.binding.handlePopRoute();
        await tester.pump();
        expect(router.state.uri.path, AppRoutePaths.memoListLocation('7'));
        expect(repository.reads, 2);
        if (fails) {
          repository.deleteBarrier!.completeError(StateError('삭제 실패'));
        } else {
          repository.deleteBarrier!.complete();
        }
        await tester.pumpAndSettle();
        expect(router.state.uri.path, AppRoutePaths.memoListLocation('7'));
        expect(find.bySemanticsLabel('메모 삭제 중'), findsNothing);
        expect(find.byTooltip('메모 작성').hitTestable(), findsOneWidget);
        expect(find.text('나의 기록'), fails ? findsOneWidget : findsNothing);
        expect(find.text('공유 기록'), findsOneWidget);
        if (fails) {
          expect(find.text('메모를 삭제하지 못했어요.'), findsOneWidget);
          await tester.tap(menu);
          await tester.pumpAndSettle();
          expect(find.text('삭제하기'), findsOneWidget);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
        }
        await tester.tap(find.byIcon(Icons.arrow_back_ios_new));
        await tester.pumpAndSettle();
        expect(router.state.uri.path, AppRoutePaths.plantDetailLocation('7'));
        expect(find.text('나의 기록'), fails ? findsOneWidget : findsNothing);
        expect(repository.reads, fails ? 2 : 4);
        expect(repository.deletes, 1);
      },
    );
  }

  test('다른 사람의 메모는 직접 접근해도 수정과 삭제를 차단한다', () async {
    final repo = _Repository();
    final container = _container(repo);
    const key = (plantId: '7', memoId: '1');
    final edit = memoWriteControllerProvider(key);
    container.listen(edit, (_, _) {});
    container.listen(memoFeedProvider('7'), (_, _) {});
    await container.read(memoFeedProvider('7').future);
    await expectLater(
      container.read(memoEditProvider(key).future),
      throwsStateError,
    );
    await container.pump();
    expect(container.read(edit).loadFailed, isTrue);
    expect(await container.read(edit.notifier).submit(), isFalse);
    await container
        .read(memoDeleteControllerProvider('7').notifier)
        .remove('1');
    expect(repo.writes, 0);
    expect(repo.deletes, 0);
  });

  test('서버 실패 후 초안을 보존하고 재시도 성공 시에만 목록과 미리보기를 갱신한다', () async {
    final repo = _Repository()..failWrite = true;
    final container = _container(repo);
    final edit = memoWriteControllerProvider((plantId: '7', memoId: null));
    container.listen(edit, (_, _) {});
    container.listen(memoFeedProvider('7'), (_, _) {});
    container.listen(recentMemosProvider('7'), (_, _) {});
    await container.read(memoFeedProvider('7').future);
    await container.read(recentMemosProvider('7').future);
    final controller = container.read(edit.notifier);
    controller.updateContent('가' * 201);
    expect(await controller.submit(), isFalse);
    controller.updateContent('저장할 내용');
    expect(await controller.submit(), isFalse);
    expect(container.read(edit).content, '저장할 내용');
    expect(container.read(edit).canSubmit, isTrue);
    expect(repo.reads, 2);
    repo.failWrite = false;
    expect(await controller.submit(), isTrue);
    expect(
      (await container.read(memoFeedProvider('7').future)).first.content,
      '저장할 내용',
    );
    expect(
      (await container.read(recentMemosProvider('7').future)).first.content,
      '저장할 내용',
    );
    expect(repo.reads, 4);
  });

  test('원본 사진의 키가 없으면 수정 요청을 보내지 않는다', () async {
    final repo = _Repository()..missingKey = true;
    final container = _container(repo);
    const key = (plantId: '7', memoId: '2');
    final form = memoWriteControllerProvider(key);
    container.listen(form, (_, _) {});
    await container.read(memoEditProvider(key).future);
    await container.pump();
    final controller = container.read(form.notifier);
    controller.updateContent('수정');
    expect(container.read(form).missingImageKey, isTrue);
    expect(await controller.submit(), isFalse);
    expect(repo.writes, 0);
    controller.removePhoto();
    expect(await controller.submit(), isTrue);
    expect(repo.key, isNull);
    expect(repo.uploads, isEmpty);
  });

  test('사진 교체를 취소하거나 실패하면 원본이 유지되고 재시도에는 새 스트림을 보낸다', () async {
    final repo = _Repository();
    var attempt = 0;
    final gateway = FakeImageSelectionGateway(() async {
      if (++attempt == 1) return null;
      if (attempt == 2) throw const ImageSelectionException('선택 실패');
      return testSelectedImage();
    });
    final container = _container(repo, gateway: gateway);
    const key = (plantId: '7', memoId: '2');
    final form = memoWriteControllerProvider(key);
    container.listen(form, (_, _) {});
    await container.read(memoEditProvider(key).future);
    await container.pump();
    final controller = container.read(form.notifier);
    expect(await controller.selectPhoto(), isNull);
    expect(container.read(form).keepsOriginal, isTrue);
    expect(await controller.selectPhoto(), '선택 실패');
    expect(container.read(form).keepsOriginal, isTrue);
    await controller.selectPhoto();
    expect(container.read(form).keepsOriginal, isFalse);
    repo.failWrite = true;
    expect(await controller.submit(), isFalse);
    expect(container.read(form).selectedImage, isNotNull);
    repo.failWrite = false;
    expect(await controller.submit(), isTrue);
    expect(repo.savedId, '2');
    expect(repo.key, isNull);
    expect(repo.uploads, hasLength(2));
    expect(repo.uploads.first, isNot(same(repo.uploads.last)));
    expect(repo.uploads.last.length, testSelectedImage().bytes.length);
  });

  test('기존 사진 삭제는 저장 시에만 파일과 키를 함께 생략한다', () async {
    final repo = _Repository();
    final container = _container(repo);
    const key = (plantId: '7', memoId: '2');
    final form = memoWriteControllerProvider(key);
    container.listen(form, (_, _) {});
    await container.read(memoEditProvider(key).future);
    await container.pump();
    final controller = container.read(form.notifier);
    controller.removePhoto();
    expect(repo.writes, 0);
    expect(container.read(form).canRestorePhoto, isTrue);
    expect(await controller.submit(), isTrue);
    expect(repo.savedId, '2');
    expect(repo.key, isNull);
    expect(repo.uploads, isEmpty);
  });

  test('선택 도중 중복 선택·저장을 차단하고 계정 변경 전 사진을 폐기한다', () async {
    final repo = _Repository();
    final photo = Completer<SelectedImage?>();
    final gateway = FakeImageSelectionGateway(() => photo.future);
    final container = _container(repo, gateway: gateway);
    final form = memoWriteControllerProvider((plantId: '7', memoId: null));
    container.listen(form, (_, _) {});
    final controller = container.read(form.notifier);
    controller.updateContent('이전 계정');
    final pending = controller.selectPhoto();
    await controller.selectPhoto();
    expect(gateway.calls, 1);
    expect(await controller.submit(), isFalse);
    container.read(userDataSessionProvider.notifier).start();
    await container.pump();
    photo.complete(testSelectedImage());
    await pending;
    expect(repo.writes, 0);
    expect(container.read(form).selectedImage, isNull);
    expect(container.read(form).isPicking, isFalse);
    expect(container.read(form).content, isEmpty);
  });

  test('중복 전송 및 계정 전환 후 늦은 저장 결과를 무시한다', () async {
    final repo = _Repository()..barrier = Completer<void>();
    final container = _container(repo);
    final form = memoWriteControllerProvider((plantId: '7', memoId: null));
    container.listen(form, (_, _) {});
    final controller = container.read(form.notifier);
    controller.updateContent('계정 A');
    final first = controller.submit();
    expect(await controller.submit(), isFalse);
    expect(repo.writes, 1);
    container.read(userDataSessionProvider.notifier).start();
    await container.pump();
    repo.barrier!.complete();
    expect(await first, isFalse);
    expect(container.read(form).content, isEmpty);
    expect(container.read(form).isSubmitting, isFalse);
  });
}

Widget _remotePlantDetailApp(
  _Repository repository,
  RouterConfig<Object> router,
) {
  return ProviderScope(
    overrides: [
      authenticatedUserDataSession,
      useRemoteApiProvider.overrideWithValue(true),
      memoRepositoryProvider.overrideWithValue(repository),
      plantDetailViewProvider((
        plantId: '7',
        placeCode: null,
      )).overrideWithValue(AsyncData(plantDetailFixture())),
    ],
    child: MaterialApp.router(routerConfig: router),
  );
}

ProviderContainer _container(
  _Repository repo, {
  ImageSelectionGateway? gateway,
}) {
  final container = ProviderContainer(
    overrides: [
      authenticatedUserDataSession,
      useRemoteApiProvider.overrideWithValue(true),
      memoRepositoryProvider.overrideWithValue(repo),
      if (gateway != null)
        imageSelectionGatewayProvider.overrideWithValue(gateway),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

class _Repository implements MemoRepository {
  bool missingKey = false;
  bool failRead = false;
  bool failWrite = false;
  String? own = '나의 기록';
  String? savedId;
  String? key;
  final uploads = <MultipartFile>[];
  Completer<void>? barrier;
  Completer<void>? deleteBarrier;
  int reads = 0, writes = 0, deletes = 0;
  List<PlantMemo> get items => [
    if (own != null)
      PlantMemo(
        id: '2',
        author: '정원사',
        content: own!,
        createdAt: DateTime(2026, 12, 22),
        mine: true,
        imageKey: missingKey ? null : 'original',
        imageUrl: missingKey ? 'https://example.com/old.jpg' : null,
      ),
    PlantMemo(
      id: '1',
      author: '팀원',
      content: '공유 기록',
      createdAt: DateTime(2026, 12, 21),
      mine: false,
    ),
  ];
  @override
  Future<List<PlantMemo>> fetchMemos(String plantId) async {
    reads++;
    if (failRead) throw StateError('목록 실패');
    return items;
  }

  @override
  Future<List<PlantMemo>> fetchRecentMemos(String plantId) =>
      fetchMemos(plantId);
  @override
  Future<PlantMemo> fetchMemo(String plantId, String memoId) async =>
      items.singleWhere((item) => item.id == memoId);
  @override
  Future<void> saveMemo({
    required String plantId,
    String? memoId,
    required String content,
    String? imageKey,
    MultipartFile? image,
  }) async {
    writes++;
    if (image != null) {
      uploads.add(image);
      await image.finalize().drain<void>();
    }
    if (failWrite) throw StateError('저장 실패');
    await barrier?.future;
    savedId = memoId;
    key = imageKey;
    own = content;
  }

  @override
  Future<void> deleteMemo(String plantId, String memoId) async {
    deletes++;
    await deleteBarrier?.future;
    own = null;
  }
}
