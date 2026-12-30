import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/image/data/gateways/image_selection_gateway.dart';
import 'package:commonplant_frontend/features/memo/memo_repository_provider.dart';
import 'package:commonplant_frontend/features/memo/presentation/providers/memo_list_provider.dart';
import 'package:commonplant_frontend/features/memo/presentation/providers/memo_write_state.dart';
import 'package:commonplant_frontend/shared/forms/pending_creation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const String memoWriteSubmitFailureMessage = '메모 저장에 실패했어요';

final memoWriteControllerProvider = NotifierProvider.autoDispose
    .family<MemoWriteController, MemoWriteState, MemoTarget>(
      MemoWriteController.new,
    );

class MemoWriteController extends Notifier<MemoWriteState> {
  MemoWriteController(this.target);

  final MemoTarget target;
  String get plantId => target.plantId;

  final _creation = PendingCreation();

  @override
  MemoWriteState build() {
    _creation.clear();
    if (ref.watch(useRemoteApiProvider)) ref.watch(userDataSessionProvider);
    if (target.memoId == null) return MemoWriteState.initial(plantId);
    final edit = ref.watch(memoEditProvider(target)).unwrapPrevious();
    final item = edit.asData?.value;
    return MemoWriteState(
      plantId: plantId,
      content: item?.content ?? '',
      isLoading: edit.isLoading,
      loadFailed: edit.hasError,
      hasPhoto:
          item?.imageKey != null ||
          item?.imageUrl != null ||
          item?.imageAsset != null,
      imageKey: item?.imageKey,
      imageUrl: item?.imageUrl,
      imageAsset: item?.imageAsset,
      submitStatus: MemoWriteSubmitStatus.idle,
    );
  }

  void retry() => ref.invalidate(memoEditProvider(target));

  void updateContent(String content) {
    if (state.isSubmitting || state.loadFailed || state.isLoading) return;
    state = state.copyWith(
      content: content,
      submitStatus: MemoWriteSubmitStatus.idle,
      clearErrorMessage: true,
    );
  }

  Future<String?> selectPhoto() async {
    if (!state.canEdit) return null;
    if (!ref.read(useRemoteApiProvider)) {
      state = state.copyWith(hasPhoto: true);
      return null;
    }
    final requestRef = ref;
    final session = ref.read(userDataSessionProvider);
    if (!session.isActive) return null;
    state = state.copyWith(isPicking: true);
    try {
      final image = await ref.read(imageSelectionGatewayProvider).pickImage();
      if (image != null && isCurrentUserDataSession(requestRef, session)) {
        state = state.copyWith(hasPhoto: true, selectedImage: image);
      }
    } catch (error) {
      if (!isCurrentUserDataSession(requestRef, session)) return null;
      return error is ImageSelectionException
          ? error.message
          : imageSelectionFailureMessage;
    } finally {
      if (isCurrentUserDataSession(requestRef, session)) {
        state = state.copyWith(isPicking: false);
      }
    }
    return null;
  }

  void removePhoto() {
    if (!state.canEdit) return;
    state = state.copyWith(hasPhoto: false, clearSelection: true);
  }

  void restorePhoto() {
    if (!state.canEdit || !state.canRestorePhoto) return;
    state = state.copyWith(hasPhoto: true, clearSelection: true);
  }

  Future<bool> submit() async {
    if (!state.canSubmit) return false;
    final requestRef = ref;
    final session = ref.read(userDataSessionProvider);
    final remote = ref.read(useRemoteApiProvider);
    if (remote && !session.isActive) return false;
    final content = state.content.trim();
    final id = target.memoId;
    state = state.copyWith(
      submitStatus: MemoWriteSubmitStatus.submitting,
      clearErrorMessage: true,
    );
    try {
      if (remote) {
        final image = state.selectedImage;
        await ref
            .read(memoRepositoryProvider)
            .saveMemo(
              plantId: plantId,
              memoId: id,
              content: content,
              // PUT에서 키와 파일을 모두 생략하면 기존 사진이 삭제된다.
              imageKey: state.keepsOriginal ? state.imageKey : null,
              image: image?.toMultipartFile(),
              idempotencyKey: id == null
                  ? _creation.keyFor([
                      plantId,
                      content,
                      image?.contentType,
                    ], imageBytes: image?.bytes)
                  : null,
            );
        if (!isCurrentUserDataSession(requestRef, session)) return false;
        if (id == null) _creation.clear();
        invalidateMemos(ref, plantId);
      } else if (id == null) {
        ref
            .read(memoListProvider.notifier)
            .addMemo(
              plantId: plantId,
              content: content,
              hasPhoto: state.hasPhoto,
            );
      } else {
        ref
            .read(memoListProvider.notifier)
            .updateMemo(
              plantId: plantId,
              memoId: id,
              content: content,
              hasPhoto: state.hasPhoto,
            );
      }
      state = state.copyWith(submitStatus: MemoWriteSubmitStatus.success);
      return true;
    } catch (error) {
      if (!isCurrentUserDataSession(requestRef, session)) return false;
      state = state.copyWith(
        submitStatus: MemoWriteSubmitStatus.failure,
        errorMessage: apiUserMessage(
          error,
          fallback: memoWriteSubmitFailureMessage,
        ),
      );
      return false;
    }
  }
}
