import 'package:shared_preferences/shared_preferences.dart';

/// Saved progress (originally user://progress.cfg).
class SavedProgress {
  final int count;
  final bool muted;

  const SavedProgress({this.count = 0, this.muted = false});
}

abstract class ProgressStore {
  Future<SavedProgress> load();
  Future<void> save(int count, bool muted);
}

class SharedPrefsStore implements ProgressStore {
  static const _kCount = 'progress.count';
  static const _kMuted = 'settings.muted';

  @override
  Future<SavedProgress> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final count = (prefs.getInt(_kCount) ?? 0).clamp(0, 100).toInt();
      final muted = prefs.getBool(_kMuted) ?? false;
      return SavedProgress(count: count, muted: muted);
    } catch (_) {
      return const SavedProgress();
    }
  }

  @override
  Future<void> save(int count, bool muted) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_kCount, count);
      await prefs.setBool(_kMuted, muted);
    } catch (_) {
      // Storage is best effort; never break the game because of it.
    }
  }
}

/// In-memory store used by tests.
class MemoryStore implements ProgressStore {
  SavedProgress progress;

  MemoryStore([this.progress = const SavedProgress()]);

  int saveCalls = 0;

  @override
  Future<SavedProgress> load() async => progress;

  @override
  Future<void> save(int count, bool muted) async {
    saveCalls++;
    progress = SavedProgress(count: count, muted: muted);
  }
}
