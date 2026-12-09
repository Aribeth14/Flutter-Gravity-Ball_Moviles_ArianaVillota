import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_gravity_ball/game.dart';

void main() {
  test('recoger objetivo suma diez puntos', () {
    final g = GravityGame()..reset(const Size(320, 500));
    g.running = true;
    g.target = g.ball;
    expect(g.step(Offset.zero, .016), 1);
    expect(g.score, 10);
  });
  test('choque resta una vida', () {
    final g = GravityGame()..reset(const Size(320, 500));
    g.running = true;
    g.ball = g.obstacles.first.center;
    final impact = g.ball;
    expect(g.step(Offset.zero, .016), -1);
    expect(g.lives, 2);
    expect(g.impact, impact);
    expect(g.running, isTrue);
  });

  test('la partida difícil termina al perder la última vida', () {
    final g = GravityGame()..difficulty = Difficulty.hard;
    g.reset(const Size(320, 500));
    expect(g.lives, 2);
    expect(g.obstacles, hasLength(5));

    g.running = true;
    for (var collision = 0; collision < 2; collision++) {
      g.ball = g.obstacles.first.center;
      expect(g.step(Offset.zero, .016), -1);
    }
    expect(g.running, isFalse);
    expect(g.finished, isTrue);
    expect(g.won, isFalse);
  });

  for (final difficulty in Difficulty.values) {
    test('la meta de ${difficulty.name} gana y detiene la partida', () {
      final g = GravityGame()..difficulty = difficulty;
      g.reset(const Size(320, 500));
      g.running = true;
      g.score = difficulty.goal - 10;
      g.target = g.ball;

      expect(g.step(Offset.zero, .016), 1);
      expect(g.score, difficulty.goal);
      expect(g.won, isTrue);
      expect(g.running, isFalse);
      expect(g.step(Offset.zero, .016), 0);
    });
  }
}
