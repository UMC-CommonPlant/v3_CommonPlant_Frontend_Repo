import 'dart:convert';
import 'dart:typed_data';

import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/api_client.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/friend/data/dtos/friend_requests.dart';
import 'package:commonplant_frontend/features/friend/data/repositories/friend_repository.dart';
import 'package:commonplant_frontend/features/image/data/gateways/image_selection_gateway.dart';
import 'package:commonplant_frontend/features/memo/memo_repository_provider.dart';
import 'package:commonplant_frontend/features/memo/presentation/providers/memo_write_controller.dart';
import 'package:commonplant_frontend/features/place/presentation/models/place_friend_profile.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_form_controller.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_friend_request_controller.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_form_controller.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_form_state.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_registration_place_provider.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/image_selection.dart';

void main() {
  late _Adapter server;
  late ProviderContainer container;

  setUp(() {
    server = _Adapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://example.invalid'))
      ..httpClientAdapter = server;
    container = ProviderContainer(
      overrides: [
        useRemoteApiProvider.overrideWithValue(true),
        dioProvider.overrideWithValue(dio),
        imageSelectionGatewayProvider.overrideWithValue(
          FakeImageSelectionGateway(() async => testSelectedImage()),
        ),
      ],
    );
    addTearDown(dio.close);
    addTearDown(container.dispose);
    container.read(userDataSessionProvider.notifier).start();
  });

  test('장소 응답 유실 뒤 같은 키로 원래 코드를 받고 다음 등록에는 새 키를 보낸다', () async {
    final form = placeFormControllerProvider(null);
    container.listen(form, (_, _) {});
    final controller = container.read(form.notifier)
      ..updateName('온실')
      ..updateAddress('서울');

    expect(await controller.submit(), isNull);
    server.loseResponse = false;
    controller.updateName(' 온실 ');
    expect((await controller.submit())?.placeCode, 'P1');
    expect((await controller.submit())?.placeCode, 'P2');

    server.expectKeys('/place/create', [0, 0, 1]);
  });

  test('식물은 소속 재조회 뒤에도 키를 유지하고 물주기 날짜가 바뀌면 교체한다', () async {
    final form = plantFormControllerProvider(
      const PlantFormArgs(initialPlantName: '나무'),
    );
    container.listen(form, (_, _) {});
    await container.read(plantRegistrationPlaceProvider.future);
    await container.pump();
    final controller = container.read(form.notifier);

    expect(await controller.submit(), isNull);
    expect(await controller.submit(), isNull);
    controller.updateLastWateredDate(DateTime(2026, 1, 1));
    server.loseResponse = false;
    expect(await controller.submit(), isNotNull);

    server.expectKeys('/plants', [0, 0, 1]);
    expect(server.otherMethods, everyElement('GET'));
    expect(server.otherMethods, hasLength(4));
  });

  test('메모는 사진을 재전송하고 사진 삭제와 본문 변경은 새 제출로 구분한다', () async {
    final form = memoWriteControllerProvider((plantId: '7', memoId: null));
    container.listen(form, (_, _) {});
    final controller = container.read(form.notifier)..updateContent('초안');
    await controller.selectPhoto();

    expect(await controller.submit(), isFalse);
    expect(await controller.submit(), isFalse);
    controller.removePhoto();
    expect(await controller.submit(), isFalse);
    controller.updateContent('다른 내용');
    server.loseResponse = false;
    expect(await controller.submit(), isTrue);

    await container
        .read(memoRepositoryProvider)
        .saveMemo(
          plantId: '7',
          memoId: '2',
          content: '수정',
          idempotencyKey: server.keys.last,
        );
    server.expectKeys('/memo/7', [0, 0, 1, 2]);
    expect(server.photos, [true, true, false, false]);
    expect(server.otherMethods, ['PUT']);
  });

  test('메모 작성 화면을 닫은 뒤 같은 내용을 새로 제출하면 새 키를 쓴다', () async {
    final form = memoWriteControllerProvider((plantId: '7', memoId: null));
    final subscription = container.listen(form, (_, _) {});
    Future<bool> submit() {
      final controller = container.read(form.notifier)..updateContent('새싹');
      return controller.submit();
    }

    expect(await submit(), isFalse);
    subscription.close();
    await container.pump();
    expect(container.exists(form), isFalse);

    container.listen(form, (_, _) {});
    server.loseResponse = false;
    expect(await submit(), isTrue);
    server.expectKeys('/memo/7', [0, 1]);
  });

  test('친구 초대는 수신자와 장소, 로그인 세션이 바뀌면 이전 키를 폐기한다', () async {
    const a = PlaceFriendProfile(id: 'u1', name: '가');
    const b = PlaceFriendProfile(id: 'u2', name: '나');
    const c = PlaceFriendProfile(id: 'u3', name: '다');
    container.listen(placeFriendRequestControllerProvider, (_, _) {});
    Future<bool> invite(String place, List<PlaceFriendProfile> friends) =>
        container
            .read(placeFriendRequestControllerProvider.notifier)
            .submit(placeCode: place, friends: friends);

    expect(await invite('P1', [a, b]), isFalse);
    expect(await invite('P1', [b, a]), isFalse);
    expect(await invite('P1', [b, c]), isFalse);
    expect(await invite('P2', [b, c]), isFalse);
    container.read(userDataSessionProvider.notifier).start();
    server.loseResponse = false;
    expect(await invite('P2', [b, c]), isTrue);

    server.expectKeys('/friends/request', [0, 0, 1, 2, 3]);
    expect(
      server.invitations.take(2),
      everyElement({
        'placeCode': 'P1',
        'receiverNanoId': unorderedEquals(['u1', 'u2']),
      }),
    );
  });

  test('장소 등록은 200 본문의 실패 상태를 거부하고 같은 사진과 키로 재시도한다', () async {
    final form = placeFormControllerProvider(null);
    container.listen(form, (_, _) {});
    final controller = container.read(form.notifier)
      ..updateName('온실')
      ..updateAddress('서울');
    await controller.selectImage();

    expect(await controller.submit(), isNull);
    server
      ..loseResponse = false
      ..postResponse = '{"success":true,"status":503,"result":"P1"}';
    expect(await controller.submit(), isNull);
    expect(container.read(form).submitState.hasError, isTrue);

    server.postResponse = null;
    expect((await controller.submit())?.placeCode, 'P1');
    expect((await controller.submit())?.placeCode, 'P2');
    server.expectKeys('/place/create', [0, 0, 0, 1]);
    expect(server.photos, [true, true, true, true]);
  });

  test('식물 등록은 실패 표시 뒤에도 사진과 키를 유지하고 성공 후 새 키를 쓴다', () async {
    final form = plantFormControllerProvider(
      const PlantFormArgs(initialPlantName: '나무'),
    );
    container.listen(form, (_, _) {});
    await container.read(plantRegistrationPlaceProvider.future);
    await container.pump();
    final controller = container.read(form.notifier);
    await controller.selectImage();

    expect(await controller.submit(), isNull);
    server
      ..loseResponse = false
      ..postResponse = '{"isSuccess":false}';
    expect(await controller.submit(), isNull);
    expect(container.read(form).submitState.hasError, isTrue);

    server.postResponse = null;
    expect(await controller.submit(), isNotNull);
    expect(await controller.submit(), isNotNull);
    server.expectKeys('/plants', [0, 0, 0, 1]);
    expect(server.photos, [true, true, true, true]);
  });

  test('메모 저장은 HTML 응답에 초안과 사진을 유지하고 같은 키로 다시 보낸다', () async {
    final form = memoWriteControllerProvider((plantId: '7', memoId: null));
    container.listen(form, (_, _) {});
    final controller = container.read(form.notifier)..updateContent('새순');
    await controller.selectPhoto();

    expect(await controller.submit(), isFalse);
    server
      ..loseResponse = false
      ..postResponse = '  <html>Bad Gateway</html>';
    expect(await controller.submit(), isFalse);
    expect(container.read(form).content, '새순');
    expect(container.read(form).errorMessage, isNotEmpty);

    controller.acknowledgeSubmitError();
    server.postResponse = null;
    expect(await controller.submit(), isTrue);
    controller.reopenAfterSave();
    await container.pump();
    final next = container.read(form.notifier)..updateContent('새순');
    await next.selectPhoto();
    expect(await next.submit(), isTrue);
    server.expectKeys('/memo/7', [0, 0, 0, 1]);
    expect(server.photos, [true, true, true, true]);
  });

  test('친구 초대는 실패 응답의 사유를 알리고 성공 후에만 키를 교체한다', () async {
    final form = placeFriendRequestControllerProvider;
    container.listen(form, (_, _) {});
    Future<bool> invite() => container
        .read(form.notifier)
        .submit(
          placeCode: 'P1',
          friends: const [PlaceFriendProfile(id: 'u1', name: '가')],
        );

    expect(await invite(), isFalse);
    server
      ..loseResponse = false
      ..postResponse = '{"success":false,"code":"F202"}';
    expect(await invite(), isFalse);
    expect(container.read(form).errorMessage, '이미 이 장소에 참여 중인 친구를 제외해 주세요.');

    server.postResponse = null;
    expect(await invite(), isTrue);
    expect(await invite(), isTrue);
    server.expectKeys('/friends/request', [0, 0, 0, 1]);
  });

  test('친구 초대 뒤 수락·거절·삭제에 생성 키를 전달하지 않는다', () async {
    final form = placeFriendRequestControllerProvider;
    container.listen(form, (_, _) {});
    server.loseResponse = false;
    final sent = await container
        .read(form.notifier)
        .submit(
          placeCode: 'P1',
          friends: const [PlaceFriendProfile(id: 'u1', name: '가')],
        );
    expect(sent, isTrue);

    final repository = container.read(friendRepositoryProvider);
    await repository.acceptRequest(const FriendDecisionRequest(friendId: 1));
    await repository.declineRequest(const FriendDecisionRequest(friendId: 2));
    await repository.deleteRequest(const FriendDecisionRequest(friendId: 3));

    expect(server.paths, [
      '/friends/request',
      '/friends/accept',
      '/friends/decline',
    ]);
    expect(server.keys, [isNotEmpty, isNull, isNull]);
    expect(server.otherMethods, ['DELETE']);
    expect(server.otherKeys, [isNull]);
  });

  test('초대 수신자의 표시 이름이 바뀌어도 같은 ID로 재시도하면 키를 유지한다', () async {
    final form = placeFriendRequestControllerProvider;
    container.listen(form, (_, _) {});
    Future<bool> invite(String name) => container
        .read(form.notifier)
        .submit(
          placeCode: 'P1',
          friends: [PlaceFriendProfile(id: 'u1', name: name)],
        );

    expect(await invite('가'), isFalse);
    server.loseResponse = false;
    expect(await invite('새 이름'), isTrue);
    server.expectKeys('/friends/request', [0, 0]);
    expect(server.invitations.last, server.invitations.first);
  });
}

class _Adapter implements HttpClientAdapter {
  bool loseResponse = true;
  String? postResponse;
  final paths = <String>[];
  final invitations = <Object?>[];
  final places = <String?, String>{};
  final keys = <String?>[];
  final photos = <bool>[];
  final otherMethods = <String>[];
  final otherKeys = <Object?>[];

  // 같은 번호는 같은 제출이다. 키 자체는 무작위이므로 최초 등장 순서로 비교한다.
  void expectKeys(String path, List<int> submissions) {
    expect(paths, everyElement(path));
    expect(keys, everyElement(matches(RegExp(r'^[0-9a-f]{32}$'))));
    final unique = keys.toSet().toList();
    expect(keys.map(unique.indexOf), submissions);
    expect(otherKeys, everyElement(isNull));
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancelFuture,
  ) async {
    final body = stream == null ? '' : await latin1.decoder.bind(stream).join();
    final key = options.headers['Idempotency-Key'];
    var result = '';
    if (options.method == 'POST') {
      paths.add(options.path);
      keys.add(key?.toString());
      photos.add(body.contains(latin1.decode(testSelectedImage().bytes)));
      if (options.path == '/place/create') {
        result = places.putIfAbsent(keys.last, () => 'P${places.length + 1}');
      } else if (options.path == '/friends/request') {
        invitations.add(options.data);
      }
      if (loseResponse) {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.receiveTimeout,
        );
      }
      if (postResponse case final response?) {
        return ResponseBody.fromString(response, 200);
      }
    } else {
      otherMethods.add(options.method);
      otherKeys.add(key);
    }
    return ResponseBody.fromString(
      options.method == 'GET'
          ? '{"success":true,"result":[{"code":"P1","name":"온실"}]}'
          : '{"success":true,"result":"$result"}',
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
