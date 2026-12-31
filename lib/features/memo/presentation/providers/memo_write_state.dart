import 'package:commonplant_frontend/features/image/data/models/selected_image.dart';

const int memoWriteMaxContentLength = 200;
const int memoWriteMaxPhotoCount = 1;

enum MemoWriteSubmitStatus { idle, submitting, success, failure }

class MemoWriteState {
  const MemoWriteState({
    required this.plantId,
    required this.content,
    this.originalContent = '',
    required this.hasPhoto,
    required this.submitStatus,
    this.errorMessage,
    this.isPicking = false,
    this.selectedImage,
    this.imageKey,
    this.imageUrl,
    this.imageAsset,
    this.isLoading = false,
    this.loadFailed = false,
  });

  const MemoWriteState.initial(String plantId)
    : this(
        plantId: plantId,
        content: '',
        hasPhoto: false,
        submitStatus: MemoWriteSubmitStatus.idle,
      );

  final bool isPicking;
  final SelectedImage? selectedImage;
  final String? imageKey;
  final String? imageUrl;
  final String? imageAsset;
  final bool isLoading;
  final bool loadFailed;
  final String plantId;
  final String content;
  final String originalContent;
  final bool hasPhoto;
  final MemoWriteSubmitStatus submitStatus;
  final String? errorMessage;

  bool get hasUnsavedChanges =>
      submitStatus != MemoWriteSubmitStatus.success &&
      (content != originalContent ||
          selectedImage != null ||
          hasPhoto != (hasOriginalPhoto || imageAsset != null));

  bool get isSubmitting => submitStatus == MemoWriteSubmitStatus.submitting;

  bool get canSubmit =>
      canEdit &&
      content.trim().isNotEmpty &&
      content.trim().length <= memoWriteMaxContentLength &&
      !missingImageKey;

  bool get canEdit =>
      !isPicking &&
      !isLoading &&
      !loadFailed &&
      !isSubmitting &&
      submitStatus != MemoWriteSubmitStatus.success;

  bool get hasOriginalPhoto => imageKey != null || imageUrl != null;

  bool get keepsOriginal =>
      hasOriginalPhoto && hasPhoto && selectedImage == null;

  bool get missingImageKey => keepsOriginal && imageKey == null;

  bool get canRestorePhoto => hasOriginalPhoto && !keepsOriginal;

  MemoWriteState copyWith({
    String? content,
    bool? hasPhoto,
    bool? isPicking,
    SelectedImage? selectedImage,
    bool clearSelection = false,
    MemoWriteSubmitStatus? submitStatus,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return MemoWriteState(
      plantId: plantId,
      content: content ?? this.content,
      originalContent: originalContent,
      hasPhoto: hasPhoto ?? this.hasPhoto,
      isPicking: isPicking ?? this.isPicking,
      isLoading: isLoading,
      loadFailed: loadFailed,
      selectedImage: clearSelection
          ? null
          : selectedImage ?? this.selectedImage,
      imageKey: imageKey,
      imageUrl: imageUrl,
      imageAsset: imageAsset,
      submitStatus: submitStatus ?? this.submitStatus,
      errorMessage: clearErrorMessage
          ? null
          : errorMessage ?? this.errorMessage,
    );
  }
}
