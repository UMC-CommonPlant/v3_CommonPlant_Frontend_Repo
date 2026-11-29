import 'dart:typed_data';

import 'package:commonplant_frontend/features/image/data/models/selected_image.dart';
import 'package:commonplant_frontend/shared/forms/form_submit_state.dart';

enum PlaceFormMode { create, edit }

enum PlaceFormLoadStatus { loading, ready, notFound, failure }

class PlaceFormState {
  const PlaceFormState({
    required this.placeId,
    required this.mode,
    required this.initialName,
    required this.currentName,
    required this.initialAddress,
    required this.currentAddress,
    required this.loadStatus,
    required this.submitState,
    this.selectedImage,
    this.useDefaultImage = false,
    this.initialImageBytes,
    this.isPickingImage = false,
    this.initialImageUrl,
    this.loadErrorMessage,
  });

  const PlaceFormState.create()
    : this(
        placeId: null,
        mode: PlaceFormMode.create,
        initialName: '',
        currentName: '',
        initialAddress: null,
        currentAddress: null,
        loadStatus: PlaceFormLoadStatus.ready,
        submitState: const FormSubmitState.idle(),
      );

  const PlaceFormState.loading(String placeId)
    : this(
        placeId: placeId,
        mode: PlaceFormMode.edit,
        initialName: '',
        currentName: '',
        initialAddress: null,
        currentAddress: null,
        loadStatus: PlaceFormLoadStatus.loading,
        submitState: const FormSubmitState.idle(),
      );

  const PlaceFormState.edit({
    required String placeId,
    required String name,
    required String? address,
    String? imageUrl,
    Uint8List? localImageBytes,
  }) : this(
         placeId: placeId,
         mode: PlaceFormMode.edit,
         initialName: name,
         currentName: name,
         initialAddress: address,
         currentAddress: address,
         initialImageUrl: imageUrl,
         initialImageBytes: localImageBytes,
         loadStatus: PlaceFormLoadStatus.ready,
         submitState: const FormSubmitState.idle(),
       );

  const PlaceFormState.notFound(String placeId)
    : this(
        placeId: placeId,
        mode: PlaceFormMode.edit,
        initialName: '',
        currentName: '',
        initialAddress: null,
        currentAddress: null,
        loadStatus: PlaceFormLoadStatus.notFound,
        submitState: const FormSubmitState.idle(),
      );

  const PlaceFormState.failure(String placeId, String message)
    : this(
        placeId: placeId,
        mode: PlaceFormMode.edit,
        initialName: '',
        currentName: '',
        initialAddress: null,
        currentAddress: null,
        loadStatus: PlaceFormLoadStatus.failure,
        submitState: const FormSubmitState.idle(),
        loadErrorMessage: message,
      );

  final SelectedImage? selectedImage;
  final bool useDefaultImage;
  final bool isPickingImage;

  final String? placeId;
  final PlaceFormMode mode;
  final String initialName;
  final String currentName;
  final String? initialAddress;
  final String? currentAddress;
  final String? initialImageUrl;
  final Uint8List? initialImageBytes;
  final PlaceFormLoadStatus loadStatus;
  final FormSubmitState submitState;
  final String? loadErrorMessage;

  bool get isEdit => mode == PlaceFormMode.edit;

  bool get isSubmitting => submitState.isSubmitting;

  String? get nameErrorMessage => submitState.fieldError('name');

  String? get addressErrorMessage => submitState.fieldError('address');

  bool get hasExistingImage =>
      initialImageBytes != null ||
      (initialImageUrl?.trim().isNotEmpty ?? false);

  bool get hasImageChange => selectedImage != null || useDefaultImage;

  bool get hasChanges =>
      hasImageChange ||
      currentName.trim() != initialName ||
      currentAddress != initialAddress;

  bool get canSubmit {
    if (loadStatus != PlaceFormLoadStatus.ready ||
        isSubmitting ||
        isPickingImage) {
      return false;
    }

    return currentName.trim().isNotEmpty && (!isEdit || hasChanges);
  }

  PlaceFormState copyWith({
    SelectedImage? selectedImage,
    bool clearSelectedImage = false,
    bool? useDefaultImage,
    bool? isPickingImage,
    String? currentName,
    Object? currentAddress = _unset,
    FormSubmitState? submitState,
  }) {
    return PlaceFormState(
      selectedImage: clearSelectedImage
          ? null
          : selectedImage ?? this.selectedImage,
      useDefaultImage: useDefaultImage ?? this.useDefaultImage,
      isPickingImage: isPickingImage ?? this.isPickingImage,
      placeId: placeId,
      mode: mode,
      initialName: initialName,
      currentName: currentName ?? this.currentName,
      initialAddress: initialAddress,
      initialImageUrl: initialImageUrl,
      initialImageBytes: initialImageBytes,
      currentAddress: identical(currentAddress, _unset)
          ? this.currentAddress
          : currentAddress as String?,
      loadStatus: loadStatus,
      submitState: submitState ?? this.submitState,
      loadErrorMessage: loadErrorMessage,
    );
  }
}

const Object _unset = Object();
