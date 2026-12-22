import 'package:commonplant_frontend/shared/widgets/common_place_card.dart';
import 'package:commonplant_frontend/shared/widgets/common_plant_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('사진 응답 실패 시 장소와 식물 기본 이미지를 표시한다', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              CommonPlaceCard(
                title: '거실',
                imageProvider: NetworkImage('https://example.com/expired.jpg'),
              ),
              CommonPlantCard(
                imageProvider: NetworkImage('https://example.com/missing.jpg'),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('장소 기본 이미지'), findsOneWidget);
    expect(find.bySemanticsLabel('식물 기본 이미지'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
