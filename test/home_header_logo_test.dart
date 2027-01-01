import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/design/tripnest_tokens.dart';
import 'package:fluttertrip/widgets/common/reference_design.dart';
import 'package:fluttertrip/widgets/navigation/tripnest_navigation.dart';

void main() {
  testWidgets('홈 상단의 TripNest 옆에는 원래 로고를 글자와 같은 색으로 보여 준다', (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            backgroundColor: TN.primary,
            body: TripNestHeader(
                serifLogo: true,
                foregroundColor: TN.onPrimary,
                trailing: SizedBox()))));
    final logo = find.byType(ReferenceLogo);
    expect(tester.widget<ReferenceLogo>(logo).color, TN.onPrimary);
    expect(tester.getRect(logo).right,
        lessThan(tester.getRect(find.text('TripNest')).left));
  });
}
