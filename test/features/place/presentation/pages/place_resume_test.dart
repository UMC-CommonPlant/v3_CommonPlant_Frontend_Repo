import 'dart:async';

import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/features/place/domain/entities/place_detail.dart';
import 'package:commonplant_frontend/features/place/domain/repositories/place_repository.dart';
import 'package:commonplant_frontend/features/place/place_repository_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/pages/place_detail_page.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_plant_watering_controller.dart';
import 'package:commonplant_frontend/shared/widgets/common_watering_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/app_lifecycle.dart';
import '../../../../helpers/user_data_session.dart';

void main() {
  testWidgets('장소 복귀 중 재조회는 한 번만 실행하고 공동 물주기와 팀짱 변경을 반영한다', (tester) async {
    final repository = _PlaceRepository();
    await tester.pumpWidget(_app(repository));
    await tester.pumpAndSettle();
    expect(repository.calls, 1);
    expect(find.byType(CommonWateringButton), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('장소 상세 메뉴'));
    await tester.pumpAndSettle();
    expect(find.text('장소 수정하기'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await resumeFromBackground(tester);
    await resumeFromBackground(tester);
    expect(repository.calls, 2);
    repository.refresh.complete(_updated);
    await tester.pumpAndSettle();
    expect(find.text('새 멤버'), findsOneWidget);
    expect(find.byType(CommonWateringButton), findsNothing);
    expect(find.text('2026.12.31'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('장소 상세 메뉴'));
    await tester.pumpAndSettle();
    expect(find.text('장소 나가기'), findsOneWidget);
    expect(find.text('장소 수정하기'), findsNothing);
    expect(find.text('장소 삭제하기'), findsNothing);
  });

  testWidgets('복귀 조회가 실패하면 이전 권한을 숨기고 다시 시도해 복구한다', (tester) async {
    final repository = _PlaceRepository();
    await tester.pumpWidget(_app(repository));
    await tester.pumpAndSettle();
    await resumeFromBackground(tester);
    expect(repository.calls, 2);
    repository.refresh.completeError(StateError('조회 실패'));
    await tester.pumpAndSettle();
    expect(find.text('장소 정보를 불러오지 못했어요'), findsOneWidget);
    expect(find.bySemanticsLabel('장소 상세 메뉴'), findsNothing);

    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();
    expect(repository.calls, 3);
    expect(find.text('새 멤버'), findsOneWidget);
  });

  testWidgets('다른 화면 아래에 남은 장소는 앱 복귀 시 재조회하지 않는다', (tester) async {
    final repository = _PlaceRepository();
    await tester.pumpWidget(_app(repository));
    await tester.pumpAndSettle();
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(
      navigator.push<void>(MaterialPageRoute(builder: (_) => const Scaffold())),
    );
    await tester.pumpAndSettle();
    await resumeFromBackground(tester);
    expect(repository.calls, 1);
  });
}

Widget _app(_PlaceRepository repository) {
  return ProviderScope(
    overrides: [
      authenticatedUserDataSession,
      useRemoteApiProvider.overrideWithValue(true),
      placeRepositoryProvider.overrideWithValue(repository),
      wateringNowProvider.overrideWithValue(() => DateTime(2026, 12, 31)),
    ],
    child: const MaterialApp(home: PlaceDetailPage(placeId: 'shared')),
  );
}

const _updated = PlaceDetail(
  code: 'shared',
  name: '공동 정원',
  address: '',
  isOwner: false,
  members: [PlaceMember(name: '새 멤버')],
  plants: [
    PlacePlant(id: '1', nickname: '공동 식물', lastWateredDate: '2026-12-31'),
  ],
);

class _PlaceRepository extends Fake implements PlaceRepository {
  final refresh = Completer<PlaceDetail>();
  int calls = 0;

  @override
  Future<PlaceDetail> fetchPlaceDetail(String code) async {
    expect(code, 'shared');
    calls++;
    if (calls == 1) {
      return const PlaceDetail(
        code: 'shared',
        name: '공동 정원',
        address: '',
        isOwner: true,
        members: [],
        plants: [PlacePlant(id: '1', nickname: '공동 식물')],
      );
    }
    if (calls == 2) return refresh.future;
    return _updated;
  }
}
