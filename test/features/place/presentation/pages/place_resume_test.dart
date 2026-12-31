import 'dart:async';

import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/time/local_day_provider.dart';
import 'package:commonplant_frontend/features/place/domain/entities/place_detail.dart';
import 'package:commonplant_frontend/features/place/domain/entities/place_summary.dart';
import 'package:commonplant_frontend/features/place/domain/repositories/place_repository.dart';
import 'package:commonplant_frontend/features/place/place_repository_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/pages/place_detail_page.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_detail_remote_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_form_controller.dart';
import 'package:commonplant_frontend/features/plant/domain/entities/plant_detail.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_detail_remote_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_form_edit_provider.dart';
import 'package:commonplant_frontend/shared/widgets/common_watering_button.dart';
import 'package:dio/dio.dart';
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

  testWidgets('복귀한 장소의 식물만 다음 상세·편집 진입 시 최신 기록과 사진을 확인한다', (tester) async {
    final repository = _PlaceRepository();
    var detailReads = 0;
    var editReads = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          placeRepositoryProvider.overrideWithValue(repository),
          remotePlantDetailProvider.overrideWith((ref, id) async {
            detailReads++;
            return PlantDetail(
              id: id,
              name: '잎',
              lastWateredDate: repository.calls == 1 ? null : '2026-12-31',
            );
          }),
          remotePlantEditInfoProvider.overrideWith((ref, id) async {
            editReads++;
            return PlantEditInfo(
              name: '잎',
              imageKey: repository.calls == 1 ? 'before' : 'after',
            );
          }),
        ],
        child: const MaterialApp(home: PlaceDetailPage(placeId: 'shared')),
      ),
    );
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(PlaceDetailPage)),
    );
    for (final id in ['1', 'other']) {
      expect(
        (await container.read(
          remotePlantDetailProvider(id).future,
        )).lastWateredDate,
        isNull,
      );
      expect(
        (await container.read(remotePlantEditInfoProvider(id).future)).imageKey,
        'before',
      );
    }
    await resumeFromBackground(tester);
    repository.refresh.complete(_updated);
    await tester.pumpAndSettle();
    expect([detailReads, editReads], [2, 2]);
    expect(
      (await container.read(
        remotePlantDetailProvider('1').future,
      )).lastWateredDate,
      '2026-12-31',
    );
    expect(
      (await container.read(remotePlantEditInfoProvider('1').future)).imageKey,
      'after',
    );
    await container.read(remotePlantDetailProvider('other').future);
    await container.read(remotePlantEditInfoProvider('other').future);
    expect([detailReads, editReads], [3, 3]);
  });

  testWidgets('장소 복귀 후 이름만 수정할 때 새로 등록된 대표 사진의 삭제를 막는다', (tester) async {
    final repository = _EditingPlaceRepository();
    await tester.pumpWidget(_app(repository));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(PlaceDetailPage)),
    );
    final form = placeFormControllerProvider('shared');
    final firstVisit = container.listen(form, (_, _) {});
    await tester.pumpAndSettle();
    expect(container.read(form).hasExistingImage, isFalse);
    firstVisit.close();
    await tester.pump();
    final other = placeFormControllerProvider('other');
    final otherVisit = container.listen(other, (_, _) {});
    addTearDown(otherVisit.close);
    await container.read(placeSummaryProvider('other').future);
    await tester.pumpAndSettle();
    container.read(other.notifier).updateName('다른 장소 초안');

    const sharedPhoto = 'https://example.com/shared.png';
    repository.sharedPhoto = sharedPhoto;
    await resumeFromBackground(tester);
    repository.refresh.complete(
      const PlaceDetail(
        code: 'shared',
        name: '공동 정원',
        address: '서울시',
        isOwner: true,
        imageUrl: sharedPhoto,
        members: [],
        plants: [],
      ),
    );
    await tester.pumpAndSettle();
    expect(repository.summaryReads, ['shared', 'other']);

    final nextVisit = container.listen(form, (_, _) {});
    addTearDown(nextVisit.close);
    await tester.pumpAndSettle();
    await container.read(placeSummaryProvider('other').future);
    expect(container.read(form).initialImageUrl, sharedPhoto);
    expect(repository.summaryReads, ['shared', 'other', 'shared']);
    expect(otherVisit.read().currentName, '다른 장소 초안');
    final controller = container.read(form.notifier);
    controller.updateName('바뀐 정원');
    expect(await controller.submit(), isNull);
    expect(repository.updateCalls, 0);
    expect(
      container.read(form).submitState.errorMessage,
      placeFormImagePreservationMessage,
    );
  });

  testWidgets('로딩 중 복귀 후 상세 재시도에도 이전 대표 사진을 재사용하지 않는다', (tester) async {
    final repository = _EditingPlaceRepository();
    await tester.pumpWidget(_app(repository));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(PlaceDetailPage)),
    );
    final summary = placeSummaryProvider('shared');
    expect((await container.read(summary.future)).imageUrl, isNull);
    container.invalidate(placeDetailProvider('shared'));
    await tester.pump();
    expect(repository.calls, 2);

    repository.sharedPhoto = 'https://example.com/shared.png';
    await resumeFromBackground(tester);
    expect(repository.calls, 2);
    repository.refresh.completeError(StateError('조회 실패'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();
    expect(repository.calls, 3);
    expect(repository.summaryReads, ['shared']);
    expect(
      (await container.read(summary.future)).imageUrl,
      repository.sharedPhoto,
    );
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
      localNowProvider.overrideWithValue(() => DateTime(2026, 12, 31)),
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

class _EditingPlaceRepository extends _PlaceRepository {
  String? sharedPhoto;
  final summaryReads = <String>[];
  int updateCalls = 0;

  @override
  Future<PlaceSummary> fetchPlace(String code) async {
    summaryReads.add(code);
    return PlaceSummary(
      id: code,
      name: '공동 정원',
      address: '서울시',
      imageUrl: code == 'shared' ? sharedPhoto : null,
    );
  }

  @override
  Future<PlaceSummary> updatePlace({
    required String code,
    required String name,
    required String address,
    String? imageKey,
    MultipartFile? image,
  }) async {
    updateCalls++;
    return PlaceSummary(id: code, name: name, address: address);
  }
}
