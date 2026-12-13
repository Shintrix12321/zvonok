import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Стеклянная карточка с размытием, тонкой белой обводкой и неоновым свечением.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 26,
    this.tint,
    this.onTap,
    this.blur = 22,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? tint;
  final VoidCallback? onTap;
  final double blur;

  @override
  Widget build(BuildContext context) {
    final border = BorderRadius.circular(radius);
    final card = ClipRRect(
      borderRadius: border,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: border,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: tint == null
                  ? const [Color(0x2BA6C9FF), Color(0x0F3F7BFF)]
                  : [
                      tint!.withValues(alpha: 0.24),
                      tint!.withValues(alpha: 0.08),
                    ],
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: tint == null ? 0.24 : 0.45),
              width: 1.1,
            ),
          ),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: border,
        boxShadow: [
          BoxShadow(
            color: (tint ?? const Color(0xFF2E7BFF)).withValues(alpha: 0.26),
            blurRadius: 30,
            spreadRadius: -4,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: onTap == null
          ? card
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: card,
            ),
    );
  }
}

/// Синяя неоновая кнопка в стиле «жидкого стекла».
class NeonButton extends StatefulWidget {
  const NeonButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.height = 58,
  });

  final String label;
  final VoidCallback? onPressed;
  final double height;

  @override
  State<NeonButton> createState() => _NeonButtonState();
}

class _NeonButtonState extends State<NeonButton> {
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: _enabled,
      label: widget.label,
      onTap: widget.onPressed,
      excludeSemantics: true,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: _enabled ? 1 : 0.45,
        child: AnimatedScale(
          duration: const Duration(milliseconds: 120),
          scale: _pressed ? 0.975 : 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.height / 2),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF2E7BFF).withValues(alpha: 0.55),
                  blurRadius: 26,
                  spreadRadius: -2,
                  offset: const Offset(0, 8),
                ),
                BoxShadow(
                  color: const Color(0xFF6FD6FF).withValues(alpha: 0.22),
                  blurRadius: 10,
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(widget.height / 2),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: _enabled ? (_) => _setPressed(true) : null,
                  onTapCancel: _enabled ? () => _setPressed(false) : null,
                  onTapUp: _enabled
                      ? (_) {
                          _setPressed(false);
                          widget.onPressed?.call();
                        }
                      : null,
                  child: Container(
                    height: widget.height,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(widget.height / 2),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF3E86FF), Color(0xFF0B39C4)],
                      ),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.45),
                        width: 1.2,
                      ),
                    ),
                    child: Stack(
                      children: [
                        // Глянцевый блик сверху.
                        Positioned(
                          left: 18,
                          right: 18,
                          top: 2,
                          height: widget.height * 0.42,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(
                                widget.height / 2,
                              ),
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.white.withValues(alpha: 0.28),
                                  Colors.white.withValues(alpha: 0.0),
                                ],
                              ),
                            ),
                          ),
                        ),
                        // Голубая подсветка нижней кромки.
                        Positioned(
                          left: 26,
                          right: 26,
                          bottom: 1,
                          height: 12,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(
                                widget.height / 2,
                              ),
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  const Color(
                                    0xFF9FE6FF,
                                  ).withValues(alpha: 0.0),
                                  const Color(
                                    0xFF9FE6FF,
                                  ).withValues(alpha: 0.45),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Padding(
                                  padding: const EdgeInsets.only(left: 16),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      widget.label,
                                      style: inter(
                                        size: 17,
                                        weight: FontWeight.w700,
                                        letterSpacing: 0.2,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Icon(
                                Icons.chevron_right_rounded,
                                size: 28,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 12),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Точки-пагинация: активная светится белым, остальные приглушённо-синие.
class PageDots extends StatelessWidget {
  const PageDots({super.key, required this.controller, required this.count});

  final PageController controller;
  final int count;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final page =
            controller.hasClients && controller.position.hasContentDimensions
            ? controller.page ?? 0
            : 0.0;
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var index = 0; index < count; index++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: _Dot(
                  active: (1 - (page - index).abs()).clamp(0.0, 1.0).toDouble(),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.active});

  final double active;

  @override
  Widget build(BuildContext context) {
    final t = Curves.easeOutCubic.transform(active);
    final size = 7.5 + 3.5 * t;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Color.lerp(
          const Color(0xFF2B5EA8).withValues(alpha: 0.75),
          Colors.white,
          t,
        ),
        boxShadow: [
          if (t > 0.02)
            BoxShadow(
              color: Colors.white.withValues(alpha: 0.55 * t),
              blurRadius: 12,
              spreadRadius: 1.5 * t,
            ),
          if (t > 0.02)
            BoxShadow(
              color: const Color(0xFF4DA3FF).withValues(alpha: 0.55 * t),
              blurRadius: 20,
              spreadRadius: 2 * t,
            ),
        ],
      ),
    );
  }
}

/// Крупная 3D-иконка с мягким ореолом.
class HeroIcon extends StatelessWidget {
  const HeroIcon({super.key, required this.asset, this.size = 128});

  final String asset;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: size * 0.9,
            height: size * 0.9,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  const Color(0xFF3D82FF).withValues(alpha: 0.28),
                  const Color(0xFF3D82FF).withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
          Image.asset(
            asset,
            width: size,
            height: size,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
          ),
        ],
      ),
    );
  }
}

/// Векторный логотип Cloudflare: оранжевое облако и белый «свиш».
///
/// Рисуется кодом, чтобы не тянуть растровую картинку с фоном.
class CloudflareMark extends StatelessWidget {
  const CloudflareMark({super.key, this.width = 92, this.height = 62});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(painter: _CloudflarePainter()),
    );
  }
}

class _CloudflarePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 100;
    canvas.save();
    canvas.translate(0, (size.height - 60 * k) / 2);
    canvas.scale(k, k);

    final cloud = Path.combine(
      PathOperation.union,
      Path.combine(
        PathOperation.union,
        Path()
          ..addOval(Rect.fromCircle(center: const Offset(38, 35), radius: 19)),
        Path()
          ..addOval(Rect.fromCircle(center: const Offset(19, 44), radius: 13)),
      ),
      Path.combine(
        PathOperation.union,
        Path()
          ..addOval(Rect.fromCircle(center: const Offset(66, 41), radius: 16)),
        Path()
          ..addRRect(RRect.fromLTRBR(11, 43, 80, 56, const Radius.circular(7))),
      ),
    );

    // Оранжевое свечение.
    canvas.drawPath(
      cloud,
      Paint()
        ..color = const Color(0xFFFF8A1E).withValues(alpha: 0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );

    canvas.drawPath(
      cloud,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFA53A), Color(0xFFF26B00)],
        ).createShader(const Rect.fromLTRB(0, 16, 100, 56)),
    );

    // Белый «свиш» Cloudflare.
    final swoosh = Path()
      ..moveTo(12, 47)
      ..cubicTo(30, 44, 50, 47, 61, 44)
      ..cubicTo(67, 42, 72, 37, 79, 38)
      ..cubicTo(73, 44, 68, 50, 59, 50)
      ..cubicTo(46, 50, 28, 50, 12, 47)
      ..close();
    canvas.drawPath(
      swoosh,
      Paint()..color = Colors.white.withValues(alpha: 0.95),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(_CloudflarePainter oldDelegate) => false;
}

/// Тумблер в стиле iOS с синим неоновым градиентом.
class PillSwitch extends StatelessWidget {
  const PillSwitch({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      toggled: value,
      label: 'Уведомления',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(!value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          width: 54,
          height: 32,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: value ? null : const Color(0xFF1B2740),
            gradient: value
                ? const LinearGradient(
                    colors: [Color(0xFF5AA0FF), Color(0xFF1350E0)],
                  )
                : null,
            border: Border.all(
              color: Colors.white.withValues(alpha: value ? 0.55 : 0.28),
            ),
            boxShadow: [
              if (value)
                BoxShadow(
                  color: const Color(0xFF2E7BFF).withValues(alpha: 0.55),
                  blurRadius: 16,
                  spreadRadius: -1,
                )
              else
                const BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
            ],
          ),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 26,
              height: 26,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Color(0x40000000),
                    blurRadius: 6,
                    offset: Offset(0, 2),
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

/// Иконка «группа людей» в том же 3D-стеклянном стиле.
class GroupsGlassIcon extends StatelessWidget {
  const GroupsGlassIcon({super.key, this.size = 120});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _GroupsPainter()),
    );
  }
}

class _GroupsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 100;
    canvas.save();
    canvas.scale(k, k);

    _glow(canvas, const Offset(50, 50), 46);

    _figure(
      canvas,
      head: const Offset(22, 43),
      headR: 8.5,
      body: RRect.fromLTRBR(8, 55, 36, 84, const Radius.circular(13)),
    );
    _figure(
      canvas,
      head: const Offset(78, 43),
      headR: 8.5,
      body: RRect.fromLTRBR(64, 55, 92, 84, const Radius.circular(13)),
    );
    _figure(
      canvas,
      head: const Offset(50, 34),
      headR: 11,
      body: RRect.fromLTRBR(31, 49, 69, 86, const Radius.circular(16)),
    );

    canvas.restore();
  }

  void _figure(
    Canvas canvas, {
    required Offset head,
    required double headR,
    required RRect body,
  }) {
    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFEAF8FF), Color(0xFF8CC8FF), Color(0xFF2568E8)],
        stops: [0.0, 0.45, 1.0],
      ).createShader(body.outerRect);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = Colors.white.withValues(alpha: 0.8);
    final glow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..color = const Color(0xFF2E7BFF).withValues(alpha: 0.5)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);

    canvas.drawCircle(head, headR, glow);
    canvas.drawRRect(body, glow);

    canvas.drawRRect(body, paint);
    canvas.drawRRect(body, stroke);
    canvas.drawCircle(head, headR, paint);
    canvas.drawCircle(head, headR, stroke);

    final bodyGlare = Rect.fromCenter(
      center: Offset(
        body.outerRect.left + body.outerRect.width * 0.30,
        body.outerRect.top + body.outerRect.height * 0.24,
      ),
      width: body.outerRect.width * 0.32,
      height: body.outerRect.height * 0.26,
    );
    canvas.drawOval(
      bodyGlare,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: 0.42),
            Colors.white.withValues(alpha: 0.0),
          ],
        ).createShader(bodyGlare),
    );

    final highlight = Paint()
      ..shader =
          RadialGradient(
            colors: [
              Colors.white.withValues(alpha: 0.55),
              Colors.white.withValues(alpha: 0.0),
            ],
          ).createShader(
            Rect.fromCircle(
              center: head.translate(-headR * 0.35, -headR * 0.4),
              radius: headR * 0.9,
            ),
          );
    canvas.drawCircle(
      head.translate(-headR * 0.35, -headR * 0.4),
      headR * 0.55,
      highlight,
    );
  }

  void _glow(Canvas canvas, Offset center, double radius) {
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF3D82FF).withValues(alpha: 0.30),
            const Color(0xFF3D82FF).withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
  }

  @override
  bool shouldRepaint(_GroupsPainter oldDelegate) => false;
}

/// Иконка «глобус» в том же 3D-стеклянном стиле.
class GlobeGlassIcon extends StatelessWidget {
  const GlobeGlassIcon({super.key, this.size = 30});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _GlobePainter()),
    );
  }
}

class _GlobePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 100;
    canvas.save();
    canvas.scale(k, k);

    const center = Offset(50, 50);
    const radius = 40.0;
    final circle = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(
      center,
      radius * 1.22,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF3D82FF).withValues(alpha: 0.30),
            const Color(0xFF3D82FF).withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius * 1.22)),
    );

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xCC8FD3FF), Color(0xCC1450D8)],
        ).createShader(circle),
    );

    canvas.save();
    canvas.clipPath(Path()..addOval(circle));

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = Colors.white.withValues(alpha: 0.70);

    for (final rx in [radius * 0.36, radius * 0.70, radius]) {
      canvas.drawOval(
        Rect.fromCenter(center: center, width: rx * 2, height: radius * 2),
        line,
      );
    }
    for (final dy in [-radius * 0.52, 0.0, radius * 0.52]) {
      canvas.drawLine(
        Offset(center.dx - radius, center.dy + dy),
        Offset(center.dx + radius, center.dy + dy),
        line,
      );
    }

    // Блик.
    canvas.drawCircle(
      const Offset(36, 32),
      16,
      Paint()
        ..shader =
            RadialGradient(
              colors: [
                Colors.white.withValues(alpha: 0.35),
                Colors.white.withValues(alpha: 0.0),
              ],
            ).createShader(
              Rect.fromCircle(center: const Offset(36, 32), radius: 16),
            ),
    );
    canvas.restore();

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white.withValues(alpha: 0.75),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlobePainter oldDelegate) => false;
}
