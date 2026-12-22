import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/features/image/data/gateways/image_selection_gateway.dart';
import 'package:commonplant_frontend/features/place/presentation/pages/place_form_page.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_list_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/pages/plant_form_page.dart';
import 'package:commonplant_frontend/features/user/domain/entities/user_profile.dart';
import 'package:commonplant_frontend/features/user/presentation/pages/user_profile_edit_page.dart';
import 'package:commonplant_frontend/features/user/presentation/providers/current_user_provider.dart';
import 'package:commonplant_frontend/shared/widgets/common_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/image_selection.dart';

void main() {
  for (final page in <Widget>[
    const PlaceFormPage(),
    const PlantFormPage(initialPlantName: '몬스테라'),
    const UserProfileEditPage(),
  ]) {
    testWidgets('${page.runtimeType}: 모바일 폼의 사진 미리보기와 변경 동선을 검증한다', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(375, 812);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      var fail = false;
      final gateway = FakeImageSelectionGateway(() async {
        if (fail) throw const ImageSelectionException('다른 사진을 선택해 주세요.');
        return testSelectedImage();
      });
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            useRemoteApiProvider.overrideWithValue(false),
            imageSelectionGatewayProvider.overrideWithValue(gateway),
            currentUserProvider.overrideWith(() => _CurrentUser()),
          ],
          child: MaterialApp(home: page),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('사진은 최대 10MB까지 업로드할 수 있어요.').hitTestable(),
        findsOneWidget,
      );
      await _selectPhoto(tester, '사진 선택', hasSheet: page is PlaceFormPage);
      final preview = find.byWidgetPredicate(
        (widget) => widget is Image && widget.image is MemoryImage,
      );
      expect(preview, findsOneWidget);
      expect(tester.widget<Image>(preview).image, isA<MemoryImage>());
      fail = true;
      await _selectPhoto(tester, '사진 교체', hasSheet: page is PlaceFormPage);
      expect(find.text('다른 사진을 선택해 주세요.'), findsOneWidget);
      expect(preview, findsOneWidget);
      fail = false;
      await _selectPhoto(tester, '사진 교체', hasSheet: page is PlaceFormPage);
      expect(gateway.calls, 3);
      if (page is PlaceFormPage) {
        expect(find.text('선택 취소'), findsNothing);
        expect(preview, findsOneWidget);
      } else {
        await tester.tap(find.text('선택 취소'));
        await tester.pumpAndSettle();
        expect(preview, findsNothing);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('장소 수정의 사진 변경은 바텀 시트에서 진행한다', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final gateway = FakeImageSelectionGateway(() async => testSelectedImage());
    final container = ProviderContainer.test(
      overrides: [
        useRemoteApiProvider.overrideWithValue(false),
        imageSelectionGatewayProvider.overrideWithValue(gateway),
      ],
    );
    final placeId = container
        .read(placeListProvider.notifier)
        .addPlace(name: '거실', localImageBytes: testSelectedImage().bytes)
        .id;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(home: PlaceFormPage(placeId: placeId)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('사진 교체'));
    await tester.pumpAndSettle();
    final sheet = find.byType(BottomSheet);
    expect(sheet, findsOneWidget);
    expect(
      find.descendant(of: sheet, matching: find.text('장소 사진 설정')),
      findsOneWidget,
    );
    expect(
      tester.getBottomLeft(sheet).dy,
      closeTo(
        tester.view.physicalSize.height / tester.view.devicePixelRatio,
        1,
      ),
    );
    expect(find.text('앨범에서 사진 선택').hitTestable(), findsOneWidget);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('사진 교체'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('기본 이미지로 변경'));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsNothing);
    final submit = find.widgetWithText(CommonButton, '완료');
    expect(tester.widget<CommonButton>(submit).onPressed, isNotNull);

    expect(find.text('선택 취소'), findsNothing);
    await _selectPhoto(tester, '사진 선택', hasSheet: true);
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('선택 취소'), findsNothing);
    expect(tester.widget<CommonButton>(submit).onPressed, isNotNull);
    expect(gateway.calls, 1);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _selectPhoto(
  WidgetTester tester,
  String semanticsLabel, {
  required bool hasSheet,
}) async {
  await tester.tap(find.bySemanticsLabel(semanticsLabel));
  await tester.pumpAndSettle();
  if (hasSheet) {
    await tester.tap(find.text('앨범에서 사진 선택'));
    await tester.pumpAndSettle();
  }
}

class _CurrentUser extends CurrentUserController {
  @override
  Future<UserProfile> build() async =>
      const UserProfile(id: 'user', name: '초록집사');
}
