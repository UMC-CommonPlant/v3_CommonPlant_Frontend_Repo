import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/features/place/domain/repositories/place_repository.dart';
import 'package:commonplant_frontend/features/place/place_repository_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_exit_controller.dart';
import 'package:commonplant_frontend/shared/forms/form_submit_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/user_data_session.dart';

void main() {
  group('PlaceExitController', () {
    test('remote 장소 삭제는 repository를 호출하고 홈 이동 결과를 반환한다', () async {
      final repository = _RecordingPlaceRepository();
      final container = ProviderContainer(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          placeRepositoryProvider.overrideWithValue(repository),
        ],
      );

      addTearDown(container.dispose);

      final result = await container
          .read(placeExitControllerProvider.notifier)
          .exit('place-1');

      expect(result, isTrue);
      expect(repository.deleteCalls, 1);
      expect(repository.latestDeleteCode, 'place-1');
      expect(
        container.read(placeExitControllerProvider),
        const FormSubmitState.idle(),
      );
    });

    test('remote 장소 삭제 실패는 사용자 메시지 상태를 남긴다', () async {
      final repository = _FailingPlaceRepository();
      final container = ProviderContainer(
        overrides: [
          authenticatedUserDataSession,
          useRemoteApiProvider.overrideWithValue(true),
          placeRepositoryProvider.overrideWithValue(repository),
        ],
      );

      addTearDown(container.dispose);

      final result = await container
          .read(placeExitControllerProvider.notifier)
          .exit('place-1');

      expect(result, isFalse);
      expect(repository.deleteCalls, 1);
      expect(
        container.read(placeExitControllerProvider),
        const FormSubmitState.failure('장소 삭제에 실패했어요'),
      );
    });

    test('local 장소 나가기는 원격 요청 없이 안내한다', () async {
      final repository = _RecordingPlaceRepository();
      final container = ProviderContainer(
        overrides: [
          authenticatedUserDataSession,
          placeRepositoryProvider.overrideWithValue(repository),
        ],
      );

      addTearDown(container.dispose);

      final result = await container
          .read(placeExitControllerProvider.notifier)
          .exit('place-1');

      expect(result, isFalse);
      expect(repository.deleteCalls, 0);
      expect(
        container.read(placeExitControllerProvider),
        const FormSubmitState.failure('연습 모드에서는 장소를 변경할 수 없어요.'),
      );
    });
  });
}

class _RecordingPlaceRepository extends Fake implements PlaceRepository {
  int deleteCalls = 0;
  String? latestDeleteCode;

  @override
  Future<void> deletePlace(String code) async {
    deleteCalls++;
    latestDeleteCode = code;
  }
}

class _FailingPlaceRepository extends Fake implements PlaceRepository {
  int deleteCalls = 0;

  @override
  Future<void> deletePlace(String code) async {
    deleteCalls++;
    throw StateError('raw failure');
  }
}
