import 'package:flutter/material.dart';

import '../../app.dart';
import '../../models/schedule.dart';
import '../../theme/app_theme.dart';
import '../widgets/glass_card.dart';

class AppearanceScreen extends StatelessWidget {
  const AppearanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final appearance = state.appearance;
    final accent = AppTheme.accentFor(appearance);
    final paletteHasAccent = _paletteHasAccent(appearance.palette);

    return SubPage(
      title: 'Оформление',
      subtitle: 'Темы, обои, цвет и эффекты',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 30),
        children: [
          const SectionLabel('Темы и обои'),
          SizedBox(
            height: 132,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: kPalettes.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final palette = kPalettes[index];
                final selected = appearance.palette == index;
                final tone = palette.accent ?? accent;
                return GestureDetector(
                  onTap: () => state.setAppearance(
                    appearance.copyWith(palette: index),
                  ),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    width: 116,
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          palette.top,
                          palette.middle,
                          palette.bottom,
                        ],
                      ),
                      border: Border.all(
                        color: selected
                            ? tone.withValues(alpha: 0.85)
                            : Colors.white.withValues(alpha: 0.09),
                        width: selected ? 1.6 : 1,
                      ),
                      boxShadow: selected
                          ? [
                              BoxShadow(
                                color: tone.withValues(alpha: 0.22),
                                blurRadius: 20,
                                offset: const Offset(0, 8),
                              ),
                            ]
                          : null,
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          right: -16,
                          top: -20,
                          child: Container(
                            width: 78,
                            height: 78,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [
                                  palette.glowA.withValues(alpha: 0.75),
                                  palette.glowA.withValues(alpha: 0),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: -18,
                          bottom: -26,
                          child: Container(
                            width: 80,
                            height: 80,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [
                                  palette.glowB.withValues(alpha: 0.7),
                                  palette.glowB.withValues(alpha: 0),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                color: tone.withValues(alpha: 0.22),
                                border: Border.all(
                                  color: tone.withValues(alpha: 0.45),
                                ),
                              ),
                              child: Icon(
                                selected
                                    ? Icons.check_rounded
                                    : Icons.ac_unit_rounded,
                                size: 13,
                                color: tone,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              palette.name,
                              style: inter(
                                size: 11.5,
                                weight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Row(
                              children: [
                                for (var i = 0; i < 3; i++)
                                  Container(
                                    width: i == 0 ? 20 : 6,
                                    height: 3,
                                    margin: const EdgeInsets.only(right: 3),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(2),
                                      color: tone.withValues(
                                        alpha: i == 0 ? 0.9 : 0.3,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 22),
          const SectionLabel('Акцентный цвет'),
          GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final preset in kAccentPresets)
                      GestureDetector(
                        onTap: () => state.setAppearance(
                          appearance.copyWith(
                            accent: preset.toARGB32(),
                            palette: _paletteWithoutAccent(appearance.palette),
                          ),
                        ),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: preset,
                            border: Border.all(
                              color:
                                  !paletteHasAccent &&
                                      appearance.accent == preset.toARGB32()
                                  ? Colors.white.withValues(alpha: 0.85)
                                  : Colors.transparent,
                              width: 2.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: preset.withValues(alpha: 0.35),
                                blurRadius: 14,
                                offset: const Offset(0, 5),
                              ),
                            ],
                          ),
                          child: !paletteHasAccent &&
                                  appearance.accent == preset.toARGB32()
                              ? Icon(
                                  Icons.check_rounded,
                                  size: 17,
                                  color: preset.onColor,
                                )
                              : null,
                        ),
                      ),
                  ],
                ),
                if (paletteHasAccent) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Тема задаёт свой акцент. Выбери цвет выше, '
                    'чтобы переопределить его.',
                    style: inter(size: 10.5, height: 1.4, color: kTextMuted),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 22),
          const SectionLabel('Эффекты'),
          ToggleTile(
            title: 'Жидкое стекло',
            subtitle: 'Размытие и прозрачность карточек',
            value: appearance.glass,
            onChanged: (value) => state.setAppearance(
              appearance.copyWith(glass: value),
            ),
            leading: const SoftIcon(
              Icons.blur_on_rounded,
              color: Color(0xFF8FB9FF),
            ),
          ),
          const SizedBox(height: 8),
          ToggleTile(
            title: 'Анимации интерфейса',
            subtitle: 'Плавные появления карточек и переходы',
            value: appearance.animations,
            onChanged: (value) => state.setAppearance(
              appearance.copyWith(animations: value),
            ),
            leading: const SoftIcon(
              Icons.auto_awesome_rounded,
              color: Color(0xFFC3A6FF),
            ),
          ),
          const SizedBox(height: 8),
          ToggleTile(
            title: 'Снег на фоне',
            subtitle: 'Зимние снежинки поверх градиента',
            value: appearance.snow,
            onChanged: (value) => state.setAppearance(
              appearance.copyWith(snow: value),
            ),
            leading: const SoftIcon(
              Icons.ac_unit_rounded,
              color: Color(0xFF6FE3D2),
            ),
          ),
          const SizedBox(height: 20),
          Center(
            child: TextButton(
              onPressed: () =>
                  state.setAppearance(const AppearanceSettings()),
              child: const Text('Вернуть оформление по умолчанию'),
            ),
          ),
        ],
      ),
    );
  }

  /// Ближайшая тема без собственного акцента.
  static int _paletteWithoutAccent(int current) {
    if (current < 0 || current >= kPalettes.length) return 0;
    if (kPalettes[current].accent == null) return current;
    final fallback = kPalettes.indexWhere((palette) => palette.accent == null);
    return fallback < 0 ? 0 : fallback;
  }

  static bool _paletteHasAccent(int index) {
    if (index < 0 || index >= kPalettes.length) return false;
    return kPalettes[index].accent != null;
  }
}
