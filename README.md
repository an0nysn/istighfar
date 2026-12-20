# Astaghfirullah Path

A Flutter port of the Godot 4 game *Astaghfirullah Path*. Tap / click / press
Space or Enter to jump across stones over lava. Every landing is one
Astaghfirullah; reach 100 to arrive in Jannah.

The original Godot project is kept intact in [`godot_original/`](godot_original/)
for reference.

## Features

- Tap (or Space / Enter) jumping with queued taps and an animated jump arc
- Procedural rock path, lava shader background, embers, fog and lighting
- Heaven transition after 100 landings: garden island, light beam, pond,
  trees, fireflies, camera pull-back and end panel
- Arabic / transliteration / English texts with the Amiri font for Arabic
- Progress and sound preference saved locally (`shared_preferences`)
- Sound: looping calm hum music with fade-in, landing chime (lower pitch every
  10th milestone), jump whoosh, mute toggle (`audioplayers`)
- Menu, Sound toggle, Look around / Begin again buttons
- Custom software 3D renderer (`CustomPainter`) so no 3D engine dependency is
  needed; the lava/sky background uses a Flutter fragment shader
  (`shaders/lava.frag`) with a gradient fallback if shaders are unavailable

## Play in the browser (free hosting)

The game is a static web app. A GitHub Actions workflow
(`.github/workflows/deploy.yml`) builds it and publishes it to GitHub Pages on
every push to `main`:

1. Create a **public** GitHub repository, for example `astaghfirullah-path`.
2. Push this project to it.
3. In the repository: **Settings → Pages → Build and deployment → Source:
   GitHub Actions**.
4. Push to `main` (or run the workflow manually from the Actions tab).

The game will be available at:

```text
https://<your-github-username>.github.io/<repository-name>/
```

The workflow builds with the correct `--base-href` for a project page, so the
shader, fonts, audio and icons load correctly. Progress is saved in each
visitor's browser (`localStorage`), so every player has their own journey.

## Running locally

Flutter 3.50.3 (Dart 3.14) is installed at `~/development/flutter`.

```sh
# Web (works in Firefox; a server is started on http://localhost:8080)
flutter run -d web-server --web-port 8080 --web-hostname localhost

# Release web build (output in build/web)
flutter build web

# Android (needs the Android SDK installed)
flutter build apk

# Linux desktop (needs clang, cmake, ninja-build, pkgconf-pkg-config, gtk3-devel)
flutter run -d linux
```

### In VSCodium

Open this folder in VSCodium. The Dart and Flutter extensions are already
installed. Press `F5` and choose **Flutter: web (Firefox)**, then open
<http://localhost:8080> in Firefox (or run the `dart` command above in the
integrated terminal).

The Linux desktop build additionally requires the C++ toolchain, which can be
installed with:

```sh
sudo dnf install clang cmake ninja-build pkgconf-pkg-config gtk3-devel
```

## Tests

```sh
flutter test                       # logic + widget tests
flutter test test/screens_test.dart # renders key screens to /tmp/opencode/shots
```

`test/screens_test.dart` writes PNG screenshots (override the folder with
`SCREENSHOT_DIR=/path`) so the visuals can be checked without a display.

## Audio

Music looks for `assets/audio/nasheed.ogg` (also `.mp3` or `.wav`) and loops it.
If the file is missing the game still runs silently for music; jump and chime
sounds use `assets/audio/jump.ogg` and `assets/audio/chime.ogg`.

## Project layout

```
lib/
  main.dart              app entry, shader loading, portrait/immersive setup
  game/
    config.dart          constants, texts, colours
    controller.dart      game state & rules (port of main.gd)
    world.dart           rock / island geometry
    renderer.dart        software 3D renderer + background shader
    particles.dart       embers & fireflies
    visuals.dart         hell / heaven look interpolation
    vec3.dart, rng.dart  math helpers
  services/
    audio.dart           audioplayers backend, NoopAudio for tests
    storage.dart         shared_preferences store, MemoryStore for tests
  ui/
    game_screen.dart     ticker, keyboard, HUD and overlays
    widgets.dart         outlined text, pulse text, buttons
shaders/lava.frag        lava, sky and heaven water shader
assets/audio/, assets/fonts/
godot_original/          untouched original Godot project
```
