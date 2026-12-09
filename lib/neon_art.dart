import 'dart:math' as math;
import 'package:flutter/material.dart';

const midnight = Color(0xff07081e);
const panel = Color(0xff101536);
const cyan = Color(0xff37e5ff);
const violet = Color(0xffba63ff);
const gold = Color(0xffffd652);
const ice = Color(0xffe7f4ff);

typedef ArenaColors = ({Color left, Color right, Color background});

ArenaColors arenaColorsAt(double meters) {
  const palettes = [
    (left: cyan, right: violet, background: midnight),
    (
      left: Color(0xff64ffc3),
      right: Color(0xff3f8fff),
      background: Color(0xff051a25)
    ),
    (
      left: Color(0xffffcf68),
      right: Color(0xffed63ba),
      background: Color(0xff201027)
    ),
    (
      left: Color(0xffc393ff),
      right: Color(0xffff8251),
      background: Color(0xff160c31)
    ),
  ];
  final zone = (meters / 25).floor();
  final progress = ((meters % 25 - 15) / 10).clamp(0.0, 1.0);
  final from = palettes[zone % palettes.length];
  final to = palettes[(zone + 1) % palettes.length];
  return (
    left: Color.lerp(from.left, to.left, progress)!,
    right: Color.lerp(from.right, to.right, progress)!,
    background: Color.lerp(from.background, to.background, progress)!,
  );
}

void paintSpace(Canvas canvas, Size size, {ArenaColors? arena}) {
  final bounds = Offset.zero & size;
  final base = arena?.background ?? midnight;
  canvas.drawRect(bounds, Paint()..color = base);
  for (final (alignment, color) in [
    (
      const Alignment(-.85, -.55),
      arena == null
          ? const Color(0xff122f85)
          : Color.lerp(base, arena.left, .30)!,
    ),
    (
      const Alignment(.95, .46),
      arena == null
          ? const Color(0xff40147b)
          : Color.lerp(base, arena.right, .31)!,
    ),
  ]) {
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = RadialGradient(
          center: alignment,
          radius: .76,
          colors: [color, color.withValues(alpha: 0)],
        ).createShader(bounds),
    );
  }
}

void paintGoldBall(Canvas canvas, Offset center, double radius) {
  final bounds = Rect.fromCircle(center: center, radius: radius);
  canvas.drawCircle(
    center,
    radius * 1.08,
    Paint()
      ..color = gold.withValues(alpha: .65)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
  );
  canvas.save();
  canvas.clipPath(Path()..addOval(bounds));
  canvas.drawRect(
    bounds,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xfffff5ae), gold, Color(0xffd77509)],
      ).createShader(bounds),
  );
  canvas.translate(center.dx, center.dy);
  canvas.rotate(-.68);
  final stripe = Paint()..color = const Color(0xff11142a);
  for (final y in [-.60, .23]) {
    canvas.drawRect(
      Rect.fromLTWH(-radius, y * radius, 2 * radius, .34 * radius),
      stripe,
    );
  }
  canvas.restore();
  canvas.drawCircle(
    center,
    radius,
    Paint()
      ..shader = const RadialGradient(
        center: Alignment(-.48, -.6),
        radius: .87,
        colors: [Color(0xafffffff), Color(0x00ffffff), Color(0x90090722)],
        stops: [0, .5, 1],
      ).createShader(bounds),
  );
  canvas.drawCircle(
    center,
    radius,
    Paint()
      ..color = const Color(0xffffed9e)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25,
  );
}

class WelcomeArtwork extends CustomPainter {
  const WelcomeArtwork();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    paintSpace(canvas, size);
    final random = math.Random(27);
    for (var i = 0; i < 100; i++) {
      final x = random.nextDouble() * size.width;
      final y = random.nextDouble() * size.height;
      canvas.drawCircle(
        Offset(x, y),
        i % 11 == 0 ? 1.6 : .65,
        Paint()..color = (i.isEven ? cyan : violet).withValues(alpha: .53),
      );
    }
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / 400, size.height / 440);
    final blueRail = Path()
      ..moveTo(-30, 440)
      ..cubicTo(36, 357, 26, 265, 106, 224)
      ..cubicTo(184, 181, 295, 199, 272, 147)
      ..cubicTo(251, 115, 188, 134, 195, 96);
    final purpleRail = Path()
      ..moveTo(438, 440)
      ..cubicTo(365, 330, 159, 306, 179, 250)
      ..cubicTo(195, 201, 380, 208, 322, 143)
      ..cubicTo(289, 104, 220, 134, 222, 96);
    for (final (path, color) in [(blueRail, cyan), (purpleRail, violet)]) {
      final rail = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(
        path,
        rail
          ..strokeWidth = 24
          ..color = color.withValues(alpha: .52)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 15),
      );
      canvas.drawPath(
        path,
        rail
          ..maskFilter = null
          ..strokeWidth = 12
          ..color = Color.lerp(midnight, color, .48)!,
      );
      canvas.drawPath(
          path,
          rail
            ..strokeWidth = 2.75
            ..color = color);
    }
    final trail = Path()
      ..moveTo(71, 441)
      ..quadraticBezierTo(179, 384, 142, 307);
    canvas.drawPath(
      trail,
      Paint()
        ..color = gold.withValues(alpha: .78)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 15
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );
    canvas.drawPath(
      trail,
      Paint()
        ..color = gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    for (final point in [
      const Offset(72, 292),
      const Offset(209, 280),
      const Offset(293, 327),
      const Offset(131, 218),
      const Offset(268, 184),
    ]) {
      final spike = Path()
        ..moveTo(point.dx, point.dy - 10)
        ..lineTo(point.dx - 9, point.dy + 6)
        ..lineTo(point.dx + 10, point.dy + 6)
        ..close();
      canvas.drawPath(spike, Paint()..color = const Color(0xffff4b48));
    }
    canvas.restore();
    paintGoldBall(
      canvas,
      Offset(size.width * .355, size.height * .69),
      math.min(size.width, size.height) * .10,
    );
  }

  @override
  bool shouldRepaint(covariant WelcomeArtwork oldDelegate) => false;
}
