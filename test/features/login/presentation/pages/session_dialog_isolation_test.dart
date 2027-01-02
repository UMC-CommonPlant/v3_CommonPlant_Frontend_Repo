import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/image/data/gateways/image_selection_gateway.dart';
import 'package:commonplant_frontend/features/memo/presentation/pages/memo_write_page.dart';
import 'package:commonplant_frontend/features/memo/presentation/providers/memo_write_controller.dart';
import 'package:commonplant_frontend/features/place/presentation/pages/place_form_page.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_form_controller.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_form_edit_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/pages/plant_form_page.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_form_edit_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../../helpers/image_selection.dart';
import '../../../../helpers/user_data_session.dart';

void main() {
  for (final action in ['기본 이미지로 변경', '앨범에서 사진 선택']) {
    testWidgets('다른 계정으로 바뀌면 열린 장소 사진 메뉴의 선택을 무시한다 ($action)', (tester) async {
      final picker = FakeImageSelectionGateway(() async => testSelectedImage());
      final container = ProviderContainer.test(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          imageSelectionGatewayProvider.overrideWithValue(picker),
          placeFormEditInfoProvider('shared').overrideWithValue(
            AsyncData(
              PlaceFormEditInfo(
                id: 'shared',
                name: '공동 장소',
                address: '서울',
                localImageBytes: testSelectedImage().bytes,
              ),
            ),
          ),
        ],
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: PlaceFormPage(placeId: 'shared')),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('사진 교체'));
      await tester.pumpAndSettle();
      container.read(userDataSessionProvider.notifier).start();
      await tester.pumpAndSettle();
      await tester.tap(find.text(action));
      await tester.pumpAndSettle();

      final state = container.read(placeFormControllerProvider('shared'));
      expect(state.hasExistingImage, isTrue);
      expect(state.useDefaultImage, isFalse);
      expect(state.selectedImage, isNull);
      expect(picker.calls, 0);
      expect(find.bySemanticsLabel('사진 교체'), findsOneWidget);
    });
  }

  testWidgets('이전 세션에서 열었던 달력은 새 계정의 물주기 날짜를 바꾸지 않는다', (tester) async {
    final container = ProviderContainer.test(
      overrides: [
        authenticatedUserDataSession,
        useRemoteApiProvider.overrideWithValue(true),
        plantFormEditInfoProvider(
          '1',
        ).overrideWithValue(const AsyncData(PlantEditInfo(name: '초록이'))),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: PlantFormPage(plantId: '1', placeId: 'shared'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('날짜 선택'));
    await tester.tap(find.text('날짜 선택'));
    await tester.pumpAndSettle();
    final calendar = tester.widget<CalendarDatePicker>(
      find.byType(CalendarDatePicker),
    );
    calendar.onDateChanged(DateTime(2024, 2, 29));
    container.read(userDataSessionProvider.notifier).start();
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(find.text('날짜 선택'), findsOneWidget);
    expect(find.text('2024. 02. 29'), findsNothing);
  });

  testWidgets('이전 세션의 메모 작성 중단 확인은 새 초안을 닫지 않는다', (tester) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const MemoWritePage(plantId: '1'),
        ),
        GoRoute(
          path: AppRoutePaths.memoListLocation('1'),
          builder: (_, _) => const Text('목록'),
        ),
      ],
    );
    addTearDown(router.dispose);
    final container = ProviderContainer.test(
      overrides: [
        authenticatedUserDataSession,
        useRemoteApiProvider.overrideWithValue(true),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '이전 메모');
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('작성을 그만둘까요?'), findsOneWidget);

    container.read(userDataSessionProvider.notifier).start();
    await tester.pump();
    final form = memoWriteControllerProvider((plantId: '1', memoId: null));
    expect(container.read(form).content, isEmpty);
    container.read(form.notifier).updateContent('새 초안');
    await tester.pump();
    await tester.tap(find.text('나가기'));
    await tester.pumpAndSettle();
    expect(find.text('새 초안'), findsOneWidget);
    expect(find.text('목록'), findsNothing);
  });
}
