# Gravity Ball

## Descripción y objetivo del videojuego

Gravity Ball es un juego de caída infinita. Mueve la bola a los lados, pasa por los huecos entre obstáculos y alcanza la mayor profundidad posible. Hay tres dificultades. Las monedas se cuentan por separado y los escudos protegen de los pinchos durante 10 segundos. La partida termina al chocar con un pincho sin escudo o al salir por la parte superior.

## Sensores utilizados

El juego usa el acelerómetro mediante `sensors_plus`. Lee el eje horizontal del dispositivo e invierte su signo para adaptarlo al sentido de la pantalla. Al inclinar el teléfono hacia un lado, la bola se mueve en esa dirección. También se puede controlar arrastrando el dedo.

## Arquitectura de la solución

La aplicación está desarrollada en Flutter y Dart.

- `lib/game.dart` contiene el motor de juego, la generación de obstáculos, las colisiones y la puntuación.
- `lib/main.dart` conecta las pantallas y los controles con el motor. Usa `shared_preferences` para guardar el récord y `audioplayers` para reproducir la música.
- `lib/neon_art.dart` dibuja la bienvenida y define las paletas que cambian con la profundidad.

## Instalación y ejecución

[Descargar la APK de Gravity Ball para Android](https://github.com/Aribeth14/Flutter-Gravity-Ball_Moviles_ArianaVillota/raw/refs/heads/main/descargas/gravity-ball.apk)

Para ejecutar el proyecto desde el código:

1. Instala Flutter 3.47 o posterior y el SDK de Android.
2. Clona el repositorio y entra en la carpeta del proyecto.

   ```bash
   git clone https://github.com/Aribeth14/Flutter-Gravity-Ball_Moviles_ArianaVillota.git
   cd Flutter-Gravity-Ball_Moviles_ArianaVillota
   flutter pub get
   ```

3. Conecta un teléfono Android con la depuración USB activada y ejecuta `flutter run`.
4. Para generar una APK de depuración, ejecuta `flutter build apk --debug`. El archivo queda en `build/app/outputs/flutter-apk/app-debug.apk`. Para instalarlo en el teléfono conectado, ejecuta `adb install -r build/app/outputs/flutter-apk/app-debug.apk`.

## Capturas de pantalla de la aplicación

| Instalación en Android | Pantalla de bienvenida |
| --- | --- |
| <img src="docs/capturas/instalacion.jpg" alt="Ícono de Gravity Ball instalado en Android" width="220"> | <img src="docs/capturas/bienvenida.jpg" alt="Pantalla de bienvenida con el botón Empezar" width="220"> |

| Nivel Fácil | Nivel Difícil |
| --- | --- |
| <img src="docs/capturas/nivel-facil.jpg" alt="Partida en nivel Fácil con el escudo activo" width="220"> | <img src="docs/capturas/nivel-dificil.jpg" alt="Partida en nivel Difícil con pinchos y el escudo activo" width="220"> |
