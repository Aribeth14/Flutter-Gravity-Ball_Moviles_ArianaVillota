import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:sensors_plus/sensors_plus.dart';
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
  Duration? last;
  bool manual = false, sensorError = false, foreground = true;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ticker = createTicker(tick)..start();
    listen();
  }

  void listen() {
    subscription =
        accelerometerEventStream(samplingPeriod: SensorInterval.gameInterval)
            .listen((e) {
      if (!manual) {
        tilt = Offset(-e.x, e.y);
      }
    }, onError: (Object e) {
      if (mounted) {
        setState(() {
          sensorError = true;
          manual = true;
          tilt = Offset.zero;
        });
      }
    });
  }

  void tick(Duration now) {
    final dt = last == null
        ? 0.0
        : ((now - last!).inMicroseconds / 1000000).clamp(0.0, .035).toDouble();
    last = now;
    if (!foreground || !game.running) return;
    final event = game.step(tilt, dt);
    if (event == 1) HapticFeedback.selectionClick();
    if (event == -1) HapticFeedback.heavyImpact();
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (kIsWeb && state == AppLifecycleState.inactive) return;

    foreground = state == AppLifecycleState.resumed;
    if (!foreground) {
      subscription?.pause();
      tilt = Offset.zero;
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
      if (game.lives == 0) game.reset(game.size);
      game.running = true;
    });
  }

  Widget direction(IconData icon, Offset value, String label) => Tooltip(
        message: label,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (_) => tilt = value,
          onPointerUp: (_) => tilt = Offset.zero,
          onPointerCancel: (_) => tilt = Offset.zero,
          child: Material(
            color: const Color(0xff243249),
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(width: 48, height: 48, child: Icon(icon)),
          ),
        ),
      );

  Widget stat(IconData icon, Color color, String label, int value) => Expanded(
        child: Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Icon(icon, color: color),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label),
                    Text('$value',
                        style: Theme.of(context).textTheme.titleLarge),
                  ],
                ),
              ),
            ]),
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
              onPressed: () => setState(() => game.reset(game.size)),
              icon: const Icon(Icons.restart_alt),
            ),
          ],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(children: [
              Row(children: [
                stat(Icons.stars_rounded, const Color(0xffffcc69), 'Puntos',
                    game.score),
                const SizedBox(width: 10),
                stat(Icons.favorite_rounded, const Color(0xffff8194), 'Vidas',
                    game.lives),
              ]),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Control táctil'),
                subtitle: Text(sensorError
                    ? 'Acelerómetro no disponible'
                    : 'Usa las flechas para mover la bola'),
                value: manual,
                onChanged: sensorError
                    ? null
                    : (value) => setState(() {
                          manual = value;
                          tilt = Offset.zero;
                        }),
              ),
              Expanded(
                child: LayoutBuilder(builder: (context, constraints) {
                  final size = constraints.biggest;
                  if (size != game.size) game.reset(size);
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Stack(fit: StackFit.expand, children: [
                      CustomPaint(painter: GamePainter(game)),
                      if (!game.running)
                        ColoredBox(
                          color: Colors.black38,
                          child: Center(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.all(16),
                              child: Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(18),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        game.lives == 0
                                            ? Icons.flag_rounded
                                            : Icons.adjust_rounded,
                                        color: const Color(0xff52e5cf),
                                        size: 32,
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        game.lives == 0
                                            ? 'Fin de la partida'
                                            : 'Recoge los cristales',
                                        textAlign: TextAlign.center,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge,
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        game.lives == 0
                                            ? 'Puntaje final: ${game.score}'
                                            : 'Los cristales verdes valen 10 puntos. Evita las barreras rojas para conservar tus vidas.',
                                        textAlign: TextAlign.center,
                                      ),
                                      const SizedBox(height: 14),
                                      FilledButton.icon(
                                        onPressed: start,
                                        icon: const Icon(Icons.play_arrow),
                                        label: Text(game.lives == 0
                                            ? 'Volver a jugar'
                                            : 'Jugar'),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ]),
                  );
                }),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 48,
                child: manual
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          direction(Icons.arrow_back, const Offset(-6, 0),
                              'Izquierda'),
                          direction(Icons.arrow_upward, const Offset(0, -6),
                              'Arriba'),
                          direction(Icons.arrow_downward, const Offset(0, 6),
                              'Abajo'),
                          direction(Icons.arrow_forward, const Offset(6, 0),
                              'Derecha'),
                        ],
                      )
                    : const Center(
                        child: Text('Inclina el teléfono para mover la bola'),
                      ),
              ),
            ]),
          ),
        ),
      );
}

class GamePainter extends CustomPainter {
  final GravityGame game;
  GamePainter(this.game);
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
    for (double y = 0; y < size.height; y += 32) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    for (final r in game.obstacles) {
      canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(6)),
          Paint()..color = const Color(0xffd8516b));
      canvas.drawRRect(
        RRect.fromRectAndRadius(r.deflate(1), const Radius.circular(5)),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = const Color(0xffff9aaa),
      );
    }
    final target = game.target;
    final radius = game.targetRadius;
    canvas.drawCircle(target, radius, Paint()..color = const Color(0xff236a65));
    final crystal = Path()
      ..moveTo(target.dx, target.dy - radius)
      ..lineTo(target.dx + radius * .75, target.dy)
      ..lineTo(target.dx, target.dy + radius)
      ..lineTo(target.dx - radius * .75, target.dy)
      ..close();
    canvas.drawPath(crystal, Paint()..color = const Color(0xff68f5be));
    final ballBounds = Rect.fromCircle(center: game.ball, radius: game.radius);
    canvas.drawCircle(
      game.ball,
      game.radius,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.4, -.4),
          colors: [Color(0xfffff4ce), Color(0xfff5a84f), Color(0xffad5227)],
        ).createShader(ballBounds),
    );
  }

  @override
  bool shouldRepaint(covariant GamePainter oldDelegate) => true;
}
