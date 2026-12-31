import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/widgets/common/reference_design.dart';

void main() {
  testWidgets('collaborator badge lays out in a positioned photo overlay',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 320,
          height: 125,
          child: Stack(children: [
            Positioned(
              right: 10,
              top: 10,
              child: ReferencePeople(count: 3),
            ),
          ]),
        ),
      ),
    ));
    expect(tester.takeException(), isNull);
    expect(find.text('3명이 함께 편집 중'), findsOneWidget);
    semantics.dispose();
  });
}
