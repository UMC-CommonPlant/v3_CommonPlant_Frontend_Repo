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

    test('요청한 장소와 응답 코드가 다르면 상세와 수정 정보를 반환하지 않는다', () async {
      for (final codes in [
        {'code': 'other'},
        {'placeCode': 'other'},
        {'code': 'shared', 'placeCode': 'other'},
      ]) {
        final repository = PlaceRepositoryImpl(
          _ResponsePlaceRemoteDataSource(
            placeResponse: {
              'result': {...codes, 'name': '다른 정원', 'owner': true},
            },
          ),
        );
        await expectLater(
          repository.fetchPlaceDetail('shared'),
          throwsA(isA<ApiException>()),
          reason: codes.toString(),
        );
        await expectLater(
          repository.fetchPlace('shared'),
          throwsA(isA<ApiException>()),
          reason: codes.toString(),
        );
      }
    });

    test('장소 목록과 편집은 내부 숫자 ID보다 장소 코드를 우선한다', () async {
      const place = {'id': 37, 'code': 'shared', 'name': '공동 정원'};
      final repository = PlaceRepositoryImpl(
        _ResponsePlaceRemoteDataSource(
          userPlacesResponse: {
            'result': [place],
          },
          placeResponse: {'result': place},
        ),
      );
      expect((await repository.fetchUserPlaces()).single.id, 'shared');
      expect((await repository.fetchPlace('shared')).id, 'shared');
      expect((await repository.fetchPlaceDetail('shared')).code, 'shared');
    });

    test('장소 코드가 없는 기존 응답은 조회에 사용한 코드를 유지한다', () async {
      final repository = PlaceRepositoryImpl(
        _ResponsePlaceRemoteDataSource(
          placeResponse: {
            'result': {'name': '공동 정원'},
          },
        ),
      );
      expect((await repository.fetchPlace('shared')).id, 'shared');
      expect((await repository.fetchPlaceDetail('shared')).code, 'shared');
    });

    test('코드 없는 응답의 내부 ID는 목록에서만 장소 식별자로 사용한다', () async {
      const place = {'id': 37, 'name': '공동 정원'};
      final repository = PlaceRepositoryImpl(
        _ResponsePlaceRemoteDataSource(
          userPlacesResponse: {
            'result': [place],
          },
          placeResponse: {'result': place},
        ),
      );
      expect((await repository.fetchUserPlaces()).single.id, '37');
      expect((await repository.fetchPlace('shared')).id, 'shared');
      final updated = await repository.updatePlace(
        code: 'shared',
        name: '공동 정원',
        address: '서울시',
      );
      expect(updated.id, 'shared');
    });

    test('다른 장소의 수정 응답을 현재 장소의 저장 결과로 처리하지 않는다', () async {
      final repository = PlaceRepositoryImpl(
        _ResponsePlaceRemoteDataSource(
          placeResponse: {
            'result': {'code': 'other', 'name': '다른 정원'},
          },
        ),
      );
      await expectLater(
        repository.updatePlace(code: 'shared', name: '공동 정원', address: '서울시'),
        throwsA(isA<ApiException>()),
      );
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
  Future<Object?> updatePlace({
    required String code,
    required UpdatePlaceRequest request,
    MultipartFile? image,
  }) async => placeResponse;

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
