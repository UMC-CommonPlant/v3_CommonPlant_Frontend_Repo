import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:commonplant_frontend/core/network/api_client.dart';
import 'package:commonplant_frontend/core/network/auth_interceptor.dart';
import 'package:commonplant_frontend/core/network/auth_session_expiration.dart';
import 'package:commonplant_frontend/core/network/auth_token_store.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final fails in [false, true]) {
    test('동시 요청은 진행 중인 읽기만 공유하고 다음 요청은 토큰을 다시 읽는다 (실패 $fails)', () async {
      final store = _TokenStore()..delayRead = true;
      final container = _container(store);
      container.read(userDataSessionProvider.notifier).start();
      final adapter = _RecordingAdapter();
      final dio = container.read(dioProvider)..httpClientAdapter = adapter;
      final requests = [
        for (final path in ['/users', '/places', '/plants', '/friends'])
          dio.get<Object?>(path),
      ];
      final finished = Future.wait([
        for (final request in requests)
          expectLater(
            request,
            fails ? throwsA(isA<DioException>()) : completes,
          ),
      ]);
      await store.readStarted.future;
      await Future<void>.delayed(Duration.zero);
      expect(adapter.requests, isEmpty);
      if (fails) {
        store.delayedToken.completeError(StateError('읽기 실패'));
      } else {
        store.delayedToken.complete('token-A');
      }
      await finished;
      expect(store.readCalls, 1);
      expect(adapter.requests.length, fails ? 0 : 4);
      for (final request in adapter.requests) {
        expect(request.headers['Authorization'], 'Bearer token-A');
      }

      store
        ..accessToken = 'new-token'
        ..delayRead = false;
      await dio.get<Object?>('/users');
      expect(store.readCalls, 2);
      expect(
        adapter.requests.last.headers['Authorization'],
        'Bearer new-token',
      );
    });
  }

  test('세션 종료 후 늦게 실패한 토큰 읽기는 취소로 처리한다', () async {
    final store = _TokenStore()..delayRead = true;
    final container = _container(store);
    final sessions = container.read(userDataSessionProvider.notifier)..start();
    final adapter = _RecordingAdapter();
    final dio = container.read(dioProvider)..httpClientAdapter = adapter;
    final cancelled = expectLater(
      dio.get<Object?>('/users'),
      throwsA(_cancelled),
    );
    await store.readStarted.future;
    sessions.end();
    store.delayedToken.completeError(StateError('이전 읽기 실패'));
    await cancelled;
    expect(adapter.requests, isEmpty);
  });

  test('활성 세션의 갱신 요청은 기존 Authorization과 token 읽기를 제외한다', () async {
    final store = _TokenStore()..readError = StateError('token read forbidden');
    final container = _container(store);
    container.read(userDataSessionProvider.notifier).start();
    final adapter = _RecordingAdapter();
    final dio = container.read(dioProvider)..httpClientAdapter = adapter;
    dio.options.headers['authorization'] = 'Bearer old-access';

    await dio.post<Object?>(
      '/auth/refresh',
      options: Options(
        headers: {'Authorization': 'Bearer request-access'},
        extra: const {skipAccessTokenExtraKey: true},
      ),
    );

    expect(store.readCalls, 0);
    expect(
      adapter.requests.single.headers.keys.map((key) => key.toLowerCase()),
      isNot(contains('authorization')),
    );
  });

  test('갱신 오류는 자동 만료에서 제외하고 다음 일반 요청은 만료를 알린다', () async {
    final expiredSessions = <UserDataSession>[];
    final container = _container(
      _TokenStore(),
      onSessionExpired: (session) async => expiredSessions.add(session),
    );
    container.read(userDataSessionProvider.notifier).start();
    final activeSession = container.read(userDataSessionProvider);
    final dio = container.read(dioProvider)
      ..httpClientAdapter = _RecordingAdapter(
        responseFactory: () => _errorResponse(statusCode: 401, code: 'A004'),
      );

    await expectLater(
      dio.post<Object?>(
        '/auth/refresh',
        options: Options(extra: const {skipAccessTokenExtraKey: true}),
      ),
      throwsA(isA<DioException>()),
    );
    await Future<void>.delayed(Duration.zero);
    expect(expiredSessions, isEmpty);
    await expectLater(dio.get<Object?>('/users'), throwsA(isA<DioException>()));
    await Future<void>.delayed(Duration.zero);
    expect(expiredSessions, [same(activeSession)]);
  });

  test('인증 전 요청에는 저장된 이전 access token을 첨부하지 않는다', () async {
    final store = _TokenStore();
    final container = _container(store);
    final adapter = _RecordingAdapter();
    final dio = container.read(dioProvider)..httpClientAdapter = adapter;

    await dio.post<Object?>('/auth/login');

    expect(store.readCalls, 0);
    expect(adapter.requests.single.headers['Authorization'], isNull);
  });

  test('토큰 읽기 중 세션이 바뀌면 이전 요청에 B의 토큰을 보내지 않는다', () async {
    final store = _TokenStore()..delayRead = true;
    final container = _container(store);
    container.read(userDataSessionProvider.notifier).start();
    final oldAdapter = _RecordingAdapter();
    final oldDio = container.read(dioProvider)..httpClientAdapter = oldAdapter;
    final pending = oldDio.get<Object?>('/users');
    final cancelled = expectLater(pending, throwsA(_cancelled));
    await store.readStarted.future;

    store
      ..accessToken = 'token-B'
      ..delayRead = false;
    container.read(userDataSessionProvider.notifier).start();
    final newAdapter = _RecordingAdapter();
    final newDio = container.read(dioProvider)..httpClientAdapter = newAdapter;
    store.delayedToken.complete('token-B');
    await cancelled;
    await newDio.get<Object?>('/users');

    expect(oldAdapter.requests, isEmpty);
    expect(oldAdapter.closed, isTrue);
    expect(
      newAdapter.requests.single.headers['Authorization'],
      'Bearer token-B',
    );
  });

  test('이미 전송된 A 요청의 늦은 응답은 취소로 처리하고 B 요청은 정상 완료한다', () async {
    final store = _TokenStore();
    final container = _container(store);
    container.read(userDataSessionProvider.notifier).start();
    final response = Completer<ResponseBody>();
    final oldAdapter = _RecordingAdapter(response: response);
    final oldDio = container.read(dioProvider)..httpClientAdapter = oldAdapter;
    final pending = oldDio.get<Object?>('/users');
    final cancelled = expectLater(pending, throwsA(_cancelled));
    await oldAdapter.started.future;
    expect(
      oldAdapter.requests.single.headers['Authorization'],
      'Bearer token-A',
    );

    store.accessToken = 'token-B';
    container.read(userDataSessionProvider.notifier).start();
    final newAdapter = _RecordingAdapter();
    final newDio = container.read(dioProvider)..httpClientAdapter = newAdapter;
    response.complete(_response());
    await cancelled;
    await newDio.get<Object?>('/users');

    expect(oldAdapter.closed, isTrue);
    expect(
      newAdapter.requests.single.headers['Authorization'],
      'Bearer token-B',
    );
  });

  test('토큰 저장소 읽기 오류도 요청을 남겨두지 않고 Dio 오류로 반환한다', () async {
    final store = _TokenStore()..readError = StateError('storage unavailable');
    final container = _container(store);
    container.read(userDataSessionProvider.notifier).start();
    final adapter = _RecordingAdapter();
    final dio = container.read(dioProvider)..httpClientAdapter = adapter;

    await expectLater(dio.get<Object?>('/users'), throwsA(isA<DioException>()));
    expect(adapter.requests, isEmpty);
  });

  test('활성 세션의 확인된 인증 만료 응답은 세션 종료를 한 번만 요청한다', () async {
    final expiredSessions = <UserDataSession>[];
    final container = _container(
      _TokenStore(),
      onSessionExpired: (session) async => expiredSessions.add(session),
    );
    container.read(userDataSessionProvider.notifier).start();
    final activeSession = container.read(userDataSessionProvider);
    final adapter = _RecordingAdapter(
      responseFactory: () => _errorResponse(statusCode: 401, code: 'A004'),
    );
    final dio = container.read(dioProvider)..httpClientAdapter = adapter;

    await expectLater(dio.get<Object?>('/users'), throwsA(isA<DioException>()));
    await expectLater(
      dio.get<Object?>('/places'),
      throwsA(isA<DioException>()),
    );
    await Future<void>.delayed(Duration.zero);

    expect(expiredSessions, [same(activeSession)]);
  });

  test('확인되지 않은 인증 코드와 상태는 세션을 종료하지 않는다', () async {
    for (final response in <ResponseBody Function()>[
      () => _errorResponse(statusCode: 401, code: 'A001'),
      () => _errorResponse(statusCode: 401),
      () => _errorResponse(statusCode: 403, code: 'A004'),
    ]) {
      final expiredSessions = <UserDataSession>[];
      final container = _container(
        _TokenStore(),
        onSessionExpired: (session) async => expiredSessions.add(session),
      );
      container.read(userDataSessionProvider.notifier).start();
      final dio = container.read(dioProvider)
        ..httpClientAdapter = _RecordingAdapter(responseFactory: response);

      await expectLater(
        dio.get<Object?>('/users'),
        throwsA(isA<DioException>()),
      );
      await Future<void>.delayed(Duration.zero);

      expect(expiredSessions, isEmpty);
    }
  });

  test('계정 전환 뒤 도착한 이전 세션의 인증 만료 응답은 새 세션을 종료하지 않는다', () async {
    final expiredSessions = <UserDataSession>[];
    final container = _container(
      _TokenStore(),
      onSessionExpired: (session) async => expiredSessions.add(session),
    );
    container.read(userDataSessionProvider.notifier).start();
    final response = Completer<ResponseBody>();
    final oldDio = container.read(dioProvider)
      ..httpClientAdapter = _RecordingAdapter(response: response);
    final pending = oldDio.get<Object?>('/users');
    final cancelled = expectLater(pending, throwsA(_cancelled));
    await Future<void>.delayed(Duration.zero);

    container.read(userDataSessionProvider.notifier).start();
    response.complete(_errorResponse(statusCode: 401, code: 'A004'));
    await cancelled;
    await Future<void>.delayed(Duration.zero);

    expect(expiredSessions, isEmpty);
    expect(container.read(userDataSessionProvider).isActive, isTrue);
  });
}

final _cancelled = isA<DioException>().having(
  (error) => error.type,
  'type',
  DioExceptionType.cancel,
);

ProviderContainer _container(
  AuthTokenStore store, {
  AuthSessionExpirationHandler? onSessionExpired,
}) {
  final container = ProviderContainer(
    overrides: [
      authTokenStoreProvider.overrideWithValue(store),
      if (onSessionExpired != null)
        authSessionExpirationHandlerProvider.overrideWithValue(
          onSessionExpired,
        ),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

ResponseBody _response() => ResponseBody.fromString(
  '{}',
  200,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

ResponseBody _errorResponse({required int statusCode, String? code}) {
  return ResponseBody.fromString(
    jsonEncode(<String, Object?>{
      'status': statusCode,
      if (code != null) 'code': code,
      'message': '인증 오류',
      'traceId': 'trace-auth',
    }),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

class _RecordingAdapter implements HttpClientAdapter {
  _RecordingAdapter({this.response, this.responseFactory});

  final Completer<ResponseBody>? response;
  final ResponseBody Function()? responseFactory;
  final started = Completer<void>();
  final requests = <RequestOptions>[];
  bool closed = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (!started.isCompleted) started.complete();
    return response?.future ?? responseFactory?.call() ?? _response();
  }

  @override
  void close({bool force = false}) => closed = true;
}

class _TokenStore implements AuthTokenStore {
  String? accessToken = 'token-A';
  bool delayRead = false;
  Object? readError;
  int readCalls = 0;
  final readStarted = Completer<void>();
  final delayedToken = Completer<String?>();

  @override
  Future<String?> readAccessToken() async {
    readCalls++;
    if (readError != null) throw readError!;
    if (delayRead) {
      if (!readStarted.isCompleted) readStarted.complete();
      return delayedToken.future;
    }
    return accessToken;
  }

  @override
  Future<String?> readRefreshToken() async => 'refresh';

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    this.accessToken = accessToken;
  }

  @override
  Future<void> clear() async => accessToken = null;
}
