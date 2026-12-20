import 'package:material_ui/material_ui.dart';

import '../game/config.dart';

/// Text with an optional dark outline (Godot's Label outline_size = 10).
class GameText extends StatelessWidget {
  final String text;
  final double size;
  final Color color;
  final String? family;
  final double outlineWidth;
  final TextAlign align;
  final double height;
  final bool softWrap;

  const GameText({
    super.key,
    required this.text,
    required this.size,
    required this.color,
    this.family,
    this.outlineWidth = 0,
    this.align = TextAlign.center,
    this.height = 1.15,
    this.softWrap = true,
  });

  @override
  Widget build(BuildContext context) {
    final base = TextStyle(
      fontSize: size,
      fontFamily: family,
      height: height,
      letterSpacing: 0,
      decoration: TextDecoration.none,
      fontWeight: FontWeight.w400,
    );
    final fill = Text(
      text,
      textAlign: align,
      softWrap: softWrap,
      style: base.copyWith(color: color),
    );
    if (outlineWidth <= 0) return fill;
    final strokeStyle = base.copyWith(
      foreground: Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = outlineWidth
        ..strokeJoin = StrokeJoin.round
        ..color = rgb(0, 0, 0, 0.65),
    );
    return Stack(
      children: [
        Text(text, textAlign: align, softWrap: softWrap, style: strokeStyle),
        fill,
      ],
    );
  }
}

/// Label that pops from [normalScale] (or [bigScale]) back to 1 whenever
/// [seq] changes (port of the tween in _update_texts).
class PulseText extends StatelessWidget {
  final String id;
  final String text;
  final double size;
  final Color color;
  final String? family;
  final double outlineWidth;
  final double height;
  final int seq;
  final bool big;
  final double normalScale;
  final double bigScale;
  final Duration duration;
  final bool backEase;

  const PulseText({
    super.key,
    required this.id,
    required this.text,
    required this.size,
    required this.color,
    this.family,
    this.outlineWidth = 0,
    this.height = 1.15,
    required this.seq,
    required this.big,
    required this.normalScale,
    required this.bigScale,
    required this.duration,
    required this.backEase,
  });

  @override
  Widget build(BuildContext context) {
    final child = GameText(
      text: text,
      size: size,
      color: color,
      family: family,
      outlineWidth: outlineWidth,
      height: height,
    );
    if (seq <= 0) return child;
    return TweenAnimationBuilder<double>(
      key: ValueKey('pulse_${id}_$seq'),
      tween: Tween(begin: big ? bigScale : normalScale, end: 1.0),
      duration: duration,
      curve: backEase ? Curves.easeOutBack : Curves.easeOut,
      builder: (context, value, c) => Transform.scale(scale: value, child: c),
      child: child,
    );
  }
}

/// Button styled like the Godot _button helper.
class GameButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;
  final bool small;
  final double width;
  final double height;
  final double fontSize;
  final double radius;
  final double borderWidth;

  const GameButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.small = false,
    required this.width,
    required this.height,
    required this.fontSize,
    required this.radius,
    this.borderWidth = 0,
  });

  @override
  Widget build(BuildContext context) {
    final bg = small ? rgb(0.08, 0.03, 0.02, 0.7) : rgb(0.96, 0.58, 0.18, 0.96);
    final fg = small ? rgb(1.0, 0.9, 0.8) : rgb(0.12, 0.04, 0.0);
    return TextButton(
      onPressed: onPressed,
      style: ButtonStyle(
        fixedSize: WidgetStatePropertyAll(Size(width, height)),
        minimumSize: WidgetStatePropertyAll(Size(width, height)),
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        splashFactory: NoSplash.splashFactory,
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) {
            return Color.lerp(bg, Colors.white, 0.18)!;
          }
          return bg;
        }),
        foregroundColor: WidgetStatePropertyAll(fg),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius),
            side: small
                ? BorderSide(
                    color: rgb(1.0, 0.6, 0.25, 0.8),
                    width: borderWidth,
                  )
                : BorderSide.none,
          ),
        ),
        textStyle: WidgetStatePropertyAll(
          TextStyle(
            fontFamily: 'Roboto',
            fontSize: fontSize,
            fontWeight: FontWeight.w400,
            height: 1.1,
          ),
        ),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        maxLines: 1,
        softWrap: false,
      ),
    );
  }
}
