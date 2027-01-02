import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/network/confirmed_response.dart';
import 'package:commonplant_frontend/features/friend/data/datasources/friend_remote_data_source.dart';
import 'package:commonplant_frontend/features/friend/data/dtos/friend_requests.dart';
import 'package:commonplant_frontend/features/login/data/datasources/auth_remote_data_source.dart';
import 'package:commonplant_frontend/features/login/data/dtos/auth_requests.dart';
import 'package:commonplant_frontend/features/memo/data/datasources/memo_remote_data_source.dart';
import 'package:commonplant_frontend/features/place/data/datasources/place_remote_data_source.dart';
import 'package:commonplant_frontend/features/plant/data/datasources/plant_remote_data_source.dart';
import 'package:commonplant_frontend/features/plant/data/dtos/plant_requests.dart';
import 'package:commonplant_frontend/features/user/data/datasources/user_remote_data_source.dart';
import 'package:commonplant_frontend/features/user/data/dtos/user_requests.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final requests = <String, Future<void> Function(Dio)>{
    '로그인': (dio) => AuthRemoteDataSource(
      dio,
    ).login(const LoginRequest(provider: 'KAKAO', token: 'fixture')),
    '사용자 정보 수정': (dio) =>
        UserRemoteDataSource(dio).updateMe(const UpdateUserRequest(name: '수정')),
    '장소 목록': (dio) => DioPlaceRemoteDataSource(dio).getUserPlaces(),
    '장소 삭제': (dio) => DioPlaceRemoteDataSource(dio).deletePlace('garden'),
    '팀장 위임': (dio) => DioPlaceRemoteDataSource(
      dio,
    ).changePlaceOwner(code: 'garden', targetNanoId: 'friend'),
    '식물 등록': (dio) => DioPlantRemoteDataSource(
      dio,
    ).createPlant(const CreatePlantRequest(placeCode: 'garden', nickname: '잎')),
    '물주기': (dio) => DioPlantRemoteDataSource(dio).updatePlant(
      plantId: '1',
      placeCode: 'garden',
      request: const UpdatePlantRequest(lastWateredDate: '2026-12-31'),
    ),
    '초대 수락': (dio) => FriendRemoteDataSource(
      dio,
    ).acceptRequest(const FriendDecisionRequest(friendId: 2)),
    '메모 등록': (dio) =>
        MemoRemoteDataSource(dio).save(plantId: '1', content: '새 잎'),
  };

  for (final entry in requests.entries) {
    test('${entry.key} 요청은 HTTP 200이라도 실패가 명시된 응답을 성공으로 처리하지 않는다', () async {
      for (final payload in [
        {
          'success': false,
          'result': {'id': '1'},
        },
        {'isSuccess': false},
        {'success': true, 'isSuccess': false},
        {'success': 'false'},
        '{"success":false,"result":null}',
      ]) {
        await expectLater(
          entry.value(_dio(payload)),
          throwsA(isA<ApiException>()),
        );
      }
    });
  }

  test('필드 오류의 코드와 사유만 전달하고 응답 원문은 남기지 않는다', () async {
    final source = DioPlantRemoteDataSource(
      _dio({
        'success': false,
        'code': 'P004',
        'message': 'private-input',
        'errors': [
          {
            'field': 'plant.nickname',
            'reason': '다시 입력',
            'value': 'private-input',
          },
        ],
      }),
    );
    await expectLater(
      source.getPlantEditInfo(plantId: '1'),
      throwsA(
        isA<ApiException>()
            .having((e) => e.code, 'code', 'P004')
            .having(
              (e) => e.fieldErrorMessages['nickname'],
              'nickname',
              '다시 입력',
            )
            .having(
              (e) => e.toString(),
              '로그',
              isNot(contains('private-input')),
            ),
      ),
    );
  });

  test('기존 목록·본문 없는 쓰기는 허용하고 탈퇴의 성공 확인은 유지한다', () async {
    final legacy = {'result': <Object>[]};
    final places = DioPlaceRemoteDataSource(_dio(legacy));
    expect(await places.getUserPlaces(), legacy);
    await places.deletePlace('garden');
    await DioPlaceRemoteDataSource(
      _dio(null, status: 204),
    ).leavePlace('garden');
    await expectLater(
      places.leaveAllPlaces(),
      throwsA(isA<UnconfirmedResponseException>()),
    );
    await expectLater(
      UserRemoteDataSource(_dio({'success': false})).deleteMe(),
      throwsA(isA<UnconfirmedResponseException>()),
    );
  });

  test('본문을 쓰지 않는 작업도 HTML 오류나 실패 상태를 저장 성공으로 보지 않는다', () async {
    for (final payload in [
      '<html>error</html>',
      '{"success":',
      {'success': true, 'status': 503},
      {'status': 400, 'message': '오류'},
    ]) {
      await expectLater(
        DioPlantRemoteDataSource(
          _dio(payload),
        ).deletePlant(plantId: '7', placeCode: 'garden'),
        throwsA(isA<ApiException>()),
      );
    }
  });
}

Dio _dio(Object? payload, {int status = 200}) {
  final dio = Dio();
  addTearDown(() => dio.close(force: true));
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) => handler.resolve(
        Response<Object?>(
          requestOptions: options,
          statusCode: status,
          data: payload,
        ),
      ),
    ),
  );
  return dio;
}
