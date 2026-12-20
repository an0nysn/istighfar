import 'dart:math' as math;
import 'dart:ui';

import 'config.dart';
import 'rng.dart';
import 'vec3.dart';

/// One flat coloured polygon of the low-poly world (local coordinates).
class Face3 {
  final List<Vec3> verts;
  final Color color;
  final Color? emission;
  final double alpha;
  final bool unshaded;
  final bool additive;
  final bool doubleSided;
  final bool ground; // drawn in the ground pre-pass (big horizontal island caps)

  const Face3(
    this.verts,
    this.color, {
    this.emission,
    this.alpha = 1.0,
    this.unshaded = false,
    this.additive = false,
    this.doubleSided = false,
    this.ground = false,
  });
}

/// A sphere rendered as a shaded billboard circle (tree leaves, flowers).
class Blob3 {
  final Vec3 center;
  final double radius;
  final Color color;

  const Blob3(this.center, this.radius, this.color);
}

/// A prefab piece of the level (one rock, or the Jannah island).
class WorldObject {
  final int index;
  final Vec3 origin;
  final List<Face3> opaque;
  final List<Face3> transparent;
  final List<Blob3> blobs;
  final bool isIsland;

  const WorldObject({
    required this.index,
    required this.origin,
    required this.opaque,
    required this.transparent,
    required this.blobs,
    required this.isIsland,
  });
}

/// Deterministic winding path, so saved progress always rebuilds the same level.
Vec3 rockPos(int i) {
  double x = math.sin(i * 0.9) * 1.3 + math.cos(i * 0.37) * 0.6 - 0.6;
  if (i >= Cfg.target) x = 0.0;
  return Vec3(x, 0.0, -i * Cfg.spacing);
}

void _addCylinder(
  List<Face3> out, {
  required Vec3 center,
  required double topRadius,
  required double bottomRadius,
  required double height,
  required int segments,
  required double rotationY,
  required Color color,
  bool capTop = true,
  bool capBottom = false,
  Color? emission,
  bool unshaded = false,
  bool additive = false,
  bool doubleSided = false,
  double alpha = 1.0,
  bool ground = false,
}) {
  final yTop = center.y + height / 2;
  final yBot = center.y - height / 2;
  final tops = <Vec3>[];
  final bots = <Vec3>[];
  for (int k = 0; k < segments; k++) {
    final a = rotationY + k * tau / segments;
    final c = math.cos(a);
    final s = math.sin(a);
    tops.add(Vec3(center.x + c * topRadius, yTop, center.z + s * topRadius));
    bots.add(Vec3(center.x + c * bottomRadius, yBot, center.z + s * bottomRadius));
  }
  for (int k = 0; k < segments; k++) {
    final k1 = (k + 1) % segments;
    out.add(Face3(
      [tops[k], tops[k1], bots[k1], bots[k]],
      color,
      emission: emission,
      alpha: alpha,
      unshaded: unshaded,
      additive: additive,
      doubleSided: doubleSided,
    ));
  }
  if (capTop) {
    final cap = <Vec3>[];
    for (int k = segments - 1; k >= 0; k--) {
      cap.add(tops[k]);
    }
    out.add(Face3(
      cap,
      color,
      emission: emission,
      alpha: alpha,
      unshaded: unshaded,
      doubleSided: doubleSided,
      ground: ground,
    ));
  }
  if (capBottom) {
    out.add(Face3(
      List<Vec3>.from(bots),
      color,
      emission: emission,
      alpha: alpha,
      unshaded: unshaded,
      doubleSided: doubleSided,
      ground: ground,
    ));
  }
}

/// Builds rock number [i] (port of _make_rock).
WorldObject buildRock(int i) {
  final origin = rockPos(i);
  final rng = Rng(1000 + i);
  final faces = <Face3>[];

  final rTop = rng.range(1.15, 1.45);
  final spin = rng.next() * tau;

  // layered stone slabs
  _addCylinder(
    faces,
    center: const Vec3(0, -0.13, 0),
    topRadius: rTop,
    bottomRadius: rTop * 0.97,
    height: 0.26,
    segments: 7,
    rotationY: spin,
    color: Cfg.rockTop,
  );
  _addCylinder(
    faces,
    center: const Vec3(0, -0.41, 0),
    topRadius: rTop * 0.95,
    bottomRadius: rTop * 0.85,
    height: 0.30,
    segments: 7,
    rotationY: spin + 0.3,
    color: Cfg.rockMid,
    capTop: false,
  );
  _addCylinder(
    faces,
    center: const Vec3(0, -1.0, 0),
    topRadius: rTop * 0.8,
    bottomRadius: rTop * 0.35,
    height: 0.9,
    segments: 7,
    rotationY: spin + 0.6,
    color: Cfg.rockDark,
    capTop: false,
    capBottom: true,
  );

  // dark cave spikes along both sides on every other rock
  if (i.isEven) {
    for (final side in const [-1.0, 1.0]) {
      final bottomR = rng.range(1.2, 2.6);
      final h = rng.range(5.0, 13.0);
      final wx = side * rng.range(10.0, 18.0);
      final z = rng.range(-1.5, 1.5);
      _addCylinder(
        faces,
        center: Vec3(wx - origin.x, h * 0.5 - 1.0, z),
        topRadius: 0.05,
        bottomRadius: bottomR,
        height: h,
        segments: 5,
        rotationY: 0.0,
        color: Cfg.spike,
        capTop: false,
      );
    }
  }
  return WorldObject(
    index: i,
    origin: origin,
    opaque: faces,
    transparent: const [],
    blobs: const [],
    isIsland: false,
  );
}

/// Builds the Jannah island (port of _make_island).
WorldObject buildIsland() {
  final origin = rockPos(Cfg.target);
  final rng = Rng(77);
  const centre = Vec3(0, 0, -4.6);
  final opaque = <Face3>[];
  final transparent = <Face3>[];
  final blobs = <Blob3>[];

  // earth body
  _addCylinder(
    opaque,
    center: centre + const Vec3(0, -0.9, 0),
    topRadius: 5.6,
    bottomRadius: 3.6,
    height: 1.6,
    segments: 28,
    rotationY: 0,
    color: Cfg.earth,
    capTop: false,
    capBottom: true,
    ground: true,
  );
  // grass top
  _addCylinder(
    opaque,
    center: centre + const Vec3(0, -0.06, 0),
    topRadius: 5.6,
    bottomRadius: 5.6,
    height: 0.12,
    segments: 28,
    rotationY: 0,
    color: Cfg.grass,
    capBottom: false,
    ground: true,
  );

  // trees
  for (int n = 0; n < 10; n++) {
    final a = rng.next() * tau;
    final rr = rng.range(2.4, 4.8);
    final p = centre + Vec3(math.cos(a) * rr, 0.0, math.sin(a) * rr);
    if (p.length < 2.4) continue;
    _addCylinder(
      opaque,
      center: p + const Vec3(0, 0.75, 0),
      topRadius: 0.12,
      bottomRadius: 0.18,
      height: 1.5,
      segments: 6,
      rotationY: 0,
      color: Cfg.trunk,
      capTop: false,
    );
    final lr = rng.range(0.9, 1.25);
    blobs.add(Blob3(p + const Vec3(0, 1.9, 0), lr, Cfg.leaf));
  }

  // flowers
  for (int n = 0; n < 36; n++) {
    final a2 = rng.next() * tau;
    final r2 = rng.range(0.5, 5.0);
    final fp = centre + Vec3(math.cos(a2) * r2, 0.08, math.sin(a2) * r2);
    if (fp.length < 1.2) continue;
    final c = Cfg.flowerColors[rng.nextInt(Cfg.flowerColors.length)];
    blobs.add(Blob3(fp, 0.09, c));
  }

  // small glowing pond
  _addCylinder(
    opaque,
    center: centre + const Vec3(1.9, 0.02, -1.0),
    topRadius: 1.3,
    bottomRadius: 1.3,
    height: 0.03,
    segments: 20,
    rotationY: 0,
    color: Cfg.pond,
    emission: Cfg.pondEmission,
    capBottom: false,
    ground: true,
  );

  // beam of light at the far end of the garden (unshaded, additive, no fog)
  _addCylinder(
    transparent,
    center: centre + const Vec3(0, 11.0, -1.5),
    topRadius: 0.9,
    bottomRadius: 1.5,
    height: 22.0,
    segments: 16,
    rotationY: 0,
    color: Cfg.beam,
    capTop: false,
    unshaded: true,
    additive: true,
    doubleSided: true,
    alpha: 0.22,
  );

  return WorldObject(
    index: Cfg.target,
    origin: origin,
    opaque: opaque,
    transparent: transparent,
    blobs: blobs,
    isIsland: true,
  );
}
