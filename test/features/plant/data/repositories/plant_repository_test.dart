import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/features/plant/data/datasources/plant_remote_data_source.dart';
import 'package:commonplant_frontend/features/plant/data/dtos/plant_requests.dart';
import 'package:commonplant_frontend/features/plant/data/repositories/plant_repository.dart';
import 'package:commonplant_frontend/features/plant/plant_repository_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_detail_view_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_place_code_provider.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/user_data_session.dart';

void main() {
  group('PlantRepository', () {
    test(
      'detail remains visible when both enrichment and place lookup fail',
      () async {
        final source = _FailingEditSource({
          'plantId': 19,
          'lastWateredDate': '2026-12-15',
        }, const ApiException(message: 'server', kind: ApiFailureKind.server));
        final container = ProviderContainer(
          overrides: [
            authenticatedUserDataSession,
            useRemoteApiProvider.overrideWithValue(true),
            plantRepositoryProvider.overrideWithValue(
              PlantRepositoryImpl(source),
            ),
            remotePlantPlaceCodeProvider('19').overrideWith(
              (ref) async => throw const ApiException(
                message: 'server',
                kind: ApiFailureKind.server,
              ),
            ),
          ],
        );
        addTearDown(container.dispose);
        final view = await container.read(
          plantRemoteDetailViewProvider((
            plantId: '19',
            placeCode: null,
          )).future,
        );
        expect(view?.name, '이름을 불러오지 못한 식물');
        expect(view?.lastWateredDate, '2026.12.15');
        expect(view?.placeCode, isNull);
      },
    );

    test('이름 보충 실패에도 상세는 표시한다', () async {
      final source = _FailingEditSource({
        'plantId': 19,
        'lastWateredDate': '2026-12-15',
      }, const ApiException(message: 'server', kind: ApiFailureKind.server));
      final detail = await PlantRepositoryImpl(
        source,
      ).fetchPlant(plantId: '19');
      expect(detail.name, '이름을 불러오지 못한 식물');
      expect(detail.lastWateredDate, '2026-12-15');
      expect(source.editIds, ['19']);
      final container = ProviderContainer(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          plantRepositoryProvider.overrideWithValue(
            PlantRepositoryImpl(source),
          ),
        ],
      );
      addTearDown(container.dispose);
      final view = await container.read(
        plantRemoteDetailViewProvider((
          plantId: '19',
          placeCode: 'place-1',
        )).future,
      );
      expect(view?.name, '이름을 불러오지 못한 식물');
      expect(view?.lastWateredDate, '2026.12.15');
    });

    test('인증 만료, 인증서 오류와 취소는 전파한다', () async {
      for (final kind in [
        ApiFailureKind.unauthenticated,
        ApiFailureKind.cancelled,
        ApiFailureKind.certificate,
      ]) {
        final error = ApiException(message: 'failure', kind: kind);
        final source = _FailingEditSource({'plantId': 19}, error);
        await expectLater(
          PlantRepositoryImpl(source).fetchPlant(plantId: '19'),
          throwsA(same(error)),
        );
      }
    });

    test('이름 보충 중 필드 오류를 포함한 재인증 응답도 그대로 전파한다', () async {
      final request = RequestOptions(path: '/plants/19/edit');
      final error = ApiException.fromDio(
        DioException(
          requestOptions: request,
          type: DioExceptionType.badResponse,
          response: Response<Map<String, Object?>>(
            requestOptions: request,
            statusCode: 401,
            data: {
              'code': 'A004',
              'errors': [
                {'field': 'token', 'reason': 'expired'},
              ],
            },
          ),
        ),
      );
      expect(error.requiresReauthentication, isTrue);
      final source = _FailingEditSource({'plantId': 19}, error);
      await expectLater(
        PlantRepositoryImpl(source).fetchPlant(plantId: '19'),
        throwsA(same(error)),
      );
    });

    test('학명이 없는 식물은 같은 ID의 수정 정보에서 애칭만 보충한다', () async {
      final source = _DetailSource({
        'plantId': 19,
        'scientificNameKo': null,
        'scientificNameEn': ' ',
        'lastWateredDate': '2026-12-15',
      });
      final detail = await PlantRepositoryImpl(
        source,
      ).fetchPlant(plantId: '19');
      expect(detail.name, '새싹');
      expect(detail.lastWateredDate, '2026-12-15');
      expect(detail.species, isNull);
      expect(source.editIds, ['19']);
    });

    test('상세에 표시할 이름이 있으면 추가 요청을 보내지 않는다', () async {
      final source = _DetailSource({'plantId': 19, 'scientificNameEn': 'Iris'});
      final detail = await PlantRepositoryImpl(
        source,
      ).fetchPlant(plantId: '19');
      expect(detail.name, 'Iris');
      expect(source.editIds, isEmpty);
    });

    test('이름이 있어도 요청한 식물과 다른 상세는 반환하지 않는다', () async {
      for (final key in ['plantId', 'id']) {
        final source = _DetailSource({key: 20, 'nickname': '다른 식물'});
        await expectLater(
          PlantRepositoryImpl(source).fetchPlant(plantId: '19'),
          throwsA(isA<ApiException>()),
          reason: key,
        );
        expect(source.editIds, isEmpty);
      }
    });

    test('이름이 있고 ID를 생략한 기존 응답은 요청 ID를 사용한다', () async {
      final source = _DetailSource({'nickname': '새싹'});
      final detail = await PlantRepositoryImpl(
        source,
      ).fetchPlant(plantId: '19');
      expect(detail.id, '19');
      expect(detail.name, '새싹');
      expect(source.editIds, isEmpty);
    });

    test('다른 식물의 수정 정보에서 애칭과 기존 사진 키를 가져오지 않는다', () async {
      final source = _DetailSource(
        {'plantId': 19},
        editInfo: {'plantId': 20, 'nickname': '다른 식물', 'imageKey': 'other.jpg'},
      );
      final repository = PlantRepositoryImpl(source);
      await expectLater(
        repository.fetchPlantEditInfo(plantId: '19'),
        throwsA(isA<ApiException>()),
      );
      final detail = await repository.fetchPlant(plantId: '19');
      expect(detail.nameLookupFailed, isTrue);
      expect(detail.name, isNot('다른 식물'));
    });

    test('이름과 ID가 없거나 다른 식물의 응답이면 애칭을 섞지 않는다', () async {
      for (final id in [null, 20]) {
        final source = _DetailSource({'plantId': id});
        await expectLater(
          PlantRepositoryImpl(source).fetchPlant(plantId: '19'),
          throwsA(isA<ApiException>()),
        );
        expect(source.editIds, isEmpty);
      }
    });

    test('응답의 식물 ID 두 개가 충돌하면 수정 정보와 합치지 않는다', () async {
      final source = _DetailSource({'plantId': 19, 'id': 20});
      await expectLater(
        PlantRepositoryImpl(source).fetchPlant(plantId: '19'),
        throwsA(isA<ApiException>()),
      );
      expect(source.editIds, isEmpty);
    });

    test('이름 수정의 기존 image key는 DTO와 datasource에 유지된다', () async {
      final dataSource = _ImagePlantRemoteDataSource();
      final repository = PlantRepositoryImpl(dataSource);

      await repository.updatePlant(
        plantId: 'plant-1',
        placeCode: 'place-1',
        nickname: '몬테라',
        imageKey: 'images/existing.png',
      );

      expect(dataSource.latestUpdateRequest?.toJson(), {
        'imageKey': 'images/existing.png',
        'nickname': '몬테라',
      });
      expect(dataSource.latestUpdateImage, isNull);
    });

    test('식물 생성은 선택된 이미지 파일을 datasource에 전달한다', () async {
      final dataSource = _ImagePlantRemoteDataSource();
      final repository = PlantRepositoryImpl(dataSource);
      final image = MultipartFile.fromString(
        'image-bytes',
        filename: 'plant.png',
      );

      await repository.createPlant(
        placeCode: 'place-1',
        nickname: '몬스테라',
        image: image,
      );

      expect(dataSource.latestCreateImage, same(image));
      expect(dataSource.latestCreateRequest?.toJson(), {
        'placeCode': 'place-1',
        'nickname': '몬스테라',
      });
    });

    test('식물 수정은 선택된 이미지 파일을 datasource에 전달한다', () async {
      final dataSource = _ImagePlantRemoteDataSource();
      final repository = PlantRepositoryImpl(dataSource);
      final image = MultipartFile.fromString(
        'image-bytes',
        filename: 'plant.png',
      );

      await repository.updatePlant(
        plantId: 'plant-1',
        placeCode: 'place-1',
        nickname: '몬스테라',
        image: image,
      );

      expect(dataSource.latestUpdateImage, same(image));
      expect(dataSource.latestUpdateRequest?.toJson(), {'nickname': '몬스테라'});
    });
  });
}

class _ImagePlantRemoteDataSource extends Fake
    implements PlantRemoteDataSource {
  CreatePlantRequest? latestCreateRequest;
  UpdatePlantRequest? latestUpdateRequest;
  MultipartFile? latestCreateImage;
  MultipartFile? latestUpdateImage;

  @override
  Future<void> createPlant(
    CreatePlantRequest request, {
    String? idempotencyKey,
    MultipartFile? image,
  }) async {
    latestCreateRequest = request;
    latestCreateImage = image;
  }

  @override
  Future<void> updatePlant({
    required String plantId,
    required String placeCode,
    required UpdatePlantRequest request,
    MultipartFile? image,
  }) async {
    latestUpdateRequest = request;
    latestUpdateImage = image;
  }
}

class _DetailSource extends Fake implements PlantRemoteDataSource {
  _DetailSource(this.detail, {this.editInfo = const {'nickname': '새싹'}});
  final Map<String, Object?> detail;
  final Map<String, Object?> editInfo;
  final editIds = <String>[];

  @override
  Future<Object?> getPlant({required String plantId}) async => {
    'result': detail,
  };

  @override
  Future<Object?> getPlantEditInfo({required String plantId}) async {
    editIds.add(plantId);
    return {'result': editInfo};
  }
}

class _FailingEditSource extends _DetailSource {
  _FailingEditSource(super.detail, this.error);

  final ApiException error;

  @override
  Future<Object?> getPlantEditInfo({required String plantId}) async {
    editIds.add(plantId);
    throw error;
  }
}
