import 'dart:math' as math;

/// Small deterministic random number generator (xorshift32).
/// Used for world decoration so the level always rebuilds identically.
class Rng {
  int _s;

  Rng(int seed) : _s = (seed * 2654435761 + 0x9E3779B9) & 0xFFFFFFFF {
    if (_s == 0) _s = 0x1234567;
  }

  int _nextU32() {
    var x = _s;
    x ^= (x << 13) & 0xFFFFFFFF;
    x ^= x >> 17;
    x ^= (x << 5) & 0xFFFFFFFF;
    _s = x & 0xFFFFFFFF;
    return _s;
  }

  /// Uniform double in [0, 1).
  double next() => _nextU32() / 4294967296.0;

  /// Uniform double in [a, b).
  double range(double a, double b) => a + (b - a) * next();

  /// Uniform int in [0, max).
  int nextInt(int max) => (next() * max).floor() % max;
}

const double tau = math.pi * 2;
