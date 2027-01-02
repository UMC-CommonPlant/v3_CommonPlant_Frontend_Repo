import 'dart:async';

import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/image/data/gateways/image_selection_gateway.dart';
import 'package:commonplant_frontend/features/user/data/dtos/user_requests.dart';
import 'package:commonplant_frontend/features/user/data/repositories/user_repository.dart';
import 'package:commonplant_frontend/features/user/domain/entities/user_profile.dart';
import 'package:commonplant_frontend/features/user/presentation/providers/current_user_provider.dart';
import 'package:commonplant_frontend/features/user/presentation/providers/user_profile_edit_controller.dart';
import 'package:commonplant_frontend/features/user/presentation/providers/user_profile_edit_state.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/image_selection.dart';
import '../../../../helpers/user_data_session.dart';

void main() {
  const initialUser = UserProfile(
    id: 'user-237',
    name: '커먼플랜트',
    email: 'common@plant.dev',
  );
  const args = UserProfileEditArgs(user: initialUser);

  test('이름 변경 없이 프로필 사진만 서버에 저장한다', () async {
    final repository = _RecordingUserRepository(initialUser: initialUser);
    final container = ProviderContainer(
      overrides: [
        authenticatedUserDataSession,
        useRemoteApiProvider.overrideWithValue(true),
        userRepositoryProvider.overrideWithValue(repository),
        imageSelectionGatewayProvider.overrideWithValue(
          FakeImageSelectionGateway(() async => testSelectedImage()),
        ),
      ],
    );
    addTearDown(container.dispose);
    final provider = userProfileEditControllerProvider(args);
    container.listen(provider, (_, _) {});
    final controller = container.read(provider.notifier);
    await controller.selectImage();
    expect(container.read(provider).canSubmit, isTrue);
    expect(await controller.submit(), isTrue);
    expect(repository.images.single?.contentType.toString(), 'image/png');
  });
  for (final fails in [false, true]) {
    test(
      '회원정보 요청 중 이름을 바꿔도 잠금을 유지하고 ${fails ? '새 입력으로 재시도한다' : '성공을 한 번 반환한다'}',
      () async {
        final barrier = Completer<void>();
        final repository = _RecordingUserRepository(initialUser: initialUser)
          ..writeBarrier = barrier;
        final container = ProviderContainer(
          overrides: [
            authenticatedUserDataSession,
            useRemoteApiProvider.overrideWithValue(true),
            userRepositoryProvider.overrideWithValue(repository),
          ],
        );
        addTearDown(container.dispose);
        final provider = userProfileEditControllerProvider(args);
        container.listen(provider, (_, _) {});
        container.listen(currentUserProvider, (_, _) {});
        await container.read(currentUserProvider.future);
        final controller = container.read(provider.notifier);
        controller.updateName('초록집사');
        final first = controller.submit();
        controller.updateName('다음집사');
        final duringSubmit = container.read(provider);
        final duplicate = controller.submit();
        if (fails) {
          barrier.completeError(StateError('첫 요청 실패'));
        } else {
          barrier.complete();
        }
        final results = await Future.wait([first, duplicate]);

        expect(duringSubmit.isSubmitting, isTrue);
        expect(duringSubmit.canSubmit, isFalse);
        expect(duringSubmit.currentName, '다음집사');
        expect(repository.updateCalls, 1);
        expect(repository.latestRequest?.name, '초록집사');
        expect(results, [!fails, false]);
        if (!fails) {
          expect(container.read(currentUserProvider).requireValue.name, '초록집사');
          return;
        }

        expect(container.read(provider).submitState.errorMessage, isNotNull);
        expect(container.read(provider).canSubmit, isTrue);
        repository.writeBarrier = null;
        expect(await controller.submit(), isTrue);
        expect(repository.updateCalls, 2);
        expect(repository.latestRequest?.name, '다음집사');
        expect(container.read(currentUserProvider).requireValue.name, '다음집사');
      },
    );
  }

  for (final changed in [true, false]) {
    final draft = changed ? '다음집사' : ' 초록집사 ';
    final change = changed ? '닉네임 수정' : '앞뒤 공백 추가';
    test('프로필 저장 중 $change 후 400은 제출값과 일치할 때만 필드에 표시한다', () async {
      final barrier = Completer<void>();
      final repository = _RecordingUserRepository(initialUser: initialUser)
        ..writeBarrier = barrier;
      final container = ProviderContainer.test(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          userRepositoryProvider.overrideWithValue(repository),
        ],
      );
      final provider = userProfileEditControllerProvider(args);
      final form = container.listen(provider, (_, _) {});
      addTearDown(form.close);
      container.listen(currentUserProvider, (_, _) {});
      await container.read(currentUserProvider.future);
      final controller = container.read(provider.notifier);
      controller.updateName('초록집사');
      final pending = controller.submit();
      controller.updateName(draft);
      expect(form.read().canSubmit, isFalse);
      expect(repository.latestRequest?.name, '초록집사');
      barrier.completeError(
        const ApiException(
          message: 'validation failed',
          kind: ApiFailureKind.validation,
          statusCode: 400,
          fieldErrors: [ApiFieldError(field: 'request.name', reason: '닉네임 오류')],
        ),
      );
      expect(await pending, isFalse);
      expect(
        container.read(currentUserProvider).requireValue.name,
        initialUser.name,
      );
      expect(form.read().currentName, draft);
      expect(form.read().isSubmitting, isFalse);
      expect(form.read().nameErrorMessage, changed ? null : '닉네임 오류');

      repository.writeBarrier = null;
      if (!changed) controller.updateName('다음집사');
      expect(form.read().canSubmit, isTrue);
      expect(await controller.submit(), isTrue);
      expect(repository.updateCalls, 2);
      expect(repository.latestRequest?.name, '다음집사');
      expect(container.read(currentUserProvider).requireValue.name, '다음집사');
    });
  }

  test('변경되지 않거나 유효하지 않은 이름은 제출할 수 없다', () async {
    final container = ProviderContainer(
      overrides: [
        authenticatedUserDataSession,
        useRemoteApiProvider.overrideWithValue(false),
      ],
    );
    addTearDown(container.dispose);
    final currentUserSubscription = container.listen(
      currentUserProvider,
      (_, _) {},
    );
    final formSubscription = container.listen(
      userProfileEditControllerProvider(args),
      (_, _) {},
    );
    addTearDown(currentUserSubscription.close);
    addTearDown(formSubscription.close);
    await container.read(currentUserProvider.future);

    final controller = container.read(
      userProfileEditControllerProvider(args).notifier,
    );
    expect(
      container.read(userProfileEditControllerProvider(args)).canSubmit,
      isFalse,
    );

    for (final name in ['abc1', '닉네임!', '테스트🌱', '  ']) {
      controller.updateName(name);
      expect(
        container.read(userProfileEditControllerProvider(args)).canSubmit,
        isFalse,
      );
      expect(await controller.submit(), isFalse);
    }
    controller.updateName('Green 새싹');
    expect(
      container.read(userProfileEditControllerProvider(args)).canSubmit,
      isTrue,
    );
    controller.updateName('한');

    expect(
      container.read(userProfileEditControllerProvider(args)).isNameValid,
      isFalse,
    );
    expect(await controller.submit(), isFalse);
  });

  test('API 비사용 모드 수정은 현재 사용자 화면 상태를 갱신한다', () async {
    final container = ProviderContainer(
      overrides: [
        authenticatedUserDataSession,
        useRemoteApiProvider.overrideWithValue(false),
      ],
    );
    addTearDown(container.dispose);
    final currentUserSubscription = container.listen(
      currentUserProvider,
      (_, _) {},
    );
    final formSubscription = container.listen(
      userProfileEditControllerProvider(args),
      (_, _) {},
    );
    addTearDown(currentUserSubscription.close);
    addTearDown(formSubscription.close);
    await container.read(currentUserProvider.future);

    final controller = container.read(
      userProfileEditControllerProvider(args).notifier,
    );
    controller.updateName('새싹집사');

    expect(await controller.submit(), isTrue);
    expect(container.read(currentUserProvider).requireValue.name, '새싹집사');
  });

  test('API 사용 모드 수정은 PUT 요청 결과로 현재 사용자를 교체한다', () async {
    final repository = _RecordingUserRepository(initialUser: initialUser);
    final container = ProviderContainer(
      overrides: [
        authenticatedUserDataSession,
        useRemoteApiProvider.overrideWithValue(true),
        userRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);
    final currentUserSubscription = container.listen(
      currentUserProvider,
      (_, _) {},
    );
    final formSubscription = container.listen(
      userProfileEditControllerProvider(args),
      (_, _) {},
    );
    addTearDown(currentUserSubscription.close);
    addTearDown(formSubscription.close);
    await container.read(currentUserProvider.future);

    final controller = container.read(
      userProfileEditControllerProvider(args).notifier,
    );
    controller.updateName('초록집사');

    expect(await controller.submit(), isTrue);
    expect(repository.updateCalls, 1);
    expect(repository.latestRequest?.name, '초록집사');
    expect(container.read(currentUserProvider).requireValue.name, '초록집사');
  });

  for (final switchAccount in [false, true]) {
    test(
      switchAccount
          ? '프로필 수정 폼 종료 뒤 이전 계정의 PUT 성공은 새 계정에 반영하지 않는다'
          : '프로필 수정 폼 종료 뒤 도착한 PUT 성공을 현재 사용자에게 반영한다',
      () async {
        final response = Completer<void>();
        final first = _RecordingUserRepository(initialUser: initialUser)
          ..writeBarrier = response;
        const other = UserProfile(id: 'other', name: '다른집사');
        final second = _RecordingUserRepository(initialUser: other);
        final container = ProviderContainer.test(
          overrides: [
            authenticatedUserDataSession,
            useRemoteApiProvider.overrideWithValue(true),
            userRepositoryProvider.overrideWith(
              (ref) =>
                  requireUserDataSession(ref).generation == 1 ? first : second,
            ),
          ],
        );
        // 프로필은 남아 있고, 수정 폼의 마지막 구독만 화면과 함께 종료된다.
        final profile = container.listen(currentUserProvider, (_, _) {});
        expect(await container.read(currentUserProvider.future), initialUser);
        final provider = userProfileEditControllerProvider(args);
        final form = container.listen(provider, (_, _) {});
        final controller = container.read(provider.notifier);
        controller.updateName('초록집사');
        final result = controller.submit();
        expect(first.latestRequest?.name, '초록집사');
        form.close();
        await container.pump();

        if (switchAccount) {
          container.read(userDataSessionProvider.notifier).start();
          expect(await container.read(currentUserProvider.future), other);
        }
        response.complete();
        final saved = await result;
        await container.pump();
        expect(
          profile.read().requireValue,
          switchAccount ? other : initialUser.copyWith(name: '초록집사'),
        );
        expect(saved, !switchAccount);
        expect([first.updateCalls, second.updateCalls], [1, 0]);
        expect(container.exists(provider), isFalse);
      },
    );
  }

  test('재진입한 폼의 저장 실패는 앞선 프로필 저장 성공을 무효화하지 않는다', () async {
    final first = Completer<void>();
    final second = Completer<void>();
    final repository = _RecordingUserRepository(initialUser: initialUser)
      ..writeBarrier = first;
    final container = ProviderContainer.test(
      overrides: [
        authenticatedUserDataSession,
        useRemoteApiProvider.overrideWithValue(true),
        userRepositoryProvider.overrideWithValue(repository),
      ],
    );
    final profile = container.listen(currentUserProvider, (_, _) {});
    final original = await container.read(currentUserProvider.future);
    final previous = userProfileEditControllerProvider(args);
    final oldForm = container.listen(previous, (_, _) {});
    final oldController = container.read(previous.notifier);
    oldController.updateName('첫번째');
    final pending = oldController.submit();
    oldForm.close();
    await container.pump();

    final next = userProfileEditControllerProvider(
      UserProfileEditArgs(user: original),
    );
    final newForm = container.listen(next, (_, _) {});
    final controller = container.read(next.notifier);
    controller.updateName('두번째');
    repository.writeBarrier = second;
    final retry = controller.submit();
    expect(repository.updateCalls, 2);
    second.completeError(StateError('두번째 저장 실패'));
    expect(await retry, isFalse);

    first.complete();
    expect(await pending, isTrue);
    expect(profile.read().requireValue.name, '첫번째');
    expect(newForm.read().currentName, '두번째');
    expect(newForm.read().submitState.hasError, isTrue);
    expect(newForm.read().canSubmit, isTrue);
  });

  for (final (reopen, readFails) in [
    (true, false),
    (true, true),
    (false, false),
  ]) {
    test(
      reopen
          ? '프로필 재진입 때 시작한 이전 GET ${readFails ? '실패' : '성공'} 응답이 PUT 성공 뒤 도착해도 저장한 이름을 유지한다'
          : '프로필과 수정 화면이 닫힌 뒤 PUT이 성공해도 사용자 조회를 새로 시작하지 않는다',
      () async {
        final write = Completer<void>();
        final repository = _RecordingUserRepository(initialUser: initialUser)
          ..writeBarrier = write;
        final container = ProviderContainer.test(
          overrides: [
            authenticatedUserDataSession,
            useRemoteApiProvider.overrideWithValue(true),
            userRepositoryProvider.overrideWithValue(repository),
          ],
        );
        final profile = container.listen(currentUserProvider, (_, _) {});
        expect(await container.read(currentUserProvider.future), initialUser);
        final provider = userProfileEditControllerProvider(args);
        final form = container.listen(provider, (_, _) {});
        final controller = container.read(provider.notifier);
        controller.updateName('초록집사');
        final pending = controller.submit();
        expect(repository.latestRequest?.name, '초록집사');
        form.close();
        profile.close();
        await container.pump();
        expect(container.exists(currentUserProvider), isFalse);

        if (reopen) {
          repository.readBarrier = Completer<void>();
          container.listen(currentUserProvider, (_, _) {});
          expect(container.read(currentUserProvider).isLoading, isTrue);
          expect(repository.fetchCalls, 2);
        }
        write.complete();
        expect(await pending, isTrue);
        expect(repository.updateCalls, 1);
        final saved = initialUser.copyWith(name: '초록집사');
        if (reopen) {
          expect(container.read(currentUserProvider).requireValue, saved);
          if (readFails) {
            repository.readBarrier!.completeError(StateError('늦은 조회 오류'));
          } else {
            repository.readBarrier!.complete();
          }
          await container.pump();
          expect(container.read(currentUserProvider).requireValue, saved);
          expect(container.read(currentUserProvider).hasError, isFalse);
          expect(repository.fetchCalls, 2);
          repository.readBarrier = null;
          final newer = saved.copyWith(name: '새 데이터');
          repository._saved = newer;
          expect(await container.refresh(currentUserProvider.future), newer);
          expect(repository.fetchCalls, 3);
        } else {
          await container.pump();
          expect(repository.fetchCalls, 1);
          expect(container.exists(currentUserProvider), isFalse);
          expect(await container.read(currentUserProvider.future), saved);
          expect(repository.fetchCalls, 2);
        }
      },
    );
  }

  test('프로필 PUT이 다른 사용자 ID를 반환하면 기존 사용자와 이름·사진 초안을 보존해 재시도한다', () async {
    final repository = _RecordingUserRepository(initialUser: initialUser)
      ..updateResponse = const UserProfile(id: 'other', name: '다른집사');
    final gateway = FakeImageSelectionGateway(() async => testSelectedImage());
    final container = ProviderContainer.test(
      overrides: [
        authenticatedUserDataSession,
        useRemoteApiProvider.overrideWithValue(true),
        userRepositoryProvider.overrideWithValue(repository),
        imageSelectionGatewayProvider.overrideWithValue(gateway),
      ],
    );
    final profile = container.listen(currentUserProvider, (_, _) {});
    expect(await container.read(currentUserProvider.future), initialUser);
    final provider = userProfileEditControllerProvider(args);
    final form = container.listen(provider, (_, _) {});
    final controller = container.read(provider.notifier);
    controller.updateName('초록집사');
    await controller.selectImage();

    expect(await controller.submit(), isFalse);
    expect(repository.updateCalls, 1);
    expect(profile.read().requireValue, initialUser);
    expect(form.read().submitState.hasError, isTrue);
    expect(form.read().initialName, initialUser.name);
    expect(form.read().currentName, '초록집사');
    expect(form.read().selectedImage?.bytes, testSelectedImage().bytes);
    expect(form.read().canSubmit, isTrue);

    repository.updateResponse = null;
    expect(await controller.submit(), isTrue);
    expect(profile.read().requireValue, initialUser.copyWith(name: '초록집사'));
    expect(repository.updateCalls, 2);
    expect(gateway.calls, 1);
    for (final image in repository.images) {
      expect(
        await image!.finalize().expand((bytes) => bytes).toList(),
        testSelectedImage().bytes,
      );
    }
    expect(form.read().selectedImage, isNull);
    expect(form.read().submitState.hasError, isFalse);
    expect(form.read().canSubmit, isFalse);
  });

  test('수정 API 오류는 사용자용 실패 상태로 변환한다', () async {
    final repository = _RecordingUserRepository(
      initialUser: initialUser,
      updateError: StateError('수정 실패'),
    );
    final container = ProviderContainer(
      overrides: [
        authenticatedUserDataSession,
        useRemoteApiProvider.overrideWithValue(true),
        userRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);
    final currentUserSubscription = container.listen(
      currentUserProvider,
      (_, _) {},
    );
    final formSubscription = container.listen(
      userProfileEditControllerProvider(args),
      (_, _) {},
    );
    addTearDown(currentUserSubscription.close);
    addTearDown(formSubscription.close);
    await container.read(currentUserProvider.future);
    final controller = container.read(
      userProfileEditControllerProvider(args).notifier,
    );
    controller.updateName('초록집사');

    expect(await controller.submit(), isFalse);
    expect(
      container
          .read(userProfileEditControllerProvider(args))
          .submitState
          .errorMessage,
      '회원 정보를 수정하지 못했어요',
    );
  });
}

class _RecordingUserRepository extends Fake implements UserRepository {
  _RecordingUserRepository({required this.initialUser, this.updateError});

  final UserProfile initialUser;
  final Object? updateError;
  Completer<void>? writeBarrier;
  Completer<void>? readBarrier;
  UserProfile? updateResponse;
  UserProfile? _saved;
  int fetchCalls = 0;
  final images = <MultipartFile?>[];
  int updateCalls = 0;
  UpdateUserRequest? latestRequest;

  @override
  Future<UserProfile> fetchMe() async {
    fetchCalls++;
    final snapshot = _saved ?? initialUser;
    if (readBarrier case final pending?) await pending.future;
    return snapshot;
  }

  @override
  Future<UserProfile> updateMe(
    UpdateUserRequest request, {
    MultipartFile? image,
  }) async {
    updateCalls++;
    images.add(image);
    latestRequest = request;
    await writeBarrier?.future;

    if (updateError != null) {
      return Future<UserProfile>.error(updateError!);
    }

    if (updateResponse case final response?) return response;
    final saved = initialUser.copyWith(name: request.name);
    _saved = saved;
    return saved;
  }
}
