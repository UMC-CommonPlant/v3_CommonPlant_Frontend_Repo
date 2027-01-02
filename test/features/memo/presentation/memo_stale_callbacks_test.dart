import 'package:commonplant_frontend/app/router/app_router.dart';
import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/image/data/gateways/image_selection_gateway.dart';
import 'package:commonplant_frontend/features/memo/domain/entities/plant_memo.dart';
import 'package:commonplant_frontend/features/memo/domain/repositories/memo_repository.dart';
import 'package:commonplant_frontend/features/memo/memo_repository_provider.dart';
import 'package:commonplant_frontend/features/memo/presentation/pages/memo_write_page.dart';
import 'package:commonplant_frontend/shared/widgets/common_photo_add_button.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/image_selection.dart';
import '../../../helpers/user_data_session.dart';

void main() {
  for (final action in ['본문 입력', '본문 입력과 완료', '사진 추가']) {
    testWidgets('계정이 바뀌면 이전 메모 폼의 $action 콜백을 무시하고 새 초안만 저장한다', (tester) async {
      const plant = '7';
      final write = AppRoutePaths.memoWriteLocation(plant);
      final router = createAppRouter(initialLocation: write);
      addTearDown(router.dispose);
      final repository = _RecordingMemoRepository();
      final gateway = FakeImageSelectionGateway(
        () async => testSelectedImage(),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authenticatedUserDataSession,
            useRemoteApiProvider.overrideWithValue(true),
            memoRepositoryProvider.overrideWithValue(repository),
            imageSelectionGatewayProvider.overrideWithValue(gateway),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(MemoWritePage)),
        listen: false,
      );
      final field = find.byType(TextField);
      final submit = find.widgetWithText(FilledButton, '완료');
      final photo = find.byType(CommonPhotoAddButton);
      await tester.enterText(field, '첫 계정의 초안');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      final oldInput = tester.widget<TextField>(field).onChanged!;
      final oldSubmit = tester.widget<FilledButton>(submit).onPressed!;
      final oldPick = tester.widget<CommonPhotoAddButton>(photo).onTap!;

      // 첫 화면 갱신 전까지 기존 입력기와 버튼의 콜백이 남아 있다.
      container.read(userDataSessionProvider.notifier).start();
      if (action == '사진 추가') {
        oldPick();
      } else {
        oldInput('첫 계정의 마지막 입력');
        if (action == '본문 입력과 완료') oldSubmit();
      }
      await tester.pumpAndSettle();
      expect(repository.writes, isEmpty);
      expect(gateway.calls, 0);
      expect(router.state.uri.path, write);
      expect(tester.widget<TextField>(field).controller!.text, isEmpty);
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      expect(find.byType(SnackBar), findsNothing);

      await tester.tap(photo);
      await tester.pumpAndSettle();
      expect(gateway.calls, 1);
      expect(find.text('사진 교체'), findsOneWidget);
      await tester.enterText(field, '두 번째 계정의 기록');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      // 새 초안이 유효해진 뒤에도 이전 완료 버튼으로는 전송할 수 없다.
      oldSubmit();
      await tester.pumpAndSettle();
      expect(repository.writes, isEmpty);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(repository.writes, ['두 번째 계정의 기록']);
      expect(repository.plantId, plant);
      expect(repository.upload, testSelectedImage().bytes);
      expect(router.state.uri.path, AppRoutePaths.memoListLocation(plant));
      expect(find.text('두 번째 계정의 기록'), findsOneWidget);
    });
  }
}

class _RecordingMemoRepository extends Fake implements MemoRepository {
  final writes = <String>[];
  String? plantId;
  List<int>? upload;

  @override
  Future<void> saveMemo({
    String? idempotencyKey,
    required String plantId,
    String? memoId,
    required String content,
    String? imageKey,
    MultipartFile? image,
  }) async {
    this.plantId = plantId;
    writes.add(content);
    upload = await image?.finalize().expand((bytes) => bytes).toList();
  }

  @override
  Future<List<PlantMemo>> fetchMemos(String plantId) async => [
    for (final text in writes)
      PlantMemo(
        id: '1',
        author: '정원사',
        content: text,
        createdAt: DateTime.utc(2026, 12, 31),
        mine: true,
      ),
  ];
}
