import 'package:integration_test/integration_test.dart';

import '../test/app/router/social_login_flow_test.dart' as login;
import '../test/app/router/withdrawal_response_flow_test.dart' as withdrawal;
import '../test/features/image/data/gateways/image_selection_gateway_test.dart'
    as image;

// 앱의 화면과 입력은 기기에서 실행하고 인증, 사진 선택기와 HTTP 응답은 대역을 쓴다.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  login.main();
  withdrawal.main();
  image.main();
}
