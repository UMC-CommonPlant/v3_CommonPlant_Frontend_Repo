import 'dart:convert';
import 'dart:typed_data';

import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/api_client.dart';
import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/features/place/presentation/pages/place_friend_add_page.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_friend_request_controller.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_friend_selection_controller.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_invitation_controller.dart';
import 'package:commonplant_frontend/features/user/data/repositories/user_repository.dart';
import 'package:commonplant_frontend/features/user/presentation/providers/user_search_provider.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/user_data_session.dart';

void main() {
  late _InviteAdapter adapter;
  late ProviderContainer container;

  setUp(() {
    adapter = _InviteAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://example.invalid'))
      ..httpClientAdapter = adapter;
    addTearDown(dio.close);
    container = ProviderContainer(
      overrides: [
        authenticatedUserDataSession,
        useRemoteApiProvider.overrideWithValue(true),
        dioProvider.overrideWithValue(dio),
      ],
    );
    addTearDown(container.dispose);
  });

  Future<void> search() async {
    container.listen(placeFriendSearchProvider, (_, _) {});
    container
        .read(placeFriendSelectionControllerProvider.notifier)
        .updateQuery('초록');
    await container.read(userSearchProvider('초록').future);
  }

  test('닉네임 검색의 빈 배열은 빈 결과다', () async {
    adapter.users = [];
    await search();
    expect(
      container.read(placeFriendSearchProvider).result.requireValue,
      isEmpty,
    );
  });

  testWidgets('검색 404 U101은 빈 결과를 표시하고 다른 닉네임을 다시 검색할 수 있다', (tester) async {
    adapter.getError = (404, 'U101');
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: PlaceFriendAddPage()),
      ),
    );
    await tester.enterText(find.byType(TextField), '없는친구');
    await tester.pumpAndSettle();
    expect(find.text('검색 결과가 없어요'), findsOneWidget);
    expect(find.text('다른 닉네임으로 검색해 주세요'), findsOneWidget);
    expect(find.text('다시 시도'), findsNothing);

    adapter.getError = null;
    await tester.enterText(find.byType(TextField), '초록');
    await tester.pumpAndSettle();
    expect(find.text('검색 결과가 없어요'), findsNothing);
    expect(find.byIcon(Icons.radio_button_unchecked), findsNWidgets(2));
  });

  for (final (status, code) in [(404, 'P101'), (404, null), (500, 'U101')]) {
    test('닉네임 검색의 HTTP $status / $code 오류를 유지한다', () async {
      adapter.getError = (status, code);
      await expectLater(
        search(),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'status', status)
              .having((e) => e.code, 'code', code),
        ),
      );
    });
  }

  test('내 정보와 받은 요청의 404 U101은 빈 결과로 바꾸지 않는다', () async {
    adapter.getError = (404, 'U101');
    final failure = throwsA(
      isA<ApiException>().having((e) => e.code, 'code', 'U101'),
    );
    await expectLater(
      container.read(userRepositoryProvider).fetchMe(),
      failure,
    );
    await expectLater(
      container.read(remotePlaceInvitationsProvider.future),
      failure,
    );
  });

  test('검색 결과의 동명이인은 서로 다른 ID로 선택하고 해제한다', () async {
    await search();
    final results = container
        .read(placeFriendSearchProvider)
        .result
        .requireValue;
    final selection = container.read(
      placeFriendSelectionControllerProvider.notifier,
    );
    expect(results.map((friend) => friend.name), ['초록', '초록']);
    selection
      ..toggle(results.first)
      ..toggle(results.last);
    expect(container.read(placeFriendSelectionControllerProvider).selectedIds, {
      'nano-a',
      'nano-b',
    });
    selection.remove(results.first);
    expect(
      container
          .read(placeFriendSelectionControllerProvider)
          .selectedFriends
          .single
          .id,
      'nano-b',
    );
  });

  test('ID가 누락된 검색 결과는 이름으로 대체하거나 선택 목록에 넣지 않는다', () async {
    adapter.users = [
      {'name': '초록'},
    ];
    await expectLater(search(), throwsA(isA<ApiException>()));
    expect(container.read(placeFriendSearchProvider).result.hasError, isTrue);
    expect(
      container.read(placeFriendSelectionControllerProvider).selectedFriends,
      isEmpty,
    );
    expect(adapter.writes, isEmpty);
  });

  for (final status in [200, 400]) {
    test('현행 서버에는 선택한 이름과 장소 코드만 한 번 전송한다 (HTTP $status)', () async {
      adapter.users = [
        {'id': 'nano-a', 'name': '초록'},
        {'id': 'nano-b', 'name': '초록이'},
      ];
      adapter.status = status;
      await search();
      final selection = container.read(
        placeFriendSelectionControllerProvider.notifier,
      );
      final results = container
          .read(placeFriendSearchProvider)
          .result
          .requireValue;
      selection
        ..toggle(results.last)
        ..toggle(results.first);
      final friends = container
          .read(placeFriendSelectionControllerProvider)
          .selectedFriends;
      container.listen(placeFriendRequestControllerProvider, (_, _) {});
      final sent = await container
          .read(placeFriendRequestControllerProvider.notifier)
          .submit(placeCode: ' aBcDeF ', friends: friends);

      expect(sent, status == 200);
      expect(
        container.read(placeFriendRequestControllerProvider).hasError,
        status == 400,
      );
      expect(adapter.writes, [
        {
          'path': '/friends/request',
          'body': {
            'receiverName': ['초록이', '초록'],
            'placeCode': 'aBcDeF',
          },
        },
      ]);
    });
  }

  test('받은 초대의 수락과 삭제는 각각 초대 번호로 수락과 거절을 요청한다', () async {
    container.listen(placeInvitationControllerProvider, (_, _) {});
    final controller = container.read(
      placeInvitationControllerProvider.notifier,
    );
    await controller.accept('first', friendId: 41);
    await controller.delete('second', friendId: 42);
    expect(adapter.writes, [
      {
        'path': '/friends/accept',
        'body': {'friendId': 41},
      },
      {
        'path': '/friends/decline',
        'body': {'friendId': 42},
      },
    ]);
  });
}

// 실제 직렬화 결과를 확인하되 외부 계정으로 초대가 나가지 않도록 전송 계층만 교체한다.
class _InviteAdapter implements HttpClientAdapter {
  List<Map<String, String>> users = [
    {'id': 'nano-a', 'name': '초록'},
    {'id': 'nano-b', 'name': '초록'},
  ];
  int status = 200;
  final writes = <Map<String, Object?>>[];
  (int, String?)? getError;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.method == 'GET' && getError != null) {
      final (status, code) = getError!;
      return _json({'code': code}, status);
    }
    if (options.method == 'GET' &&
        Uri.decodeComponent(options.path) == '/users/초록') {
      return _json({'result': users}, 200);
    }
    if (options.method != 'POST' || requestStream == null) {
      throw StateError('예상하지 않은 요청: ${options.method} ${options.path}');
    }

    final body = await utf8.decoder.bind(requestStream).join();
    writes.add({'path': options.path, 'body': jsonDecode(body)});
    return _json({'isSuccess': status == 200}, status);
  }

  ResponseBody _json(Object body, int code) => ResponseBody.fromString(
    jsonEncode(body),
    code,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  @override
  void close({bool force = false}) {}
}
