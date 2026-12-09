import 'dart:math';
import 'package:flutter/widgets.dart';

enum Difficulty {
  easy('Fácil', 'Filas separadas y huecos amplios', 100, 126, 200, [
    ObstacleKind.platform,
    ObstacleKind.movingBar,
    ObstacleKind.platform,
    ObstacleKind.spikes,
    ObstacleKind.platform,
    ObstacleKind.rotor,
  ]),
  medium('Medio', 'Más velocidad y obstáculos más cercanos', 125, 105, 164, [
    ObstacleKind.platform,
    ObstacleKind.spikes,
    ObstacleKind.movingBar,
    ObstacleKind.rotor,
  ]),
  hard('Difícil', 'Filas muy juntas y más pinchos', 155, 86, 126, [
    ObstacleKind.spikes,
    ObstacleKind.movingBar,
    ObstacleKind.spikes,
    ObstacleKind.rotor,
    ObstacleKind.platform,
    ObstacleKind.spikes,
  ]);

  const Difficulty(this.label, this.description, this.initialSpeed,
      this.initialGap, this.rowSpacing, this.pattern);

  final String label;
  final String description;
  final double initialSpeed;
  final double initialGap;
  final double rowSpacing;
  final List<ObstacleKind> pattern;
}

enum ObstacleKind { platform, spikes, movingBar, rotor }

class ObstacleRow {
  ObstacleRow(this.depth, this.gapCenter, this.gapWidth, this.kind, this.index);

  final double depth;
  final double gapCenter;
  final double gapWidth;
  final ObstacleKind kind;
  final int index;
  bool collected = false;

  bool get isShield => index % 5 == 0;

  double center(double time, double width) {
    if (kind != ObstacleKind.movingBar) return gapCenter;
    final edgeDistance = min(gapCenter, width - gapCenter) - gapWidth / 2;
    final amplitude = min(22.0, max(0.0, edgeDistance));
    return gapCenter + sin(time * 1.8 + index) * amplitude;
  }

  Iterable<Rect> bars(double y, double time, double width) sync* {
    if (kind == ObstacleKind.rotor) return;
    final x = center(time, width);
    final left = x - gapWidth / 2;
    final right = x + gapWidth / 2;
    if (left > 0) yield Rect.fromLTRB(0, y - 12, left, y + 12);
    if (right < width) yield Rect.fromLTRB(right, y - 12, width, y + 12);
  }

  Iterable<Rect> rotors(double y, double width) sync* {
    if (kind != ObstacleKind.rotor) return;
    final left = gapCenter - gapWidth / 2;
    final right = gapCenter + gapWidth / 2;
    final leftRadius = min(22.0, left / 2);
    final rightRadius = min(22.0, (width - right) / 2);
    if (leftRadius >= 7) {
      yield Rect.fromCircle(center: Offset(left / 2, y), radius: leftRadius);
    }
    if (rightRadius >= 7) {
      yield Rect.fromCircle(
        center: Offset((right + width) / 2, y),
        radius: rightRadius,
      );
    }
  }

  Offset collectible(double y) => Offset(gapCenter, y - 46);
}

/// Motor independiente del sensor y de la interfaz.
class GravityGame {
  static const shieldDuration = 10.0;
  static const pixelsPerMeter = 38.0;
  static const maxHorizontalSpeed = 450.0;
  static const minGap = 70.0;

  GravityGame({Random? random}) : random = random ?? Random();

  final Random random;
  final List<ObstacleRow> rows = [];
  Size size = Size.zero;
  Offset ball = Offset.zero;
  double _velocityX = 0;
  double _depth = 0;
  double time = 0;
  double _nextRow = 0;
  double _lastGap = 0;
  int _rowIndex = 0;
  int coins = 0;
  bool running = false;
  Difficulty difficulty = Difficulty.easy;
  Offset? impact;
  bool finished = false;
  double _shieldRemaining = 0;

  int get score => (_depth / pixelsPerMeter).floor();
  int get difficultyStage => max(score ~/ 10, time ~/ 15);
  double get fallSpeed =>
      min(255, difficulty.initialSpeed + 9 * difficultyStage);
  double get shieldRemaining => _shieldRemaining;
  bool get shieldActive => shieldRemaining > 0;
  double get radius => 17;
  double get targetRadius => 12;
  double get anchor => size.height / 3;
  double get scrollOffset => _depth;

  void reset(Size s) {
    size = s;
    running = false;
    finished = false;
    impact = null;
    _velocityX = 0;
    _depth = 0;
    time = 0;
    coins = 0;
    _shieldRemaining = 0;
    ball = Offset(size.width / 2, anchor);
    rows.clear();
    _nextRow = size.height + 48;
    _lastGap = ball.dx;
    _rowIndex = 0;
    if (size.width >= minGap && size.height >= 80) _fillRows();
  }

  double rowY(ObstacleRow row) => row.depth - _depth;

  void _fillRows() {
    while (_nextRow - _depth <= size.height + difficulty.rowSpacing * 2) {
      final gap = min(
          size.width, max(minGap, difficulty.initialGap - 3 * difficultyStage));
      final halfGap = gap / 2;
      final shift = min(size.width * .24, difficulty.rowSpacing * .46);
      final left = max(halfGap, _lastGap - shift);
      final right = min(size.width - halfGap, _lastGap + shift);
      final center = left + random.nextDouble() * (right - left);
      final pattern = difficulty.pattern;
      final kind = pattern[_rowIndex % pattern.length];
      _rowIndex++;
      rows.add(ObstacleRow(_nextRow, center, gap, kind, _rowIndex));
      _lastGap = center;
      _nextRow += difficulty.rowSpacing;
    }
  }

  bool hits(Offset p, double r, Rect rect) {
    final nearest = Offset(p.dx.clamp(rect.left, rect.right).toDouble(),
        p.dy.clamp(rect.top, rect.bottom).toDouble());
    return (p - nearest).distance <= r;
  }

  int _end({required bool hitSpikes}) {
    if (hitSpikes) impact = ball;
    finished = true;
    running = false;
    _shieldRemaining = 0;
    return -1;
  }

  /// Devuelve 1 al recoger un objeto, -1 al perder, 0 en otro caso.
  int step(Offset tilt, double dt, {double? elapsed, double? dragX}) {
    if (!running || size.width < minGap || size.height < 80) return 0;
    final seconds = elapsed ?? dt;
    _shieldRemaining = max(0.0, _shieldRemaining - seconds);
    time += seconds;
    final rise = fallSpeed * dt;
    _depth += rise;
    _fillRows();
    rows.removeWhere((row) => rowY(row) < -24);

    _velocityX =
        (_velocityX + tilt.dx * (95 * dt)) * pow(.97, dt * 60).toDouble();
    _velocityX = _velocityX.clamp(-maxHorizontalSpeed, maxHorizontalSpeed);
    final dx = dragX == null
        ? _velocityX * dt
        : (dragX - ball.dx)
            .clamp(-maxHorizontalSpeed * dt, maxHorizontalSpeed * dt);
    if (dragX != null) _velocityX = 0;

    final previous = ball;
    ball = Offset(
      (ball.dx + dx).clamp(radius, size.width - radius),
      min(anchor, ball.dy + 330 * dt),
    );

    var collected = false;
    for (final row in rows) {
      final y = rowY(row);
      if ((ball.dy - y).abs() <= 48) {
        for (final bar in row.bars(y, time, size.width)) {
          if (!hits(ball, radius, bar)) continue;
          if (row.kind == ObstacleKind.spikes) {
            if (!shieldActive) return _end(hitSpikes: true);
          } else if (previous.dy <= bar.center.dy + rise) {
            ball = Offset(ball.dx, min(ball.dy, bar.top - radius));
          }
        }
        if (!shieldActive) {
          for (final rotor in row.rotors(y, size.width)) {
            if ((ball - rotor.center).distance <= radius + rotor.width / 2) {
              return _end(hitSpikes: true);
            }
          }
        }
      }
      if (!row.collected &&
          (ball - row.collectible(y)).distance <= radius + targetRadius) {
        row.collected = true;
        collected = true;
        if (row.isShield) {
          _shieldRemaining = shieldDuration;
        } else {
          coins++;
        }
      }
    }
    if (ball.dy + radius <= 0) return _end(hitSpikes: false);
    return collected ? 1 : 0;
  }
}
