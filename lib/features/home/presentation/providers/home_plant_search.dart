import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/plant/domain/entities/plant_summary.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final homePlantQueryProvider =
    NotifierProvider.autoDispose<HomePlantQuery, String?>(HomePlantQuery.new);

/// null은 닫힌 제목 줄, 빈 문자열은 검색창을 연 전체 목록이다.
class HomePlantQuery extends Notifier<String?> {
  @override
  String? build() {
    ref.watch(userDataSessionProvider);
    return null;
  }

  void open() => state = '';
  void updateQuery(String query) => state = query;
  void cancel() => state = null;
}

List<PlantSummary> matchingHomePlants(List<PlantSummary> plants, String query) {
  final term = query.trim().toLowerCase();
  if (term.isEmpty) return plants;
  return [
    for (final plant in plants)
      if (plant.name.toLowerCase().contains(term)) plant,
  ];
}
