import 'package:flutter/material.dart';

import 'brand.dart';

/// Логотип «Звонок»: синяя стеклянная плитка с колокольчиком и часами.
///
/// Используется в предпросмотре и на промо-экранах. В шапке приложения
/// его нет — там только текст.
class ZvonokLogo extends StatelessWidget {
  const ZvonokLogo({super.key, this.size = 46, this.showClock = true});

  final double size;
  final bool showClock;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: ZvonokLogoPainter(accent: accent, showClock: showClock),
      ),
    );
  }
}
