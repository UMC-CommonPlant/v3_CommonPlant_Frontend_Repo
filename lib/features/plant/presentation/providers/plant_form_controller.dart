import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/api_calendar_date.dart';
import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/image/data/gateways/image_selection_gateway.dart';
import 'package:commonplant_frontend/features/place/place_feature_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_detail_remote_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_plant_watering_controller.dart';
import 'package:commonplant_frontend/features/plant/plant_repository_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/fixtures/plant_registration_place_fixture.dart';
import 'package:commonplant_frontend/features/plant/presentation/models/plant_registration_place.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_detail_remote_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_form_edit_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_form_state.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_list_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_registration_place_provider.dart';
import 'package:commonplant_frontend/shared/forms/form_submit_state.dart';
import 'package:commonplant_frontend/shared/forms/pending_creation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const String plantFormImagePreservationMessage =
    '기존 사진 정보를 확인할 수 없어 수정하지 못했어요. 다시 불러와 주세요.';

final plantFormControllerProvider = NotifierProvider.autoDispose
    .family<PlantFormController, PlantFormState, PlantFormArgs>(
      PlantFormController.new,
    );

enum PlantFormSubmitDestination { home, plantDetail }

class PlantFormSubmitResult {
  const PlantFormSubmitResult._({
    required this.destination,
    this.plantId,
    this.placeId,
  });

  const PlantFormSubmitResult.home()
    : this._(destination: PlantFormSubmitDestination.home);

  const PlantFormSubmitResult.plantDetail({
    required String plantId,
    String? placeId,
  }) : this._(
         destination: PlantFormSubmitDestination.plantDetail,
         plantId: plantId,
         placeId: placeId,
       );

  final PlantFormSubmitDestination destination;
  final String? plantId;
  final String? placeId;
}

class PlantFormController extends Notifier<PlantFormState> {
  PlantFormController(this.args);

  final PlantFormArgs args;

  int _imageGeneration = 0;
  bool _unconfirmedPhoto = false;
  String? _preferredPlaceId;
  bool Function()? _willClose;
  _NextPlantDraft? _next;

  // 새 편집 원본의 사진 키와 다음 화면에서 입력한 이름·날짜를 함께 사용한다.
  _NextPlantDraft? get _newInput {
    if (!state.isSubmitting || _willClose?.call() != false) return null;
    return _next ??= _NextPlantDraft(ref.read(userDataSessionProvider));
  }

  PlantFormState _restoreInput(PlantFormState fresh) {
    final draft = _next;
    _next = null;
    if (draft == null) return fresh;
    return fresh.copyWith(
      currentName: draft.name,
      currentLastWateredDate: draft.date ?? fresh.currentLastWateredDate,
    );
  }

  final _creation = PendingCreation();

  @override
  PlantFormState build() {
    _creation.clear();
    _imageGeneration++;
    _unconfirmedPhoto = false;
    _willClose = null;
    if (_next case final draft?
        when !isCurrentUserDataSession(ref, draft.session)) {
      _next = null;
    }
    _preferredPlaceId = _next?.placeId ?? args.placeId?.trim();
    final useRemoteApi = ref.watch(useRemoteApiProvider);
    if (useRemoteApi) {
      ref.watch(userDataSessionProvider);
    }
    final plantId = args.plantId;

    if (plantId != null) {
      final placeId = args.placeId?.trim();
      if (useRemoteApi) {
        if (placeId == null || placeId.isEmpty) {
          return PlantFormState.missingPlace(plantId: plantId);
        }
        // 닫힌 폼의 조회가 아직 진행 중이어도 새 폼의 원본으로 쓰지 않는다.
        // 물주기 실패 시 별도 갱신이 없으므로 대기 전에 무효화한다.
        if (ref.isFirstBuild) {
          ref.invalidate(remotePlantEditInfoProvider(plantId));
        }
        final watering = placePlantWateringControllerProvider((
          placeId: placeId,
          plantId: plantId,
        ));
        if (ref.watch(watering.select((state) => state.isSaving))) {
          return PlantFormState.loadingEdit(plantId: plantId, placeId: placeId);
        }
      }

      return ref
          .watch(plantFormEditInfoProvider(plantId))
          .when(
            data: (info) {
              if (info == null) {
                return PlantFormState.notFound(
                  plantId: plantId,
                  placeId: placeId,
                );
              }

              return _restoreInput(
                PlantFormState.edit(
                  plantId: plantId,
                  placeId: placeId,
                  wateringCycleSupported: !useRemoteApi,
                  wateringCycleDays: info.wateringCycleDays,
                  name: info.name.trim(),
                  imageKey: info.imageKey,
                  imageUrl: info.imageUrl,
                  lastWateredDate: apiCalendarDay(info.lastWateredDate),
                ),
              );
            },
            error: (error, stackTrace) => PlantFormState.failure(
              plantId: plantId,
              placeId: placeId,
              message: '식물 수정 정보를 불러오지 못했어요',
            ),
            loading: () =>
                PlantFormState.loadingEdit(plantId: plantId, placeId: placeId),
          );
    }

    ref.listen(plantRegistrationPlaceProvider, (previous, next) {
      state = _withRegistrationPlaces(
        state,
        next,
        preferredPlaceId: _preferredPlaceId,
        useRemoteApi: useRemoteApi,
      );
    });

    return _withRegistrationPlaces(
      _restoreInput(
        PlantFormState.create(
          wateringCycleSupported: !useRemoteApi,
          plantName: args.initialPlantName?.trim() ?? '',
          places: const [],
        ),
      ),
      ref.read(plantRegistrationPlaceProvider),
      preferredPlaceId: _preferredPlaceId,
      useRemoteApi: useRemoteApi,
    );
  }

  void updateName(String name) {
    if (state.loadStatus != PlantFormLoadStatus.ready) {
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

  void updateWateringCycle(String value) {
    if (!state.wateringCycleSupported ||
        state.isSubmitting ||
        state.loadStatus != PlantFormLoadStatus.ready) {
      return;
    }
    state = state.copyWith(
      wateringCycleInput: value,
      submitState: const FormSubmitState.idle(),
    );
  }

  void updateLastWateredDate(DateTime date) {
    if (state.loadStatus != PlantFormLoadStatus.ready) {
      return;
    }

    final formatted = _formatPlantWateringDate(date);
    _newInput?.date = formatted;
    state = state.copyWith(
      currentLastWateredDate: formatted,
      submitState: state.isSubmitting
          ? state.submitState
          : const FormSubmitState.idle(),
    );
  }

  void selectPlace(PlantRegistrationPlace place) {
    _syncRegistrationPlaces();
    if (state.isEdit ||
        state.loadStatus != PlantFormLoadStatus.ready ||
        !state.places.any((item) => item.id == place.id)) {
      return;
    }

    _newInput?.placeId = place.id;
    _preferredPlaceId = place.id;
    state = state.copyWith(
      selectedPlaceId: place.id,
      submitState: state.isSubmitting
          ? state.submitState
          : const FormSubmitState.idle(),
    );
  }

  void retryLoad() {
    if (state.loadStatus == PlantFormLoadStatus.missingPlace) return;
    final plantId = args.plantId;

    if (plantId == null) {
      ref.invalidate(userPlaceSummariesProvider);
      return;
    }

    ref.invalidate(remotePlantEditInfoProvider(plantId));
  }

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
        state = state.copyWith(selectedImage: image);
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

  void clearSelectedImage() {
    if (state.isSubmitting || state.isPickingImage) return;
    state = state.copyWith(
      clearSelectedImage: true,
      submitState: const FormSubmitState.idle(),
    );
  }

  Future<PlantFormSubmitResult?> submit({bool Function()? willClose}) async {
    _syncRegistrationPlaces();
    if (!state.canSubmit) {
      return null;
    }

    final requestRef = ref;
    final session = ref.read(userDataSessionProvider);
    final isRemote = ref.read(useRemoteApiProvider);
    if (isRemote && !session.isActive) return null;
    if (state.isEdit &&
        isRemote &&
        (state.hasUnresolvedImage || _unconfirmedPhoto) &&
        state.selectedImage == null) {
      state = state.copyWith(
        submitState: const FormSubmitState.failure(
          plantFormImagePreservationMessage,
        ),
      );
      return null;
    }

    final isEdit = state.isEdit;
    final submitted = state;
    _next = null;
    _willClose = isRemote ? willClose : null;
    final pending = isRemote && isEdit ? requestRef.keepAlive() : null;
    state = state.copyWith(submitState: const FormSubmitState.submitting());

    try {
      final result = isEdit
          ? await _update(requestRef, session)
          : await _create(requestRef, session);
      if (result == null || !isCurrentUserDataSession(requestRef, session)) {
        return null;
      }
      state = state.copyWith(submitState: const FormSubmitState.idle());

      final closing = _willClose?.call();
      if (closing != false) _next = null;
      if (isEdit && isRemote) {
        // 폼이 구독하는 수정 정보는 성공 결과를 확정한 뒤 갱신한다.
        ref.invalidate(remotePlantListProvider);
        ref.invalidate(remotePlantDetailProvider(result.plantId!));
        ref.invalidate(placeDetailProvider(result.placeId!));
        // 원래 폼이 사라졌다면 뒤늦게 재진입한 편집도 저장한 사진 키를 다시 읽는다.
        if (closing != true) {
          ref.invalidate(remotePlantEditInfoProvider(result.plantId!));
        }
      } else if (!isEdit && closing == false) {
        ref.invalidateSelf();
      }

      return result;
    } catch (error) {
      if (!isCurrentUserDataSession(requestRef, session)) return null;
      _next = null;
      if (isEdit &&
          state.selectedImage != null &&
          (error is! ApiException || error.isWriteUnconfirmed)) {
        // 응답이 끊긴 뒤 선택을 취소해도 예전 키로 서버 사진을 덮지 않는다.
        _unconfirmedPhoto = true;
      }
      state = state.copyWith(
        submitState: FormSubmitState.failureFrom(
          error,
          fallbackMessage: isEdit ? '식물 수정에 실패했어요' : '식물 등록에 실패했어요',
          changedFields: {
            if (submitted.currentName.trim() != state.currentName.trim())
              'nickname',
            if (submitted.currentLastWateredDate !=
                state.currentLastWateredDate)
              'lastWateredDate',
            if (submitted.selectedPlaceId != state.selectedPlaceId) 'placeCode',
          },
        ),
      );

      return null;
    } finally {
      if (requestRef.mounted) _willClose = null;
      pending?.close();
    }
  }

  void _syncRegistrationPlaces() {
    if (args.isEdit || !ref.read(useRemoteApiProvider)) return;

    // 화면 재빌드 전의 콜백도 무효화된 장소 목록으로 등록하지 못하게 한다.
    final places = ref.read(plantRegistrationPlaceProvider);
    state = _withRegistrationPlaces(
      state,
      places,
      preferredPlaceId: _preferredPlaceId,
      useRemoteApi: true,
    );
  }

  Future<PlantFormSubmitResult?> _create(
    Ref requestRef,
    UserDataSession session,
  ) async {
    final plantName = state.currentName.trim();
    final selectedPlace = state.selectedPlace!;

    if (ref.read(useRemoteApiProvider)) {
      final draft = state;
      // 서버의 소속 목록이 변경된 경우 다른 장소로 자동 등록하지 않는다.
      ref.invalidate(userPlaceSummariesProvider);
      final latest = await ref.read(plantRegistrationPlaceProvider.future);
      if (!isCurrentUserDataSession(requestRef, session)) return null;
      if (!latest.any((place) => place.id == selectedPlace.id)) {
        state = state.copyWith(
          submitState: const FormSubmitState.failure('등록할 장소를 다시 선택해 주세요.'),
        );
        return null;
      }
      // 장소 확인 중 폼을 닫으면 등록하지 않는다. 전송을 시작한 뒤에만 갱신까지 유지한다.
      final pending = requestRef.keepAlive();
      try {
        final image = draft.selectedImage;
        await ref
            .read(plantRepositoryProvider)
            .createPlant(
              placeCode: selectedPlace.id,
              nickname: plantName,
              lastWateredDate: draft.currentLastWateredDate,
              image: image?.toMultipartFile(),
              idempotencyKey: _creation.keyFor([
                selectedPlace.id,
                plantName,
                draft.currentLastWateredDate,
                image?.contentType,
              ], imageBytes: image?.bytes),
            );
        if (!isCurrentUserDataSession(requestRef, session)) return null;
        _creation.clear();
        ref.invalidate(remotePlantListProvider);
        ref.invalidate(placeDetailProvider(selectedPlace.id));
      } finally {
        pending.close();
      }
    }

    ref
        .read(plantListProvider.notifier)
        .addPlant(
          name: plantName,
          placeId: selectedPlace.id,
          placeName: selectedPlace.name,
          wateringCycleDays: state.wateringCycleSupported
              ? state.wateringCycleDays
              : null,
        );

    return const PlantFormSubmitResult.home();
  }

  Future<PlantFormSubmitResult?> _update(
    Ref requestRef,
    UserDataSession session,
  ) async {
    final plantId = state.plantId!;
    final plantName = state.currentName.trim();
    final placeId = state.placeId;

    if (ref.read(useRemoteApiProvider)) {
      if (placeId == null || placeId.isEmpty) {
        state = PlantFormState.missingPlace(plantId: plantId);
        return null;
      }
      await ref
          .read(plantRepositoryProvider)
          .updatePlant(
            plantId: plantId,
            placeCode: placeId,
            imageKey: state.initialImageKey,
            nickname: plantName,
            lastWateredDate: state.currentLastWateredDate,
            image: state.selectedImage?.toMultipartFile(),
          );
      if (!isCurrentUserDataSession(requestRef, session)) return null;
    }

    ref
        .read(plantListProvider.notifier)
        .updatePlant(
          id: plantId,
          name: plantName,
          wateringCycleDays: state.wateringCycleSupported
              ? state.wateringCycleDays
              : null,
        );

    return PlantFormSubmitResult.plantDetail(
      plantId: plantId,
      placeId: placeId,
    );
  }
}

PlantFormState _withRegistrationPlaces(
  PlantFormState state,
  AsyncValue<List<PlantRegistrationPlace>> value, {
  required bool useRemoteApi,
  required String? preferredPlaceId,
}) {
  final current = value.unwrapPrevious();
  if (!useRemoteApi) {
    final places = current.value ?? const [];
    return _withLoadedPlaces(
      state,
      places.isEmpty ? plantRegistrationPlaceFallbacks : places,
    );
  }

  return current.when(
    skipLoadingOnRefresh: false,
    skipLoadingOnReload: false,
    data: (places) =>
        _withLoadedPlaces(state, places, preferredPlaceId: preferredPlaceId),
    loading: () => state.copyWith(
      loadStatus: PlantFormLoadStatus.loading,
      loadErrorMessage: null,
      places: const [],
      selectedPlaceId: null,
    ),
    error: (error, stackTrace) => state.copyWith(
      loadStatus: PlantFormLoadStatus.failure,
      loadErrorMessage: '등록할 장소를 불러오지 못했어요',
      places: const [],
      selectedPlaceId: null,
    ),
  );
}

PlantFormState _withLoadedPlaces(
  PlantFormState state,
  List<PlantRegistrationPlace> places, {
  String? preferredPlaceId,
}) {
  return state.copyWith(
    loadStatus: places.isEmpty
        ? PlantFormLoadStatus.empty
        : PlantFormLoadStatus.ready,
    loadErrorMessage: null,
    places: places,
    selectedPlaceId: _effectiveSelectedPlaceId(
      places,
      preferredPlaceId ?? state.selectedPlaceId,
    ),
  );
}

String? _effectiveSelectedPlaceId(
  List<PlantRegistrationPlace> places,
  String? selectedPlaceId,
) {
  if (selectedPlaceId != null && selectedPlaceId.isNotEmpty) {
    return places.any((place) => place.id == selectedPlaceId)
        ? selectedPlaceId
        : null;
  }

  return places.isEmpty ? null : places.first.id;
}

String _formatPlantWateringDate(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');

  return '${date.year}-$month-$day';
}

class _NextPlantDraft {
  _NextPlantDraft(this.session);
  final UserDataSession session;
  String? name;
  String? date;
  String? placeId;
}
