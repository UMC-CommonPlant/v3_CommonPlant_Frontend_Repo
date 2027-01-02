import 'package:commonplant_frontend/features/image/data/gateways/image_selection_gateway.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.flutter.io/image_picker');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  test('Android에서 사진 선택 플러그인을 사용할 수 없어도 앱 시작을 계속한다', () async {
    await expectLater(discardOrphanedImageSelection(), completes);
  });

  test('이전 선택 정리가 실패해도 다음 실행에서 다시 정리할 수 있다', () async {
    var calls = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'retrieve');
      if (++calls == 1) throw PlatformException(code: 'missing_activity');
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await discardOrphanedImageSelection();
    await discardOrphanedImageSelection();
    expect(calls, 2);
  });
}
