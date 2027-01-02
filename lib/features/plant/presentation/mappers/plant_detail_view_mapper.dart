import 'package:commonplant_frontend/core/network/api_calendar_date.dart';
import 'package:commonplant_frontend/features/plant/domain/entities/plant_detail.dart';
import 'package:commonplant_frontend/features/plant/presentation/models/plant_detail_view_data.dart';

PlantDetailViewData? mapPlantDetailToViewData({
  required PlantDetail detail,
  required String? placeCode,
  required DateTime now,
  bool placeLookupFailed = false,
}) {
  if (detail.name.trim().isEmpty) {
    return null;
  }

  final registeredDate = parseApiCalendarDate(detail.registeredAt);
  final today = DateTime.utc(now.year, now.month, now.day);
  final daysTogether = registeredDate == null || registeredDate.isAfter(today)
      ? null
      : today.difference(registeredDate).inDays + 1;

  return PlantDetailViewData(
    placeCode: _nonBlank(detail.placeId) ?? placeCode,
    placeName: _nonBlank(detail.placeName) ?? '장소 정보 없음',
    name: detail.name.trim(),
    nameLookupFailed: detail.nameLookupFailed,
    placeLookupFailed: placeLookupFailed,
    species: _nonBlank(detail.species) ?? '학명 정보 없음',
    imageUrl: _nonBlank(detail.imageUrl),
    imageAsset: null,
    daysTogether: daysTogether,
    dDayLabel: null,
    startDate: registeredDate == null ? null : _formatDate(registeredDate),
    lastWateredDate: _formatApiDate(detail.lastWateredDate),
    wateringCycleLabel: null,
    representativeMemo: _nonBlank(detail.memo),
    plantInfo: _nonBlank(detail.description),
    supportsMemoActions: true,
  );
}

String? _nonBlank(String? value) {
  final normalized = value?.trim();
  return normalized == null || normalized.isEmpty ? null : normalized;
}

String? _formatApiDate(String? value) {
  final date = parseApiCalendarDate(value);
  return date == null ? null : _formatDate(date);
}

String _formatDate(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year}.$month.$day';
}
