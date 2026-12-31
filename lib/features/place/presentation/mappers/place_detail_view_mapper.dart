import 'package:commonplant_frontend/core/network/api_calendar_date.dart';
import 'package:commonplant_frontend/features/place/domain/entities/place_detail.dart';
import 'package:commonplant_frontend/features/place/presentation/models/place_detail_role.dart';
import 'package:commonplant_frontend/features/place/presentation/models/place_detail_view_data.dart';

PlaceDetailViewData? mapPlaceDetailToViewData(
  PlaceDetail detail, {
  Map<String, String> namesById = const {},
}) {
  if (detail.name.trim().isEmpty) {
    return null;
  }

  return PlaceDetailViewData(
    role: detail.isOwner ? PlaceDetailRole.leader : PlaceDetailRole.member,
    name: detail.name,
    address: detail.address,
    friends: [
      for (final (index, member) in detail.members.indexed)
        PlaceDetailFriendItem(
          id: _nonBlank(member.nanoId) ?? 'member-${index + 1}',
          isOwner: member.isOwner ?? false,
          name: member.name,
          imageUrl: _nonBlank(member.imageUrl),
        ),
    ],
    plants: [
      for (final plant in detail.plants) _mapPlant(plant, namesById[plant.id]),
    ],
  );
}

PlaceDetailPlantItem _mapPlant(PlacePlant plant, String? listName) {
  final wateredDay = _calendarDay(plant.lastWateredDate);
  final date = wateredDay ?? _calendarDay(plant.registeredAt);
  final dateTypeLabel = wateredDay != null
      ? '마지막 물주기'
      : date != null
      ? '등록일'
      : null;

  return PlaceDetailPlantItem(
    id: plant.id,
    name: plant.displayName ?? _nonBlank(listName) ?? '식물 #${plant.id}',
    species:
        _nonBlank(plant.scientificNameEn) ??
        _nonBlank(plant.scientificNameKo) ??
        '학명 정보 없음',
    description:
        _nonBlank(plant.description) ?? _nonBlank(plant.memo) ?? '등록된 설명이 없어요',
    dDayLabel: dateTypeLabel,
    dateLabel: date?.replaceAll('-', '.'),
    canWater: true,
    lastWateredDate: wateredDay,
    imageUrl: _nonBlank(plant.imageUrl),
  );
}

String? _calendarDay(String? value) =>
    parseApiCalendarDate(value)?.toIso8601String().substring(0, 10);

String? _nonBlank(String? value) {
  final normalized = value?.trim();
  return normalized == null || normalized.isEmpty ? null : normalized;
}
