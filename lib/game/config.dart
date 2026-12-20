import 'dart:ui';

/// Builds a Color from floating point RGB(A) components in 0..1,
/// matching the Color(r, g, b) calls of the original GDScript.
Color rgb(double r, double g, double b, [double a = 1.0]) => Color.fromARGB(
      (a * 255).round().clamp(0, 255),
      (r * 255).round().clamp(0, 255),
      (g * 255).round().clamp(0, 255),
      (b * 255).round().clamp(0, 255),
    );

/// Settings and texts (originally the top of scripts/main.gd).
class Cfg {
  // ------------------------------------------------------------------ settings
  static const int target = 100; // how many dhikr until Jannah
  static const double spacing = 3.4; // distance between rocks
  static const double jumpTime = 0.40; // seconds per jump
  static const double jumpHeight = 1.4;
  static const double fovDeg = 62.0;

  static const double camHeightNormal = 3.1;
  static const double camBackNormal = 5.4;
  static const double camHeightHeaven = 4.2;
  static const double camBackHeaven = 9.0;
  static const double lavaY = -0.95;

  // ------------------------------------------------------------------ texts
  static const String arDhikr = 'أَسْتَغْفِرُ اللَّهَ';
  static const String trDhikr = 'Astaghfirullah';
  static const String enDhikr = 'I seek forgiveness from Allah.';
  static const String arJannah = 'الْجَنَّة';
  static const String enJannah =
      'You reached 100.\nMay Allah forgive us and grant us Jannah. Ameen.';
  static const String hint = 'Tap anywhere to jump';
  static const String tagline =
      'Tap to jump across the stones.\nEvery landing is one Astaghfirullah.\nReach $target to arrive in Jannah.';

  // ------------------------------------------------------------------ materials
  static final Color rockTop = rgb(0.52, 0.50, 0.48);
  static final Color rockMid = rgb(0.31, 0.28, 0.27);
  static final Color rockDark = rgb(0.16, 0.14, 0.14);
  static final Color spike = rgb(0.12, 0.10, 0.10);
  static final Color grass = rgb(0.22, 0.66, 0.26);
  static final Color earth = rgb(0.36, 0.25, 0.16);
  static final Color trunk = rgb(0.35, 0.22, 0.12);
  static final Color leaf = rgb(0.14, 0.55, 0.22);
  static final Color pond = rgb(0.30, 0.85, 0.95);
  static final Color pondEmission = rgb(0.12, 0.36, 0.42);
  static final Color beam = rgb(1.0, 0.95, 0.70);
  static final List<Color> flowerColors = [
    rgb(1.0, 0.55, 0.75),
    rgb(1.0, 0.90, 0.30),
    rgb(1.0, 1.0, 1.0),
    rgb(0.70, 0.60, 1.0),
  ];

  // player
  static final Color playerWhite = rgb(0.96, 0.96, 0.94);
  static final Color playerSkin = rgb(0.82, 0.62, 0.48);

  // ------------------------------------------------------------------ UI colors
  static final Color uiAr = rgb(1.0, 0.97, 0.90);
  static final Color uiTr = rgb(1.0, 0.93, 0.80);
  static final Color uiEn = rgb(0.95, 0.90, 0.85);
  static final Color uiBottom = rgb(1.0, 0.93, 0.80);
  static final Color uiHint = rgb(1.0, 1.0, 1.0, 0.85);
}
