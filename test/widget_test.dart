import 'package:astaghfirullah_path/game/config.dart';
import 'package:astaghfirullah_path/game/controller.dart';
import 'package:astaghfirullah_path/main.dart';
import 'package:astaghfirullah_path/services/audio.dart';
import 'package:astaghfirullah_path/services/storage.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pumpFrames(WidgetTester tester, int frames,
    {Duration step = const Duration(milliseconds: 50)}) async {
  for (int i = 0; i < frames; i++) {
    await tester.pump(step);
  }
}

void main() {
  testWidgets('menu -> Start -> tap surface -> counter updates',
      (tester) async {
    tester.view.physicalSize = const Size(450, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final store = MemoryStore();
    final audio = NoopAudio();
    final controller = GameController(store: store, audio: audio, seed: 1);
    await controller.init();

    await tester.pumpWidget(AstaghfirullahApp(controller: controller));
    await tester.pump();

    // Menu overlay + title
    expect(find.text('Start'), findsOneWidget);
    expect(find.text(Cfg.arDhikr), findsWidgets);
    expect(find.text(Cfg.hint), findsNothing);
    expect(find.text('0 / 100'), findsWidgets);

    // Start playing
    await tester.tap(find.byKey(const Key('btnContinue')));
    await tester.pump();
    expect(find.text('Start'), findsNothing);
    expect(find.text(Cfg.hint), findsWidgets);

    // Tap the game area (center of screen, away from HUD buttons)
    await tester.tapAt(const Offset(225, 500));
    await _pumpFrames(tester, 12);
    expect(find.text('1 / 100'), findsWidgets);
    expect(controller.count, 1);
    expect(controller.jumping, isFalse);

    // Second tap
    await tester.tapAt(const Offset(225, 500));
    await _pumpFrames(tester, 12);
    expect(find.text('2 / 100'), findsWidgets);
    expect(store.progress.count, 2);
    expect(audio.jumpRates.length, 2);
    expect(audio.chimeRates.length, 2);
    expect(find.text(Cfg.hint), findsNothing);

    // Sound button
    expect(find.text('Sound: On'), findsOneWidget);
    await tester.tap(find.byKey(const Key('btnSound')));
    await tester.pump();
    expect(find.text('Sound: Off'), findsOneWidget);
    expect(controller.muted, isTrue);

    // Menu button reopens the menu with Continue label
    await tester.tap(find.byKey(const Key('btnMenu')));
    await tester.pump();
    expect(find.text('Continue  (2 / 100)'), findsOneWidget);
    expect(find.text('New journey'), findsOneWidget);

    // Tapping the overlay does not jump
    await tester.tapAt(const Offset(225, 700));
    await _pumpFrames(tester, 10);
    expect(controller.count, 2);
  });

  testWidgets('Space key also jumps', (tester) async {
    tester.view.physicalSize = const Size(450, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = GameController(
      store: MemoryStore(),
      audio: NoopAudio(),
      seed: 1,
    );
    await controller.init();
    await tester.pumpWidget(AstaghfirullahApp(controller: controller));
    await tester.tap(find.byKey(const Key('btnContinue')));
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await _pumpFrames(tester, 12);
    expect(controller.count, 1);
  });

  testWidgets('New journey resets progress and returns to Start',
      (tester) async {
    tester.view.physicalSize = const Size(450, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final store = MemoryStore(const SavedProgress(count: 10));
    final controller = GameController(
      store: store,
      audio: NoopAudio(),
      progress: store.progress,
      seed: 1,
    );
    await controller.init();
    await tester.pumpWidget(AstaghfirullahApp(controller: controller));
    await tester.pump();
    expect(find.text('Continue  (10 / 100)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('btnNew')));
    await tester.pump();
    expect(find.text('Start'), findsOneWidget);
    expect(find.text('New journey'), findsNothing);
    expect(controller.count, 0);
    expect(store.progress.count, 0);
  });

  testWidgets('finished game shows Jannah panel; Look around and Begin again work',
      (tester) async {
    tester.view.physicalSize = const Size(450, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final store = MemoryStore(const SavedProgress(count: 100));
    final controller = GameController(
      store: store,
      audio: NoopAudio(),
      progress: store.progress,
      seed: 1,
    );
    await controller.init();
    await tester.pumpWidget(AstaghfirullahApp(controller: controller));
    await tester.pump();

    expect(find.text('Jannah'), findsWidgets);
    expect(find.byKey(const Key('btnLook')), findsOneWidget);
    expect(find.byKey(const Key('btnAgain')), findsOneWidget);
    expect(find.text('100 / 100'), findsWidgets);

    await tester.tap(find.byKey(const Key('btnLook')));
    await tester.pump();
    expect(find.text('Jannah'), findsNothing);
    expect(find.byKey(const Key('btnLook')), findsNothing);

    await tester.tap(find.byKey(const Key('btnMenu')));
    await tester.pump();
    expect(find.text('Jannah'), findsWidgets);

    await tester.tap(find.byKey(const Key('btnAgain')));
    await tester.pump();
    expect(find.text('Jannah'), findsNothing);
    expect(find.text('Start'), findsOneWidget);
    expect(controller.count, 0);
    expect(controller.inHeaven, isFalse);
  });
}
