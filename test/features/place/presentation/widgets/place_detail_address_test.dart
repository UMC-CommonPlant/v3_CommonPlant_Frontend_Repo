import 'package:commonplant_frontend/features/place/presentation/models/place_detail_view_data.dart';
import 'package:commonplant_frontend/features/place/presentation/widgets/place_detail_header.dart';
import 'package:commonplant_frontend/shared/widgets/common_scaffold.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/golden_test_helper.dart';
import '../../../../helpers/test_viewport.dart';

void main() {
  for (final scale in [1.0, 2.0]) {
    testWidgets('좁은 화면에서 긴 주소 전체를 표시하고 멤버까지 접근할 수 있다 ($scale)', (tester) async {
      await tester.runAsync(loadGoldenTestFonts);
      configureTestViewport(tester, TestViewports.compactWidth);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      const address = '경기도 용인시 기흥구 가상의 식물로 123번길 45 커먼플랜트 정원 A동 1234호';
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: CommonScaffold(
              title: 'My place',
              bodyPadding: EdgeInsets.zero,
              child: PlaceDetailHeader(
                placeId: 'place-1',
                name: '옥상 정원',
                address: address,
                friends: [
                  PlaceDetailFriendItem(id: 'a', name: '나', isOwner: true),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final label = find.text(address);
      final weather = find.byKey(const ValueKey('place-weather-region'));
      final member = find.text('나');
      expect(
        tester.renderObject<RenderParagraph>(label).didExceedMaxLines,
        isFalse,
      );
      expect(tester.getRect(label).overlaps(tester.getRect(weather)), isFalse);
      expect(
        tester.getRect(label).bottom,
        lessThan(tester.getRect(member).top),
      );
      await tester.ensureVisible(member);
      await tester.pumpAndSettle();
      expect(member.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
