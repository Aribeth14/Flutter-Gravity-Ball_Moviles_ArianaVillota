import 'dart:async';
import 'dart:math' as math;
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'game.dart';
import 'neon_art.dart';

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
          seedColor: cyan,
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: midnight,
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: gold,
            foregroundColor: midnight,
            minimumSize: const Size(0, 48),
            textStyle:
                const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: midnight,
          foregroundColor: ice,
          centerTitle: true,
        ),
        useMaterial3: true,
      ),
      home: const WelcomePage());
}

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 530),
            child: LayoutBuilder(builder: (context, constraints) {
              final compact = constraints.maxHeight < 580;
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 24),
                child: Column(
                  children: [
                    const Text(
                      'Bienvenido a Gravity Ball',
                      style: TextStyle(
                        color: ice,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: SizedBox(
                        height: (constraints.maxHeight * (compact ? .57 : .68))
                            .clamp(160.0, 510.0),
                        width: double.infinity,
                        child: CustomPaint(
                          painter: const WelcomeArtwork(),
                          child: Align(
                            alignment: const Alignment(0, -.73),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: ExcludeSemantics(
                                child: Text.rich(
                                  const TextSpan(children: [
                                    TextSpan(
                                        text: 'GRAVITY\n',
                                        style: TextStyle(color: cyan)),
                                    TextSpan(
                                        text: 'BALL',
                                        style: TextStyle(color: gold)),
                                  ]),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: compact ? 41 : 52,
                                    height: .89,
                                    letterSpacing: -1.5,
                                    fontStyle: FontStyle.italic,
                                    fontWeight: FontWeight.w900,
                                    shadows: const [
                                      Shadow(color: violet, blurRadius: 20),
                                      Shadow(
                                          color: midnight,
                                          offset: Offset(2, 4)),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: const Text('Empezar'),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                              builder: (_) => const GamePage()),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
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
  bool musicMuted = false;
  bool musicReady = false;
  AudioPlayer? music;
  Future<void> musicCommands = Future.value();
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

  void syncMusic() {
    musicCommands = musicCommands.then((_) async {
      if (!mounted) return;
      try {
        if (musicMuted || !foreground || !game.running) {
          await music?.pause();
          return;
        }
        final player = music ??= AudioPlayer();
        if (!musicReady) {
          await player.setReleaseMode(ReleaseMode.loop);
          await player.setVolume(.46);
          await player.setSource(AssetSource('audio/arcade.wav'));
          musicReady = true;
        }
        if (mounted && !musicMuted && foreground && game.running) {
          await player.resume();
        }
      } on PlatformException catch (error) {
        debugPrint('No se pudo reproducir la música: ${error.code}');
      } on MissingPluginException {
        // El juego sigue disponible sin audio en esta plataforma.
      } on TimeoutException {
        debugPrint('El reproductor de música no respondió a tiempo.');
      }
    });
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
      syncMusic();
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
    syncMusic();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    subscription?.cancel();
    ticker.dispose();
    unawaited(musicCommands.then((_) async {
      try {
        await music?.dispose();
      } on PlatformException catch (error) {
        debugPrint('No se pudo liberar el audio: ${error.code}');
      } on MissingPluginException {
        // No hay un reproductor nativo que liberar.
      }
    }));
    super.dispose();
  }

  void start() {
    setState(() {
      if (game.finished) game.reset(game.size);
      game.running = true;
    });
    syncMusic();
  }

  void reset() {
    saveRecord();
    burstRemaining = 0;
    dragX = null;
    game.reset(game.size);
    syncMusic();
  }

  Widget difficultyPicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('Nivel',
            style: TextStyle(color: violet, fontWeight: FontWeight.w700)),
        DropdownButton<Difficulty>(
          dropdownColor: panel,
          iconEnabledColor: violet,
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
      color: midnight.withValues(alpha: .60),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: Card(
            color: panel,
            elevation: 0,
            shape: RoundedRectangleBorder(
              side: BorderSide(color: cyan.withValues(alpha: .45)),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    game.finished
                        ? 'Fin de la caída'
                        : 'Desciende todo lo que puedas',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          color: ice,
                          fontWeight: FontWeight.w800,
                        ),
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
                      'Pasa por los huecos y esquiva los pinchos. Recoge un escudo azul para protegerte durante 10 segundos.',
                      textAlign: TextAlign.center,
                    ),
                  if (!game.finished) ...[
                    const SizedBox(height: 12),
                    Text(
                      game.difficulty.description,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: violet, fontWeight: FontWeight.w700),
                    ),
                  ],
                  const SizedBox(height: 18),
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
          elevation: 0,
          color: panel,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: color.withValues(alpha: .34)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Icon(icon, color: color, size: 16),
                  const SizedBox(width: 4),
                  Expanded(
                      child: Text(label,
                          style: const TextStyle(color: ice, fontSize: 12))),
                ]),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: TextStyle(
                      fontSize: 20, color: color, fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) saveRecord();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Gravity Ball',
              style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: .6)),
          actions: [
            IconButton(
              tooltip: musicMuted ? 'Activar música' : 'Silenciar música',
              onPressed: () {
                setState(() => musicMuted = !musicMuted);
                syncMusic();
              },
              icon: Icon(
                musicMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                color: musicMuted ? violet : cyan,
              ),
            ),
            IconButton(
              tooltip: 'Reiniciar partida',
              onPressed: () => setState(reset),
              icon: const Icon(Icons.restart_alt, color: cyan),
            ),
          ],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(children: [
              Row(children: [
                stat(Icons.south_rounded, cyan, 'Profundidad',
                    '${game.score} m'),
                const SizedBox(width: 10),
                stat(Icons.emoji_events_outlined, gold, 'Récord',
                    '${math.max(bestDepth, game.score)} m'),
                const SizedBox(width: 10),
                difficultyPicker(),
              ]),
              const SizedBox(height: 10),
              Expanded(
                child: LayoutBuilder(builder: (context, constraints) {
                  final size = constraints.biggest;
                  if (size != game.size) {
                    final wasRunning = game.running;
                    burstRemaining = 0;
                    game.reset(size);
                    if (wasRunning) syncMusic();
                  }
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(19),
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
                              backgroundColor: panel,
                              side: const BorderSide(color: cyan),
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
              const SizedBox(height: 10),
              Row(children: [
                const Icon(Icons.toll_rounded, color: gold, size: 18),
                const SizedBox(width: 5),
                Text('Monedas: ${game.coins}',
                    style: const TextStyle(color: gold)),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Arrastra o inclina para moverte',
                    textAlign: TextAlign.end,
                    style: TextStyle(color: ice, fontSize: 12),
                  ),
                ),
              ]),
            ]),
          ),
        ),
      ));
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
          colors: [Color(0xffff623c), Color(0xff5e122a), Color(0xffff3947)],
        ).createShader(bounds),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.3
        ..color = const Color(0xffff9470),
    );
  }

  void drawBall(Canvas canvas, Offset position) {
    paintGoldBall(canvas, position, game.radius);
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
        Offset.zero, radius, Paint()..color = const Color(0xffd82d49));
    final edge = Paint()
      ..color = const Color(0xffffa078)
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
    if (size.isEmpty) return;
    final arena = arenaColorsAt(game.scrollOffset / GravityGame.pixelsPerMeter);
    paintSpace(canvas, size, arena: arena);
    final streak = Paint()..strokeWidth = 1.6;
    for (var lane = 1; lane < 9; lane++) {
      final x = size.width * lane / 9;
      final color = lane < 5 ? arena.left : arena.right;
      for (double y = (lane * 17 - game.scrollOffset * .72) % 84 - 84;
          y < size.height;
          y += 84) {
        canvas.drawLine(
          Offset(x, y),
          Offset(x, y + 10 + lane % 4 * 6),
          streak..color = color.withValues(alpha: .33),
        );
      }
    }
    for (final (x, color) in [
      (2.0, arena.left),
      (size.width - 2, arena.right)
    ]) {
      final top = Offset(x, 0);
      final bottom = Offset(x, size.height);
      canvas.drawLine(
        top,
        bottom,
        Paint()
          ..color = color.withValues(alpha: .83)
          ..strokeWidth = 10
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
      canvas.drawLine(
          top,
          bottom,
          Paint()
            ..color = color
            ..strokeWidth = 4);
    }
    for (final row in game.rows) {
      final y = game.rowY(row);
      for (final bar in row.bars(y, game.time, size.width)) {
        if (row.kind == ObstacleKind.spikes) {
          drawSpikes(canvas, bar);
        } else {
          final color =
              row.kind == ObstacleKind.movingBar ? arena.right : arena.left;
          final shape = RRect.fromRectAndRadius(bar, const Radius.circular(4));
          canvas.drawRRect(
            shape,
            Paint()
              ..shader = LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color.lerp(midnight, color, .65)!, panel],
              ).createShader(bar),
          );
          canvas.drawRRect(
            shape,
            Paint()
              ..style = PaintingStyle.stroke
              ..color = color
              ..strokeWidth = 2.4,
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
