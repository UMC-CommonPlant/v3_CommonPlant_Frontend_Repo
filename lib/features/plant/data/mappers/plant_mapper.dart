import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/network/api_response_parser.dart';
import 'package:commonplant_frontend/core/network/paged_list.dart';
import 'package:commonplant_frontend/features/plant/domain/entities/plant_detail.dart';
import 'package:commonplant_frontend/features/plant/domain/entities/plant_summary.dart';

Future<List<PlantSummary>> plantSummariesFromPages({
  required int startPage,
  required int size,
  required Future<Object?> Function(int page) fetch,
}) => fetchPagedList<PlantSummary>(
  startPage: startPage,
  size: size,
  fetch: fetch,
  parse: plantSummariesFromResponse,
  idOf: (plant) => plant.id,
  context: '식물 목록 조회',
);

List<PlantSummary> plantSummariesFromResponse(Object? data) {
  final items = jsonListFromResponse(data, context: '식물 목록 조회');

  return [for (final item in items) plantSummaryFromJson(item)];
}

PlantDetail plantDetailFromResponse(
  Object? data, {
  required String fallbackId,
}) {
  final object = unwrapJsonObject(data, context: '식물 상세 조회');

  return plantDetailFromJson(object, fallbackId: fallbackId);
}

PlantEditInfo plantEditInfoFromResponse(Object? data) {
  final object = unwrapJsonObject(data, context: '식물 수정 정보 조회');

  return plantEditInfoFromJson(object);
}

PlantSummary plantSummaryFromJson(JsonMap json) {
  return PlantSummary(
    id:
        readConsistentId(json, const ['id', 'plantId']) ??
        (throw const ApiException(message: '식물 ID가 없습니다.')),
    name: readRequiredString(json, const ['nickname', 'name'], '식물 이름'),
    placeId: readOptionalString(json, const ['placeId', 'placeCode']),
    placeName: readOptionalString(json, const ['placeName']),
    description: readOptionalString(json, const ['description']),
    imageUrl: readOptionalString(json, const [
      'representativeImageUrl',
      'imageUrl',
    ]),
  );
}

String? plantDisplayNameFromJson(JsonMap json) => readNonBlankString(
  json,
  const ['nickname', 'name', 'scientificNameKo', 'scientificNameEn'],
);

PlantDetail plantDetailFromJson(
  JsonMap json, {
  required String fallbackId,
  String? fallbackPlaceId,
  String? fallbackName,
  bool nameLookupFailed = false,
}) {
  final name = plantDisplayNameFromJson(json) ?? fallbackName;
  if (name == null || name.trim().isEmpty) {
    throw const ApiException(message: '식물 이름을 확인할 수 없습니다.');
  }
  return PlantDetail(
    id: readConsistentId(json, const ['id', 'plantId']) ?? fallbackId,
    name: name.trim(),
    nameLookupFailed: nameLookupFailed,
    placeId:
        readOptionalString(json, const ['placeId', 'placeCode']) ??
        fallbackPlaceId,
    placeName: readOptionalString(json, const ['placeName']),
    species: readNonBlankString(json, const [
      'scientificNameEn',
      'scientificNameKo',
      'species',
    ]),
    description: readOptionalString(json, const ['plantInfo', 'description']),
    lastWateredDate: readOptionalString(json, const ['lastWateredDate']),
    imageKey: readOptionalString(json, const ['imageKey']),
    imageUrl: readOptionalString(json, const ['imageUrl']),
    memo: readOptionalString(json, const ['memo']),
    registeredAt: readOptionalString(json, const ['registeredAt']),
  );
}

PlantEditInfo plantEditInfoFromJson(JsonMap json) {
  return PlantEditInfo(
    name: readRequiredString(json, const ['nickname', 'name'], '식물 애칭'),
    lastWateredDate: readOptionalString(json, const ['lastWateredDate']),
    imageKey: readOptionalString(json, const ['imageKey']),
    imageUrl: readOptionalString(json, const ['imageUrl']),
  );
}
