import 'dart:async';

import 'package:commonplant_frontend/app/router/submission_route.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../helpers/user_data_session.dart';

void main() {
  for (final action in ['복귀', '같은 프레임에 응답', '계정 전환', '화면 교체']) {
    testWidgets('여러 화면이 겹친 동안 제출 결과는 처음 요청한 화면에서만 처리한다 ($action)', (
      tester,
    ) async {
      final saved = Completer<void>();
      final delivered = <bool>[];
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => Consumer(
              builder: (context, ref, _) => TextButton(
                child: const Text('저장'),
                onPressed: () async {
                  final page = SubmissionRoute(ref);
                  await saved.future;
                  delivered.add(await page.canPresent());
                },
              ),
            ),
          ),
          GoRoute(
            path: '/plants/:id',
            builder: (_, state) => Text("상세 ${state.pathParameters['id']}"),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [authenticatedUserDataSession],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.text('저장')),
        listen: false,
      );
      await tester.tap(find.text('저장'));
      unawaited(router.push<void>('/plants/1'));
      if (action != '같은 프레임에 응답') await tester.pumpAndSettle();
      saved.complete();
      await tester.pumpAndSettle();
      expect(delivered, isEmpty);
      unawaited(router.push<void>('/plants/2'));
      await tester.pumpAndSettle();
      expect(find.text('상세 2'), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      expect(find.text('상세 1'), findsOneWidget);
      expect(delivered, isEmpty);

      if (action == '계정 전환') {
        container.read(userDataSessionProvider.notifier).start();
      }
      if (action == '화면 교체') {
        router.go('/plants/3');
      } else {
        router.pop();
      }
      await tester.pumpAndSettle();
      expect(delivered, [action == '복귀' || action == '같은 프레임에 응답']);
      expect(tester.takeException(), isNull);
    });
  }
}
