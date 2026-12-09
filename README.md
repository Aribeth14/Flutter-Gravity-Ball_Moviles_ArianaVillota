# 🎮 Gravity Ball — Flutter

![Flutter](https://img.shields.io/badge/Flutter-02569B?logo=flutter&logoColor=white) ![Dart](https://img.shields.io/badge/Dart-0175C2?logo=dart&logoColor=white) ![Android](https://img.shields.io/badge/Android-3DDC84?logo=android&logoColor=white)

Proyecto didáctico de **Desarrollo de Aplicaciones Móviles**. Aprende a utilizar los sensores de un teléfono Android mediante un videojuego desarrollado con Flutter y Dart.

Inclina el celular para recoger cristales verdes y esquivar las púas. Ganas al alcanzar la meta del nivel y pierdes al quedarte sin vidas.

| Nivel | Meta | Vidas | Barreras con púas |
|---|---:|---:|---:|
| Fácil | 5 cristales (50 puntos) | 3 | 3 |
| Medio | 7 cristales (70 puntos) | 3 | 4 |
| Difícil | 10 cristales (100 puntos) | 2 | 5 |

## 📚 Contenido

- [Funcionalidades](#funcionalidades)
- [Instalación](#instalación)
- [Generar la APK](#generar-la-apk)
- [Arquitectura](#arquitectura)
- [Funcionamiento del sensor](#funcionamiento-del-sensor)
- [Física del juego](#física-del-juego)
- [Pruebas](#pruebas)
- [Retos del taller](#retos-del-taller)

## Funcionalidades

| Elemento | Comportamiento |
|---|---|
| 🟠 Bolita | Se mueve según la inclinación del dispositivo |
| 🟢 Objetivo | Otorga 10 puntos y cambia de posición |
| 🟥 Púas | Restan una vida y hacen que el balón se aplaste y reviente. Si quedan vidas, reaparece en el centro. |
| ❤️ Vidas | Dependen del nivel seleccionado |
| Bordes | Rebote con pérdida de velocidad |
| Vibración | Retroalimentación háptica al recoger objetivos o chocar |
| Control manual | Flechas táctiles para probar sin sensor |
| Ciclo de vida | Pausa al salir de la aplicación |

## Instalación

### 1. Requisitos

- Flutter SDK estable con Dart 3.4 o superior (dentro de la serie 3.x).
- Android Studio, Android SDK y herramientas de plataforma.
- Git y un dispositivo Android o emulador.
- Plugins Flutter y Dart si se utiliza Android Studio como editor.

Comprueba el entorno:

```bash
flutter doctor -v
flutter doctor --android-licenses
```

### 2. Clonar el repositorio

```bash
git clone https://github.com/jzaldumbide/flutter_gravity_ball.git
cd flutter_gravity_ball
```

### 3. Preparar el proyecto

Si la carpeta `android/` ya existe, ejecuta únicamente `flutter pub get`. Si no existe, genera la configuración nativa con el SDK instalado:

**macOS / Linux**

```bash
bash preparar.sh
```

**Windows (PowerShell)**

```powershell
.\preparar.bat
```

Si no están disponibles los scripts, el equivalente es:

```bash
flutter create --platforms=android --org ec.edu.taller --project-name flutter_gravity_ball .
flutter pub get
```

No uses `--overwrite`: conserva los archivos Dart existentes. Abre la carpeta raíz del proyecto, no solamente `android/`, desde Android Studio o VS Code.

### 4. Ejecutar en el celular

1. Activa las opciones de desarrollador y la depuración USB en Android.
2. Conecta el teléfono mediante un cable de datos y acepta la autorización de depuración.
3. Ejecuta:

```bash
flutter devices
flutter run
```

Si hay varios dispositivos, utiliza `flutter run -d ID_DEL_DISPOSITIVO`.

En el selector **Nivel** junto a los marcadores, elige **Fácil**, **Medio** o **Difícil**. Pulsa **Jugar** e inclina suavemente el teléfono. Para el emulador, activa **Control táctil** y mantén pulsadas las flechas.

## Generar la APK

Para una prueba local:

```bash
flutter build apk --debug
```

Archivo resultante: `build/app/outputs/flutter-apk/app-debug.apk`.

Para generar una compilación optimizada:

```bash
flutter build apk --release
```

Archivo resultante: `build/app/outputs/flutter-apk/app-release.apk`. Para distribución formal configura una clave de firma propia.

Instala la APK de depuración con el teléfono conectado:

```bash
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

## Arquitectura

```mermaid
flowchart TD
    A[Acelerómetro Android] --> B[sensors_plus]
    B --> C[Stream de eventos]
    M[Control manual] --> D[GamePage: inclinación]
    C --> D
    T[Ticker: tiempo entre cuadros] --> E[GravityGame.step]
    D --> E
    E --> F[Posición, velocidad, colisiones y puntaje]
    F --> G[setState]
    G --> H[CustomPainter / Canvas]
    F --> I[HapticFeedback]
```

### Estructura del código

```text
flutter_gravity_ball/
├── lib/
│   ├── main.dart       # Interfaz, sensores, animación y dibujo
│   └── game.dart       # Motor y reglas del juego
├── test/
│   └── game_test.dart  # Pruebas del motor
├── android/            # Plataforma generada por Flutter
├── pubspec.yaml        # Dependencias
├── preparar.sh         # Preparación macOS/Linux
├── preparar.bat        # Preparación Windows
└── README.md
```

`GravityApp` configura Material 3. `GamePage` es un `StatefulWidget` que administra el sensor y el ciclo de vida. `GravityGame` separa las reglas de la interfaz. `GamePainter` dibuja el escenario utilizando `Canvas`.

## Funcionamiento del sensor

El proyecto utiliza [`sensors_plus`](https://pub.dev/packages/sensors_plus), declarado en `pubspec.yaml` como `^6.1.2`.

El acelerómetro mide aceleración en m/s², incluyendo la componente gravitatoria. No mide directamente el ángulo de inclinación; cuando el teléfono está relativamente quieto, la gravedad proyectada sobre sus ejes permite aproximar la inclinación.

```dart
subscription = accelerometerEventStream(
  samplingPeriod: SensorInterval.gameInterval,
).listen((e) {
  if (!manual) tilt = Offset(-e.x, e.y);
});
```

| Eje | Interpretación |
|---|---|
| X | Horizontal del dispositivo |
| Y | Vertical del dispositivo |
| Z | Perpendicular a la pantalla |

Se invierte X para adaptar el movimiento a las coordenadas de dibujo en orientación vertical. El juego usa X e Y; Z no interviene. No requiere permiso de ubicación. Los movimientos bruscos también afectan la lectura.

La suscripción se cancela en `dispose()` y se pausa cuando la aplicación pasa a segundo plano.

## Física del juego

El motor utiliza integración discreta: actualiza velocidad y posición en cada cuadro, considerando el tiempo transcurrido (`dt`).

```dart
velocity = (velocity + tilt * (95 * dt))
    * pow(.97, dt * 60).toDouble();
var p = ball + velocity * dt;
```

- `95`: factor de sensibilidad.
- `.97`: amortiguación que simula fricción.
- `450`: límite de velocidad en píxeles lógicos por segundo.
- `.65`: factor de restitución al rebotar.

La colisión con un obstáculo rectangular se calcula buscando el punto del rectángulo más cercano al centro de la bolita y comparando la distancia con su radio. Para los objetivos circulares se compara la distancia entre centros con la suma de radios.

## Kotlin nativo vs. Flutter

| Concepto | Kotlin Android | Flutter |
|---|---|---|
| Lenguaje | Kotlin | Dart |
| Sensor | SensorManager | sensors_plus |
| Eventos | SensorEventListener | StreamSubscription |
| Dibujo | View / Canvas | CustomPainter / Canvas |
| Redibujado | invalidate() | setState() |
| Ciclo de vida | onResume / onPause | WidgetsBindingObserver |
| Vibración | Vibrator | HapticFeedback |

## Pruebas

```bash
flutter analyze
flutter test
```

Prueba también en un celular físico: inclinación en cuatro direcciones, rebotes, suma de puntos, pérdida de vidas, reinicio y pausa al cambiar de aplicación.

### Solución de problemas

| Problema | Acción |
|---|---|
| No aparece el celular | Revisar cable, autorización USB y `flutter devices` |
| Faltan archivos Gradle | Generar `android/` siguiendo el paso 3 |
| Dependencias sin resolver | Ejecutar `flutter pub get` y revisar `flutter doctor -v` |
| Sensor no disponible | Activar el control manual |
| APK no instala | Revisar versión de Android, firma y espacio disponible |

## Retos del taller

| Nivel | Actividad |
|---|---|
| Básico | Cambiar colores, radios y sensibilidad |
| Básico | Mostrar la velocidad de la bolita |
| Intermedio | Incorporar niveles y nuevos obstáculos |
| Intermedio | Agregar un temporizador y dificultad progresiva |
| Avanzado | Guardar el récord localmente y añadir calibración del sensor |

**Entregable sugerido:** repositorio GitHub con el código modificado, descripción de los cambios, capturas de pantalla y video de funcionamiento en un celular.

## Recursos

- [Documentación de Flutter](https://docs.flutter.dev/)
- [Dart](https://dart.dev/)
- [sensors_plus](https://pub.dev/packages/sensors_plus)
- [Sensores de Android](https://developer.android.com/develop/sensors-and-location/sensors/sensors_overview)

---

**Autor:** Juan Pablo Zaldumbide · Material didáctico de Desarrollo de Aplicaciones Móviles.
