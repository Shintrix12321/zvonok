import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Фон онбординга: глубокий тёмно-синий градиент и плавающие 3D-сферы.
///
/// Сферы нарисованы кодом (радиальные градиенты + мягкое свечение), поэтому
/// картинка не нужна и всё остаётся чётким на любом экране.
class OnboardingBackdrop extends StatefulWidget {
  const OnboardingBackdrop({super.key, required this.child});

  final Widget child;

  @override
  State<OnboardingBackdrop> createState() => _OnboardingBackdropState();
}

class _OnboardingBackdropState extends State<OnboardingBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _float = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  )..repeat();

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _float,
      builder: (context, child) {
        return CustomPaint(painter: _BubblePainter(_float.value), child: child);
      },
      child: widget.child,
    );
  }
}

class _Bubble {
  const _Bubble({
    required this.x,
    required this.y,
    required this.radius,
    required this.phase,
    this.drift = 1,
  });

  /// Координаты и радиус — доли от размера экрана.
  final double x;
  final double y;
  final double radius;
  final double phase;

  /// Насколько сильно сфера «плавает».
  final double drift;
}

const List<_Bubble> _bubbles = [
  _Bubble(x: -0.10, y: 0.00, radius: 0.34, phase: 0.0, drift: 1.2),
  _Bubble(x: 1.02, y: 0.08, radius: 0.18, phase: 1.1, drift: 1.6),
  _Bubble(x: -0.02, y: 0.30, radius: 0.15, phase: 2.4, drift: 1.8),
  _Bubble(x: 1.06, y: 0.38, radius: 0.27, phase: 0.6, drift: 1.0),
  _Bubble(x: 0.04, y: 0.56, radius: 0.19, phase: 3.2, drift: 1.4),
  _Bubble(x: -0.08, y: 0.90, radius: 0.25, phase: 1.7, drift: 1.1),
  _Bubble(x: 0.58, y: 1.04, radius: 0.30, phase: 2.9, drift: 1.3),
  _Bubble(x: 1.04, y: 0.86, radius: 0.20, phase: 0.2, drift: 1.5),
];

class _BubblePainter extends CustomPainter {
  _BubblePainter(this.time);

  final double time;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // Глубокий тёмно-синий фон.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF02060F), Color(0xFF04112A), Color(0xFF06193C)],
          stops: [0.0, 0.55, 1.0],
        ).createShader(rect),
    );

    // Мягкое синее свечение по центру — чтобы фон «дышал».
    canvas.drawCircle(
      Offset(size.width * 0.5, size.height * 0.30),
      size.width * 0.9,
      Paint()
        ..shader =
            RadialGradient(
              colors: [
                const Color(0xFF1E63FF).withValues(alpha: 0.30),
                const Color(0xFF1E63FF).withValues(alpha: 0.0),
              ],
            ).createShader(
              Rect.fromCircle(
                center: Offset(size.width * 0.5, size.height * 0.30),
                radius: size.width * 0.9,
              ),
            ),
    );

    // Широкие полупрозрачные дуги — как на референсе.
    _arc(canvas, size, 0.28, 1.20, -0.10, 0.10);
    _arc(canvas, size, 0.72, 1.05, 0.62, 0.07);

    for (final bubble in _bubbles) {
      final wobble = math.sin((time * 2 * math.pi) + bubble.phase);
      final wobble2 = math.cos((time * 2 * math.pi * 0.8) + bubble.phase);
      final center = Offset(
        size.width * bubble.x +
            wobble * bubble.radius * size.width * 0.05 * bubble.drift,
        size.height * bubble.y +
            wobble2 * bubble.radius * size.height * 0.02 * bubble.drift,
      );
      _sphere(canvas, center, bubble.radius * size.width);
    }
  }

  void _arc(
    Canvas canvas,
    Size size,
    double x,
    double y,
    double dy,
    double opacity,
  ) {
    final center = Offset(size.width * x, size.height * (y + dy));
    final radius = size.width * 0.9;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.09
        ..color = const Color(0xFF3B77FF).withValues(alpha: opacity),
    );
  }

  void _sphere(Canvas canvas, Offset center, double radius) {
    final body = Rect.fromCircle(center: center, radius: radius);

    // Неоновый ореол, прижатый к кромке сферы.
    canvas.drawCircle(
      center,
      radius * 1.18,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF2E7BFF).withValues(alpha: 0.0),
            const Color(0xFF2E7BFF).withValues(alpha: 0.0),
            const Color(0xFF2E7BFF).withValues(alpha: 0.30),
            const Color(0xFF6FD6FF).withValues(alpha: 0.14),
            const Color(0xFF6FD6FF).withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.66, 0.80, 0.93, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: radius * 1.18)),
    );

    // Тело сферы: тёмный центр и яркая голубая кромка.
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.34, -0.42),
          radius: 1.18,
          colors: const [
            Color(0xF2020A1A),
            Color(0xFA06183A),
            Color(0xFF0B3485),
            Color(0xFF1F63E8),
            Color(0xFF54A9FF),
            Color(0xFFB7ECFF),
          ],
          stops: const [0.0, 0.38, 0.63, 0.82, 0.94, 1.0],
        ).createShader(body),
    );

    // Тонкая светлая кромка.
    canvas.drawCircle(
      center,
      radius * 0.985,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.2, radius * 0.014)
        ..color = const Color(0x99DFF4FF),
    );

    // Блик сверху-слева.
    canvas.save();
    canvas.clipPath(Path()..addOval(body));
    final glareCenter = center.translate(-radius * 0.34, -radius * 0.44);
    canvas.drawCircle(
      glareCenter,
      radius * 0.46,
      Paint()
        ..shader =
            RadialGradient(
              colors: [
                Colors.white.withValues(alpha: 0.24),
                Colors.white.withValues(alpha: 0.0),
              ],
            ).createShader(
              Rect.fromCircle(center: glareCenter, radius: radius * 0.46),
            ),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BubblePainter oldDelegate) => oldDelegate.time != time;
}
