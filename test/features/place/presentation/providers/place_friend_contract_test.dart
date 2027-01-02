import 'dart:convert';
import 'dart:typed_data';

import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/api_client.dart';
import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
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
    await container.read(
      userSearchProvider((
        keyword: '초록',
        session: container.read(userDataSessionProvider),
      )).future,
    );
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

  for (final invalidId in [null, '  ', 123, true]) {
    test('잘못된 검색 ID를 이름이나 다른 필드로 대체하지 않는다 ($invalidId)', () async {
      adapter.users = [
        {
          if (invalidId != null) 'id': invalidId,
          'name': '초록',
          'userId': 'other',
        },
      ];
      await expectLater(search(), throwsA(isA<ApiException>()));
      expect(container.read(placeFriendSearchProvider).result.hasError, isTrue);
      expect(
        container.read(placeFriendSelectionControllerProvider).selectedFriends,
        isEmpty,
      );
      expect(adapter.writes, isEmpty);
    });
  }

  for (final (status, code, message) in [
    (200, null, null),
    (409, 'F202', '이미 이 장소에 참여 중인 친구를 제외해 주세요.'),
    (403, 'F203', '이 장소의 멤버만 친구를 초대할 수 있어요.'),
    (400, 'F204', '초대할 친구를 한 명 이상 선택해 주세요.'),
    (400, 'F205', '장소 정보를 확인할 수 없어요'),
    (400, 'UNKNOWN', '입력 내용을 확인해 주세요.'),
  ]) {
    test('동명이인의 ID를 선택 순서대로 한 번 전송하고 결과를 반영한다 ($status/$code)', () async {
      adapter.status = status;
      adapter.errorCode = code;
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
        container.read(placeFriendRequestControllerProvider).errorMessage,
        message,
      );
      expect(adapter.writes, [
        {
          'path': '/friends/request',
          'body': {
            'receiverNanoId': ['nano-b', 'nano-a'],
            'placeCode': 'aBcDeF',
          },
        },
      ]);
    });
  }

  test('받은 초대를 수락할 때는 POST 본문에, 삭제할 때는 DELETE 경로에 요청 번호를 넣는다', () async {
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
      {'path': '/friends/request/42', 'body': null},
    ]);
  });
}

// 실제 직렬화 결과를 확인하되 외부 계정으로 초대가 나가지 않도록 전송 계층만 교체한다.
class _InviteAdapter implements HttpClientAdapter {
  List<Map<String, Object?>> users = [
    {'id': 'nano-a', 'name': '초록'},
    {'id': 'nano-b', 'name': '초록'},
  ];
  int status = 200;
  String? errorCode;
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
    if (options.method == 'DELETE' && requestStream == null) {
      writes.add({'path': options.path, 'body': null});
      return _json({'success': true, 'result': null}, 200);
    }
    if (options.method != 'POST' || requestStream == null) {
      throw StateError('예상하지 않은 요청: ${options.method} ${options.path}');
    }

    final body = await utf8.decoder.bind(requestStream).join();
    writes.add({'path': options.path, 'body': jsonDecode(body)});
    if (errorCode != null) {
      return _json({'code': errorCode, 'message': 'server detail'}, status);
    }
    return _json({
      'success': true,
      'result': options.path == '/friends/request'
          ? {
              'placeCode': 'aBcDeF',
              'receiverList': ['nano-b', 'nano-a'],
            }
          : null,
    }, status);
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
