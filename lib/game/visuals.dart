import 'dart:ui';

import 'config.dart';

/// All environment / lighting values that change during the Jannah transition
/// (the Godot version tweened these properties on Environment, the sun and the
/// omni "glow" light).
class WorldLook {
  final Color bg;
  final Color fog;
  final double fogDensity;
  final Color ambientColor;
  final double ambientEnergy;
  final Color sunColor;
  final double sunEnergy;
  final Color glowColor;
  final double glowRange;
  final double heaven; // shader parameter: 0 lava, 1 water

  const WorldLook({
    required this.bg,
    required this.fog,
    required this.fogDensity,
    required this.ambientColor,
    required this.ambientEnergy,
    required this.sunColor,
    required this.sunEnergy,
    required this.glowColor,
    required this.glowRange,
    required this.heaven,
  });

  static final WorldLook hellLook = WorldLook(
    bg: rgb(0.03, 0.008, 0.006),
    fog: rgb(0.20, 0.04, 0.015),
    fogDensity: 0.028,
    ambientColor: rgb(0.55, 0.25, 0.15),
    ambientEnergy: 0.7,
    sunColor: rgb(1.0, 0.55, 0.35),
    sunEnergy: 0.55,
    glowColor: rgb(1.0, 0.42, 0.1),
    glowRange: 11.0,
    heaven: 0.0,
  );

  static final WorldLook heavenLook = WorldLook(
    bg: rgb(0.55, 0.82, 1.0),
    fog: rgb(0.85, 0.95, 1.0),
    fogDensity: 0.006,
    ambientColor: rgb(0.95, 0.98, 0.95),
    ambientEnergy: 1.0,
    sunColor: rgb(1.0, 0.96, 0.85),
    sunEnergy: 1.2,
    glowColor: rgb(1.0, 0.42, 0.1),
    glowRange: 0.01,
    heaven: 1.0,
  );

  static WorldLook lerp(WorldLook a, WorldLook b, double t) {
    Color c(Color x, Color y) => Color.lerp(x, y, t)!;
    double d(double x, double y) => x + (y - x) * t;
    return WorldLook(
      bg: c(a.bg, b.bg),
      fog: c(a.fog, b.fog),
      fogDensity: d(a.fogDensity, b.fogDensity),
      ambientColor: c(a.ambientColor, b.ambientColor),
      ambientEnergy: d(a.ambientEnergy, b.ambientEnergy),
      sunColor: c(a.sunColor, b.sunColor),
      sunEnergy: d(a.sunEnergy, b.sunEnergy),
      glowColor: c(a.glowColor, b.glowColor),
      glowRange: d(a.glowRange, b.glowRange),
      heaven: d(a.heaven, b.heaven),
    );
  }
}
