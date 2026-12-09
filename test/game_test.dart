import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_gravity_ball/game.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  GravityGame start({Difficulty difficulty = Difficulty.easy}) {
    final game = GravityGame(random: Random(9))..difficulty = difficulty;
    game.reset(const Size(320, 500));
    game.running = true;
    return game;
  }

  test('cada nivel acerca las filas y Difícil arranca con pinchos', () {
    final easy = start();
    final medium = start(difficulty: Difficulty.medium);
    final hard = start(difficulty: Difficulty.hard);

    double spacing(GravityGame game) => game.rows[1].depth - game.rows[0].depth;

    expect(spacing(medium), lessThan(spacing(easy)));
    expect(spacing(hard), lessThan(spacing(medium)));
    expect(hard.rows.first.gapWidth, lessThan(easy.rows.first.gapWidth));
    expect(hard.rows.first.kind, ObstacleKind.spikes);
    expect(easy.rows.first.kind, ObstacleKind.platform);
  });

  test('cae sin entrada e ignora el eje vertical del acelerómetro', () {
    final game = start();
    final original = game.ball;
    final row = game.rows.first;
    final y = game.rowY(row);
    for (var frame = 0; frame < 40; frame++) {
      game.step(const Offset(0, 9), .016);
    }
    expect(game.ball, original);
    expect(game.rowY(row), lessThan(y));
    expect(game.score, greaterThan(0));
    game.step(Offset.zero, .016, dragX: 280);
    expect(game.ball.dx, greaterThan(original.dx));
    expect(game.ball.dy, original.dy);
  });

  test('se puede seguir el corredor procedural mientras sube la dificultad',
      () {
    final game = start(difficulty: Difficulty.hard);
    final initialSpeed = game.fallSpeed;
    final initialGap = game.rows.first.gapWidth;
    for (var frame = 0; frame < 4200; frame++) {
      final next =
          game.rows.firstWhere((row) => game.rowY(row) > game.anchor - 36);
      final x = next.center(game.time, game.size.width);
      expect(game.step(Offset.zero, .016, dragX: x), isNot(-1));
      expect(game.rows.length, lessThan(8));
    }
    expect(game.fallSpeed, greaterThan(initialSpeed));
    expect(game.rows.last.gapWidth, lessThan(initialGap));
    expect(game.rows.last.gapWidth, greaterThan(game.radius * 2));
  });

  test('un pincho termina la partida al instante', () {
    final game = start();
    game.rows
        .insert(0, ObstacleRow(game.anchor, 160, 100, ObstacleKind.spikes, 1));
    game.ball = Offset(40, game.anchor);
    expect(game.step(Offset.zero, 0), -1);
    expect(game.impact, game.ball);
    expect(game.finished, isTrue);
    expect(game.running, isFalse);
  });

  test('una plataforma puede empujar la bola fuera de la pantalla', () {
    final game = start();
    game.rows.insert(
        0, ObstacleRow(game.anchor + 20, 160, 100, ObstacleKind.platform, 1));
    game.ball = Offset(40, game.anchor);
    for (var frame = 0; frame < 160 && game.running; frame++) {
      game.step(Offset.zero, .016);
    }
    expect(game.finished, isTrue);
    expect(game.impact, isNull);
  });

  test(
      'recoger escudos protege, refresca el tiempo y permite perder al expirar',
      () {
    final game = start();
    void collectShield(int index) {
      final depth = game.anchor + 46 + game.scrollOffset;
      game.rows.insert(
          0, ObstacleRow(depth, 160, 100, ObstacleKind.platform, index));
      game.ball = Offset(160, game.anchor);
      expect(game.step(Offset.zero, 0), 1);
      expect(game.shieldRemaining, 10);
    }

    collectShield(5);
    game.step(Offset.zero, 0, elapsed: 7);
    expect(game.shieldRemaining, 3);
    collectShield(10);

    final depth = game.anchor + game.scrollOffset;
    game.rows.insert(0, ObstacleRow(depth, 160, 100, ObstacleKind.spikes, 1));
    game.ball = Offset(40, game.anchor);
    expect(game.step(Offset.zero, 0, elapsed: 9), 0);
    expect(game.shieldRemaining, 1);
    expect(game.step(Offset.zero, 0, elapsed: 1), -1);
    expect(game.shieldActive, isFalse);

    game.reset(game.size);
    expect(game.shieldActive, isFalse);
    expect(game.score, 0);
  });
}
