import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

/// Audio backend used by the game controller.
abstract class GameAudio {
  Future<void> init({required bool muted});
  void onUserGesture();
  Future<void> playJump(double rate);
  Future<void> playChime(double rate);
  void setMuted(bool muted);
  void setMusicDb(double db);
  void pauseMusic();
  void resumeMusic();
  Future<void> dispose();
}

double dbToGain(double db) => math.pow(10.0, db / 20.0).toDouble();

/// No-op backend (tests, or if audio cannot be initialised).
class NoopAudio implements GameAudio {
  bool muted = false;
  double musicDb = -60.0;
  final List<double> jumpRates = [];
  final List<double> chimeRates = [];
  int pauseCalls = 0;
  int resumeCalls = 0;

  @override
  Future<void> init({required bool muted}) async {
    this.muted = muted;
  }

  @override
  void onUserGesture() {}

  @override
  Future<void> playJump(double rate) async => jumpRates.add(rate);

  @override
  Future<void> playChime(double rate) async => chimeRates.add(rate);

  @override
  void setMuted(bool muted) => this.muted = muted;

  @override
  void setMusicDb(double db) => musicDb = db;

  @override
  void pauseMusic() => pauseCalls++;

  @override
  void resumeMusic() => resumeCalls++;

  @override
  Future<void> dispose() async {}
}

/// Real audio via the audioplayers package (web, Linux, Android, ...).
class AudioPlayersGameAudio implements GameAudio {
  static const _musicDefault = 'audio/calm_hum.ogg';

  final AudioPlayer _music = AudioPlayer(playerId: 'music');
  final AudioPlayer _chime = AudioPlayer(playerId: 'chime');
  final AudioPlayer _jump = AudioPlayer(playerId: 'jump');

  bool _muted = false;
  double _musicDb = -60.0;
  bool _ready = false;
  bool _paused = false;
  String _musicAsset = _musicDefault;

  @override
  Future<void> init({required bool muted}) async {
    _muted = muted;
    try {
      _musicAsset = await _findMusicAsset();
      await _music.setReleaseMode(ReleaseMode.loop);
      await _music.setSource(AssetSource(_musicAsset));
      await _music.setVolume(0.0);
      await _chime.setReleaseMode(ReleaseMode.stop);
      await _chime.setSource(AssetSource('audio/chime.ogg'));
      await _jump.setReleaseMode(ReleaseMode.stop);
      await _jump.setSource(AssetSource('audio/jump.ogg'));
      _ready = true;
      // Do not await play(): browsers may block autoplay until the first user
      // gesture and keep the promise pending. onUserGesture() retries it.
      unawaited(_music.resume().catchError((_) {}));
    } catch (_) {
      _ready = false;
    }
  }

  /// Looks for a user supplied nasheed.ogg / nasheed.mp3 in assets/audio,
  /// otherwise falls back to the built-in calm hum (same as the Godot version).
  static Future<String> _findMusicAsset() async {
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final assets = manifest.listAssets().toSet();
      const candidates = [
        'assets/audio/nasheed.ogg',
        'assets/audio/nasheed.mp3',
        'assets/audio/nasheed.wav',
      ];
      for (final c in candidates) {
        if (assets.contains(c)) {
          return c.substring('assets/'.length);
        }
      }
    } catch (_) {
      // ignore and use default
    }
    return _musicDefault;
  }

  Future<void> _applyMusicVolume() async {
    try {
      final gain = _muted ? 0.0 : dbToGain(_musicDb);
      await _music.setVolume(gain);
    } catch (_) {}
  }

  @override
  void onUserGesture() {
    if (!_ready || _muted || _paused) return;
    _music.resume().catchError((_) {});
  }

  @override
  Future<void> playJump(double rate) async {
    if (!_ready || _muted) return;
    try {
      await _jump.stop();
      await _jump.setVolume(dbToGain(-14.0));
      await _jump.setPlaybackRate(rate);
      await _jump.resume();
    } catch (_) {}
  }

  @override
  Future<void> playChime(double rate) async {
    if (!_ready || _muted) return;
    try {
      await _chime.stop();
      await _chime.setVolume(dbToGain(-6.0));
      await _chime.setPlaybackRate(rate);
      await _chime.resume();
    } catch (_) {}
  }

  @override
  void setMuted(bool muted) {
    _muted = muted;
    _applyMusicVolume();
  }

  @override
  void setMusicDb(double db) {
    _musicDb = db;
    _applyMusicVolume();
  }

  @override
  void pauseMusic() {
    _paused = true;
    if (!_ready) return;
    _music.pause().catchError((_) {});
  }

  @override
  void resumeMusic() {
    _paused = false;
    if (!_ready || _muted) return;
    _music.resume().catchError((_) {});
  }

  @override
  Future<void> dispose() async {
    try {
      await _music.dispose();
      await _chime.dispose();
      await _jump.dispose();
    } catch (_) {}
  }
}
