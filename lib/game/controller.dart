import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../services/audio.dart';
import '../services/storage.dart';
import 'config.dart';
import 'vec3.dart';
import 'visuals.dart';
import 'world.dart';

/// ChangeNotifier whose notifications can be triggered from outside.
class SimpleNotifier extends ChangeNotifier {
  void ping() => notifyListeners();
}

double easeOutBackCurve(double t) {
  const c1 = 1.70158;
  const c3 = c1 + 1.0;
  final u = t - 1.0;
  return 1.0 + c3 * u * u * u + c1 * u * u;
}

class _ScaleSeg {
  final Vec3 to;
  final double duration;
  final bool easeOutBack;

  _ScaleSeg(this.to, this.duration, this.easeOutBack);
}

/// Small tween chain for the player's squash & stretch scale.
class TripleTween {
  Vec3 value = Vec3.one;
  Vec3 _from = Vec3.one;
  Vec3 _to = Vec3.one;
  double _t = 0;
  double _dur = 0;
  bool _back = false;
  final List<_ScaleSeg> _queue = [];

  bool get isAnimating => _queue.isNotEmpty || _t < _dur;

  void jumpTo(Vec3 v) {
    value = v;
    _from = v;
    _to = v;
    _t = 0;
    _dur = 0;
    _queue.clear();
  }

  void start(Vec3 from, Vec3 to, double duration, {bool easeOutBack = false}) {
    value = from;
    _from = from;
    _to = to;
    _t = 0;
    _dur = duration;
    _back = easeOutBack;
    _queue.clear();
  }

  void then(Vec3 to, double duration, {bool easeOutBack = false}) {
    _queue.add(_ScaleSeg(to, duration, easeOutBack));
  }

  void update(double dt) {
    var rem = dt;
    while (true) {
      final left = _dur - _t;
      if (left > rem) {
        _t += rem;
        break;
      }
      rem -= math.max(0.0, left);
      _t = _dur;
      if (_queue.isEmpty) break;
      final seg = _queue.removeAt(0);
      _from = _to;
      _to = seg.to;
      _dur = seg.duration;
      _t = 0;
      _back = seg.easeOutBack;
    }
    final double u = _dur <= 0 ? 1.0 : (_t / _dur).clamp(0.0, 1.0).toDouble();
    final double e = _back ? easeOutBackCurve(u) : u;
    value = Vec3.lerp(_from, _to, e);
  }
}

/// All game state and rules. Port of scripts/main.gd.
///
/// [world] notifies every frame (renderer repaints);
/// [ui] notifies only when something visible in the HUD changes.
class GameController {
  final ProgressStore store;
  final GameAudio audio;
  final math.Random _random;
  final SavedProgress _initialProgress;

  final SimpleNotifier world = SimpleNotifier();
  final SimpleNotifier ui = SimpleNotifier();

  // ------------------------------------------------------------------ state
  int count = 0;
  bool muted = false;
  bool jumping = false;
  bool queuedTap = false;
  bool playing = false; // false while a menu is open
  bool inHeaven = false;
  double timePassed = 0.0;

  Vec3 playerPos = const Vec3(0, 0, 0);
  Vec3 camPos = const Vec3(0, Cfg.camHeightNormal, Cfg.camBackNormal);
  double _camHeight = Cfg.camHeightNormal;
  double _camBack = Cfg.camBackNormal;

  WorldLook look = WorldLook.hellLook;
  WorldLook _heavenFrom = WorldLook.hellLook;
  double _heavenElapsed = 0.0;
  double _heavenDuration = 0.0;
  bool _heavenAnimating = false;

  bool embersOn = true;
  bool firefliesOn = false;

  // jump tween
  Vec3 _jumpStart = Vec3.zero;
  Vec3 _jumpEnd = Vec3.zero;
  int _jumpTarget = 0;
  double _jumpElapsed = 0.0;

  // squash & stretch
  final TripleTween _scale = TripleTween();

  // UI state (read by the HUD widgets)
  bool menuVisible = false;
  bool endVisible = false;
  bool endInstant = true;
  int endSeq = 0;
  bool hintVisible = false;
  int pulseSeq = 0;
  int pulseCountSeq = 0;
  bool pulseBig = false;
  String continueLabel = 'Start';
  bool showNew = false;

  double _completeTimer = -1.0;
  double _musicFadeElapsed = 0.0;

  // rocks currently instantiated (index -> prefab)
  final Map<int, WorldObject> rocks = {};

  bool _initialized = false;

  GameController({
    required this.store,
    required this.audio,
    SavedProgress progress = const SavedProgress(),
    int? seed,
    math.Random? random,
  })  : _initialProgress = progress,
        _random = random ??
            math.Random(seed ?? DateTime.now().millisecondsSinceEpoch);

  static const int target = Cfg.target;

  Vec3 get visualScale => _scale.value;
  double get bobOffset =>
      jumping ? 0.0 : math.sin(timePassed * 2.2) * 0.025;
  double get glowEnergy =>
      3.2 + math.sin(timePassed * 3.1) * 0.5 + math.sin(timePassed * 7.3) * 0.25;
  Vec3 get cameraTarget =>
      playerPos + Vec3(0.0, 0.7, inHeaven ? -3.0 : -4.0);
  bool get heavenAnimating => _heavenAnimating;

  // ================================================================== lifecycle
  Future<void> init() async {
    count = _initialProgress.count.clamp(0, Cfg.target).toInt();
    muted = _initialProgress.muted;
    playerPos = rockPos(count);
    _camHeight = Cfg.camHeightNormal;
    _camBack = Cfg.camBackNormal;
    camPos = playerPos + Vec3(0, _camHeight, _camBack);
    _refreshRocks();

    if (count >= Cfg.target) {
      _enterHeaven(instant: true);
      _showEnd(instant: true);
    } else {
      _showMenu();
    }

    // Audio setup may be slow (or wait for a user gesture on the web), so it
    // must never block the first frame.
    unawaited(audio.init(muted: muted));
    _musicFadeElapsed = 0.0;
    _initialized = true;
    ui.ping();
    world.ping();
  }

  /// Advance the simulation by [dt] seconds (called from the frame ticker).
  void tick(double rawDt) {
    if (!_initialized) return;
    if (rawDt <= 0) return;
    final dt = rawDt > 0.1 ? 0.1 : rawDt;
    timePassed += dt;

    // fade the music in from -60 dB to -9 dB over 4 seconds
    if (_musicFadeElapsed < 4.0) {
      _musicFadeElapsed = math.min(4.0, _musicFadeElapsed + dt);
      audio.setMusicDb(-60.0 + 51.0 * (_musicFadeElapsed / 4.0));
    }

    _scale.update(dt);

    if (_heavenAnimating) {
      _heavenElapsed += dt;
      final t = (_heavenElapsed / _heavenDuration).clamp(0.0, 1.0).toDouble();
      look = WorldLook.lerp(_heavenFrom, WorldLook.heavenLook, t);
      if (t >= 1.0) _heavenAnimating = false;
    }

    if (jumping) {
      _jumpElapsed += dt;
      final t = (_jumpElapsed / Cfg.jumpTime).clamp(0.0, 1.0).toDouble();
      final p = Vec3.lerp(_jumpStart, _jumpEnd, t);
      playerPos = Vec3(p.x, p.y + math.sin(t * math.pi) * Cfg.jumpHeight, p.z);
      if (t >= 1.0) _land(_jumpTarget);
    }

    final targetPos = playerPos + Vec3(0, _camHeight, _camBack);
    final k = 1.0 - math.exp(-dt * 4.0);
    camPos = Vec3.lerp(camPos, targetPos, k);

    if (_completeTimer >= 0) {
      _completeTimer -= dt;
      if (_completeTimer <= 0) {
        _completeTimer = -1.0;
        _showEnd(instant: false);
        ui.ping();
      }
    }

    world.ping();
  }

  void onAppPaused() {
    unawaited(store.save(count, muted));
    audio.pauseMusic();
  }

  void onAppResumed() {
    audio.resumeMusic();
  }

  Future<void> dispose() async {
    await audio.dispose();
    world.dispose();
    ui.dispose();
  }

  // ================================================================== gameplay
  /// A tap anywhere on the game area (or Space / Enter).
  void onTapGame() {
    if (!playing || inHeaven) return;
    if (jumping) {
      queuedTap = true; // remember one tap so fast tapping feels smooth
      return;
    }
    _doJump();
  }

  void _doJump() {
    jumping = true;
    hintVisible = false;
    _jumpStart = playerPos;
    _jumpTarget = count + 1;
    _jumpEnd = rockPos(_jumpTarget);
    _jumpElapsed = 0.0;

    audio.playJump(0.9 + _random.nextDouble() * 0.2);

    _scale.jumpTo(Vec3.one);
    _scale.start(Vec3.one, const Vec3(1.12, 0.78, 1.12), 0.05);
    _scale.then(const Vec3(0.92, 1.14, 0.92), Cfg.jumpTime - 0.05);
    ui.ping();
  }

  void _land(int idx) {
    jumping = false;
    count = idx;
    playerPos = rockPos(idx);

    _scale.jumpTo(const Vec3(1.22, 0.74, 1.22));
    _scale.start(const Vec3(1.22, 0.74, 1.22), Vec3.one, 0.2, easeOutBack: true);

    final milestone = count % 10 == 0;
    const notes = [0.75, 0.84, 1.0, 1.12, 1.26, 1.5];
    audio.playChime(milestone ? 0.5 : notes[_random.nextInt(notes.length)]);

    _refreshRocks();
    pulseSeq++;
    pulseCountSeq++;
    pulseBig = milestone;
    unawaited(store.save(count, muted));

    if (count >= Cfg.target) {
      _complete();
    } else if (queuedTap) {
      queuedTap = false;
      _doJump();
    }
    ui.ping();
  }

  void _complete() {
    playing = false;
    queuedTap = false;
    _enterHeaven(instant: false);
    _completeTimer = 3.0;
  }

  void _enterHeaven({required bool instant}) {
    inHeaven = true;
    _camHeight = Cfg.camHeightHeaven;
    _camBack = Cfg.camBackHeaven;
    embersOn = false;
    firefliesOn = true;

    if (instant) {
      look = WorldLook.heavenLook;
      _heavenAnimating = false;
    } else {
      _heavenFrom = look;
      _heavenElapsed = 0.0;
      _heavenDuration = 3.5;
      _heavenAnimating = true;
    }
    ui.ping();
  }

  void _refreshRocks() {
    final from = math.max(0, count - 4);
    final to = math.min(Cfg.target, count + 12);
    for (int i = from; i <= to; i++) {
      if (!rocks.containsKey(i)) {
        rocks[i] = i == Cfg.target ? buildIsland() : buildRock(i);
      }
    }
    rocks.removeWhere((k, _) => k < from || k > to);
  }

  // ================================================================== UI actions
  void _showMenu() {
    playing = false;
    menuVisible = true;
    endVisible = false;
    continueLabel =
        count == 0 ? 'Start' : 'Continue  ($count / ${Cfg.target})';
    showNew = count > 0;
    ui.ping();
  }

  void _showEnd({required bool instant}) {
    menuVisible = false;
    endVisible = true;
    endInstant = instant;
    endSeq++;
    ui.ping();
  }

  void onContinuePressed() {
    menuVisible = false;
    playing = true;
    hintVisible = count == 0;
    audio.onUserGesture();
    ui.ping();
  }

  void onNewPressed() {
    count = 0;
    _resetJourney();
    unawaited(store.save(count, muted));
    _showMenu();
    ui.ping();
  }

  void _resetJourney() {
    jumping = false;
    queuedTap = false;
    playing = false;
    inHeaven = false;
    _completeTimer = -1.0;
    _heavenAnimating = false;
    look = WorldLook.hellLook;
    _camHeight = Cfg.camHeightNormal;
    _camBack = Cfg.camBackNormal;
    playerPos = rockPos(0);
    camPos = playerPos + Vec3(0, _camHeight, _camBack);
    _scale.jumpTo(Vec3.one);
    embersOn = true;
    firefliesOn = false;
    endVisible = false;
    hintVisible = false;
    pulseBig = false;
    rocks.clear();
    _refreshRocks();
  }

  void onLookAroundPressed() {
    endVisible = false;
    ui.ping();
  }

  void onMenuPressed() {
    if (inHeaven) {
      _showEnd(instant: true);
    } else {
      _showMenu();
    }
  }

  void onSoundPressed() {
    muted = !muted;
    audio.setMuted(muted);
    unawaited(store.save(count, muted));
    ui.ping();
  }

  // ================================================================== test helpers
  /// Mimics the Godot `--autotest`: taps until Jannah is reached.
  void debugAutotest() {
    menuVisible = false;
    playing = true;
    ui.ping();
  }
}
