import 'dart:math';
import 'package:flutter/widgets.dart';

enum Difficulty {
  easy('Fácil', 3, 50),
  medium('Medio', 3, 70),
  hard('Difícil', 2, 100);

  const Difficulty(this.label, this.startingLives, this.goal);

  final String label;
  final int startingLives;
  final int goal;
}

/// Motor independiente del sensor y de la interfaz.
class GravityGame {
  final Random random;
  GravityGame({Random? random}) : random = random ?? Random();
  Size size = Size.zero;
  Offset ball = Offset.zero, velocity = Offset.zero, target = Offset.zero;
  List<Rect> obstacles = [];
  int score = 0, lives = 3;
  bool running = false;
  Difficulty difficulty = Difficulty.easy;
  Offset? impact;
  bool get won => score >= difficulty.goal;
  bool get finished => won || lives == 0;
  double get radius => 14;
  double get targetRadius => 12;
  void reset(Size s) {
    size = s;
    score = 0;
    lives = difficulty.startingLives;
    running = false;
    impact = null;
    ball = Offset(s.width / 2, s.height / 2);
    velocity = Offset.zero;
    obstacles = [
      Rect.fromLTRB(
          s.width * .12, s.height * .30, s.width * .45, s.height * .35),
      Rect.fromLTRB(
          s.width * .55, s.height * .60, s.width * .88, s.height * .65),
      Rect.fromLTRB(
          s.width * .20, s.height * .78, s.width * .60, s.height * .83),
      if (difficulty != Difficulty.easy)
        Rect.fromLTRB(
            s.width * .53, s.height * .15, s.width * .86, s.height * .20),
      if (difficulty == Difficulty.hard)
        Rect.fromLTRB(
            s.width * .12, s.height * .55, s.width * .39, s.height * .60),
    ];
    relocate();
  }

  bool hits(Offset p, double r, Rect rect) {
    final nearest = Offset(p.dx.clamp(rect.left, rect.right).toDouble(),
        p.dy.clamp(rect.top, rect.bottom).toDouble());
    return (p - nearest).distance <= r;
  }

  void relocate() {
    for (int i = 0; i < 300; i++) {
      final p = Offset(20 + random.nextDouble() * max(0, size.width - 40),
          20 + random.nextDouble() * max(0, size.height - 40));
      if ((p - ball).distance > radius + targetRadius + 12 &&
          !obstacles.any((r) => hits(p, targetRadius + 4, r))) {
        target = p;
        return;
      }
    }
    target = const Offset(20, 20);
  }

  /// Devuelve 1 al recoger un objetivo, -1 al chocar, 0 en otro caso.
  int step(Offset tilt, double dt) {
    if (!running || finished || size.width < 40 || size.height < 40) return 0;
    velocity = (velocity + tilt * (95 * dt)) * pow(.97, dt * 60).toDouble();
    if (velocity.distance > 450) velocity = velocity / velocity.distance * 450;
    final p = ball + velocity * dt;
    if (p.dx < radius || p.dx > size.width - radius) {
      velocity = Offset(-velocity.dx * .65, velocity.dy);
    }
    if (p.dy < radius || p.dy > size.height - radius) {
      velocity = Offset(velocity.dx, -velocity.dy * .65);
    }
    ball = Offset(p.dx.clamp(radius, size.width - radius).toDouble(),
        p.dy.clamp(radius, size.height - radius).toDouble());
    if (obstacles.any((r) => hits(ball, radius, r))) {
      lives--;
      impact = ball;
      ball = Offset(size.width / 2, size.height / 2);
      velocity = Offset.zero;
      if (lives == 0) running = false;
      return -1;
    }
    if ((ball - target).distance <= radius + targetRadius) {
      score += 10;
      if (won) {
        running = false;
      } else {
        relocate();
      }
      return 1;
    }
    return 0;
  }
}
