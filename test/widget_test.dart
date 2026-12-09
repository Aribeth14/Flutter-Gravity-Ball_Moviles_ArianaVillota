// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_gravity_ball/main.dart';
import 'package:flutter_gravity_ball/neon_art.dart';

void main() {
  test('la paleta cambia de manera continua al bajar', () {
    final first = arenaColorsAt(0);
    final second = arenaColorsAt(25);
    final transition = arenaColorsAt(20);
    expect(second.left, isNot(first.left));
    expect(second.background, isNot(first.background));
    expect(transition.left, isNot(first.left));
    expect(transition.left, isNot(second.left));
    expect(arenaColorsAt(100), first);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({'best_depth_meters': 28});
  });

  testWidgets('Gravity app starts with a playable menu',
      (WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(const GravityApp());

    expect(find.text('Bienvenido a Gravity Ball'), findsOneWidget);
    expect(find.text('Jugar'), findsNothing);
    await tester.tap(find.text('Empezar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Desciende todo lo que puedas'), findsOneWidget);
    expect(find.text('Gravity Ball'), findsOneWidget);
    expect(find.text('Jugar'), findsOneWidget);
    expect(find.text('0 m'), findsOneWidget);
    expect(find.text('28 m'), findsOneWidget);

    await tester.tap(find.text('Fácil'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Medio').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Medio'), findsOneWidget);

    await tester.tap(find.text('Medio'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Difícil').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Difícil'), findsOneWidget);
  });

  testWidgets('keeps the active game when the app loses focus',
      (WidgetTester tester) async {
    await tester.pumpWidget(const GravityApp());
    await tester.tap(find.text('Empezar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byTooltip('Silenciar música'), findsOneWidget);
    await tester.tap(find.byTooltip('Silenciar música'));
    await tester.pump();
    expect(find.byTooltip('Activar música'), findsOneWidget);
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
