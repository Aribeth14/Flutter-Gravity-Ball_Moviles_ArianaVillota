import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'game.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const GravityApp());
}

class GravityApp extends StatelessWidget {
  const GravityApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xff52e5cf),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xff101726),
        useMaterial3: true,
      ),
      home: const GamePage());
}

class GamePage extends StatefulWidget {
  const GamePage({super.key});
  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final game = GravityGame();
  late final Ticker ticker;
  StreamSubscription<AccelerometerEvent>? subscription;
  Offset tilt = Offset.zero;
  double? dragX;
  static const recordKey = 'best_depth_meters';
  late final Future<SharedPreferences?> preferences;
  Future<void> recordWrites = Future.value();
  int bestDepth = 0;
  Duration? last;
  static const burstDuration = .55;
  double burstRemaining = 0;
  bool foreground = true;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    preferences = loadRecord();
    ticker = createTicker(tick)..start();
    listen();
  }

  Future<SharedPreferences?> loadRecord() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (mounted) {
        setState(() =>
            bestDepth = math.max(bestDepth, prefs.getInt(recordKey) ?? 0));
      }
      return prefs;
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  void saveRecord() {
    if (game.score <= bestDepth) return;
    bestDepth = game.score;
    recordWrites = recordWrites.then((_) async {
      final prefs = await preferences;
      try {
        await prefs?.setInt(recordKey, bestDepth);
      } on PlatformException {
        // La partida sigue disponible aunque falle el almacenamiento.
      }
    });
  }

  void listen() {
    subscription =
        accelerometerEventStream(samplingPeriod: SensorInterval.gameInterval)
            .listen((e) {
      tilt = Offset(-e.x, 0);
    }, onError: (Object _) => tilt = Offset.zero);
  }

  void tick(Duration now) {
    final elapsed = last == null
        ? 0.0
        : (now - last!).inMicroseconds / Duration.microsecondsPerSecond;
    final dt = math.min(elapsed, .035);
    last = now;
    if (!foreground) return;
    if (burstRemaining > 0) {
      setState(() => burstRemaining = math.max(0.0, burstRemaining - dt));
      return;
    }
    if (!game.running) return;
    final event = game.step(tilt, dt, elapsed: elapsed, dragX: dragX);
    if (event == 1) HapticFeedback.selectionClick();
    if (event == -1) {
      HapticFeedback.lightImpact();
      if (game.impact != null) burstRemaining = burstDuration;
      saveRecord();
      dragX = null;
    }
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (kIsWeb && state == AppLifecycleState.inactive) return;

    foreground = state == AppLifecycleState.resumed;
    if (!foreground) {
      if (subscription?.isPaused == false) subscription?.pause();
      tilt = Offset.zero;
      dragX = null;
      saveRecord();
    } else {
      if (subscription?.isPaused ?? false) subscription?.resume();
      last = null;
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    subscription?.cancel();
    ticker.dispose();
    super.dispose();
  }

  void start() {
    setState(() {
      if (game.finished) game.reset(game.size);
      game.running = true;
    });
  }

  void reset() {
    saveRecord();
    burstRemaining = 0;
    dragX = null;
    game.reset(game.size);
  }

  Widget difficultyPicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('Nivel'),
        DropdownButton<Difficulty>(
          value: game.difficulty,
          isDense: true,
          items: [
            for (final option in Difficulty.values)
              DropdownMenuItem(value: option, child: Text(option.label)),
          ],
          onChanged: game.running || burstRemaining > 0
              ? null
              : (option) {
                  if (option == null || option == game.difficulty) return;
                  setState(() {
                    game.difficulty = option;
                    reset();
                  });
                },
        ),
      ],
    );
  }

  Widget roundMenu(BuildContext context) {
    return ColoredBox(
      color: Colors.black38,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    game.finished
                        ? 'Fin de la caída'
                        : 'Desciende todo lo que puedas',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  if (game.finished)
                    Text(
                      '${game.impact == null ? 'Saliste por arriba.' : 'Chocaste con pinchos.'}\n'
                      'Profundidad: ${game.score} m · Récord: $bestDepth m',
                      textAlign: TextAlign.center,
                    )
                  else
                    const Text(
                      'Arrastra o inclina el teléfono para moverte a los lados. Pasa por los huecos y esquiva los pinchos. Los escudos azules te protegen durante 10 segundos.',
                      textAlign: TextAlign.center,
                    ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: start,
                    icon: const Icon(Icons.play_arrow),
                    label: Text(game.finished ? 'Reintentar' : 'Jugar'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget stat(IconData icon, Color color, String label, String value) =>
      Expanded(
        child: Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Icon(icon, color: color, size: 16),
                  const SizedBox(width: 4),
                  Expanded(child: Text(label)),
                ]),
                Text(value, style: Theme.of(context).textTheme.titleMedium),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Gravity Ball'),
          actions: [
            IconButton(
              tooltip: 'Reiniciar partida',
              onPressed: () => setState(reset),
              icon: const Icon(Icons.restart_alt),
            ),
          ],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(children: [
              Row(children: [
                stat(Icons.south, const Color(0xff76dfff), 'Profundidad',
                    '${game.score} m'),
                const SizedBox(width: 10),
                stat(Icons.emoji_events_outlined, const Color(0xffffcc69),
                    'Récord', '${math.max(bestDepth, game.score)} m'),
                const SizedBox(width: 10),
                difficultyPicker(),
              ]),
              const SizedBox(height: 10),
              Expanded(
                child: LayoutBuilder(builder: (context, constraints) {
                  final size = constraints.biggest;
                  if (size != game.size) {
                    burstRemaining = 0;
                    game.reset(size);
                  }
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Stack(fit: StackFit.expand, children: [
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onHorizontalDragStart:
                            game.running ? (_) => dragX = game.ball.dx : null,
                        onHorizontalDragUpdate: (details) {
                          final x = dragX;
                          if (x == null) return;
                          dragX = (x + details.delta.dx)
                              .clamp(game.radius, size.width - game.radius);
                        },
                        onHorizontalDragEnd: (_) => dragX = null,
                        onHorizontalDragCancel: () => dragX = null,
                        child: CustomPaint(
                          painter: GamePainter(
                            game,
                            burstRemaining > 0
                                ? 1 - burstRemaining / burstDuration
                                : null,
                          ),
                        ),
                      ),
                      if (game.shieldActive)
                        Positioned(
                          top: 10,
                          right: 10,
                          child: IgnorePointer(
                            child: Chip(
                              avatar: const Icon(
                                Icons.shield_outlined,
                                color: Color(0xff76dfff),
                              ),
                              label: Text(
                                'Escudo · ${game.shieldRemaining.ceil()} s',
                              ),
                            ),
                          ),
                        ),
                      if (!game.running && burstRemaining == 0)
                        roundMenu(context),
                    ]),
                  );
                }),
              ),
              const SizedBox(height: 8),
              Text('Monedas: ${game.coins}'),
            ]),
          ),
        ),
      );
}

class GamePainter extends CustomPainter {
  static const shieldColor = Color(0xff76dfff);
  final GravityGame game;
  final double? burst;
  GamePainter(this.game, this.burst);

  void drawSpikes(Canvas canvas, Rect bounds) {
    if (bounds.isEmpty) return;
    final teeth = math.max(1, (bounds.width / 18).round());
    final width = bounds.width / teeth;
    final upperBase = bounds.center.dy - bounds.height * .10;
    final lowerBase = bounds.center.dy + bounds.height * .10;
    final path = Path()..moveTo(bounds.left, upperBase);
    for (var tooth = 0; tooth < teeth; tooth++) {
      path
        ..lineTo(bounds.left + width * (tooth + .5), bounds.top)
        ..lineTo(bounds.left + width * (tooth + 1), upperBase);
    }
    path.lineTo(bounds.right, lowerBase);
    for (var tooth = teeth - 1; tooth >= 0; tooth--) {
      path
        ..lineTo(bounds.left + width * (tooth + .5), bounds.bottom)
        ..lineTo(bounds.left + width * tooth, lowerBase);
    }
    path.close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xffb52f53), Color(0xff441a3b), Color(0xffb52f53)],
        ).createShader(bounds),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0xffffb6c8),
    );
  }

  void drawBall(Canvas canvas, Offset position) {
    final bounds = Rect.fromCircle(center: position, radius: game.radius);
    canvas.drawCircle(
      position,
      game.radius,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.4, -.4),
          colors: [Color(0xfffff4ce), Color(0xfff5a84f), Color(0xffad5227)],
        ).createShader(bounds),
    );
  }

  void drawBurst(Canvas canvas, Offset impact, double progress) {
    if (progress < .35) {
      final squash = progress / .35;
      canvas.save();
      canvas.translate(impact.dx, impact.dy);
      canvas.scale(1 + .38 * squash, 1 - .78 * squash);
      drawBall(canvas, Offset.zero);
      canvas.restore();
      return;
    }

    final spread = (progress - .35) / .65;
    final paint = Paint()
      ..color = const Color(0xffffbd69).withValues(alpha: 1 - spread);
    for (var fragment = 0; fragment < 8; fragment++) {
      final angle = fragment * math.pi / 4;
      final direction = Offset(math.cos(angle), math.sin(angle));
      canvas.drawCircle(
          impact + direction * (6 + 31 * spread), 3 - 2 * spread, paint);
    }
  }

  void drawRotor(Canvas canvas, Rect rotor) {
    final radius = rotor.width / 2;
    canvas.save();
    canvas.translate(rotor.center.dx, rotor.center.dy);
    canvas.rotate(game.time * 3);
    canvas.drawCircle(
        Offset.zero, radius, Paint()..color = const Color(0xffbd4163));
    final edge = Paint()
      ..color = const Color(0xffffb6c8)
      ..strokeWidth = 2;
    for (var blade = 0; blade < 6; blade++) {
      canvas.drawLine(
          Offset(0, -radius * .42), Offset(radius * .31, -radius), edge);
      canvas.rotate(math.pi / 3);
    }
    canvas.drawCircle(
        Offset.zero, radius * .24, Paint()..color = const Color(0xff441a3b));
    canvas.restore();
  }

  void drawCollectible(Canvas canvas, Offset target, bool isShield) {
    final radius = game.targetRadius;
    if (isShield) {
      final shield = Path()
        ..moveTo(target.dx, target.dy - radius)
        ..lineTo(target.dx + radius * .8, target.dy - radius * .65)
        ..lineTo(target.dx + radius * .65, target.dy + radius * .35)
        ..lineTo(target.dx, target.dy + radius)
        ..lineTo(target.dx - radius * .65, target.dy + radius * .35)
        ..lineTo(target.dx - radius * .8, target.dy - radius * .65)
        ..close();
      canvas.drawPath(shield, Paint()..color = shieldColor);
    } else {
      canvas.drawCircle(
          target, radius * .82, Paint()..color = const Color(0xffffcc69));
      canvas.drawCircle(
        target,
        radius * .53,
        Paint()
          ..color = const Color(0xffa96125)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xff1d3048), Color(0xff101b2e)],
        ).createShader(bounds),
    );
    final grid = Paint()..color = const Color(0xff293c54);
    for (double x = 0; x < size.width; x += 32) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (double y = -(game.scrollOffset % 32); y < size.height; y += 32) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    for (final row in game.rows) {
      final y = game.rowY(row);
      for (final bar in row.bars(y, game.time, size.width)) {
        if (row.kind == ObstacleKind.spikes) {
          drawSpikes(canvas, bar);
        } else {
          final color = row.kind == ObstacleKind.movingBar
              ? const Color(0xff6b8fd0)
              : const Color(0xff405a7f);
          canvas.drawRRect(
            RRect.fromRectAndRadius(bar, const Radius.circular(4)),
            Paint()..color = color,
          );
        }
      }
      for (final rotor in row.rotors(y, size.width)) {
        drawRotor(canvas, rotor);
      }
      if (!row.collected) {
        drawCollectible(canvas, row.collectible(y), row.isShield);
      }
    }
    final impact = game.impact;
    final progress = burst;
    if (progress != null && impact != null) {
      drawBurst(canvas, impact, progress);
    } else if (!game.finished) {
      drawBall(canvas, game.ball);
      final remaining = game.shieldRemaining;
      if (game.shieldActive &&
          (remaining > 2 || (remaining * 6).ceil().isEven)) {
        canvas.drawCircle(
          game.ball,
          game.radius + 5,
          Paint()
            ..color = shieldColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant GamePainter oldDelegate) => true;
}
