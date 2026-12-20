import 'dart:math' as math;

import 'package:astaghfirullah_path/game/config.dart';
import 'package:astaghfirullah_path/game/controller.dart';
import 'package:astaghfirullah_path/game/particles.dart';
import 'package:astaghfirullah_path/game/vec3.dart';
import 'package:astaghfirullah_path/game/visuals.dart';
import 'package:astaghfirullah_path/game/world.dart';
import 'package:astaghfirullah_path/services/audio.dart';
import 'package:astaghfirullah_path/services/storage.dart';
import 'package:flutter_test/flutter_test.dart';

class TestRig {
  final MemoryStore store;
  final NoopAudio audio;
  final GameController controller;

  TestRig(this.store, this.audio, this.controller);

  void advance(double seconds, {double step = 1 / 60}) {
    var t = 0.0;
    while (t < seconds - 1e-9) {
      final dt = math.min(step, seconds - t);
      controller.tick(dt);
      t += dt;
    }
  }
}

Future<TestRig> makeRig({
  SavedProgress progress = const SavedProgress(),
  int seed = 7,
}) async {
  final store = MemoryStore(progress);
  final audio = NoopAudio();
  final c = GameController(
    store: store,
    audio: audio,
    progress: progress,
    seed: seed,
  );
  await c.init();
  return TestRig(store, audio, c);
}

void main() {
  group('startup & menus', () {
    test('fresh start shows the menu with Start', () async {
      final rig = await makeRig();
      final c = rig.controller;
      expect(c.count, 0);
      expect(c.menuVisible, isTrue);
      expect(c.endVisible, isFalse);
      expect(c.playing, isFalse);
      expect(c.continueLabel, 'Start');
      expect(c.showNew, isFalse);
      expect(c.hintVisible, isFalse);
      expect(c.playerPos.x, rockPos(0).x);
      expect(c.playerPos.z, 0);
      expect(c.look.heaven, 0);
    });

    test('saved progress shows Continue and New journey', () async {
      final rig = await makeRig(progress: const SavedProgress(count: 42));
      final c = rig.controller;
      expect(c.count, 42);
      expect(c.menuVisible, isTrue);
      expect(c.continueLabel, 'Continue  (42 / 100)');
      expect(c.showNew, isTrue);
      expect(c.playerPos.z, rockPos(42).z);
    });

    test('saved muted flag is restored and applied to audio', () async {
      final rig = await makeRig(progress: const SavedProgress(count: 3, muted: true));
      expect(rig.controller.muted, isTrue);
      expect(rig.audio.muted, isTrue);
    });

    test('count is clamped to target', () async {
      final rig = await makeRig(progress: const SavedProgress(count: 250));
      expect(rig.controller.count, 100);
      expect(rig.controller.inHeaven, isTrue);
    });

    test('saved 100 starts in Jannah with end panel visible instantly', () async {
      final rig = await makeRig(progress: const SavedProgress(count: 100));
      final c = rig.controller;
      expect(c.inHeaven, isTrue);
      expect(c.endVisible, isTrue);
      expect(c.endInstant, isTrue);
      expect(c.menuVisible, isFalse);
      expect(c.playing, isFalse);
      expect(c.look.heaven, 1.0);
      expect(c.firefliesOn, isTrue);
      expect(c.embersOn, isFalse);
      c.onTapGame();
      expect(c.jumping, isFalse);
      rig.advance(0.5);
      expect(c.count, 100);
    });

    test('taps are ignored while the menu is open', () async {
      final rig = await makeRig();
      rig.controller.onTapGame();
      expect(rig.controller.jumping, isFalse);
    });
  });

  group('jumping', () {
    test('tap jumps in an arc, lands on the next rock and counts', () async {
      final rig = await makeRig();
      final c = rig.controller;
      c.onContinuePressed();
      expect(c.menuVisible, isFalse);
      expect(c.playing, isTrue);
      expect(c.hintVisible, isTrue);

      c.onTapGame();
      expect(c.jumping, isTrue);
      expect(c.hintVisible, isFalse);
      expect(c.jumpCount(), 1);
      rig.advance(0.2);
      expect(c.jumping, isTrue);
      expect(c.playerPos.y, greaterThan(1.0)); // mid air arc

      rig.advance(0.25);
      expect(c.jumping, isFalse);
      expect(c.count, 1);
      expect(c.playerPos.x, rockPos(1).x);
      expect(c.playerPos.z, rockPos(1).z);
      expect(c.playerPos.y, closeTo(0, 1e-9));
      expect(rig.audio.jumpRates.length, 1);
      expect(rig.audio.chimeRates.length, 1);
      expect(rig.store.progress.count, 1);
      expect(c.pulseSeq, 1);
      expect(c.pulseCountSeq, 1);
      expect(c.pulseBig, isFalse);
    });

    test('one queued tap is remembered during a jump', () async {
      final rig = await makeRig();
      final c = rig.controller;
      c.onContinuePressed();
      c.onTapGame();
      rig.advance(0.1);
      c.onTapGame(); // queued
      c.onTapGame(); // still only one queued
      rig.advance(0.35); // first landing at ~0.4s, second jump starts
      expect(c.count, 1);
      expect(c.jumping, isTrue);
      rig.advance(0.45);
      expect(c.count, 2);
      expect(c.jumping, isFalse);
      rig.advance(0.5);
      expect(c.count, 2); // no third jump queued
    });

    test('every 10th landing is a milestone (low chime + big pulse)', () async {
      final rig = await makeRig(progress: const SavedProgress(count: 9));
      final c = rig.controller;
      c.onContinuePressed();
      c.onTapGame();
      rig.advance(0.45);
      expect(c.count, 10);
      expect(c.pulseBig, isTrue);
      expect(rig.audio.chimeRates.last, 0.5);
    });

    test('jump heights follow sin arc', () async {
      final rig = await makeRig();
      final c = rig.controller;
      c.onContinuePressed();
      c.onTapGame();
      rig.advance(Cfg.jumpTime / 2);
      expect(c.playerPos.y, closeTo(Cfg.jumpHeight, 0.03));
    });
  });

  group('reaching Jannah', () {
    test('autotest: 100 jumps reach the garden and show the end panel', () async {
      final rig = await makeRig();
      final c = rig.controller;
      c.onContinuePressed();
      var guard = 0;
      while (c.count < 100 && guard++ < 5000) {
        c.onTapGame();
        rig.advance(0.05);
      }
      expect(c.count, 100);
      expect(c.inHeaven, isTrue);
      expect(c.playing, isFalse);
      expect(c.endVisible, isFalse); // waits 3 seconds
      expect(c.embersOn, isFalse);
      expect(c.firefliesOn, isTrue);
      expect(c.playerPos.z, rockPos(100).z);
      expect(rig.store.progress.count, 100);
      expect(c.look.heaven, lessThan(0.2));

      rig.advance(1.5);
      expect(c.endVisible, isFalse);
      expect(c.look.heaven, closeTo(1.5 / 3.5, 0.05));

      rig.advance(2.0); // now 3.5s total
      expect(c.endVisible, isTrue);
      expect(c.endInstant, isFalse);
      expect(c.look.heaven, 1.0);
      expect(c.heavenAnimating, isFalse);
    });

    test('Look around hides the end panel; Menu brings it back', () async {
      final rig = await makeRig(progress: const SavedProgress(count: 100));
      final c = rig.controller;
      c.onLookAroundPressed();
      expect(c.endVisible, isFalse);
      c.onMenuPressed();
      expect(c.endVisible, isTrue);
      expect(c.endInstant, isTrue);
      expect(c.menuVisible, isFalse);
    });

    test('Begin again resets the journey and saves 0', () async {
      final rig = await makeRig(progress: const SavedProgress(count: 100));
      final c = rig.controller;
      c.onNewPressed();
      expect(c.count, 0);
      expect(c.inHeaven, isFalse);
      expect(c.endVisible, isFalse);
      expect(c.menuVisible, isTrue);
      expect(c.playing, isFalse);
      expect(c.continueLabel, 'Start');
      expect(c.showNew, isFalse);
      expect(c.look.heaven, 0.0);
      expect(c.embersOn, isTrue);
      expect(c.firefliesOn, isFalse);
      expect(c.camPos.z, rockPos(0).z + Cfg.camBackNormal);
      expect(rig.store.progress.count, 0);
      expect(c.rocks.containsKey(0), isTrue);
      expect(c.rocks.containsKey(100), isFalse);
    });

    test('Menu during play pauses taps until Continue', () async {
      final rig = await makeRig();
      final c = rig.controller;
      c.onContinuePressed();
      c.onTapGame();
      rig.advance(0.45);
      expect(c.count, 1);
      c.onMenuPressed();
      expect(c.menuVisible, isTrue);
      expect(c.playing, isFalse);
      expect(c.continueLabel, 'Continue  (1 / 100)');
      expect(c.showNew, isTrue);
      c.onTapGame();
      rig.advance(0.5);
      expect(c.count, 1); // ignored
      c.onContinuePressed();
      expect(c.hintVisible, isFalse); // only shown when count == 0
      c.onTapGame();
      rig.advance(0.45);
      expect(c.count, 2);
    });
  });

  group('settings & lifecycle', () {
    test('sound button toggles mute, updates audio and saves', () async {
      final rig = await makeRig();
      final c = rig.controller;
      c.onSoundPressed();
      expect(c.muted, isTrue);
      expect(rig.audio.muted, isTrue);
      expect(rig.store.progress.muted, isTrue);
      c.onSoundPressed();
      expect(c.muted, isFalse);
      expect(rig.audio.muted, isFalse);
      expect(rig.store.progress.muted, isFalse);
    });

    test('music fades in from -60 dB to -9 dB over 4 seconds', () async {
      final rig = await makeRig();
      rig.advance(2.0);
      expect(rig.audio.musicDb, closeTo(-60 + 51 * 0.5, 0.6));
      rig.advance(2.5);
      expect(rig.audio.musicDb, closeTo(-9.0, 1e-9));
    });

    test('pausing saves progress and pauses music', () async {
      final rig = await makeRig(progress: const SavedProgress(count: 5));
      rig.controller.onAppPaused();
      expect(rig.store.saveCalls, 1);
      expect(rig.audio.pauseCalls, 1);
      rig.controller.onAppResumed();
      expect(rig.audio.resumeCalls, 1);
    });
  });

  group('world geometry', () {
    test('rock path is deterministic and ends at x = 0', () {
      expect(rockPos(0).x, closeTo(0, 1e-9));
      expect(rockPos(0).z, 0);
      for (int i = 0; i < 100; i++) {
        expect(rockPos(i).z, closeTo(-i * Cfg.spacing, 1e-9));
        expect(rockPos(i).x.abs(), lessThan(2.6));
      }
      expect(rockPos(100).x, 0);
      expect(rockPos(100).z, closeTo(-340, 1e-9));
      expect(rockPos(130).x, 0);
    });

    test('rock meshes have upward top caps and spikes only on even rocks', () {
      final r0 = buildRock(0);
      final r1 = buildRock(1);
      expect(r0.origin.z, rockPos(0).z);
      // top cap is the 8th face (7 side quads + top cap)
      final cap = r0.opaque[7];
      final n = (cap.verts[1] - cap.verts[0])
          .cross(cap.verts[2] - cap.verts[0])
          .normalized;
      expect(n.y, greaterThan(0.99));
      // sides look outward (radial)
      final side = r0.opaque[0];
      final sn = (side.verts[1] - side.verts[0])
          .cross(side.verts[2] - side.verts[0])
          .normalized;
      final centre = Vec3.zero;
      var cx = 0.0, cz = 0.0;
      for (final v in side.verts) {
        cx += v.x;
        cz += v.z;
      }
      final mid = Vec3(cx / side.verts.length, 0, cz / side.verts.length) - centre;
      expect(sn.x * mid.x + sn.z * mid.z, greaterThan(0));
      // even rock: 7+1 + 7 + 7+1 + 2*5 spike faces = 33
      expect(r0.opaque.length, 33);
      // odd rock: no spikes
      expect(r1.opaque.length, 23);
    });

    test('rocks are identical when rebuilt', () {
      final a = buildRock(12);
      final b = buildRock(12);
      expect(a.opaque.length, b.opaque.length);
      expect(a.opaque[7].verts[0].x, b.opaque[7].verts[0].x);
      expect(a.opaque[7].verts[0].z, b.opaque[7].verts[0].z);
    });

    test('island has earth, grass, trees, flowers, pond, beam', () {
      final island = buildIsland();
      expect(island.isIsland, isTrue);
      expect(island.origin.x, 0);
      expect(island.origin.z, closeTo(-340, 1e-9));
      expect(island.opaque.isNotEmpty, isTrue);
      expect(island.transparent.isNotEmpty, isTrue);
      for (final f in island.transparent) {
        expect(f.additive, isTrue);
        expect(f.unshaded, isTrue);
        expect(f.alpha, closeTo(0.22, 1e-9));
      }
      final groundCaps = island.opaque.where((f) => f.ground).toList();
      expect(groundCaps.isNotEmpty, isTrue);
      final pond = island.opaque.where((f) => f.emission != null).toList();
      expect(pond, isNotEmpty);
      expect(island.blobs.length, greaterThan(36));
      expect(island.blobs.where((b) => b.radius > 0.5).length, greaterThanOrEqualTo(8));
    });

    test('WorldLook.lerp interpolates all values', () {
      final mid = WorldLook.lerp(WorldLook.hellLook, WorldLook.heavenLook, 0.5);
      expect(mid.heaven, 0.5);
      expect(mid.fogDensity, closeTo((0.028 + 0.006) / 2, 1e-9));
      expect(mid.glowRange, closeTo((11.0 + 0.01) / 2, 1e-9));
      expect(mid.bg.r, closeTo((0.03 + 0.55) / 2, 0.01));
    });
  });

  group('particles', () {
    test('fade gradient matches the original ramp', () {
      expect(ParticleField.fadeAlpha(0.0), 0.0);
      expect(ParticleField.fadeAlpha(0.1), closeTo(0.5, 1e-9));
      expect(ParticleField.fadeAlpha(0.2), closeTo(1.0, 1e-9));
      expect(ParticleField.fadeAlpha(0.5), closeTo(0.9, 1e-9));
      expect(ParticleField.fadeAlpha(0.9), closeTo(0.4, 1e-9));
      expect(ParticleField.fadeAlpha(1.0), 0.0);
    });

    test('ember and firefly fields have the right counts and stay finite', () {
      expect(emberField.particles.length, 70);
      expect(fireflyField.particles.length, 40);
      for (final p in emberField.particles) {
        final pos = emberField.positionAt(p, 1.234);
        expect(pos.x.isFinite && pos.y.isFinite && pos.z.isFinite, isTrue);
        expect(p.scale, inInclusiveRange(0.5, 1.2));
      }
      for (final p in fireflyField.particles) {
        final pos = fireflyField.positionAt(p, 5.5);
        expect(pos.length, lessThan(16.0));
      }
    });
  });
}

extension on GameController {
  int jumpCount() => jumping ? 1 : 0;
}
