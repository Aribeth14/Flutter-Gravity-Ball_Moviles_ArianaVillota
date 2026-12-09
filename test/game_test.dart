import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_gravity_ball/game.dart';

void main() {
  void collect(GravityGame game, int count) {
    for (var item = 0; item < count; item++) {
      game.target = game.ball;
      expect(game.step(Offset.zero, 0), 1);
    }
  }

  test('el quinto objeto protege hasta que se agota el tiempo', () {
    final game = GravityGame()..reset(const Size(320, 500));
    game.running = true;
    collect(game, 4);
    expect(game.targetIsShield, isTrue);
    collect(game, 1);
    expect(game.score, 40);
    expect(game.shieldRemaining, 10);
    expect(game.targetIsShield, isFalse);

    game.ball = game.obstacles.first.center;
    expect(game.step(Offset.zero, 0, elapsed: 9), 0);
    expect(game.shieldRemaining, 1);
    expect(game.lives, 3);
    expect(game.impact, isNull);

    expect(game.step(Offset.zero, 0, elapsed: 1), -1);
    expect(game.shieldActive, isFalse);
    expect(game.lives, 2);
  });

  test('recoger otro escudo repone 10 segundos y reiniciar lo elimina', () {
    final game = GravityGame()..difficulty = Difficulty.hard;
    game.reset(const Size(320, 500));
    game.running = true;
    collect(game, 5);
    game.step(Offset.zero, 0, elapsed: 4);
    expect(game.shieldRemaining, 6);
    collect(game, 5);
    expect(game.shieldRemaining, 10);

    game.reset(game.size);
    expect(game.shieldActive, isFalse);
    expect(game.targetIsShield, isFalse);
  });

  test('ganar desactiva el escudo', () {
    final game = GravityGame()..reset(const Size(320, 500));
    game.running = true;
    collect(game, 5);
    expect(game.shieldActive, isTrue);
    collect(game, 1);
    expect(game.won, isTrue);
    expect(game.shieldActive, isFalse);
  });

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
