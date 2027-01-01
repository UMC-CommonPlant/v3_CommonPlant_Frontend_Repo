import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:integration_test/integration_test.dart';

import '../test/app/router/withdrawal_response_flow_test.dart' as withdrawal;
import '../test/features/memo/presentation/memo_save_consistency_test.dart'
    as memo;
import '../test/features/plant/presentation/pages/plant_detail_page_test.dart'
    as detail;
import '../test/features/plant/presentation/pages/plant_form_page_test.dart'
    as plant;
import '../test/features/plant/presentation/providers/plant_form_controller_test.dart'
    as watering;
import '../test/features/user/presentation/pages/user_profile_edit_page_test.dart'
    as profile;

// 실제 폼과 라우터를 실행하되 HTTP·저장소·사진 선택은 각 검사의 대역을 쓴다.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  if (AppEnvironment.useRemoteApi) {
    throw StateError('이 검사는 CommonPlant API를 끈 환경에서만 실행합니다.');
  }
  watering.registerWateringEditTests();
  withdrawal.registerWithdrawalInterruptionTests();
  profile.registerProfileReentryTests();
  detail.registerDeleteDuringMemoTests();
  plant.registerReopenedPlantEditTests();
  memo.registerMemoNavigationTests();
}
