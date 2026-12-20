import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'game/controller.dart';
import 'services/audio.dart';
import 'services/storage.dart';
import 'ui/game_screen.dart';

Future<ui.FragmentShader?> _loadLavaShader() async {
  try {
    final program = await ui.FragmentProgram.fromAsset('shaders/lava.frag');
    return program.fragmentShader();
  } catch (_) {
    // If fragment shaders are unavailable the renderer falls back to gradients.
    return null;
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS)) {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  final store = SharedPrefsStore();
  final progress = await store.load();
  final audio = AudioPlayersGameAudio();
  final shader = await _loadLavaShader();

  final controller = GameController(
    store: store,
    audio: audio,
    progress: progress,
  );
  await controller.init();

  runApp(AstaghfirullahApp(controller: controller, lavaShader: shader));
}

class AstaghfirullahApp extends StatelessWidget {
  final GameController controller;
  final ui.FragmentShader? lavaShader;

  const AstaghfirullahApp({
    super.key,
    required this.controller,
    this.lavaShader,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Astaghfirullah Path',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: rgbBlack,
        fontFamily: 'Roboto',
        visualDensity: VisualDensity.standard,
      ),
      home: GameScreen(controller: controller, lavaShader: lavaShader),
    );
  }
}

const Color rgbBlack = Color(0xFF000000);
