import 'dart:io';

import 'package:flutter/services.dart';

import '../../theme/app_theme.dart';

/// Цвет, который приложение показывало последним: из него собираем
/// системные иконки (iOS) и плитки приложения (Android 8+).
class LauncherIconService {
  const LauncherIconService._();

  static const MethodChannel _channel = MethodChannel('zvonok/icon');

  /// Пытается заменить иконку. Ошибки не страшны: иконка просто
  /// останется стандартной.
  static Future<void> apply(int accent) async {
    if (Platform.isIOS) {
      final palette = kPalettes.firstWhere(
        (item) => item.accent?.toARGB32() == accent,
        orElse: () => kPalettes.first,
      );
      try {
        await _channel.invokeMethod<void>('setTint', {
          'hex': _hex(palette.top),
          'glow': _hex(palette.glowA),
        });
      } catch (_) {
        // Ничего: цвет останется прежним.
      }
    }
  }

  static String _hex(Color color) {
    final value = color.toARGB32() & 0xFFFFFF;
    return '#${value.toRadixString(16).padLeft(6, '0')}';
  }
}
