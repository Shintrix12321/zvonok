import 'package:flutter/material.dart';


class ZvonokLogoPainter extends CustomPainter {
  const ZvonokLogoPainter({required this.accent, required this.showClock});

  final Color accent;
  final bool showClock;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Rect.fromLTWH(0, 0, w, h);
    final radius = w * 0.3;

    // Фон: глубокий синий с бликом.
    final background = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF163A7A), Color(0xFF0B1E4A), Color(0xFF050E2A)],
        stops: [0, 0.55, 1],
      ).createShader(rect);
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    canvas.drawRRect(rrect, background);

    // Сияние в правом верхнем углу.
    final glow = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.55, -0.6),
        radius: 0.9,
        colors: [accent.withValues(alpha: 0.55), accent.withValues(alpha: 0)],
      ).createShader(rect);
    canvas.save();
    canvas.clipRRect(rrect);
    canvas.drawRect(rect, glow);

    // Полупрозрачные «волны» стекла.
    final wave = Paint()..color = Colors.white.withValues(alpha: 0.05);
    final path = Path()
      ..moveTo(w * 0.05, h * 0.95)
      ..quadraticBezierTo(w * 0.55, h * 0.55, w * 1.02, h * 0.62)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(path, wave);
    canvas.restore();

    // Колокольчик.
    final cx = w * 0.47;
    final bellTop = h * 0.24;
    final bellBottom = h * 0.7;
    final bellWidth = w * 0.5;
    final bell = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.95),
          accent.withValues(alpha: 0.85),
          const Color(0xFF2A6BE0).withValues(alpha: 0.75),
        ],
        stops: const [0, 0.45, 1],
      ).createShader(Rect.fromLTWH(cx - bellWidth / 2, bellTop, bellWidth, bellBottom - bellTop));
    final bellPath = Path()
      ..moveTo(cx - bellWidth / 2, bellBottom)
      ..quadraticBezierTo(cx - bellWidth * 0.42, h * 0.46, cx - w * 0.13, h * 0.4)
      ..lineTo(cx - w * 0.11, h * 0.33)
      ..quadraticBezierTo(cx, h * 0.22, cx + w * 0.11, h * 0.33)
      ..lineTo(cx + w * 0.13, h * 0.4)
      ..quadraticBezierTo(cx + bellWidth * 0.42, h * 0.46, cx + bellWidth / 2, bellBottom)
      ..close();
    canvas.drawPath(bellPath, bell);

    // Ручка сверху.
    final knob = Paint()..color = Colors.white.withValues(alpha: 0.9);
    canvas.drawCircle(Offset(cx, h * 0.25), w * 0.055, knob);

    // Язычок.
    canvas.drawCircle(Offset(cx, h * 0.73), w * 0.045, knob);

    // Блик на колокольчике.
    final shine = Paint()
      ..color = Colors.white.withValues(alpha: 0.55)
      ..strokeWidth = w * 0.045
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(
      Path()
        ..moveTo(cx - w * 0.17, h * 0.55)
        ..quadraticBezierTo(cx - w * 0.16, h * 0.36, cx - w * 0.06, h * 0.3),
      shine,
    );

    // «Звонки» слева.
    final ring = Paint()
      ..color = accent.withValues(alpha: 0.95)
      ..strokeWidth = w * 0.04
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      Offset(w * 0.14, h * 0.3),
      Offset(w * 0.22, h * 0.36),
      ring,
    );
    canvas.drawLine(
      Offset(w * 0.11, h * 0.4),
      Offset(w * 0.2, h * 0.44),
      ring,
    );

    if (showClock) {
      final clockCenter = Offset(w * 0.72, h * 0.7);
      final clockRadius = w * 0.18;
      final clock = Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF1B3E7C).withValues(alpha: 0.95),
            const Color(0xFF0A1B3D).withValues(alpha: 0.95),
          ],
        ).createShader(
          Rect.fromCircle(center: clockCenter, radius: clockRadius),
        );
      canvas.drawCircle(clockCenter, clockRadius, clock);
      canvas.drawCircle(
        clockCenter,
        clockRadius,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.022,
      );
      final hands = Paint()
        ..color = Colors.white.withValues(alpha: 0.95)
        ..strokeWidth = w * 0.035
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      canvas.drawLine(
        clockCenter,
        clockCenter.translate(0, -clockRadius * 0.5),
        hands,
      );
      canvas.drawLine(
        clockCenter,
        clockCenter.translate(clockRadius * 0.42, 0),
        hands,
      );
    }

    // Стеклянная кромка.
    canvas.drawRRect(
      rrect.deflate(0.6),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(covariant ZvonokLogoPainter oldDelegate) =>
      oldDelegate.accent != accent || oldDelegate.showClock != showClock;
}

