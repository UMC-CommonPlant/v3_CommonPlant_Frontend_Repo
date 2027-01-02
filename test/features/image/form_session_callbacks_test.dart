import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/image/data/gateways/image_selection_gateway.dart';
import 'package:commonplant_frontend/features/login/presentation/pages/profile_setup_page.dart';
import 'package:commonplant_frontend/features/place/domain/entities/place_summary.dart';
import 'package:commonplant_frontend/features/place/place_feature_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/pages/place_form_page.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_form_controller.dart';
import 'package:commonplant_frontend/features/plant/presentation/pages/plant_form_page.dart';
import 'package:commonplant_frontend/features/user/domain/entities/user_profile.dart';
import 'package:commonplant_frontend/features/user/presentation/pages/user_profile_edit_page.dart';
import 'package:commonplant_frontend/features/user/presentation/providers/current_user_provider.dart';
import 'package:commonplant_frontend/shared/widgets/common_form_image_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/image_selection.dart';
import '../../helpers/test_viewport.dart';
import '../../helpers/user_data_session.dart';

void main() {
  for (final (label, page, editName) in const [
    ('장소 등록 이름', PlaceFormPage(), true),
    ('장소 등록 사진', PlaceFormPage(), false),
    ('식물 등록 사진', PlantFormPage(), false),
    ('프로필 사진', UserProfileEditPage(), false),
    ('가입 프로필 사진', ProfileSetupPage(), false),
  ]) {
    testWidgets('계정 교체 직후 이전 $label 콜백을 무시하고 새 폼은 입력을 받는다', (tester) async {
      configureTestViewport(tester, TestViewports.reference);
      final gateway = FakeImageSelectionGateway(
        () async => testSelectedImage(),
      );
      final container = ProviderContainer.test(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(page is! ProfileSetupPage),
          imageSelectionGatewayProvider.overrideWithValue(gateway),
          if (page is PlantFormPage)
            userPlaceSummariesProvider.overrideWith((ref) async {
              final session = requireUserDataSession(ref);
              return [
                PlaceSummary(id: 'place-${session.generation}', name: '거실'),
              ];
            }),
          if (page is UserProfileEditPage)
            currentUserProvider.overrideWith(_SessionUser.new),
        ],
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(home: page),
        ),
      );
      await tester.pumpAndSettle();
      final name = find.byType(TextField).first;
      final photo = find.byType(CommonFormImageField);
      final oldPick = tester.widget<CommonFormImageField>(photo).onPick!;
      final oldInput = tester.widget<TextField>(name).onChanged!;
      container.read(userDataSessionProvider.notifier).start();
      if (editName) {
        oldInput('이전 계정의 장소');
      } else {
        oldPick();
      }
      await tester.pumpAndSettle();
      expect(gateway.calls, 0);
      expect(find.byType(BottomSheet), findsNothing);
      expect(tester.widget<CommonFormImageField>(photo).imageProvider, isNull);
      expect(
        tester.widget<TextField>(name).controller!.text,
        page is UserProfileEditPage ? '새집사' : '',
      );

      if (editName) {
        await tester.enterText(name, '새 계정의 장소');
        await tester.pumpAndSettle();
        expect(find.text('새 계정의 장소'), findsOneWidget);
        final draft = container.read(placeFormControllerProvider(null));
        expect(draft.currentName, '새 계정의 장소');
        expect(draft.currentAddress, isNull);
      } else {
        await tester.tap(find.bySemanticsLabel('사진 선택'));
        await tester.pumpAndSettle();
        if (page is PlaceFormPage) {
          await tester.tap(find.text('앨범에서 사진 선택'));
          await tester.pumpAndSettle();
        }
        expect(gateway.calls, 1);
        expect(
          tester.widget<CommonFormImageField>(photo).imageProvider,
          isA<MemoryImage>(),
        );
      }
      expect(find.byType(SnackBar), findsNothing);
    });
  }
}

class _SessionUser extends CurrentUserController {
  @override
  Future<UserProfile> build() async {
    final session = requireUserDataSession(ref);
    return UserProfile(
      id: 'user-${session.generation}',
      name: session.generation == 1 ? '첫집사' : '새집사',
    );
  }
}
