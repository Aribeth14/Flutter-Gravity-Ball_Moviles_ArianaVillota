// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';

import 'package:flutter_gravity_ball/main.dart';

void main() {
  testWidgets('Gravity app starts with a playable menu',
      (WidgetTester tester) async {
    await tester.pumpWidget(const GravityApp());

    expect(find.text('Recoge los cristales'), findsOneWidget);
    expect(find.text('Gravity Ball'), findsOneWidget);
    expect(find.text('Jugar'), findsOneWidget);
    expect(find.text('Inclina el teléfono para mover la bola'), findsOneWidget);
  });

  testWidgets('keeps the active game when the app loses focus',
      (WidgetTester tester) async {
    await tester.pumpWidget(const GravityApp());
    await tester.tap(find.text('Jugar'));
    await tester.pump();

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(find.text('Jugar'), findsNothing);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text('Jugar'), findsNothing);
  });
}
