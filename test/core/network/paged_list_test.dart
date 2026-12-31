import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/network/api_response_parser.dart';
import 'package:commonplant_frontend/core/network/paged_list.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('문자열 배열과 메타데이터 없는 기존 목록을 한 번만 읽는다', () async {
    for (final data in ['[{"id":"a"}]', '{"result":{"items":[{"id":"a"}]}}']) {
      expect((await _pages([data])).single['id'], 'a');
    }
  });

  test('잘못된 JSON의 원문을 예외에 보존하지 않는다', () async {
    await expectLater(
      _pages(['{"private-name":']),
      throwsA(
        isA<ApiException>().having(
          (error) => error.toString(),
          '표시',
          isNot(contains('private-name')),
        ),
      ),
    );
  });

  test('중첩 페이지의 겹친 항목을 최신 값으로 바꾸고 최초 순서를 보존한다', () async {
    final result = await _pages([
      _page(
        [
          {'id': 'a'},
          {'id': 'b', 'name': '이전'},
        ],
        page: '0',
        total: '4',
        size: '2',
      ),
      _page(
        [
          {'id': 'b', 'name': '현재'},
          {'id': 'c'},
        ],
        page: 1,
        total: 6,
        size: 2,
      ),
    ]);
    expect(result.map((e) => e['id']), ['a', 'b', 'c']);
    expect(result[1]['name'], '현재');
    expect(() => result.clear(), throwsUnsupportedError);
  });

  test('페이지 값은 정수와 10진 정수 문자열만 허용한다', () async {
    for (final field in ['totalCount', 'page', 'size']) {
      for (final invalid in [0.5, true, 'bad', '0x0', -1, null]) {
        final info = <String, Object?>{
          'items': [
            {'id': 'a'},
          ],
          'totalCount': 1,
          'page': 0,
          'size': 1,
          field: invalid,
        };
        await expectLater(
          _pages([info]),
          throwsA(isA<ApiException>()),
          reason: '$field=$invalid',
        );
      }
    }
  });

  test('첫 페이지 이후 전체 건수가 사라졌을 때 부분 목록을 성공으로 반환하지 않는다', () async {
    await expectLater(
      _pages([
        _page(
          [
            {'id': 'a'},
          ],
          page: 0,
          total: 3,
          size: 1,
        ),
        {
          'items': [
            {'id': 'b'},
          ],
        },
      ]),
      throwsA(isA<ApiException>()),
    );
  });

  test('잘못된 요청 범위면 요청 전에 중단한다', () async {
    for (final (start, size) in [(-1, 1), (0, 0), (0, -1)]) {
      await expectLater(
        _pages([], start: start, size: size),
        throwsA(isA<ApiException>()),
      );
    }
  });

  test('조회 도중 데이터가 줄어 끝 페이지가 비면 정상 종료한다', () async {
    final result = await _pages([
      _page(
        [
          {'id': 'a'},
        ],
        page: 0,
        total: 3,
        size: 1,
      ),
      _page([], page: 1, total: 1, size: 1),
    ]);
    expect(result.single['id'], 'a');
  });

  test('누락된 페이지나 잘못된 크기로 중간 데이터가 건너뛰어지지 않는다', () async {
    for (final invalid in [
      _page([], page: 1, total: 3, size: 1),
      _page(
        [
          {'id': 'b'},
        ],
        page: 1,
        total: 3,
        size: 2,
      ),
      _page(
        [
          {'id': 'b'},
        ],
        page: 2,
        total: 3,
        size: 1,
      ),
      _page(
        [
          {'id': 'b'},
        ],
        page: 1,
        total: 3,
        size: 0,
      ),
    ]) {
      await expectLater(
        _pages([
          _page(
            [
              {'id': 'a'},
            ],
            page: 0,
            total: 3,
            size: 1,
          ),
          invalid,
        ]),
        throwsA(isA<ApiException>()),
        reason: '$invalid',
      );
    }
  });
}

JsonMap _page(
  List<JsonMap> items, {
  required Object page,
  required Object total,
  required Object size,
}) => {
  'result': {
    'content': {
      'items': items,
      'page': page,
      'totalCount': total,
      'size': size,
    },
  },
};

Future<List<JsonMap>> _pages(
  List<Object?> pages, {
  int start = 0,
  int size = 20,
}) => fetchPagedList(
  fetch: (page) async => pages[page],
  parse: (raw) => jsonListFromResponse(raw, context: '테스트'),
  idOf: (item) => item['id']! as String,
  context: '테스트',
  startPage: start,
  size: size,
);
