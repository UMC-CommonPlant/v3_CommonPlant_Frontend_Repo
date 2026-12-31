import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/friend/data/dtos/friend_requests.dart';
import 'package:commonplant_frontend/features/friend/data/repositories/friend_repository.dart';
import 'package:commonplant_frontend/features/place/presentation/models/place_friend_profile.dart';
import 'package:commonplant_frontend/shared/forms/form_submit_state.dart';
import 'package:commonplant_frontend/shared/forms/pending_creation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final placeFriendRequestControllerProvider =
    NotifierProvider.autoDispose<PlaceFriendRequestController, FormSubmitState>(
      PlaceFriendRequestController.new,
    );

class PlaceFriendRequestController extends Notifier<FormSubmitState> {
  final _creation = PendingCreation();

  @override
  FormSubmitState build() {
    _creation.clear();
    if (ref.watch(useRemoteApiProvider)) ref.watch(userDataSessionProvider);
    return const FormSubmitState.idle();
  }

  Future<bool> submit({
    required String? placeCode,
    required List<PlaceFriendProfile> friends,
  }) async {
    if (state.isSubmitting) {
      return false;
    }

    if (friends.isEmpty || !ref.read(useRemoteApiProvider)) {
      return true;
    }

    final requestRef = ref;
    final session = ref.read(userDataSessionProvider);
    if (!session.isActive) return false;
    final normalizedPlaceCode = placeCode?.trim();
    if (normalizedPlaceCode == null || normalizedPlaceCode.isEmpty) {
      state = const FormSubmitState.failure('장소 정보를 확인할 수 없어요');
      return false;
    }

    final receiverNanoIds = friends.map((friend) => friend.id.trim()).toSet();
    if (receiverNanoIds.contains('') ||
        receiverNanoIds.length != friends.length) {
      state = const FormSubmitState.failure('선택한 사용자 정보를 확인할 수 없어요');
      return false;
    }

    state = const FormSubmitState.submitting();

    try {
      // 같은 수신자를 다른 순서로 선택해도 같은 제출이다.
      final recipients = [...friends]..sort((a, b) => a.id.compareTo(b.id));
      await ref
          .read(friendRepositoryProvider)
          .sendRequest(
            SendFriendRequest(
              receiverNanoIds: receiverNanoIds.toList(growable: false),
              placeCode: normalizedPlaceCode,
            ),
            idempotencyKey: _creation.keyFor([
              normalizedPlaceCode,
              for (final friend in recipients) ...[
                friend.id.trim(),
                friend.name.trim(),
              ],
            ]),
          );
      if (!isCurrentUserDataSession(requestRef, session)) {
        return false;
      }

      _creation.clear();
      state = const FormSubmitState.idle();
      return true;
    } catch (error) {
      if (!isCurrentUserDataSession(requestRef, session)) {
        return false;
      }

      state = switch (error) {
        ApiException(code: 'F202') => const FormSubmitState.failure(
          '이미 이 장소에 참여 중인 친구를 제외해 주세요.',
        ),
        ApiException(code: 'F203') => const FormSubmitState.failure(
          '이 장소의 멤버만 친구를 초대할 수 있어요.',
        ),
        ApiException(code: 'F204') => const FormSubmitState.failure(
          '초대할 친구를 한 명 이상 선택해 주세요.',
        ),
        ApiException(code: 'F205') => const FormSubmitState.failure(
          '장소 정보를 확인할 수 없어요',
        ),
        _ => FormSubmitState.failureFrom(
          error,
          fallbackMessage: '친구 요청을 보내지 못했어요',
        ),
      };
      return false;
    }
  }
}
