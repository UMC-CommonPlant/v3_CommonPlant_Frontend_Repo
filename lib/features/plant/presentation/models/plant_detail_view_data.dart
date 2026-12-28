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
  final bool supportsMemoActions;
  final bool nameLookupFailed;
  final bool placeLookupFailed;

  bool get hasLookupFailure => nameLookupFailed || placeLookupFailed;
}
