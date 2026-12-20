import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../game/config.dart';
import '../game/controller.dart';
import '../game/renderer.dart';
import 'widgets.dart';

class GameScreen extends StatefulWidget {
  final GameController controller;
  final ui.FragmentShader? lavaShader;

  const GameScreen({
    super.key,
    required this.controller,
    this.lavaShader,
  });

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(_handleKey);
    _ticker = createTicker(_onTick)..start();
  }

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1000000.0;
    _last = elapsed;
    widget.controller.tick(dt);
  }

  bool _handleKey(KeyEvent event) {
    if (event is KeyDownEvent &&
        (event.logicalKey == LogicalKeyboardKey.space ||
            event.logicalKey == LogicalKeyboardKey.enter ||
            event.logicalKey == LogicalKeyboardKey.numpadEnter)) {
      widget.controller.onTapGame();
      return true;
    }
    return false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final c = widget.controller;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      c.onAppPaused();
    } else if (state == AppLifecycleState.resumed) {
      c.onAppResumed();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    WidgetsBinding.instance.removeObserver(this);
    HardwareKeyboard.instance.removeHandler(_handleKey);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return Material(
      color: const Color(0xFF000000),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          final s = h / 1920.0; // Godot stretch: canvas_items, aspect expand
          return Stack(
            fit: StackFit.expand,
            children: [
              // ---- the 3D world. Tap anywhere here to jump.
              Listener(
                key: const Key('gameSurface'),
                behavior: HitTestBehavior.opaque,
                onPointerDown: (_) => c.onTapGame(),
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: WorldPainter(
                      controller: c,
                      lavaShader: widget.lavaShader,
                    ),
                    size: Size(w, h),
                  ),
                ),
              ),
              // ---- HUD
              AnimatedBuilder(
                animation: c.ui,
                builder: (context, _) => _Hud(controller: c, s: s, width: w),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Hud extends StatelessWidget {
  final GameController controller;
  final double s;
  final double width;

  const _Hud({required this.controller, required this.s, required this.width});

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Stack(
      children: [
        // ---- top text block (Arabic / transliteration / English) + progress
        Positioned(
          top: 190 * s,
          left: 40 * s,
          right: 40 * s,
          child: IgnorePointer(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PulseText(
                  id: 'ar',
                  text: Cfg.arDhikr,
                  size: 118 * s,
                  color: Cfg.uiAr,
                  family: 'Amiri',
                  height: 1.35,
                  outlineWidth: 9 * s,
                  seq: c.pulseSeq,
                  big: c.pulseBig,
                  normalScale: 1.12,
                  bigScale: 1.25,
                  duration: const Duration(milliseconds: 350),
                  backEase: true,
                ),
                PulseText(
                  id: 'tr',
                  text: Cfg.trDhikr,
                  size: 56 * s,
                  color: Cfg.uiTr,
                  height: 1.2,
                  outlineWidth: 7 * s,
                  seq: c.pulseSeq,
                  big: c.pulseBig,
                  normalScale: 1.12,
                  bigScale: 1.25,
                  duration: const Duration(milliseconds: 350),
                  backEase: true,
                ),
                GameText(
                  text: Cfg.enDhikr,
                  size: 40 * s,
                  color: Cfg.uiEn,
                  height: 1.2,
                  outlineWidth: 5 * s,
                ),
                SizedBox(height: 18 * s),
                _ProgressBar(
                  value: c.count / Cfg.target,
                  width: 640 * s,
                  height: 10 * s,
                ),
              ],
            ),
          ),
        ),

        // ---- counter
        Positioned(
          left: 0,
          right: 0,
          bottom: 230 * s,
          height: 100 * s,
          child: IgnorePointer(
            child: Center(
              child: PulseText(
                id: 'count',
                text: '${c.count} / ${Cfg.target}',
                size: 76 * s,
                color: Cfg.uiBottom,
                height: 1.15,
                outlineWidth: 7 * s,
                seq: c.pulseCountSeq,
                big: c.pulseBig,
                normalScale: 1.1,
                bigScale: 1.3,
                duration: const Duration(milliseconds: 300),
                backEase: false,
              ),
            ),
          ),
        ),

        // ---- hint
        if (c.hintVisible)
          Positioned(
            left: 0,
            right: 0,
            bottom: 140 * s,
            height: 70 * s,
            child: IgnorePointer(
              child: Center(
                child: GameText(
                  text: Cfg.hint,
                  size: 40 * s,
                  color: Cfg.uiHint,
                  height: 1.2,
                  outlineWidth: 5 * s,
                ),
              ),
            ),
          ),

        // ---- small corner buttons
        Positioned(
          left: 36 * s,
          top: 60 * s,
          child: GameButton(
            key: const Key('btnMenu'),
            label: 'Menu',
            small: true,
            width: 230 * s,
            height: 92 * s,
            fontSize: 34 * s,
            radius: 30 * s,
            borderWidth: 2 * s,
            onPressed: c.onMenuPressed,
          ),
        ),
        Positioned(
          right: 36 * s,
          top: 60 * s,
          child: GameButton(
            key: const Key('btnSound'),
            label: c.muted ? 'Sound: Off' : 'Sound: On',
            small: true,
            width: 230 * s,
            height: 92 * s,
            fontSize: 34 * s,
            radius: 30 * s,
            borderWidth: 2 * s,
            onPressed: c.onSoundPressed,
          ),
        ),

        // ---- overlays
        if (c.menuVisible) Positioned.fill(child: _MenuOverlay(c: c, s: s)),
        if (c.endVisible) Positioned.fill(child: _EndOverlay(c: c, s: s)),
      ],
    );
  }
}

class _ProgressBar extends StatelessWidget {
  final double value;
  final double width;
  final double height;

  const _ProgressBar({
    required this.value,
    required this.width,
    required this.height,
  });

  @override
  Widget build(BuildContext context) {
    final v = value.clamp(0.0, 1.0).toDouble();
    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: Container(
        width: width,
        height: height,
        color: rgb(1, 1, 1, 0.2),
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: v,
          heightFactor: 1.0,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: rgb(1.0, 0.78, 0.35, 0.95),
              borderRadius: BorderRadius.circular(height / 2),
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuOverlay extends StatelessWidget {
  final GameController c;
  final double s;

  const _MenuOverlay({required this.c, required this.s});

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      child: ColoredBox(
        color: rgb(0, 0, 0, 0.78),
        child: Center(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 60 * s),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                GameText(
                  text: Cfg.arDhikr,
                  size: 140 * s,
                  color: Cfg.uiAr,
                  family: 'Amiri',
                  height: 1.35,
                  outlineWidth: 9 * s,
                ),
                SizedBox(height: 26 * s),
                GameText(
                  text: Cfg.trDhikr,
                  size: 64 * s,
                  color: rgb(1.0, 0.85, 0.55),
                  height: 1.2,
                  outlineWidth: 7 * s,
                ),
                SizedBox(height: 26 * s),
                GameText(
                  text: Cfg.tagline,
                  size: 38 * s,
                  color: rgb(1, 1, 1, 0.85),
                  height: 1.25,
                  outlineWidth: 5 * s,
                ),
                SizedBox(height: 66 * s),
                GameButton(
                  key: const Key('btnContinue'),
                  label: c.continueLabel,
                  width: 660 * s,
                  height: 130 * s,
                  fontSize: 46 * s,
                  radius: 46 * s,
                  onPressed: c.onContinuePressed,
                ),
                if (c.showNew) ...[
                  SizedBox(height: 26 * s),
                  GameButton(
                    key: const Key('btnNew'),
                    label: 'New journey',
                    width: 660 * s,
                    height: 130 * s,
                    fontSize: 46 * s,
                    radius: 46 * s,
                    onPressed: c.onNewPressed,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EndOverlay extends StatelessWidget {
  final GameController c;
  final double s;

  const _EndOverlay({required this.c, required this.s});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey('end_${c.endSeq}'),
      tween: Tween(begin: c.endInstant ? 1.0 : 0.0, end: 1.0),
      duration: c.endInstant ? Duration.zero : const Duration(milliseconds: 1500),
      builder: (context, opacity, child) => Opacity(opacity: opacity, child: child),
      child: Listener(
        behavior: HitTestBehavior.opaque,
        child: ColoredBox(
          color: rgb(0.02, 0.18, 0.1, 0.5),
          child: Center(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 60 * s),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GameText(
                    text: Cfg.arJannah,
                    size: 170 * s,
                    color: rgb(1.0, 0.95, 0.65),
                    family: 'Amiri',
                    height: 1.35,
                    outlineWidth: 9 * s,
                  ),
                  SizedBox(height: 26 * s),
                  GameText(
                    text: 'Jannah',
                    size: 76 * s,
                    color: const Color(0xFFFFFFFF),
                    height: 1.15,
                    outlineWidth: 7 * s,
                  ),
                  SizedBox(height: 26 * s),
                  GameText(
                    text: Cfg.enJannah,
                    size: 40 * s,
                    color: rgb(1, 1, 1, 0.95),
                    height: 1.25,
                    outlineWidth: 5 * s,
                  ),
                  SizedBox(height: 66 * s),
                  GameButton(
                    key: const Key('btnLook'),
                    label: 'Look around',
                    width: 660 * s,
                    height: 130 * s,
                    fontSize: 46 * s,
                    radius: 46 * s,
                    onPressed: c.onLookAroundPressed,
                  ),
                  SizedBox(height: 26 * s),
                  GameButton(
                    key: const Key('btnAgain'),
                    label: 'Begin again',
                    width: 660 * s,
                    height: 130 * s,
                    fontSize: 46 * s,
                    radius: 46 * s,
                    onPressed: c.onNewPressed,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
