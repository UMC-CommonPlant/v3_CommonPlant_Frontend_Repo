import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/features/place/data/datasources/place_remote_data_source.dart';
import 'package:commonplant_frontend/features/place/data/dtos/place_requests.dart';
import 'package:commonplant_frontend/features/place/data/mappers/place_mapper.dart';
import 'package:commonplant_frontend/features/place/domain/entities/place_detail.dart';
import 'package:commonplant_frontend/features/place/domain/entities/place_summary.dart';
import 'package:commonplant_frontend/features/place/domain/repositories/place_repository.dart';
import 'package:dio/dio.dart';

class PlaceRepositoryImpl implements PlaceRepository {
  const PlaceRepositoryImpl(this._remoteDataSource);

  final PlaceRemoteDataSource _remoteDataSource;

  @override
  Future<List<PlaceSummary>> fetchMyGardenPlaces() async {
    final data = await _remoteDataSource.getMyGarden();

    return placeSummariesFromResponse(data);
  }

  @override
  Future<List<PlaceSummary>> fetchUserPlaces() async {
    final data = await _remoteDataSource.getUserPlaces();

    return placeSummariesFromResponse(data);
  }

  @override
  Future<PlaceSummary> fetchPlace(String code) async {
    final data = await _remoteDataSource.getPlace(code);

    final place = placeSummaryFromResponse(data, fallbackId: code);
    _requireMatchingCode(place.id, code);
    return place;
  }

  @override
  Future<PlaceDetail> fetchPlaceDetail(String code) async {
    final data = await _remoteDataSource.getPlace(code);

    final detail = placeDetailFromResponse(data, fallbackCode: code);
    _requireMatchingCode(detail.code, code);
    return detail;
  }

  @override
  Future<List<PlaceMember>> fetchPlaceMembers(String code) async {
    final data = await _remoteDataSource.getPlaceMembers(code);

    return placeMembersFromResponse(data);
  }

  @override
  Future<void> changePlaceOwner({
    required String code,
    required String targetNanoId,
  }) {
    return _remoteDataSource.changePlaceOwner(
      code: code,
      targetNanoId: targetNanoId,
    );
  }

  @override
  Future<String> createPlace({
    String? idempotencyKey,
    required String name,
    required String address,
    MultipartFile? image,
  }) async {
    final request = CreatePlaceRequest(name: name, address: address);
    final data = await _remoteDataSource.createPlace(
      request,
      image: image,
      idempotencyKey: idempotencyKey,
    );

    return placeCodeFromCreateResponse(data);
  }

  @override
  Future<PlaceSummary> updatePlace({
    required String code,
    required String name,
    required String address,
    String? imageKey,
    MultipartFile? image,
  }) async {
    final request = UpdatePlaceRequest(
      name: name,
      address: address,
      imageKey: imageKey,
    );

    final data = await _remoteDataSource.updatePlace(
      code: code,
      request: request,
      image: image,
    );

    final place = updatedPlaceFromResponse(data, fallbackCode: code);
    _requireMatchingCode(place.id, code);
    return place;
  }

  @override
  Future<void> deletePlace(String code) {
    return _remoteDataSource.deletePlace(code);
  }

  @override
  Future<void> leavePlace(String code) {
    return _remoteDataSource.leavePlace(code);
  }

  @override
  Future<void> leaveAllPlaces() {
    return _remoteDataSource.leaveAllPlaces();
  }
}

void _requireMatchingCode(String actual, String requested) {
  if (actual != requested) {
    throw const ApiException(message: '요청한 장소와 응답의 코드가 다릅니다.');
  }
}
