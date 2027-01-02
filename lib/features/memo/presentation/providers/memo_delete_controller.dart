import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/memo/memo_repository_provider.dart';
import 'package:commonplant_frontend/features/memo/presentation/providers/memo_list_provider.dart';
import 'package:commonplant_frontend/shared/forms/form_submit_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final memoDeleteControllerProvider = NotifierProvider.autoDispose
    .family<MemoDeleteController, FormSubmitState, String>(
      MemoDeleteController.new,
    );

class MemoDeleteController extends Notifier<FormSubmitState> {
  MemoDeleteController(this.plantId);
  final String plantId;

  @override
  FormSubmitState build() {
    if (ref.watch(useRemoteApiProvider)) ref.watch(userDataSessionProvider);
    return const FormSubmitState.idle();
  }

  Future<void> remove(String memoId) async {
    if (state.isSubmitting) return;
    final current = ref
        .read(memoFeedProvider(plantId))
        .unwrapPrevious()
        .asData
        ?.value;
    if (current == null ||
        !current.any((item) => item.id == memoId && item.mine)) {
      return;
    }
    final requestRef = ref;
    final session = ref.read(userDataSessionProvider);
    final remote = ref.read(useRemoteApiProvider);
    if (remote && !session.isActive) return;
    final pending = remote ? requestRef.keepAlive() : null;
    state = const FormSubmitState.submitting();
    try {
      if (remote) {
        await ref.read(memoRepositoryProvider).deleteMemo(plantId, memoId);
        if (!isCurrentUserDataSession(requestRef, session)) return;
        invalidateMemos(ref, plantId);
      } else {
        ref
            .read(memoListProvider.notifier)
            .deleteMemo(plantId: plantId, memoId: memoId);
      }
      state = const FormSubmitState.idle();
    } catch (error) {
      if (!isCurrentUserDataSession(requestRef, session)) return;
      state = FormSubmitState.failureFrom(
        error,
        fallbackMessage: '메모를 삭제하지 못했어요.',
      );
    } finally {
      pending?.close();
    }
  }
}
