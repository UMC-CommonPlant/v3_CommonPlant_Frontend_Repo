import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/image/data/gateways/image_selection_gateway.dart';
import 'package:commonplant_frontend/features/place/place_feature_provider.dart';
import 'package:commonplant_frontend/features/place/place_repository_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/models/address_search_result.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_detail_remote_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_form_edit_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_form_state.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_list_provider.dart';
import 'package:commonplant_frontend/shared/forms/form_submit_state.dart';
import 'package:commonplant_frontend/shared/forms/pending_creation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const String placeFormAddressRequiredMessage = '장소 주소를 입력해 주세요.';
const String placeFormImagePreservationMessage =
    '기존 사진을 유지할 수 없어 지금은 장소를 수정할 수 없어요.';

final placeFormControllerProvider = NotifierProvider.autoDispose
    .family<PlaceFormController, PlaceFormState, String?>(
      PlaceFormController.new,
    );

enum PlaceFormSubmitDestination { home, friendAdd }

class PlaceFormSubmitResult {
  const PlaceFormSubmitResult._(this.destination, this.placeCode);

  const PlaceFormSubmitResult.home(String placeCode)
    : this._(PlaceFormSubmitDestination.home, placeCode);

  const PlaceFormSubmitResult.friendAdd(String placeCode)
    : this._(PlaceFormSubmitDestination.friendAdd, placeCode);

  final PlaceFormSubmitDestination destination;
  final String placeCode;
}

class PlaceFormController extends Notifier<PlaceFormState> {
  PlaceFormController(this.placeId);

  final String? placeId;

  int _imageGeneration = 0;
  bool Function()? _willClose;
  _NextPlaceDraft? _next;

  // 전송한 사진과 주소는 버리고, 다시 연 화면에서 입력한 항목만 넘긴다.
  _NextPlaceDraft? get _newInput {
    if (!state.isSubmitting || _willClose?.call() != false) return null;
    return _next ??= _NextPlaceDraft(ref.read(userDataSessionProvider));
  }

  PlaceFormState _restoreInput(PlaceFormState fresh) {
    final draft = _next;
    _next = null;
    if (draft == null) return fresh;
    return fresh.copyWith(
      currentName: draft.name,
      currentAddress: draft.addressChanged
          ? draft.address
          : fresh.currentAddress,
    );
  }

  final _creation = PendingCreation();

  @override
  PlaceFormState build() {
    _creation.clear();
    _imageGeneration++;
    _willClose = null;
    if (_next case final draft?
        when !isCurrentUserDataSession(ref, draft.session)) {
      _next = null;
    }
    if (ref.watch(useRemoteApiProvider)) {
      ref.watch(userDataSessionProvider);
    }
    final placeId = this.placeId;

    if (placeId == null) {
      return _restoreInput(const PlaceFormState.create());
    }

    return ref
        .watch(placeFormEditInfoProvider(placeId))
        .when(
          data: (info) {
            if (info == null) {
              return PlaceFormState.notFound(placeId);
            }

            return _restoreInput(
              PlaceFormState.edit(
                placeId: placeId,
                name: info.name,
                address: info.address,
                imageUrl: info.imageUrl,
                localImageBytes: info.localImageBytes,
              ),
            );
          },
          error: (error, stackTrace) =>
              PlaceFormState.failure(placeId, '장소 정보를 불러오지 못했어요'),
          loading: () => PlaceFormState.loading(placeId),
        );
  }

  void updateName(String name) {
    if (state.loadStatus != PlaceFormLoadStatus.ready) {
      return;
    }

    _newInput?.name = name;
    state = state.copyWith(
      currentName: name,
      submitState: state.isSubmitting
          ? state.submitState
          : const FormSubmitState.idle(),
    );
  }

  void updateAddress(String? address) {
    if (state.loadStatus != PlaceFormLoadStatus.ready) {
      return;
    }

    _newInput
      ?..addressChanged = true
      ..address = address;
    state = state.copyWith(
      currentAddress: address,
      submitState: state.isSubmitting
          ? state.submitState
          : const FormSubmitState.idle(),
    );
  }

  void clearAddress() => updateAddress(null);

  Future<String?> selectImage() async {
    if (state.isSubmitting || state.isPickingImage) return null;
    final requestRef = ref;
    final generation = _imageGeneration;
    final session = ref.read(userDataSessionProvider);
    bool isCurrent() =>
        requestRef.mounted &&
        generation == _imageGeneration &&
        isCurrentUserDataSession(requestRef, session);
    state = state.copyWith(
      isPickingImage: true,
      submitState: const FormSubmitState.idle(),
    );
    try {
      final image = await ref.read(imageSelectionGatewayProvider).pickImage();
      if (isCurrent() && image != null) {
        state = state.copyWith(selectedImage: image, useDefaultImage: false);
      }
    } catch (error) {
      if (!isCurrent()) return null;
      final message = imageSelectionUserMessage(error);
      state = state.copyWith(submitState: FormSubmitState.failure(message));
      return message;
    } finally {
      if (isCurrent()) state = state.copyWith(isPickingImage: false);
    }
    return null;
  }

  void selectDefaultImage() {
    if (state.isSubmitting || state.isPickingImage) return;
    state = state.copyWith(
      clearSelectedImage: true,
      useDefaultImage: state.hasExistingImage,
      submitState: const FormSubmitState.idle(),
    );
  }

  Future<void> applyAddressSelection(
    Future<AddressSearchResult?> selection,
  ) async {
    final requestRef = ref;
    final session = ref.read(userDataSessionProvider);
    final isRemote = ref.read(useRemoteApiProvider);
    final result = await selection;

    // Notifier가 재사용되어도 검색을 시작한 폼·계정의 결과만 반영한다.
    if (!requestRef.mounted || result == null) return;
    if (isRemote &&
        (!session.isActive ||
            !isCurrentUserDataSession(requestRef, session) ||
            result.source != AddressSearchResultSource.searchService)) {
      return;
    }

    final address = _normalizeAddress(result.address);
    if (address != null) updateAddress(address);
  }

  void retryLoad() {
    final placeId = this.placeId;

    if (placeId == null) {
      return;
    }

    ref.invalidate(placeSummaryProvider(placeId));
  }

  Future<PlaceFormSubmitResult?> submit({bool Function()? willClose}) async {
    if (!state.canSubmit) {
      return null;
    }

    final requestRef = ref;
    final session = ref.read(userDataSessionProvider);
    final isRemote = ref.read(useRemoteApiProvider);
    if (isRemote && !session.isActive) return null;
    final isEdit = state.isEdit;
    final submitted = state;
    _next = null;
    _willClose = isRemote ? willClose : null;
    // 알림 화면에서 홈으로 돌아간 뒤에도 전송한 저장의 결과는 목록에 반영한다.
    final pending = isRemote ? requestRef.keepAlive() : null;
    state = state.copyWith(submitState: const FormSubmitState.submitting());

    try {
      final result = isEdit ? await _update() : await _create();
      if (!isCurrentUserDataSession(requestRef, session)) return null;
      if (!isEdit) _creation.clear();
      state = state.copyWith(submitState: const FormSubmitState.idle());
      if (isRemote) {
        final closing = _willClose?.call();
        if (closing != false) _next = null;
        ref.invalidate(remotePlaceListProvider);
        ref.invalidate(userPlaceSummariesProvider);
        if (isEdit) {
          ref.invalidate(placeDetailProvider(placeId!));
          if (closing != true) {
            ref.invalidate(placeSummaryProvider(placeId!));
          }
        } else if (closing == false) {
          // 원래 폼이 폐기된 동안 다시 연 등록 화면에서 완료된 내용을 재전송하지 않는다.
          ref.invalidateSelf();
        }
      }

      return result;
    } on _PlaceFormValidationException catch (error) {
      if (!isCurrentUserDataSession(requestRef, session)) return null;
      _next = null;
      state = state.copyWith(
        submitState: FormSubmitState.failure(error.message),
      );

      return null;
    } catch (error) {
      if (!isCurrentUserDataSession(requestRef, session)) return null;
      _next = null;
      state = state.copyWith(
        submitState: FormSubmitState.failureFrom(
          error,
          fallbackMessage: isEdit ? '장소 수정에 실패했어요' : '장소 생성에 실패했어요',
          changedFields: {
            if (submitted.currentName.trim() != state.currentName.trim())
              'name',
            if (_normalizeAddress(submitted.currentAddress) !=
                _normalizeAddress(state.currentAddress))
              'address',
          },
        ),
      );

      return null;
    } finally {
      if (requestRef.mounted) _willClose = null;
      pending?.close();
    }
  }

  Future<PlaceFormSubmitResult> _create() async {
    final name = state.currentName.trim();
    final address = _normalizeAddress(state.currentAddress);
    final String placeCode;

    if (ref.read(useRemoteApiProvider)) {
      final requiredAddress = _requiredAddress(address);

      final image = state.selectedImage;
      placeCode = await ref
          .read(placeRepositoryProvider)
          .createPlace(
            name: name,
            address: requiredAddress,
            image: image?.toMultipartFile(),
            idempotencyKey: _creation.keyFor([
              name,
              requiredAddress,
              image?.contentType,
            ], imageBytes: image?.bytes),
          );
    } else {
      placeCode = ref
          .read(placeListProvider.notifier)
          .addPlace(
            name: name,
            address: address,
            localImageBytes: state.selectedImage?.bytes,
          )
          .id;
    }

    return PlaceFormSubmitResult.friendAdd(placeCode);
  }

  Future<PlaceFormSubmitResult> _update() async {
    final placeId = state.placeId!;
    final name = state.currentName.trim();
    final address = _normalizeAddress(state.currentAddress);
    var resultPlaceCode = placeId;

    if (ref.read(useRemoteApiProvider)) {
      // 새 파일과 key가 모두 없으면 서버에서 기존 사진을 삭제한다.
      if (state.hasExistingImage && !state.hasImageChange) {
        throw const _PlaceFormValidationException(
          placeFormImagePreservationMessage,
        );
      }

      final requiredAddress = _requiredAddress(address);

      final updatedPlace = await ref
          .read(placeRepositoryProvider)
          .updatePlace(
            code: placeId,
            name: name,
            address: requiredAddress,
            image: state.selectedImage?.toMultipartFile(),
          );
      resultPlaceCode = updatedPlace.id;
    } else {
      ref
          .read(placeListProvider.notifier)
          .updatePlace(
            id: placeId,
            name: name,
            address: address,
            localImageBytes: state.selectedImage?.bytes,
            clearLocalImage: state.useDefaultImage,
          );
    }

    return PlaceFormSubmitResult.home(resultPlaceCode);
  }
}

String? _normalizeAddress(String? address) {
  final trimmed = address?.trim();

  if (trimmed == null || trimmed.isEmpty) {
    return null;
  }

  return trimmed;
}

String _requiredAddress(String? address) {
  if (address == null || address.isEmpty) {
    throw const _PlaceFormValidationException(placeFormAddressRequiredMessage);
  }

  return address;
}

class _PlaceFormValidationException implements Exception {
  const _PlaceFormValidationException(this.message);

  final String message;
}

class _NextPlaceDraft {
  _NextPlaceDraft(this.session);
  final UserDataSession session;
  String? name;
  bool addressChanged = false;
  String? address;
}
