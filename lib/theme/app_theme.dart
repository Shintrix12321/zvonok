import 'dart:ui' show FontVariation;

import 'package:flutter/material.dart';

import '../models/schedule.dart';

class AppPalette {
  const AppPalette({
    required this.name,
    required this.top,
    required this.middle,
    required this.bottom,
    required this.glowA,
    required this.glowB,
    this.accent,
  });

  final String name;
  final Color top;
  final Color middle;
  final Color bottom;
  final Color glowA;
  final Color glowB;

  /// Акцент темы. Если задан, применяется вместе с обоиной.
  final Color? accent;
}

const List<AppPalette> kPalettes = [
  AppPalette(
    name: 'Полночь',
    top: Color(0xFF0A1A27),
    middle: Color(0xFF07131E),
    bottom: Color(0xFF040A11),
    glowA: Color(0xFF2E7C86),
    glowB: Color(0xFF1D3F73),
  ),
  AppPalette(
    name: 'Сапфир',
    top: Color(0xFF0A1A45),
    middle: Color(0xFF071231),
    bottom: Color(0xFF04081A),
    glowA: Color(0xFF2D5BE0),
    glowB: Color(0xFF5B2BD6),
    accent: Color(0xFF82B8FF),
  ),
  AppPalette(
    name: 'Космос',
    top: Color(0xFF221443),
    middle: Color(0xFF120B2B),
    bottom: Color(0xFF070416),
    glowA: Color(0xFF8B3BFF),
    glowB: Color(0xFF3A1FB5),
    accent: Color(0xFFB8A4FF),
  ),
  AppPalette(
    name: 'Глубина',
    top: Color(0xFF06202E),
    middle: Color(0xFF04141F),
    bottom: Color(0xFF020A10),
    glowA: Color(0xFF14A3C7),
    glowB: Color(0xFF0B5E8C),
    accent: Color(0xFF63D8F0),
  ),
  AppPalette(
    name: 'Иней',
    top: Color(0xFF0A2125),
    middle: Color(0xFF07161A),
    bottom: Color(0xFF030C0F),
    glowA: Color(0xFF2E8A82),
    glowB: Color(0xFF2F6F8B),
  ),
  AppPalette(
    name: 'Аметист',
    top: Color(0xFF171329),
    middle: Color(0xFF0D0B1B),
    bottom: Color(0xFF06050D),
    glowA: Color(0xFF5E4AA8),
    glowB: Color(0xFF2B4C7E),
  ),
  AppPalette(
    name: 'Графит',
    top: Color(0xFF161C22),
    middle: Color(0xFF0D1116),
    bottom: Color(0xFF070A0D),
    glowA: Color(0xFF4B5C69),
    glowB: Color(0xFF2A4353),
  ),
  AppPalette(
    name: 'Янтарь',
    top: Color(0xFF21180E),
    middle: Color(0xFF120D07),
    bottom: Color(0xFF080503),
    glowA: Color(0xFF8A5A24),
    glowB: Color(0xFF5C3618),
    accent: Color(0xFFE8B45A),
  ),
];

const List<Color> kAccentPresets = [
  Color(0xFF6FE3D2),
  Color(0xFF82B8FF),
  Color(0xFFB8A4FF),
  Color(0xFF63D8F0),
  Color(0xFFE8B45A),
  Color(0xFFF19DB2),
];

const Color kInk = Color(0xFF05111C);

/// Тёмный цвет текста на акцентной плашке: тёмно-синий, чтобы не выглядеть чёрным.
const Color kOnAccent = Color(0xFF0B1A2A);
const Color kTextPrimary = Color(0xFFF3F8FA);
const Color kTextSecondary = Color(0xB3DCE9EF);
const Color kTextMuted = Color(0x7ADCE9EF);
const Color kDanger = Color(0xFFF08D9B);

TextStyle inter({
  double size = 14,
  FontWeight weight = FontWeight.w400,
  Color color = kTextPrimary,
  double? height,
  double? letterSpacing,
}) {
  return TextStyle(
    fontFamily: 'Inter',
    fontFamilyFallback: const ['Roboto', 'Segoe UI', 'Arial'],
    fontSize: size,
    color: color,
    fontWeight: weight,
    height: height,
    letterSpacing: letterSpacing,
    fontVariations: [FontVariation('wght', weight.value.toDouble())],
  );
}

class AppTheme {
  const AppTheme._();

  static ThemeData build({required Color accent}) {
    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: Brightness.dark,
    ).copyWith(
      primary: accent,
      onPrimary: kOnAccent,
      secondary: kAccentPresets[2],
      surface: const Color(0xFF0D1822),
      error: kDanger,
      onSurface: kTextPrimary,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
    );
    base.hashCode; // держит ссылку, чтобы анализатор не ругался

    final textTheme = TextTheme(
      displayLarge: inter(size: 38, weight: FontWeight.w600, height: 1.05),
      displayMedium: inter(size: 32, weight: FontWeight.w600, height: 1.08),
      displaySmall: inter(size: 27, weight: FontWeight.w600, height: 1.12),
      headlineMedium: inter(size: 23, weight: FontWeight.w600),
      headlineSmall: inter(size: 19, weight: FontWeight.w600),
      titleLarge: inter(size: 17, weight: FontWeight.w600),
      titleMedium: inter(size: 15, weight: FontWeight.w600),
      titleSmall: inter(size: 13, weight: FontWeight.w600),
      bodyLarge: inter(size: 15, height: 1.45, color: kTextSecondary),
      bodyMedium: inter(size: 13.5, height: 1.45, color: kTextSecondary),
      bodySmall: inter(size: 12, height: 1.4, color: kTextMuted),
      labelLarge: inter(size: 13, weight: FontWeight.w600),
      labelMedium: inter(size: 11.5, weight: FontWeight.w600),
      labelSmall: inter(
        size: 10.5,
        weight: FontWeight.w600,
        letterSpacing: 1.5,
        color: kTextMuted,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: 'Inter',
      fontFamilyFallback: const ['Roboto', 'Segoe UI', 'Arial'],
      colorScheme: scheme,
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: const Color(0xFF0B151E),
      textTheme: textTheme,
      splashFactory: InkRipple.splashFactory,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
        },
      ),
      iconTheme: base.iconTheme,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: kOnAccent,
          minimumSize: const Size(0, 54),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          textStyle: inter(size: 14.5, weight: FontWeight.w600),
          elevation: 0,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: accent,
          textStyle: inter(size: 13, weight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.045),
        hintStyle: inter(size: 14, color: kTextMuted),
        labelStyle: inter(size: 14, color: kTextSecondary),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 18,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(17),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(17),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(17),
          borderSide: BorderSide(color: accent.withValues(alpha: 0.65)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF16242F),
        contentTextStyle: inter(size: 13.5, color: kTextPrimary),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        insetPadding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: const Color(0xFF0F1B25),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        titleTextStyle: inter(size: 18, weight: FontWeight.w600),
        contentTextStyle: inter(size: 14, height: 1.45, color: kTextSecondary),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: Colors.transparent,
      ),
      dividerColor: Colors.white.withValues(alpha: 0.08),
      listTileTheme: ListTileThemeData(
        iconColor: kTextSecondary,
        textColor: kTextPrimary,
        titleTextStyle: inter(size: 15, weight: FontWeight.w500),
        subtitleTextStyle: inter(size: 12.5, height: 1.4, color: kTextMuted),
      ),
    );
  }

  static AppPalette paletteFor(AppearanceSettings settings) {
    return kPalettes[settings.palette.clamp(0, kPalettes.length - 1)];
  }

  /// Акцент с учётом выбранной темы-обоины.
  static Color accentFor(AppearanceSettings settings) {
    return paletteFor(settings).accent ?? Color(settings.accent);
  }
}

extension ColorX on Color {
  Color get onColor =>
      ThemeData.estimateBrightnessForColor(this) == Brightness.dark
      ? Colors.white
      : kInk;

  String get hex {
    final value = toARGB32() & 0xFFFFFF;
    return '#${value.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }
}

Color colorFromHex(String value, {Color fallback = const Color(0xFFD49A35)}) {
  var text = value.trim().replaceAll('#', '');
  if (text.length == 6) text = 'FF$text';
  final parsed = int.tryParse(text, radix: 16);
  if (parsed == null) return fallback;
  return Color(parsed);
}
