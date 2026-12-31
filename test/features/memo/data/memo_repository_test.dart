import 'dart:convert';
import 'dart:typed_data';

import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/features/memo/data/datasources/memo_remote_data_source.dart';
import 'package:commonplant_frontend/features/memo/data/repositories/memo_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late _Adapter adapter;
  late MemoRepositoryImpl repository;
  setUp(() {
    adapter = _Adapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://example.com'))
      ..httpClientAdapter = adapter;
    repository = MemoRepositoryImpl(MemoRemoteDataSource(dio));
  });
  test('두 페이지의 작성자·권한과 상세 사진 키를 읽는다', () async {
    final memos = await repository.fetchMemos('7');
    expect(adapter.paths, ['GET /memo/7', 'GET /memo/7']);
    expect(memos.map((item) => item.id), ['2', '1']);
    expect(memos.first.author, '정원사');
    expect(memos.first.avatarUrl, 'https://example.com/user');
    expect(memos.last.mine, isFalse);
    final memo = await repository.fetchMemo('7', '2');
    expect(memo.imageKey, 'original');
    expect(memo.imageUrl, 'https://example.com/photo');
    expect(adapter.paths.last, 'GET /memo/7/2');
  });
  test('첫 페이지에 사진이 없어도 뒤쪽 사진을 가져오며 작성 시각 누락은 조회 오류다', () async {
    adapter.textOnlyFirstPage = true;
    final memos = await repository.fetchMemos('7');
    expect(memos.first.imageUrl, isNull);
    expect(memos.last.imageUrl, 'https://example.com/photo');
    expect(adapter.paths, ['GET /memo/7', 'GET /memo/7']);
    adapter.omitDate = true;
    await expectLater(repository.fetchMemos('7'), throwsA(isA<ApiException>()));
  });

  test('허용되지 않은 경로와 잘못된 작성자 정보는 거부한다', () async {
    await expectLater(
      repository.fetchMemo('../x', '2'),
      throwsA(isA<ApiException>()),
    );
    expect(adapter.paths, isEmpty);
    adapter.invalid = true;
    await expectLater(repository.fetchMemos('7'), throwsA(isA<ApiException>()));
  });
  test('등록·수정·삭제 경로와 이미지 유지, 명시적 제거, 교체 요청을 구분한다', () async {
    await repository.saveMemo(
      plantId: '7',
      content: '사진 메모',
      image: MultipartFile.fromString('new-photo', filename: 'memo.jpg'),
    );
    expect(adapter.paths.last, 'POST /memo/7');
    expect(adapter.body, contains('name="image"'));
    expect(adapter.body, contains('new-photo'));
    expect(adapter.body, isNot(contains('imageKey')));
    await repository.saveMemo(plantId: '7', content: '새 메모');
    expect(adapter.paths.last, 'POST /memo/7');
    expect(adapter.body, contains('name="memo"'));
    expect(adapter.body, contains('application/json'));
    expect(adapter.body, contains('"content":"새 메모"'));
    expect(adapter.body, isNot(contains('name="image"')));
    await repository.saveMemo(
      plantId: '7',
      memoId: '2',
      content: '텍스트',
      imageKey: 'original',
    );
    expect(adapter.paths.last, 'PUT /memo/7/2');
    expect(adapter.body, contains('"imageKey":"original"'));
    await repository.saveMemo(plantId: '7', memoId: '2', content: '제거');
    expect(adapter.body, isNot(contains('imageKey')));
    await repository.saveMemo(
      plantId: '7',
      memoId: '2',
      content: '교체',
      image: MultipartFile.fromString('image-bytes', filename: 'memo.jpg'),
    );
    expect(adapter.body, contains('name="image"'));
    expect(adapter.body, contains('image-bytes'));
    expect(adapter.body, isNot(contains('imageKey')));
    await repository.deleteMemo('7', '2');
    expect(adapter.paths.last, 'DELETE /memo/7/2');
  });
  test('서버 실패 응답을 저장 성공으로 처리하지 않는다', () async {
    adapter.fail = true;
    await expectLater(
      repository.saveMemo(plantId: '7', content: '다시'),
      throwsA(isA<ApiException>()),
    );
  });
}

class _Adapter implements HttpClientAdapter {
  final paths = <String>[];
  String body = '';
  bool invalid = false, fail = false;
  bool textOnlyFirstPage = false;
  bool omitDate = false;
  @override
  void close({bool force = false}) {}
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    paths.add('${options.method} ${options.path}');
    body = requestStream == null
        ? ''
        : await utf8.decoder.bind(requestStream).join();
    final page = options.queryParameters['page'] ?? 0;
    final item = {
      'memoId': 2 - page,
      'writer': {'name': '정원사', 'imageUrl': 'https://example.com/user'},
      if (!textOnlyFirstPage || page != 0) ...{
        'imageKey': 'original',
        'imageUrl': 'https://example.com/photo',
      },
      if (!omitDate) 'createdAt': '2026-12-22T15:00:00',
      'content': '한 줄',
      if (!invalid) 'mine': page == 0,
    };
    final result = options.queryParameters.containsKey('page')
        ? {
            'items': [item],
            'page': page,
            'size': 1,
            'totalCount': 2,
          }
        : item;
    return ResponseBody.fromString(
      jsonEncode({'success': !fail, 'result': result}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}
