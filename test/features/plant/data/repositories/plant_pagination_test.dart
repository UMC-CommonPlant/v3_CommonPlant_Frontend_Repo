import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/features/plant/data/datasources/plant_remote_data_source.dart';
import 'package:commonplant_frontend/features/plant/data/repositories/plant_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('21번째 식물은 두 번째 페이지에서 가져온다', () async {
    final source = _Pages();
    final plants = await PlantRepositoryImpl(source).fetchPlants();
    expect(source.pages, [0, 1]);
    expect(plants, hasLength(21));
    expect(plants.last.id, '21');
  });
  test('첫 페이지가 반복되면 무한 조회하지 않는다', () async {
    final source = _Pages(repeat: true);
    await expectLater(
      PlantRepositoryImpl(source).fetchPlants(),
      throwsA(isA<ApiException>()),
    );
    expect(source.pages, [0, 1]);
  });
}

class _Pages extends Fake implements PlantRemoteDataSource {
  _Pages({this.repeat = false});
  final bool repeat;
  final pages = <int>[];
  @override
  Future<Object?> getPlants({int page = 0, int size = 20}) async {
    pages.add(page);
    final start = repeat ? 0 : page * size;
    return {
      'result': {
        'content': {
          'totalCount': 21,
          'page': page,
          'size': size,
          'items': [
            for (var i = start + 1; i <= start + size && i <= 21; i++)
              {'plantId': i, 'nickname': '반려식물 $i'},
          ],
        },
      },
    };
  }
}
