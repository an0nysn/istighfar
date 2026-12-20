// Renders the game at several moments to PNG files so the visuals can be
// inspected without a display (flutter test test/screens_test.dart).
// Output folder: /tmp/opencode/shots (override with SCREENSHOT_DIR env var).

import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:astaghfirullah_path/game/controller.dart';
import 'package:astaghfirullah_path/main.dart';
import 'package:astaghfirullah_path/services/audio.dart';
import 'package:astaghfirullah_path/services/storage.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<ui.FragmentShader?> _loadShader() async {
  try {
    final program = await ui.FragmentProgram.fromAsset('shaders/lava.frag');
    return program.fragmentShader();
  } catch (e) {
    // ignore: avoid_print
    print('Shader load failed: $e');
    return null;
  }
}

Future<void> _loadFonts() async {
  final amiri = FontLoader('Amiri')
    ..addFont(rootBundle.load('assets/fonts/Amiri-Regular.ttf'));
  await amiri.load();
  const candidates = [
    '/usr/share/fonts/liberation-sans-fonts/LiberationSans-Regular.ttf',
    '/usr/share/fonts/dejavu-sans-fonts/DejaVuSans.ttf',
    '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
  ];
  for (final path in candidates) {
    final f = File(path);
    if (f.existsSync()) {
      final bytes = f.readAsBytesSync();
      final loader = FontLoader('Roboto')
        ..addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
      break;
    }
  }
}

void _advance(GameController c, double seconds, {double step = 1 / 60}) {
  var t = 0.0;
  while (t < seconds - 1e-9) {
    final dt = math.min(step, seconds - t);
    c.tick(dt);
    t += dt;
  }
}

Future<void> _capture(
    WidgetTester tester, GlobalKey boundaryKey, String name) async {
  await tester.pump(const Duration(milliseconds: 16));
  final boundary =
      boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
  final dir = Platform.environment['SCREENSHOT_DIR'] ?? '/tmp/opencode/shots';
  Directory(dir).createSync(recursive: true);
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1.0);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('$dir/$name.png');
    file.writeAsBytesSync(data!.buffer.asUint8List());
    // ignore: avoid_print
    print('wrote ${file.path} (${image.width}x${image.height})');
    image.dispose();
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('render key screens', (tester) async {
    await _loadFonts();
    final shader = await _loadShader();
    final useShader = Platform.environment['NO_SHADER'] == null;
    // ignore: avoid_print
    print('shader loaded: ${shader != null}');

    tester.view.physicalSize = const Size(450, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final boundaryKey = GlobalKey();

    // ---- 1. menu
    final c1 = GameController(store: MemoryStore(), audio: NoopAudio(), seed: 3);
    await c1.init();
    await tester.pumpWidget(RepaintBoundary(
      key: boundaryKey,
      child: AstaghfirullahApp(controller: c1, lavaShader: useShader ? shader : null),
    ));
    await _capture(tester, boundaryKey, '01_menu');

    // ---- 2. gameplay (4 jumps, then mid-air on the 5th)
    c1.onContinuePressed();
    for (int i = 0; i < 4; i++) {
      c1.onTapGame();
      _advance(c1, 0.45);
    }
    c1.onTapGame();
    _advance(c1, 0.2);
    await _capture(tester, boundaryKey, '02_gameplay_midjump');

    _advance(c1, 0.3);
    _advance(c1, 0.5);
    await _capture(tester, boundaryKey, '03_gameplay_landed');

    // ---- 3. approaching Jannah (count 97, view of the island)
    final store2 = MemoryStore(const SavedProgress(count: 97));
    final c2 = GameController(
      store: store2,
      audio: NoopAudio(),
      progress: store2.progress,
      seed: 3,
    );
    await c2.init();
    await tester.pumpWidget(RepaintBoundary(
      key: boundaryKey,
      child: AstaghfirullahApp(controller: c2, lavaShader: useShader ? shader : null),
    ));
    c2.onContinuePressed();
    _advance(c2, 0.5);
    await _capture(tester, boundaryKey, '04_approach_island');

    // ---- 4. heaven end panel
    for (int i = 0; i < 3; i++) {
      c2.onTapGame();
      _advance(c2, 0.45);
    }
    // 3s to end panel + a bit of transition
    _advance(c2, 4.3);
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 1600));
    await _capture(tester, boundaryKey, '05_jannah_end');

    // ---- 5. look around the garden
    await tester.tap(find.byKey(const Key('btnLook')));
    await tester.pump(const Duration(milliseconds: 16));
    await _capture(tester, boundaryKey, '06_jannah_island');
  });
}
