import 'dart:typed_data';

import 'package:commonplant_frontend/app/common_plant_app.dart';
import 'package:commonplant_frontend/app/router/app_router.dart';
import 'package:commonplant_frontend/app/router/route_paths.dart';
import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/api_client.dart';
import 'package:commonplant_frontend/core/network/auth_token_store.dart';
import 'package:commonplant_frontend/features/login/data/gateways/social_auth_credential_gateway.dart';
import 'package:commonplant_frontend/features/login/presentation/providers/auth_session_controller.dart';
import 'package:commonplant_frontend/features/onboarding/presentation/providers/onboarding_controller.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_app.dart';

const _leave = 'DELETE /place/leave';
const _delete = 'DELETE /users';
const _get = 'GET /users';
const _success = '{"success":true,"status":200,"result":null}';
const _active =
    '{"success":true,"status":200,"result":{"id":"active-user","name":"사용자"}}';

void main() {
  for (final (label, body) in [
    ('실패 플래그', '{"success":false}'),
    ('대체 실패 플래그', '{"isSuccess":false}'),
    ('HTML', '<html>error</html>'),
    ('깨진 JSON', '{"success":'),
    ('빈 본문', ''),
  ]) {
    testWidgets('장소 나가기 200 $label 이후 계정 삭제를 막고 장소부터 다시 시도한다', (tester) async {
      final server = _Server([
        _response(body),
        _response(_success),
        _response(_success),
      ]);
      final container = await _submitWithdrawal(tester, server);
      expect(server.requests, [_leave]);
      _expectRetry(container, server);
      await _tap(tester, '다시 시도');
      expect(server.requests, [_leave, _leave, _delete]);
      _expectSignedOut(container, server);
    });

    testWidgets('계정 삭제 200 $label 이후 조회만 하고 수동 재시도 시 활성 계정을 재확인한다', (
      tester,
    ) async {
      final server = _Server([
        _response(_success),
        _response(body),
        _response(_active),
        _response(_active),
        _response(_success),
      ]);
      final container = await _submitWithdrawal(tester, server);
      expect(server.requests, [_leave, _delete, _get]);
      _expectRetry(container, server);
      expect(find.textContaining('계정이 아직 남아 있어요.'), findsOneWidget);
      await _tap(tester, '다시 시도');
      expect(server.requests, [_leave, _delete, _get, _get, _delete]);
      _expectSignedOut(container, server);
    });
  }

  testWidgets('계정 삭제 결과가 불명확해도 최초 조회가 404 U101이면 재삭제 없이 종료한다', (tester) async {
    final server = _Server([
      _response(_success),
      _response('<html>error</html>'),
      _response('{"code":"U101"}', status: 404),
    ]);
    final container = await _submitWithdrawal(tester, server);
    expect(server.requests, [_leave, _delete, _get]);
    _expectSignedOut(container, server);
  });

  testWidgets('확인 실패나 일반 404는 세션을 유지하고 404 U101만 삭제 완료로 처리한다', (tester) async {
    final server = _Server([
      _response(_success),
      _response('{"success":false}'),
      _response('{}'),
      _response('{"success":false,"result":{"id":"user","name":"사용자"}}'),
      _response('{"code":"other"}', status: 404),
      _response('{"code":"U101"}', status: 404),
    ]);
    final container = await _submitWithdrawal(tester, server);
    final expected = [_leave, _delete, _get];
    for (var retry = 0; retry < 3; retry++) {
      expect(server.requests, expected);
      _expectRetry(container, server);
      expect(find.textContaining('계정 탈퇴 결과를 확인하지 못했어요.'), findsOneWidget);
      await _tap(tester, '다시 시도');
      expected.add(_get);
    }
    expect(server.requests, expected);
    _expectSignedOut(container, server);
  });

  testWidgets('탈퇴 화면에 다시 들어오면 계정과 장소 정리를 다시 확인한다', (tester) async {
    final server = _Server([
      _response(_success),
      _response('{"success":false}'),
      _response(_active),
      _response('{}'),
      _response(_active),
      _response('{"code":"U101"}', status: 404),
      _response(_success),
      _response(_success),
    ]);
    final container = await _submitWithdrawal(tester, server);
    _expectRetry(container, server);
    await _reenterWithdrawal(tester);
    expect(server.requests, [_leave, _delete, _get, _get]);
    _expectRetry(container, server);
    expect(find.textContaining('모든 장소에서 나갔어요.'), findsNothing);
    await _tap(tester, '다시 시도');
    expect(server.requests, [_leave, _delete, _get, _get, _get, _leave]);
    _expectRetry(container, server);
    await _tap(tester, '다시 시도');
    expect(server.requests, [
      _leave,
      _delete,
      _get,
      _get,
      _get,
      _leave,
      _leave,
      _delete,
    ]);
    _expectSignedOut(container, server);
  });

  testWidgets('재진입 후 이미 탈퇴한 계정이면 장소와 계정 삭제를 반복하지 않는다', (tester) async {
    final server = _Server([
      _response(_success),
      _response(''),
      _response('{}'),
      _response('{"code":"U101"}', status: 404),
    ]);
    final container = await _submitWithdrawal(tester, server);
    _expectRetry(container, server);
    await _reenterWithdrawal(tester);
    expect(server.requests, [_leave, _delete, _get, _get]);
    _expectSignedOut(container, server);
  });
}

void _expectRetry(ProviderContainer container, _Server server) {
  expect(
    container.read(authSessionControllerProvider).requireValue.isAuthenticated,
    isTrue,
  );
  expect(server.tokens.clearCalls, 0);
  expect(find.text('다시 시도'), findsOneWidget);
}

void _expectSignedOut(ProviderContainer container, _Server server) {
  expect(
    container
        .read(authSessionControllerProvider)
        .requireValue
        .isUnauthenticated,
    isTrue,
  );
  expect(server.tokens.clearCalls, 1);
  expect(find.text('카카오로 로그인'), findsOneWidget);
}

Future<void> _tap(WidgetTester tester, String label) async {
  final target = find.text(label);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<ProviderContainer> _submitWithdrawal(
  WidgetTester tester,
  _Server server,
) async {
  final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'))
    ..httpClientAdapter = server;
  addTearDown(dio.close);
  final container = ProviderContainer(
    overrides: [
      useRemoteApiProvider.overrideWithValue(true),
      dioProvider.overrideWithValue(dio),
      authTokenStoreProvider.overrideWithValue(server.tokens),
      socialAuthSessionCleanupProvider.overrideWithValue(() async {}),
      onboardingLocalStoreProvider.overrideWithValue(
        TestOnboardingLocalStore(completed: true),
      ),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const CommonPlantApp(),
    ),
  );
  await tester.pumpAndSettle();
  container.read(appRouterProvider).go(AppRoutePaths.userSettings);
  await tester.pumpAndSettle();
  await _submitFromSettings(tester);
  return container;
}

Future<void> _reenterWithdrawal(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
  await _submitFromSettings(tester);
}

Future<void> _submitFromSettings(WidgetTester tester) async {
  await _tap(tester, '회원탈퇴');
  await _tap(tester, '유의사항을 모두 확인하였습니다.');
  await _tap(tester, '계정 삭제하기');
}

ResponseBody _response(String body, {int status = 200}) =>
    ResponseBody.fromString(
      body,
      status,
      headers: {
        Headers.contentTypeHeader: [
          body.startsWith('<') ? 'text/html' : Headers.jsonContentType,
        ],
      },
    );

class _Server implements HttpClientAdapter {
  _Server(this.responses);

  final tokens = _Tokens();
  final List<ResponseBody> responses;
  final requests = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final endpoint = '${options.method} ${options.path}';
    // 홈의 최초 조회는 탈퇴 요청과 분리한다.
    if (requests.isEmpty && endpoint != _leave && endpoint != _delete) {
      return _response('{}', status: 503);
    }
    requests.add(endpoint);
    return responses.removeAt(0);
  }

  @override
  void close({bool force = false}) {}
}

class _Tokens extends Fake implements AuthTokenStore {
  int clearCalls = 0;

  @override
  Future<String?> readAccessToken() async => clearCalls == 0 ? 'access' : null;

  @override
  Future<String?> readRefreshToken() async =>
      clearCalls == 0 ? 'refresh' : null;

  @override
  Future<void> clear() async => clearCalls++;
}
