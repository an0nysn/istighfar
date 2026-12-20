import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'config.dart';
import 'controller.dart';
import 'particles.dart';
import 'vec3.dart';
import 'visuals.dart';
import 'world.dart';

/// CustomPainter driving the software-rendered 3D world.
class WorldPainter extends CustomPainter {
  final GameController controller;
  final ui.FragmentShader? lavaShader;

  WorldPainter({required this.controller, this.lavaShader})
      : super(repaint: controller.world);

  @override
  void paint(Canvas canvas, Size size) {
    WorldRenderer.paint(canvas, size, controller, lavaShader);
  }

  @override
  bool shouldRepaint(covariant WorldPainter oldDelegate) =>
      oldDelegate.lavaShader != lavaShader ||
      oldDelegate.controller != controller;
}

abstract class _Item {
  final double depth;
  _Item(this.depth);
}

class _PolyItem extends _Item {
  final List<Offset> pts;
  final Color color;
  final BlendMode blend;
  final bool stroke;

  _PolyItem({
    required double depth,
    required this.pts,
    required this.color,
    required this.blend,
    required this.stroke,
  }) : super(depth);
}

class _CircleItem extends _Item {
  final Offset center;
  final double rx;
  final double ry;
  final Color? flatColor;
  final Color? light;
  final Color? dark;
  final BlendMode blend;

  _CircleItem({
    required double depth,
    required this.center,
    required this.rx,
    required this.ry,
    this.flatColor,
    this.light,
    this.dark,
    this.blend = BlendMode.srcOver,
  }) : super(depth);
}

class _CapsuleItem extends _Item {
  final Offset a;
  final Offset b;
  final double radius;
  final Color light;
  final Color mid;
  final Color dark;

  _CapsuleItem({
    required double depth,
    required this.a,
    required this.b,
    required this.radius,
    required this.light,
    required this.mid,
    required this.dark,
  }) : super(depth);
}

class _Frame {
  final GameController c;
  final Size size;
  final double W;
  final double H;
  final double focal;
  final Vec3 camPos;
  final Vec3 right;
  final Vec3 up;
  final Vec3 fwd;
  final WorldLook look;
  final Vec3 glowPos;
  final double glowEnergy;
  final double ambR, ambG, ambB;
  final double sunR, sunG, sunB;

  static const Vec3 sunDir = Vec3(-0.22, 0.766, 0.604);

  _Frame._({
    required this.c,
    required this.size,
    required this.W,
    required this.H,
    required this.focal,
    required this.camPos,
    required this.right,
    required this.up,
    required this.fwd,
    required this.look,
    required this.glowPos,
    required this.glowEnergy,
    required this.ambR,
    required this.ambG,
    required this.ambB,
    required this.sunR,
    required this.sunG,
    required this.sunB,
  });

  factory _Frame(GameController c, Size size) {
    final camPos = c.camPos;
    final target = c.cameraTarget;
    final fwd = (target - camPos).normalized;
    final right = fwd.cross(const Vec3(0, 1, 0)).normalized;
    final up = right.cross(fwd).normalized;
    final focal = (size.height / 2) / math.tan(Cfg.fovDeg * math.pi / 360.0);
    final look = c.look;
    final glowPos = Vec3(c.playerPos.x, c.playerPos.y - 0.4, c.playerPos.z + 0.5);
    return _Frame._(
      c: c,
      size: size,
      W: size.width,
      H: size.height,
      focal: focal,
      camPos: camPos,
      right: right,
      up: up,
      fwd: fwd,
      look: look,
      glowPos: glowPos,
      glowEnergy: c.glowEnergy,
      ambR: look.ambientColor.r * look.ambientEnergy,
      ambG: look.ambientColor.g * look.ambientEnergy,
      ambB: look.ambientColor.b * look.ambientEnergy,
      sunR: look.sunColor.r * look.sunEnergy,
      sunG: look.sunColor.g * look.sunEnergy,
      sunB: look.sunColor.b * look.sunEnergy,
    );
  }

  Vec3 toCam(Vec3 world) {
    final d = world - camPos;
    return Vec3(d.dot(right), d.dot(up), d.dot(fwd));
  }

  Offset project(Vec3 cam) =>
      Offset(W / 2 + cam.x / cam.z * focal, H / 2 - cam.y / cam.z * focal);

  double fogAmount(double cz) =>
      1.0 - math.exp(-look.fogDensity * math.max(0.0, cz));

  Color shade(Color base, Vec3 normal, Vec3 worldPos,
      {Color? emission, bool unshaded = false}) {
    double r = base.r;
    double g = base.g;
    double b = base.b;
    if (!unshaded) {
      double lr = ambR, lg = ambG, lb = ambB;
      final ndl = math.max(0.0, normal.dot(sunDir));
      lr += sunR * ndl;
      lg += sunG * ndl;
      lb += sunB * ndl;
      if (look.glowRange > 0.05) {
        final toGlow = glowPos - worldPos;
        final d = toGlow.length;
        if (d < look.glowRange && d > 1e-4) {
          final f = 1.0 - d / look.glowRange;
          final ndg = math.max(0.0, normal.dot(toGlow * (1.0 / d)));
          final att = f * f * glowEnergy * ndg;
          lr += look.glowColor.r * att;
          lg += look.glowColor.g * att;
          lb += look.glowColor.b * att;
        }
      }
      r *= lr;
      g *= lg;
      b *= lb;
    }
    if (emission != null) {
      r += emission.r;
      g += emission.g;
      b += emission.b;
    }
    return Color.fromARGB(
      255,
      (r.clamp(0.0, 1.0) * 255).round(),
      (g.clamp(0.0, 1.0) * 255).round(),
      (b.clamp(0.0, 1.0) * 255).round(),
    );
  }
}

// ------------------------------------------------------------------ helpers

Color _withAlpha(Color c, double a) => Color.fromARGB(
      (a.clamp(0.0, 1.0) * 255).round(),
      (c.r * 255).round(),
      (c.g * 255).round(),
      (c.b * 255).round(),
    );

Color _mix(Color a, Color b, double t) => Color.fromARGB(
      255,
      ((a.r + (b.r - a.r) * t).clamp(0.0, 1.0) * 255).round(),
      ((a.g + (b.g - a.g) * t).clamp(0.0, 1.0) * 255).round(),
      ((a.b + (b.b - a.b) * t).clamp(0.0, 1.0) * 255).round(),
    );

Color _lighten(Color c, double t) => Color.fromARGB(
      255,
      ((c.r + (1.0 - c.r) * t).clamp(0.0, 1.0) * 255).round(),
      ((c.g + (1.0 - c.g) * t).clamp(0.0, 1.0) * 255).round(),
      ((c.b + (1.0 - c.b) * t).clamp(0.0, 1.0) * 255).round(),
    );

Color _darken(Color c, double t) => Color.fromARGB(
      255,
      ((c.r * (1.0 - t)).clamp(0.0, 1.0) * 255).round(),
      ((c.g * (1.0 - t)).clamp(0.0, 1.0) * 255).round(),
      ((c.b * (1.0 - t)).clamp(0.0, 1.0) * 255).round(),
    );

// ------------------------------------------------------------------ renderer

class WorldRenderer {
  static const double _near = 0.15;

  static void paint(Canvas canvas, Size size, GameController c,
      ui.FragmentShader? shader) {
    if (size.width <= 0 || size.height <= 0) return;
    final f = _Frame(c, size);

    _drawBackground(canvas, f, shader);

    final groundItems = <_Item>[];
    final items = <_Item>[];

    // ---- world objects (rocks + island)
    for (final obj in c.rocks.values) {
      for (final face in obj.opaque) {
        final target = (face.ground && obj.isIsland) ? groundItems : items;
        _emitFace(f, target, face, obj.origin);
      }
      for (final face in obj.transparent) {
        _emitFace(f, items, face, obj.origin);
      }
      for (final blob in obj.blobs) {
        _emitBlob(f, items, blob, obj.origin);
      }
    }

    // ---- particles (embers + fireflies)
    final follow = Vec3(c.playerPos.x, 0.0, c.playerPos.z);
    if (c.embersOn) _emitParticles(f, items, emberField, follow);
    if (c.firefliesOn) _emitParticles(f, items, fireflyField, follow);

    // ---- player
    _emitPlayer(f, items);

    groundItems.sort((a, b) => b.depth.compareTo(a.depth));
    items.sort((a, b) => b.depth.compareTo(a.depth));

    for (final it in groundItems) {
      _drawItem(canvas, it);
    }
    for (final it in items) {
      _drawItem(canvas, it);
    }
  }

  // ---------------------------------------------------------------- background
  static void _drawBackground(
      Canvas canvas, _Frame f, ui.FragmentShader? shader) {
    if (shader != null) {
      try {
        var i = 0;
        void f1(double v) => shader.setFloat(i++, v);
        final look = f.look;
        f1(f.W);
        f1(f.H);
        f1(f.c.timePassed);
        f1(look.heaven);
        f1(f.camPos.x);
        f1(f.camPos.y);
        f1(f.camPos.z);
        f1(f.right.x);
        f1(f.right.y);
        f1(f.right.z);
        f1(f.up.x);
        f1(f.up.y);
        f1(f.up.z);
        f1(f.fwd.x);
        f1(f.fwd.y);
        f1(f.fwd.z);
        f1(f.focal);
        f1(look.bg.r);
        f1(look.bg.g);
        f1(look.bg.b);
        f1(look.fog.r);
        f1(look.fog.g);
        f1(look.fog.b);
        f1(look.fogDensity);
        f1(Cfg.lavaY);
        canvas.drawRect(Offset.zero & f.size, Paint()..shader = shader);
        return;
      } catch (_) {
        // fall through to the gradient fallback
      }
    }
    _drawFallbackBackground(canvas, f);
  }

  static void _drawFallbackBackground(Canvas canvas, _Frame f) {
    final look = f.look;
    final rect = Offset.zero & f.size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, f.H),
          [look.bg, _mix(look.bg, look.fog, 0.55)],
          [0.0, 1.0],
        ),
    );
    final horizDir = Vec3(f.fwd.x, 0, f.fwd.z).normalized;
    final hz = math.max(1e-4, horizDir.dot(f.fwd));
    final yH = (f.H / 2 - f.focal * (horizDir.dot(f.up) / hz))
        .clamp(0.0, f.H)
        .toDouble();
    final lavaColor = _mix(rgb(0.55, 0.18, 0.06), rgb(0.25, 0.62, 0.72), look.heaven);
    canvas.drawRect(
      Rect.fromLTRB(0, yH, f.W, f.H),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, yH),
          Offset(0, f.H),
          [look.fog, _mix(look.fog, lavaColor, 0.7)],
          [0.0, 1.0],
        ),
    );
  }

  // ---------------------------------------------------------------- meshes
  static void _emitFace(
      _Frame f, List<_Item> items, Face3 face, Vec3 origin) {
    final n = face.verts.length;
    if (n < 3) return;

    // world-space vertices
    final world = List<Vec3>.generate(n, (i) => origin + face.verts[i]);
    final camPts = List<Vec3>.generate(n, (i) => f.toCam(world[i]));

    var anyFront = false;
    for (final p in camPts) {
      if (p.z >= _near) {
        anyFront = true;
        break;
      }
    }
    if (!anyFront) return;

    // clip against near plane
    final clipped = <Vec3>[];
    for (int i = 0; i < n; i++) {
      final a = camPts[i];
      final b = camPts[(i + 1) % n];
      final ain = a.z >= _near;
      final bin = b.z >= _near;
      if (ain) clipped.add(a);
      if (ain != bin) {
        final t = (_near - a.z) / (b.z - a.z);
        clipped.add(Vec3(
            a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, _near));
      }
    }
    if (clipped.length < 3) return;

    final pts = List<Offset>.generate(clipped.length, (i) => f.project(clipped[i]));
    var depth = 0.0;
    for (final p in clipped) {
      depth += p.z;
    }
    depth /= clipped.length;

    // normal + centroid in world space
    final normal = (world[1] - world[0]).cross(world[2] - world[0]).normalized;
    var cx = 0.0, cy = 0.0, cz = 0.0;
    for (final w in world) {
      cx += w.x;
      cy += w.y;
      cz += w.z;
    }
    final centroid = Vec3(cx / n, cy / n, cz / n);

    var nrm = normal;
    if (!face.doubleSided && nrm.dot(f.camPos - centroid) < 0) {
      nrm = -nrm; // two-sided lighting keeps everything visible & lit
    }

    Color col;
    if (face.unshaded) {
      col = face.color;
    } else {
      col = f.shade(face.color, nrm, centroid, emission: face.emission);
      final fog = face.additive ? 0.0 : f.fogAmount(depth);
      if (fog > 0.0) col = _mix(col, f.look.fog, fog);
    }

    items.add(_PolyItem(
      depth: depth,
      pts: pts,
      color: _withAlpha(col, face.alpha),
      blend: face.additive ? BlendMode.plus : BlendMode.srcOver,
      stroke: !face.additive && face.alpha >= 0.999,
    ));
  }

  static void _emitBlob(
      _Frame f, List<_Item> items, Blob3 blob, Vec3 origin) {
    final wc = origin + blob.center;
    final cc = f.toCam(wc);
    if (cc.z < 0.25) return;
    final center = f.project(cc);
    final rpx = blob.radius * f.focal / cc.z;
    if (rpx < 0.2) return;

    final toCam = (f.camPos - wc).normalized;
    final normal = (toCam * 0.5 + const Vec3(0, 0.6, 0)).normalized;
    final shaded = f.shade(blob.color, normal, wc);
    final fog = f.fogAmount(cc.z);

    final light = _mix(_lighten(shaded, 0.22), f.look.fog, fog);
    final dark = _mix(_darken(shaded, 0.4), f.look.fog, fog);
    items.add(_CircleItem(
      depth: cc.z,
      center: center,
      rx: rpx,
      ry: rpx,
      light: light,
      dark: dark,
    ));
  }

  static void _emitParticles(
      _Frame f, List<_Item> items, ParticleField field, Vec3 follow) {
    final time = f.c.timePassed;
    for (final p in field.particles) {
      final alpha = ParticleField.fadeAlpha(
          ((time + p.phase * p.life) % p.life) / p.life);
      if (alpha <= 0.01) continue;
      final wc = follow + field.positionAt(p, time);
      final cc = f.toCam(wc);
      if (cc.z < 0.3 || cc.z > 75.0) continue;
      final center = f.project(cc);
      final rpx = math.max(0.6, field.size * 0.5 * p.scale * f.focal / cc.z);
      final fog = f.fogAmount(cc.z);
      final col = _mix(field.color, f.look.fog, fog * 0.85);
      items.add(_CircleItem(
        depth: cc.z,
        center: center,
        rx: rpx,
        ry: rpx,
        flatColor: _withAlpha(col, alpha),
        blend: BlendMode.plus,
      ));
    }
  }

  // ---------------------------------------------------------------- player
  static void _emitPlayer(_Frame f, List<_Item> items) {
    final c = f.c;
    final base = c.playerPos;
    final bob = c.bobOffset;
    final s = c.visualScale;

    Vec3 w(double lx, double ly, double lz) =>
        Vec3(base.x + lx * s.x, base.y + bob + ly * s.y, base.z + lz * s.x);

    // ---- body: white capsule (radius 0.3, total height 1.1)
    final camA = f.toCam(w(0, 0.3, 0));
    final camB = f.toCam(w(0, 0.8, 0));
    final camC = f.toCam(w(0, 0.55, 0));
    if (camA.z > 0.2 && camB.z > 0.2) {
      final pA = f.project(camA);
      final pB = f.project(camB);
      final rpx = 0.3 * s.x * f.focal / camC.z;
      final wc = w(0, 0.55, 0);
      final toCam = (f.camPos - wc).normalized;
      final normal = (toCam * 0.7 + const Vec3(0, 0.45, 0)).normalized;
      final shaded = f.shade(Cfg.playerWhite, normal, wc);
      final fog = f.fogAmount(camC.z);
      items.add(_CapsuleItem(
        depth: camC.z,
        a: pA,
        b: pB,
        radius: rpx,
        light: _mix(_lighten(shaded, 0.22), f.look.fog, fog),
        mid: _mix(shaded, f.look.fog, fog),
        dark: _mix(_darken(shaded, 0.32), f.look.fog, fog),
      ));
    }

    // ---- head: skin sphere (radius 0.21 at y = 1.27)
    _emitPlayerBall(f, items, w(0, 1.27, 0), 0.21 * s.x, 0.21 * s.y, Cfg.playerSkin, 0.26, 0.36);

    // ---- cap: squashed white sphere (radius 0.23, y scale 0.6, at y = 1.38)
    _emitPlayerBall(f, items, w(0, 1.38, 0), 0.23 * s.x, 0.23 * 0.6 * s.y,
        Cfg.playerWhite, 0.30, 0.30);
  }

  static void _emitPlayerBall(_Frame f, List<_Item> items, Vec3 wc,
      double rxWorld, double ryWorld, Color base, double lightT, double darkT) {
    final cc = f.toCam(wc);
    if (cc.z < 0.2) return;
    final center = f.project(cc);
    final rx = rxWorld * f.focal / cc.z;
    final ry = ryWorld * f.focal / cc.z;
    final toCam = (f.camPos - wc).normalized;
    final normal = (toCam * 0.7 + const Vec3(0, 0.45, 0)).normalized;
    final shaded = f.shade(base, normal, wc);
    final fog = f.fogAmount(cc.z);
    items.add(_CircleItem(
      depth: cc.z,
      center: center,
      rx: rx,
      ry: ry,
      light: _mix(_lighten(shaded, lightT), f.look.fog, fog),
      dark: _mix(_darken(shaded, darkT), f.look.fog, fog),
    ));
  }

  // ---------------------------------------------------------------- drawing
  static void _drawItem(Canvas canvas, _Item item) {
    if (item is _PolyItem) {
      final pts = item.pts;
      final path = Path()..moveTo(pts[0].dx, pts[0].dy);
      for (int i = 1; i < pts.length; i++) {
        path.lineTo(pts[i].dx, pts[i].dy);
      }
      path.close();
      final fill = Paint()
        ..color = item.color
        ..style = PaintingStyle.fill
        ..isAntiAlias = true;
      if (item.blend != BlendMode.srcOver) fill.blendMode = item.blend;
      canvas.drawPath(path, fill);
      if (item.stroke) {
        final stroke = Paint()
          ..color = item.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0
          ..isAntiAlias = true;
        canvas.drawPath(path, stroke);
      }
    } else if (item is _CircleItem) {
      final paint = Paint()..isAntiAlias = true;
      if (item.blend != BlendMode.srcOver) paint.blendMode = item.blend;
      if (item.flatColor != null) {
        paint.color = item.flatColor!;
        canvas.drawCircle(item.center, item.rx, paint);
      } else {
        final light = item.light!;
        final dark = item.dark!;
        final r = math.max(item.rx, 0.5);
        paint.shader = ui.Gradient.radial(
          item.center + Offset(-0.28 * item.rx, -0.32 * item.ry),
          r * 1.7,
          [light, item.light == item.dark ? light : _mix(light, dark, 0.45), dark],
          [0.0, 0.55, 1.0],
        );
        canvas.drawOval(
          Rect.fromCenter(
              center: item.center, width: item.rx * 2, height: item.ry * 2),
          paint,
        );
      }
    } else if (item is _CapsuleItem) {
      final d = item.b - item.a;
      final len = d.distance;
      final angle = math.atan2(d.dy, d.dx);
      canvas.save();
      canvas.translate((item.a.dx + item.b.dx) / 2,
          (item.a.dy + item.b.dy) / 2);
      canvas.rotate(angle - math.pi / 2);
      final r = math.max(item.radius, 0.5);
      final rect = Rect.fromCenter(
          center: Offset.zero, width: 2 * r, height: len + 2 * r);
      final rrect = RRect.fromRectAndRadius(rect, Radius.circular(r));
      final paint = Paint()
        ..isAntiAlias = true
        ..shader = ui.Gradient.linear(
          Offset(-r, 0),
          Offset(r, 0),
          [item.light, item.mid, item.dark],
          [0.0, 0.45, 1.0],
        );
      canvas.drawRRect(rrect, paint);
      canvas.restore();
    }
  }
}
