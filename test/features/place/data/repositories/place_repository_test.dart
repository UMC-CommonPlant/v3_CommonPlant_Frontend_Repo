import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/features/place/data/datasources/place_remote_data_source.dart';
import 'package:commonplant_frontend/features/place/data/dtos/place_requests.dart';
import 'package:commonplant_frontend/features/place/data/repositories/place_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PlaceRepository', () {
    test('탈퇴는 별도 endpoint로 위임하고 실패를 보존한다', () async {
      final dataSource = _LeaveDataSource();
      final repository = PlaceRepositoryImpl(dataSource);
      await repository.leavePlace('place-code');
      expect(dataSource.codes, ['place-code']);
      dataSource.failure = const ApiException(
        message: 'not found',
        statusCode: 404,
      );
      await expectLater(
        repository.leavePlace('place-code'),
        throwsA(same(dataSource.failure)),
      );
    });
    test('팀짱 위임은 code와 실제 nanoId를 그대로 전달하고 실패를 보존한다', () async {
      final dataSource = _OwnerDataSource();
      final repository = PlaceRepositoryImpl(dataSource);
      await repository.changePlaceOwner(code: 'place', targetNanoId: 'nano-id');
      expect(dataSource.requests, [(code: 'place', targetNanoId: 'nano-id')]);
      dataSource.failure = const ApiException(
        message: 'denied',
        statusCode: 403,
      );
      await expectLater(
        repository.changePlaceOwner(code: 'place', targetNanoId: 'nano-id'),
        throwsA(same(dataSource.failure)),
      );
    });
    test('소속 장소 목록의 잘못된 항목을 부분 성공으로 반환하지 않는다', () async {
      final repository = PlaceRepositoryImpl(
        _ResponsePlaceRemoteDataSource(
          userPlacesResponse: {
            'result': [
              {'code': 'place-1', 'name': '거실'},
              2,
            ],
          },
        ),
      );

      await expectLater(
        repository.fetchUserPlaces(),
        throwsA(
          isA<ApiException>().having(
            (error) => error.message,
            'message',
            contains('장소 목록 조회 응답 목록 2번째 항목'),
          ),
        ),
      );
    });

    test('장소 멤버 응답을 code별 typed 목록으로 반환한다', () async {
      final dataSource = _ResponsePlaceRemoteDataSource(
        membersResponse: {
          'result': [
            {
              'nanoId': 'member-id',
              'name': 'API 멤버',
              'image': 'https://example.com/member.png',
              'owner': false,
            },
          ],
        },
      );
      final repository = PlaceRepositoryImpl(dataSource);

      final members = await repository.fetchPlaceMembers('place-1');

      expect(dataSource.requestedMembersCode, 'place-1');
      expect(members.single.name, 'API 멤버');
      expect(members.single.nanoId, 'member-id');
      expect(members.single.isOwner, isFalse);
      expect(members.single.imageUrl, 'https://example.com/member.png');
    });

    test('myGarden 응답의 장소 목록을 반환한다', () async {
      final repository = PlaceRepositoryImpl(
        _ResponsePlaceRemoteDataSource(
          myGardenResponse: {
            'result': {
              'name': '커먼이',
              'placeList': [
                {'code': 'place-1', 'name': '거실', 'member': '2'},
              ],
            },
          },
        ),
      );

      final places = await repository.fetchMyGardenPlaces();

      expect(places.single.id, 'place-1');
      expect(places.single.name, '거실');
      expect(places.single.memberCount, 2);
    });

    test('장소 상세 응답을 멤버와 식물 도메인 모델로 반환한다', () async {
      final repository = PlaceRepositoryImpl(
        _ResponsePlaceRemoteDataSource(
          placeResponse: {
            'result': {
              'code': 'place-1',
              'name': '거실',
              'address': '서울시',
              'owner': true,
              'userList': [
                {'name': '커먼맘'},
              ],
              'plantList': [
                {'plantId': 1, 'scientificNameKo': '몬스테라'},
              ],
            },
          },
        ),
      );

      final detail = await repository.fetchPlaceDetail('place-1');

      expect(detail.code, 'place-1');
      expect(detail.isOwner, isTrue);
      expect(detail.members.single.name, '커먼맘');
      expect(detail.plants.single.id, '1');
    });

    test('장소 생성은 선택된 이미지 파일을 datasource에 전달한다', () async {
      final dataSource = _ImagePlaceRemoteDataSource();
      final repository = PlaceRepositoryImpl(dataSource);
      final image = MultipartFile.fromString(
        'image-bytes',
        filename: 'place.png',
      );

      final code = await repository.createPlace(
        name: '거실',
        address: '서울시 성북구',
        image: image,
      );

      expect(code, 'created-place');
      expect(dataSource.latestCreateImage, same(image));
      expect(dataSource.latestCreateRequest?.toJson(), {
        'name': '거실',
        'address': '서울시 성북구',
      });
    });

    test('장소 수정은 선택된 이미지 파일을 datasource에 전달한다', () async {
      final dataSource = _ImagePlaceRemoteDataSource();
      final repository = PlaceRepositoryImpl(dataSource);
      final image = MultipartFile.fromString(
        'image-bytes',
        filename: 'place.png',
      );

      final place = await repository.updatePlace(
        code: 'place-1',
        name: '거실',
        address: '서울시 성북구',
        image: image,
      );

      expect(place.id, 'place-1');
      expect(place.name, '거실');
      expect(place.imageUrl, 'https://example.com/place.png');
      expect(dataSource.latestUpdateImage, same(image));
      expect(dataSource.latestUpdateRequest?.toJson(), {
        'name': '거실',
        'address': '서울시 성북구',
      });
    });
  });
}

class _LeaveDataSource extends Fake implements PlaceRemoteDataSource {
  final codes = <String>[];
  Object? failure;
  @override
  Future<void> leavePlace(String code) async {
    codes.add(code);
    if (failure case final error?) throw error;
  }
}

class _OwnerDataSource extends Fake implements PlaceRemoteDataSource {
  final requests = <({String code, String targetNanoId})>[];
  Object? failure;

  @override
  Future<void> changePlaceOwner({
    required String code,
    required String targetNanoId,
  }) async {
    requests.add((code: code, targetNanoId: targetNanoId));
    if (failure case final error?) throw error;
  }
}

class _ResponsePlaceRemoteDataSource extends Fake
    implements PlaceRemoteDataSource {
  _ResponsePlaceRemoteDataSource({
    this.myGardenResponse,
    this.placeResponse,
    this.membersResponse,
    this.userPlacesResponse,
  });

  final Object? myGardenResponse;
  final Object? placeResponse;
  final Object? membersResponse;
  final Object? userPlacesResponse;
  String? requestedMembersCode;

  @override
  Future<Object?> getMyGarden() async => myGardenResponse;

  @override
  Future<Object?> getUserPlaces() async => userPlacesResponse;

  @override
  Future<Object?> getPlace(String code) async => placeResponse;

  @override
  Future<Object?> getPlaceMembers(String code) async {
    requestedMembersCode = code;
    return membersResponse;
  }
}

class _ImagePlaceRemoteDataSource extends Fake
    implements PlaceRemoteDataSource {
  CreatePlaceRequest? latestCreateRequest;
  UpdatePlaceRequest? latestUpdateRequest;
  MultipartFile? latestCreateImage;
  MultipartFile? latestUpdateImage;

  @override
  Future<Object?> createPlace(
    CreatePlaceRequest request, {
    String? idempotencyKey,
    MultipartFile? image,
  }) async {
    latestCreateRequest = request;
    latestCreateImage = image;

    return {'result': 'created-place'};
  }

  @override
  Future<Object?> updatePlace({
    required String code,
    required UpdatePlaceRequest request,
    MultipartFile? image,
  }) async {
    latestUpdateRequest = request;
    latestUpdateImage = image;

    return {
      'result': {
        'code': code,
        'name': request.name,
        'address': request.address,
        'imgUrl': 'https://example.com/place.png',
      },
    };
  }
}
