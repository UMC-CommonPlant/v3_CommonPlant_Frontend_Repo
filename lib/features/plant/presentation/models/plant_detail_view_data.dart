class PlantDetailViewData {
  const PlantDetailViewData({
    required this.placeCode,
    required this.placeName,
    required this.name,
    required this.species,
    required this.imageUrl,
    required this.imageAsset,
    required this.daysTogether,
    required this.dDayLabel,
    required this.startDate,
    required this.lastWateredDate,
    required this.wateringCycleLabel,
    required this.representativeMemo,
    required this.plantInfo,
    required this.memos,
    required this.supportsMemoActions,
    this.nameLookupFailed = false,
    this.placeLookupFailed = false,
  });

  final String? placeCode;
  final String placeName;
  final String name;
  final String species;
  final String? imageUrl;
  final String? imageAsset;
  final int? daysTogether;
  final String? dDayLabel;
  final String? startDate;
  final String? lastWateredDate;
  final String? wateringCycleLabel;
  final String? representativeMemo;
  final String? plantInfo;
  final List<PlantDetailMemoItem> memos;
  final bool supportsMemoActions;
  final bool nameLookupFailed;
  final bool placeLookupFailed;

  bool get hasLookupFailure => nameLookupFailed || placeLookupFailed;
}

class PlantDetailMemoItem {
  const PlantDetailMemoItem({
    required this.author,
    required this.content,
    required this.dateLabel,
    this.avatarAsset,
    this.thumbnailAsset,
    this.avatarUrl,
    this.thumbnailUrl,
  });

  final String author;
  final String content;
  final String dateLabel;
  final String? avatarAsset;
  final String? thumbnailAsset;
  final String? avatarUrl;
  final String? thumbnailUrl;
}
