const int memoWriteMaxContentLength = 200;
const int memoWriteMaxPhotoCount = 1;

enum MemoWriteSubmitStatus { idle, submitting, success, failure }

class MemoWriteState {
  const MemoWriteState({
    required this.plantId,
    required this.content,
    required this.hasPhoto,
    required this.submitStatus,
    this.errorMessage,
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

  final String? imageKey;
  final String? imageUrl;
  final String? imageAsset;
  final bool isLoading;
  final bool loadFailed;
  final String plantId;
  final String content;
  final bool hasPhoto;
  final MemoWriteSubmitStatus submitStatus;
  final String? errorMessage;

  bool get isSubmitting => submitStatus == MemoWriteSubmitStatus.submitting;

  bool get canSubmit =>
      !isLoading &&
      !loadFailed &&
      !isSubmitting &&
      submitStatus != MemoWriteSubmitStatus.success &&
      content.trim().isNotEmpty &&
      content.trim().length <= memoWriteMaxContentLength &&
      !missingImageKey;

  bool get missingImageKey => imageUrl != null && imageKey == null;

  MemoWriteState copyWith({
    String? content,
    bool? hasPhoto,
    bool clearImage = false,
    MemoWriteSubmitStatus? submitStatus,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return MemoWriteState(
      plantId: plantId,
      content: content ?? this.content,
      hasPhoto: hasPhoto ?? this.hasPhoto,
      isLoading: isLoading,
      loadFailed: loadFailed,
      imageKey: clearImage ? null : imageKey,
      imageUrl: clearImage ? null : imageUrl,
      imageAsset: clearImage ? null : imageAsset,
      submitStatus: submitStatus ?? this.submitStatus,
      errorMessage: clearErrorMessage
          ? null
          : errorMessage ?? this.errorMessage,
    );
  }
}
