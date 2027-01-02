import 'dart:async';

import 'package:commonplant_frontend/app/router/app_router.dart';
import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/image/data/gateways/image_selection_gateway.dart';
import 'package:commonplant_frontend/features/memo/data/datasources/memo_remote_data_source.dart';
import 'package:commonplant_frontend/features/memo/data/repositories/memo_repository.dart';
import 'package:commonplant_frontend/features/memo/memo_repository_provider.dart';
import 'package:commonplant_frontend/features/memo/presentation/providers/memo_delete_controller.dart';
import 'package:commonplant_frontend/features/memo/presentation/providers/memo_growth_provider.dart';
import 'package:commonplant_frontend/features/memo/presentation/providers/memo_list_provider.dart';
import 'package:commonplant_frontend/features/memo/presentation/providers/memo_write_controller.dart';
import 'package:commonplant_frontend/features/plant/presentation/fixtures/plant_detail_fixture.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_detail_view_provider.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/image_selection.dart';
import '../../../helpers/user_data_session.dart';

const _plant = '7';
final _create = memoWriteControllerProvider((plantId: _plant, memoId: null));
final _feed = memoFeedProvider(_plant);
final _recent = recentMemosProvider(_plant);
final _visible = visibleMemosProvider(_plant);

void main() {
  test('연속 등록 도중 첫 조회가 늦게 끝나도 목록·최근 3건·성장 기록은 최신 상태를 유지한다', () async {
    final source = _MemoSource();
    final container = _watchMemos(source);
    await _expectMemos(container, [], []);
    final delayed = Completer<void>();
    source.readBarrier = delayed;
    await _add(container, '씨앗', photo: true);
    expect(source.delayedReads, 2);
    source.readBarrier = null;
    await _add(container, '물주기');
    await _expectMemos(container, ['물주기', '씨앗'], ['씨앗']);

    delayed.complete();
    await container.pump();
    await _expectMemos(container, ['물주기', '씨앗'], ['씨앗']);
    await _add(container, '새 잎', photo: true);
    await _add(container, '분갈이');
    await _expectMemos(container, ['분갈이', '새 잎', '물주기', '씨앗'], ['새 잎', '씨앗']);

    const target = (plantId: _plant, memoId: '3');
    final edit = memoWriteControllerProvider(target);
    final visit = container.listen(edit, (_, _) {});
    await container.read(memoEditProvider(target).future);
    await container.pump();
    final controller = container.read(edit.notifier);
    controller.updateContent('잎이 펼쳐졌다');
    controller.removePhoto();
    expect(await controller.submit(), isTrue);
    visit.close();
    await _expectMemos(container, ['분갈이', '잎이 펼쳐졌다', '물주기', '씨앗'], ['씨앗']);

    final deletion = memoDeleteControllerProvider(_plant);
    container.listen(deletion, (_, _) {});
    await container.read(deletion.notifier).remove('4');
    await _expectMemos(container, ['잎이 펼쳐졌다', '물주기', '씨앗'], ['씨앗']);
  });

  for (final switched in [false, true]) {
    final outcome = switched ? '새 계정의 캐시를 유지한다' : '목록과 최근 미리보기를 갱신한다';
    test('메모 삭제 도중 목록 화면이 교체돼도 성공하면 $outcome', () async {
      final source = _MemoSource();
      final other = _MemoSource();
      final container = _watchMemos(source, other: other);
      await _add(container, '첫 잎', photo: true);
      await _expectMemos(container, ['첫 잎'], ['첫 잎']);
      source.writeBarrier = Completer<void>();
      final provider = memoDeleteControllerProvider(_plant);
      final visit = container.listen(provider, (_, _) {});
      final pending = container.read(provider.notifier).remove('1');
      expect(source.deletes, 1);
      visit.close();
      await container.pump();
      if (switched) {
        container.read(userDataSessionProvider.notifier).start();
        await _add(container, '새 계정의 잎', photo: true);
      }
      final previous = [switched ? '새 계정의 잎' : '첫 잎'];
      await _expectMemos(container, previous, previous);
      final reads = other.reads;

      source.writeBarrier!.complete();
      await pending;
      await container.pump();
      expect(source.deletes, 1);
      expect(source._items, isEmpty);
      final expected = <String>[if (switched) '새 계정의 잎'];
      await _expectMemos(container, expected, expected);
      expect(other.reads, reads);
      expect(container.exists(provider), isFalse);
    });
  }

  test('첫 사진의 업로드 스트림을 소진한 뒤 실패해도 본문과 사진을 다시 보낼 수 있다', () async {
    final source = _MemoSource()..failUpload = true;
    final container = _watchMemos(source);
    await _expectMemos(container, [], []);
    final form = container.listen(_create, (_, _) {});
    final controller = container.read(_create.notifier);
    controller.updateContent('첫 잎');
    await controller.selectPhoto();
    expect(await controller.submit(), isFalse);
    expect(form.read().content, '첫 잎');
    expect(form.read().selectedImage?.bytes, testSelectedImage().bytes);
    expect(form.read().canSubmit, isTrue);
    await _expectMemos(container, [], []);
    source.failUpload = false;
    expect(await controller.submit(), isTrue);
    expect(source.uploads, [
      testSelectedImage().bytes,
      testSelectedImage().bytes,
    ]);
    await _expectMemos(container, ['첫 잎'], ['첫 잎']);
  });

  test('저장 완료 후 늦은 입력은 완료된 폼을 다시 제출할 수 있게 만들지 않는다', () async {
    final source = _MemoSource();
    final container = _watchMemos(source);
    final visit = container.listen(_create, (_, _) {});
    final controller = container.read(_create.notifier);
    controller.updateContent('한 번만 저장');
    expect(await controller.submit(), isTrue);
    controller.updateContent('늦게 도착한 입력');
    expect(visit.read().content, '한 번만 저장');
    expect(await controller.submit(), isFalse);
    expect(source.writes, 1);
  });

  test('같은 메모를 다시 편집하면 저장된 사진 키를 읽고 미저장 중인 초안은 초기화하지 않는다', () async {
    final source = _MemoSource();
    final container = _watchMemos(source);
    await _add(container, '씨앗', photo: true);
    const target = (plantId: _plant, memoId: '1');
    final edit = memoWriteControllerProvider(target);
    final visit = container.listen(edit, (_, _) {});
    await container.read(memoEditProvider(target).future);
    await container.pump();
    final controller = container.read(edit.notifier);
    expect(visit.read().imageKey, 'photo-1');
    await controller.selectPhoto();
    expect(await controller.submit(), isTrue);
    controller.reopenAfterSave();
    await container.read(memoEditProvider(target).future);
    await container.pump();
    expect(visit.read().imageKey, 'photo-2');
    expect(visit.read().selectedImage, isNull);
    controller.updateContent('추가 입력');
    controller.reopenAfterSave();
    await container.pump();
    expect(visit.read().content, '추가 입력');
    expect(await controller.submit(), isTrue);
    expect(source._items.single['imageKey'], 'photo-2');
    expect(source.writes, 3);
  });

  registerMemoNavigationTests();
}

void registerMemoNavigationTests() {
  for (final flow in _MemoFlow.values) {
    testWidgets(flow.description, (tester) async {
      final failedReopen =
          flow == _MemoFlow.coveredFailure || flow == _MemoFlow.replacedFailure;
      final replaced =
          flow == _MemoFlow.replace ||
          flow == _MemoFlow.reopenReplaced ||
          flow == _MemoFlow.replacedThenCovered ||
          flow == _MemoFlow.replacedFailure;
      final fails = flow == _MemoFlow.failure || failedReopen;
      final coveredTwice =
          flow == _MemoFlow.coveredTwice ||
          flow == _MemoFlow.replacedThenCovered;
      final reopened =
          flow == _MemoFlow.reopenReplaced ||
          flow == _MemoFlow.reopenCovered ||
          coveredTwice ||
          failedReopen;
      final writeAgain = flow == _MemoFlow.nextDraft;
      final source = _MemoSource()..writeBarrier = Completer<void>();
      final router = createAppRouter(
        initialLocation: AppRoutePaths.memoWriteLocation(_plant),
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authenticatedUserDataSession,
            useRemoteApiProvider.overrideWithValue(true),
            imageSelectionGatewayProvider.overrideWithValue(
              FakeImageSelectionGateway(() async => testSelectedImage()),
            ),
            memoRepositoryProvider.overrideWithValue(
              MemoRepositoryImpl(source),
            ),
            plantDetailViewProvider((
              plantId: _plant,
              placeCode: null,
            )).overrideWithValue(AsyncData(plantDetailFixture())),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '새 기록');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      if (failedReopen) {
        await tester.tap(find.bySemanticsLabel('사진 추가'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.widgetWithText(FilledButton, '완료'));
      await tester.pump();
      expect(source.writes, 1);

      final detail = AppRoutePaths.plantDetailLocation(_plant);
      if (replaced) {
        router.go(detail);
      } else {
        // Android 알림과 같은 경로 이동만 모사한다.
        unawaited(router.push<void>(detail));
      }
      await tester.pumpAndSettle();
      expect(find.text('아직 작성된 메모가 없어요'), findsOneWidget);
      if (reopened) {
        unawaited(router.push<void>(AppRoutePaths.memoWriteLocation(_plant)));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(find.byType(TextField), findsOneWidget);
      }
      if (coveredTwice) {
        unawaited(router.push<void>(detail));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
      }
      if (fails) {
        source.writeBarrier!.completeError(StateError('저장 실패'));
      } else {
        source.writeBarrier!.complete();
      }
      await tester.pumpAndSettle();
      if (failedReopen) {
        expect(router.state.uri.path, AppRoutePaths.memoWriteLocation(_plant));
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller!.text,
          '새 기록',
        );
        expect(source.writes, 1);
        expect(find.byTooltip('첨부 사진 삭제'), findsOneWidget);
        expect(find.text(memoWriteSubmitFailureMessage), findsOneWidget);
        ScaffoldMessenger.of(
          tester.element(find.byType(TextField)),
        ).removeCurrentSnackBar();
        unawaited(router.push<void>(detail));
        await tester.pumpAndSettle();
        router.pop();
        await tester.pumpAndSettle();
        expect(find.byType(SnackBar), findsNothing);
        source.writeBarrier = null;
        await tester.tap(find.widgetWithText(FilledButton, '완료'));
        await tester.pumpAndSettle();
        expect(source.writes, 2);
        expect(source.keys.first, isNotEmpty);
        expect(source.keys.last, source.keys.first);
        expect(source.uploads, [
          testSelectedImage().bytes,
          testSelectedImage().bytes,
        ]);
        expect(router.state.uri.path, detail);
        expect(find.text('새 기록'), findsOneWidget);
        expect(find.byType(SnackBar), findsNothing);
        return;
      }
      expect(router.state.uri.path, detail);
      expect(source.writes, 1);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.text('새 기록'), fails ? findsNothing : findsOneWidget);
      expect(
        find.text('아직 작성된 메모가 없어요'),
        fails ? findsOneWidget : findsNothing,
      );
      if (writeAgain || coveredTwice) {
        source.writeBarrier = null;
        await tester.ensureVisible(find.text('작성하기'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('작성하기'));
        await tester.pumpAndSettle();
        expect(router.state.uri.path, AppRoutePaths.memoWriteLocation(_plant));
        final field = find.byType(TextField);
        expect(tester.widget<TextField>(field).controller!.text, isEmpty);
        expect(source.writes, 1);
        await tester.enterText(field, '두 번째 기록');
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, '완료'));
        await tester.pumpAndSettle();
        expect(router.state.uri.path, detail);
        expect(find.text('두 번째 기록'), findsOneWidget);
        expect(find.text('새 기록'), findsOneWidget);
        expect(find.byType(SnackBar), findsNothing);
        expect(source.writes, 2);
        expect(source.keys, everyElement(isNotEmpty));
        expect(source.keys.last, isNot(source.keys.first));
        if (coveredTwice) return;
        await tester.ensureVisible(find.text('작성하기'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('작성하기'));
        await tester.pumpAndSettle();
        expect(tester.widget<TextField>(field).controller!.text, isEmpty);
        await tester.enterText(field, '버릴 기록');
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await tester.tap(find.bySemanticsLabel('사진 추가'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('첨부 사진 삭제'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tester.tap(find.text('나가기'));
        await tester.pumpAndSettle();
        expect(router.state.uri.path, detail);
        await tester.tap(find.text('작성하기'));
        await tester.pumpAndSettle();
        expect(tester.widget<TextField>(field).controller!.text, isEmpty);
        expect(find.byTooltip('첨부 사진 삭제'), findsNothing);
        expect(source.uploads, isEmpty);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(router.state.uri.path, detail);
        expect(source.writes, 2);
      }
      if (!replaced) {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        if (fails) {
          expect(
            router.state.uri.path,
            AppRoutePaths.memoWriteLocation(_plant),
          );
          expect(find.text('새 기록'), findsOneWidget);
          source.writeBarrier = null;
          await tester.tap(find.widgetWithText(FilledButton, '완료'));
          await tester.pumpAndSettle();
        }
        expect(router.state.uri.path, AppRoutePaths.memoListLocation(_plant));
        expect(find.text('새 기록'), findsOneWidget);
        if (writeAgain) {
          expect(find.text('두 번째 기록'), findsOneWidget);
          expect(find.byType(SnackBar), findsNothing);
        }
        expect(source.writes, fails || writeAgain ? 2 : 1);
        await tester.tap(find.text('작성하기'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller!.text,
          isEmpty,
        );
      }
      expect(tester.takeException(), isNull);
    });
  }
}

enum _MemoFlow {
  replacedThenCovered('기존 메모 폼을 교체하고 다음 폼도 가려진 뒤 새 기록을 작성할 수 있다'),
  coveredTwice('첫 메모가 저장될 때 두 번째 작성 폼이 가려져도 새 기록을 작성할 수 있다'),
  coveredFailure('[427] 같은 메모를 겹쳐 열었을 때 실패를 현재 폼에서 알리고 다시 저장할 수 있다'),
  replacedFailure('[427] 같은 메모를 교체 후 다시 열었을 때 실패를 현재 폼에서 알리고 다시 저장할 수 있다'),
  cover('저장 중 알림으로 연 상세를 유지하고 미리보기를 갱신한다'),
  replace('저장 중 작성 폼을 교체해도 현재 상세를 유지하고 미리보기를 갱신한다'),
  failure('다른 화면에서 저장이 실패해도 그 화면에 오류를 표시하지 않고 돌아오면 다시 저장할 수 있다'),
  reopenReplaced('저장 중 작성 폼을 교체하고 다시 열어도 완료된 폼이 남지 않고 미리보기로 돌아간다'),
  reopenCovered('저장 중 가려진 작성 폼과 같은 화면을 열어도 완료된 폼이 남지 않고 미리보기로 돌아간다'),
  nextDraft('첫 저장이 끝난 뒤 알림으로 연 상세에서 새 메모를 작성하면 두 기록이 상세와 목록에 남는다');

  const _MemoFlow(this.description);
  final String description;
}

ProviderContainer _watchMemos(_MemoSource source, {_MemoSource? other}) {
  final container = ProviderContainer.test(
    overrides: [
      authenticatedUserDataSession,
      useRemoteApiProvider.overrideWithValue(true),
      memoRepositoryProvider.overrideWith((ref) {
        final current = requireUserDataSession(ref);
        return MemoRepositoryImpl(
          current.generation == 1 ? source : other ?? source,
        );
      }),
      imageSelectionGatewayProvider.overrideWithValue(
        FakeImageSelectionGateway(() async => testSelectedImage()),
      ),
    ],
  );
  container.listen(_recent, (_, _) {});
  container.listen(_visible, (_, _) {});
  container.read(memoViewProvider(_plant).notifier).select(MemoView.growth);
  return container;
}

Future<void> _expectMemos(
  ProviderContainer container,
  List<String> all,
  List<String> photos,
) async {
  final feed = await container.read(_feed.future);
  final recent = await container.read(_recent.future);
  final growth = container.read(_visible).requireValue;
  expect(feed.map((m) => m.content), all);
  expect(recent.map((m) => m.content), all.take(3));
  expect(growth.map((m) => m.content), photos);
  expect(
    recent.where((m) => m.hasPhoto).map((m) => m.content),
    all.take(3).where(photos.contains),
  );
}

Future<void> _add(
  ProviderContainer container,
  String text, {
  bool photo = false,
}) async {
  final visit = container.listen(_create, (_, _) {});
  expect(visit.read().content, isEmpty);
  final controller = container.read(_create.notifier);
  controller.updateContent(text);
  if (photo) await controller.selectPhoto();
  expect(await controller.submit(), isTrue);
  visit.close();
  await container.pump();
}

class _MemoSource extends Fake implements MemoRemoteDataSource {
  final _items = <Map<String, Object?>>[];
  final keys = <String?>[];
  final uploads = <List<int>>[];
  bool failUpload = false;
  Completer<void>? readBarrier;
  Completer<void>? writeBarrier;
  int delayedReads = 0;
  int reads = 0;
  int writes = 0;
  int deletes = 0;

  @override
  Future<Object?> list(String plantId, int page, int size) async {
    reads++;
    final snapshot = _items.skip(page * size).take(size).toList();
    if (readBarrier case final gate?) {
      delayedReads++;
      await gate.future;
    }
    return {'result': snapshot};
  }

  @override
  Future<Object?> detail(String plantId, String memoId) async => {
    'result': _items.singleWhere((item) => item['memoId'] == memoId),
  };

  @override
  Future<void> save({
    String? idempotencyKey,
    required String plantId,
    String? memoId,
    required String content,
    String? imageKey,
    MultipartFile? image,
  }) async {
    writes++;
    keys.add(idempotencyKey);
    if (image != null) {
      uploads.add(await image.finalize().expand((bytes) => bytes).toList());
      if (failUpload) throw StateError('업로드 실패');
    }
    await writeBarrier?.future;
    final id = memoId ?? writes.toString();
    final item = {
      'memoId': id,
      'writer': {'name': '정원사'},
      'mine': true,
      'createdAt': DateTime.utc(
        2026,
        12,
        31,
        12,
        int.parse(id),
      ).toIso8601String(),
      'content': content,
      'imageKey': image == null ? imageKey : 'photo-$writes',
    };
    if (memoId == null) {
      _items.insert(0, item);
    } else {
      _items[_items.indexWhere((item) => item['memoId'] == memoId)] = item;
    }
  }

  @override
  Future<void> delete(String plantId, String memoId) async {
    deletes++;
    if (writeBarrier case final barrier?) await barrier.future;
    _items.removeWhere((item) => item['memoId'] == memoId);
  }
}
