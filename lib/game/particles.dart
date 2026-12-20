import 'dart:math' as math;
import 'dart:ui';

import 'config.dart';
import 'rng.dart';
import 'vec3.dart';

/// One analytically simulated particle (port of the two CPUParticles3D nodes).
class ParticleDef {
  final Vec3 start; // local offset from the emitter origin
  final Vec3 velocity;
  final double scale;
  final double phase; // 0..1 offset in its lifetime
  final double life;

  const ParticleDef({
    required this.start,
    required this.velocity,
    required this.scale,
    required this.phase,
    required this.life,
  });
}

class ParticleField {
  final List<ParticleDef> particles;
  final Vec3 originOffset; // relative to "follow" (player x, 0, player z)
  final Vec3 gravity;
  final double size; // world size of the billboard quad
  final Color color;

  const ParticleField({
    required this.particles,
    required this.originOffset,
    required this.gravity,
    required this.size,
    required this.color,
  });

  /// Gradient ramp from _fade_gradient():
  /// offsets [0, .2, .8, 1] -> alphas [0, 1, .8, 0].
  static double fadeAlpha(double t) {
    if (t <= 0.0 || t >= 1.0) return 0.0;
    if (t < 0.2) return t / 0.2;
    if (t < 0.8) return 1.0 - 0.2 * ((t - 0.2) / 0.6);
    return 0.8 * (1.0 - (t - 0.8) / 0.2);
  }

  Vec3 positionAt(ParticleDef p, double time) {
    final age = (time + p.phase * p.life) % p.life;
    return originOffset +
        p.start +
        p.velocity * age +
        gravity * (0.5 * age * age);
  }

  double alphaAt(ParticleDef p, double time) {
    final age = (time + p.phase * p.life) % p.life;
    return fadeAlpha(age / p.life);
  }
}

Vec3 _uniformDirection(Rng rng) {
  final z = rng.range(-1.0, 1.0);
  final phi = rng.next() * tau;
  final s = math.sqrt(math.max(0.0, 1.0 - z * z));
  return Vec3(s * math.cos(phi), z, s * math.sin(phi));
}

/// Floating embers above the lava (70 particles).
final ParticleField emberField = _buildEmbers();

/// Golden fireflies that appear in Jannah (40 particles).
final ParticleField fireflyField = _buildFireflies();

ParticleField _buildEmbers() {
  final rng = Rng(0xA57A6);
  const spread = 25.0 * math.pi / 180.0;
  final list = <ParticleDef>[];
  for (int i = 0; i < 70; i++) {
    final start = Vec3(rng.range(-10, 10), rng.range(-0.1, 0.1), rng.range(-14, 14));
    final el = rng.next() * spread;
    final az = rng.next() * tau;
    final dir = Vec3(
      math.sin(el) * math.cos(az),
      math.cos(el),
      math.sin(el) * math.sin(az),
    );
    final speed = rng.range(0.8, 2.4);
    final scaleAmt = rng.range(0.5, 1.2);
    final phase = rng.next();
    list.add(ParticleDef(
      start: start,
      velocity: dir * speed,
      scale: scaleAmt,
      phase: phase,
      life: 4.0,
    ));
  }
  return ParticleField(
    particles: list,
    originOffset: const Vec3(0, -0.8, -4.0),
    gravity: const Vec3(0, 0.2, 0),
    size: 0.09,
    color: rgb(1.0, 0.55, 0.12),
  );
}

ParticleField _buildFireflies() {
  final rng = Rng(0xF1EF11E5);
  final list = <ParticleDef>[];
  for (int i = 0; i < 40; i++) {
    // emission sphere, radius 7
    final r = 7.0 * math.pow(rng.next(), 1.0 / 3.0).toDouble();
    final start = _uniformDirection(rng) * r;
    final dir = _uniformDirection(rng);
    final speed = rng.range(0.1, 0.5);
    final phase = rng.next();
    list.add(ParticleDef(
      start: start,
      velocity: dir * speed,
      scale: 1.0,
      phase: phase,
      life: 6.0,
    ));
  }
  return ParticleField(
    particles: list,
    originOffset: const Vec3(0, 2.0, -4.0),
    gravity: Vec3.zero,
    size: 0.12,
    color: rgb(1.0, 0.92, 0.5),
  );
}
