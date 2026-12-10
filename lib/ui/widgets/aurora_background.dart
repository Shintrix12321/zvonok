import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/schedule.dart';
import '../../theme/app_theme.dart';

/// Даёт виджетам доступ к настройкам оформления без протягивания параметров.
class LookScope extends InheritedWidget {
  const LookScope({
    super.key,
    required this.appearance,
    required super.child,
  });

  final AppearanceSettings appearance;

  static AppearanceSettings of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<LookScope>();
    return scope?.appearance ?? const AppearanceSettings();
  }

  @override
  bool updateShouldNotify(LookScope oldWidget) =>
      oldWidget.appearance.glass != appearance.glass ||
      oldWidget.appearance.animations != appearance.animations ||
      oldWidget.appearance.snow != appearance.snow ||
      oldWidget.appearance.palette != appearance.palette ||
      oldWidget.appearance.accent != appearance.accent;
}

class AuroraBackground extends StatefulWidget {
  const AuroraBackground({
    super.key,
    required this.palette,
    required this.animate,
    this.snow = true,
    required this.child,
  });

  final AppPalette palette;
  final bool animate;
  final bool snow;
  final Widget child;

  @override
  State<AuroraBackground> createState() => _AuroraBackgroundState();
}

class _AuroraBackgroundState extends State<AuroraBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 48),
  );

  @override
  void initState() {
    super.initState();
    if (widget.animate && widget.snow) _controller.repeat();
  }

  @override
  void didUpdateWidget(covariant AuroraBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    final shouldRun = widget.animate && widget.snow;
    if (shouldRun && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!shouldRun && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 650),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [palette.top, palette.middle, palette.bottom],
              stops: const [0, 0.52, 1],
            ),
          ),
        ),
        Positioned(
          top: -170,
          right: -120,
          child: _Glow(color: palette.glowA, size: 430, opacity: 0.32),
        ),
        Positioned(
          top: 240,
          left: -210,
          child: _Glow(color: palette.glowB, size: 520, opacity: 0.26),
        ),
        Positioned(
          bottom: -240,
          right: -160,
          child: _Glow(color: palette.glowA, size: 520, opacity: 0.16),
        ),
        if (widget.animate && widget.snow)
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _SnowPainter(_controller),
                  isComplex: true,
                ),
              ),
            ),
          ),
        widget.child,
      ],
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({
    required this.color,
    required this.size,
    required this.opacity,
  });

  final Color color;
  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color.withValues(alpha: opacity),
            color.withValues(alpha: opacity * 0.35),
            color.withValues(alpha: 0),
          ],
          stops: const [0, 0.45, 1],
        ),
      ),
    );
  }
}

class _SnowPainter extends CustomPainter {
  _SnowPainter(this.animation) : super(repaint: animation);

  final Animation<double> animation;

  double get progress => animation.value;

  /// 40 снежинок достаточно для эффекта и заметно легче для слабых телефонов.
  static final List<_Flake> _flakes = _makeFlakes();

  static List<_Flake> _makeFlakes() {
    final random = math.Random(19);
    return List.generate(40, (index) {
      return _Flake(
        x: random.nextDouble(),
        y: random.nextDouble(),
        size: 0.8 + random.nextDouble() * 1.9,
        speed: 0.16 + random.nextDouble() * 0.5,
        drift: (random.nextDouble() - 0.5) * 0.06,
        phase: random.nextDouble() * math.pi * 2,
        opacity: 0.06 + random.nextDouble() * 0.22,
      );
    });
  }

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    for (final flake in _flakes) {
      final travel = (flake.y + progress * flake.speed) % 1.15;
      final y = (travel - 0.08) * size.height;
      final sway = math.sin(progress * math.pi * 2 + flake.phase) * 10;
      final x = flake.x * size.width + sway + progress * flake.drift * size.width;
      paint.color = Colors.white.withValues(alpha: flake.opacity);
      canvas.drawCircle(Offset(x, y), flake.size, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SnowPainter oldDelegate) =>
      oldDelegate.animation != animation;
}

class _Flake {
  const _Flake({
    required this.x,
    required this.y,
    required this.size,
    required this.speed,
    required this.drift,
    required this.phase,
    required this.opacity,
  });

  final double x;
  final double y;
  final double size;
  final double speed;
  final double drift;
  final double phase;
  final double opacity;
}
