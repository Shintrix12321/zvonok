import 'dart:async';

import 'package:flutter/material.dart';

import '../../app.dart';
import '../../services/college_api.dart';
import '../../services/notification_service.dart';
import '../../theme/app_theme.dart';
import '../onboarding/onboarding_backdrop.dart';
import '../onboarding/onboarding_widgets.dart';

/// Приветственный экран первого запуска.
///
/// Шесть шагов в [PageView]: знакомство, VPN, тема, группа, уведомления
/// и финал. Факт прохождения хранится в SharedPreferences (см. `AppState`).
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

/// Порядок тем как в макете: Глубина, Иней, Аметист, Полночь, Сапфир, Космос,
/// Графит, Янтарь (индексы в [kPalettes]).
const List<int> _themeOrder = [3, 4, 5, 0, 1, 2, 6, 7];

const Map<int, String> _themeHints = {
  3: 'Тёмный с бирюзовым акцентом',
  4: 'Свежий и прохладный',
  5: 'Роскошный фиолетовый',
  0: 'Глубокая ночь',
  1: 'Насыщенный синий',
  2: 'Космическая атмосфера',
  6: 'Строгий и стильный',
  7: 'Тёплый золотистый',
};

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const int _pagesCount = 6;

  final PageController _pages = PageController();

  Future<List<CollegeGroup>>? _groups;
  CollegeGroup? _group;
  bool _savingGroup = false;
  bool _askingNotifications = false;
  bool _finishing = false;
  bool _notifications = false;

  String _query = '';
  int? _course;

  @override
  void initState() {
    super.initState();
    _groups = CollegeApi.fetchGroups();
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    if (!_pages.hasClients) return;
    _pages.animateToPage(
      index.clamp(0, _pagesCount - 1).toInt(),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  void _reloadGroups() {
    setState(() => _groups = CollegeApi.fetchGroups());
  }

  void _selectTheme(int index) {
    final state = AppScope.of(context);
    final palette = kPalettes[index];
    unawaited(
      state.setAppearance(
        state.appearance.copyWith(
          palette: index,
          accent: palette.accent?.toARGB32() ?? state.appearance.accent,
        ),
      ),
    );
  }

  Future<void> _confirmGroup() async {
    final group = _group;
    if (group == null || _savingGroup) return;
    final state = AppScope.of(context);
    setState(() => _savingGroup = true);
    try {
      // Разрешение на уведомления спросим отдельным шагом.
      await state.selectGroup(group, requestNotifications: false);
    } catch (error) {
      debugPrint('Не удалось сохранить группу: $error');
    }
    if (!mounted) return;
    setState(() => _savingGroup = false);
    _goTo(4);
  }

  /// Пропуск выбора группы: идём дальше, группу можно выбрать позже
  /// в настройках.
  void _skipGroup() {
    if (_savingGroup) return;
    _goTo(4);
  }

  Future<void> _allowNotifications() async {
    if (_askingNotifications) return;
    setState(() => _askingNotifications = true);
    if (_notifications) {
      await NotificationService.requestPermission();
    }
    if (!mounted) return;
    setState(() => _askingNotifications = false);
    _goTo(5);
  }

  Future<void> _finish() async {
    if (_finishing) return;
    final state = AppScope.of(context);
    setState(() => _finishing = true);
    await state.completeOnboarding();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);

    return OnboardingBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: PageView(
                  controller: _pages,
                  physics: const BouncingScrollPhysics(),
                  children: [
                    _WelcomeSlide(onStart: () => _goTo(1)),
                    _VpnSlide(onNext: () => _goTo(2)),
                    _ThemeSlide(
                      selected: state.appearance.palette,
                      onSelect: _selectTheme,
                      onDone: () => _goTo(3),
                    ),
                    _GroupSlide(
                      future: _groups,
                      selected: _group,
                      query: _query,
                      course: _course,
                      saving: _savingGroup,
                      onRetry: _reloadGroups,
                      onQuery: (value) => setState(() => _query = value),
                      onCourse: (value) => setState(() => _course = value),
                      onSelect: (group) => setState(() => _group = group),
                      onConfirm: _confirmGroup,
                      onSkip: _skipGroup,
                    ),
                    _NotifySlide(
                      enabled: _notifications,
                      busy: _askingNotifications,
                      onToggle: (value) {
                        setState(() => _notifications = value);
                        if (value) {
                          // Разрешение спрашиваем сразу, как включают тумблер.
                          unawaited(NotificationService.requestPermission());
                        }
                      },
                      onNext: _allowNotifications,
                    ),
                    _FinishSlide(finishing: _finishing, onFinish: _finish),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 12),
                child: PageDots(controller: _pages, count: _pagesCount),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Общий каркас слайда: контент и кнопка, прижатая к низу.
class _SlideLayout extends StatelessWidget {
  const _SlideLayout({
    required this.child,
    required this.action,
    this.scroll = true,
  });

  final Widget child;
  final Widget action;
  final bool scroll;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 2),
      child: Column(
        children: [
          Expanded(
            child: scroll
                ? LayoutBuilder(
                    builder: (context, constraints) {
                      return SingleChildScrollView(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: constraints.maxHeight,
                          ),
                          child: child,
                        ),
                      );
                    },
                  )
                : child,
          ),
          const SizedBox(height: 12),
          action,
        ],
      ),
    );
  }
}

TextStyle _titleStyle(double size) {
  return inter(
    size: size,
    weight: FontWeight.w700,
    height: 1.12,
    letterSpacing: -0.7,
  ).copyWith(
    shadows: [
      Shadow(
        color: const Color(0xFF2E7BFF).withValues(alpha: 0.55),
        blurRadius: 24,
      ),
    ],
  );
}

/// Строка списка возможностей на первом экране.
class _FeatureRow extends StatelessWidget {
  const _FeatureRow({
    required this.asset,
    required this.title,
    required this.subtitle,
  });

  final String asset;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Image.asset(
          asset,
          width: 42,
          height: 42,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: inter(size: 14.5, weight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: inter(size: 11.5, color: const Color(0xFF8FA9D8)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RowDivider extends StatelessWidget {
  const _RowDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 1,
      margin: const EdgeInsets.symmetric(vertical: 11),
      color: Colors.white.withValues(alpha: 0.08),
    );
  }
}

/// Шаг 1. Знакомство.
class _WelcomeSlide extends StatelessWidget {
  const _WelcomeSlide({required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return _SlideLayout(
      action: NeonButton(label: 'Начать', onPressed: onStart),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 8),
          const HeroIcon(asset: 'assets/icons/logo_flutter.png', size: 132),
          const SizedBox(height: 18),
          Text('Звонок', style: _titleStyle(38)),
          const SizedBox(height: 8),
          Text(
            'Твоё расписание\nвсегда под рукой',
            textAlign: TextAlign.center,
            style: inter(
              size: 15.5,
              height: 1.38,
              color: const Color(0xFFB7CCEE),
            ),
          ),
          const SizedBox(height: 24),
          GlassPanel(
            radius: 26,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: Column(
              children: const [
                _FeatureRow(
                  asset: 'assets/icons/calendar.png',
                  title: 'Удобное расписание',
                  subtitle: 'Все пары в одном месте',
                ),
                _RowDivider(),
                _FeatureRow(
                  asset: 'assets/icons/clock.png',
                  title: 'Полезные функции',
                  subtitle: 'Время, дорога и статистика',
                ),
                _RowDivider(),
                _FeatureRow(
                  asset: 'assets/icons/palette.png',
                  title: 'Множество тем оформления',
                  subtitle: 'Выбирай стиль под себя',
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

/// Шаг 2. VPN.
class _VpnSlide extends StatelessWidget {
  const _VpnSlide({required this.onNext});

  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return _SlideLayout(
      action: NeonButton(label: 'Далее', onPressed: onNext),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 4),
          const HeroIcon(asset: 'assets/icons/shield_lock.png', size: 128),
          const SizedBox(height: 14),
          Text('Включите VPN', style: _titleStyle(34)),
          const SizedBox(height: 8),
          Text(
            'Для стабильной работы\nприложения необходим VPN',
            textAlign: TextAlign.center,
            style: inter(
              size: 14.5,
              height: 1.38,
              color: const Color(0xFFB7CCEE),
            ),
          ),
          const SizedBox(height: 22),
          GlassPanel(
            radius: 26,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: Row(
              children: [
                const CloudflareMark(width: 92, height: 62),
                Container(
                  width: 1,
                  height: 74,
                  margin: const EdgeInsets.symmetric(horizontal: 14),
                  color: Colors.white.withValues(alpha: 0.18),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Где размещён сервис?',
                        style: inter(size: 15.5, weight: FontWeight.w700),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'Сейчас наш сервис работает на Cloudflare, '
                        'а в ближайшее время будет перенесён '
                        'на российский хостинг.',
                        style: inter(
                          size: 11.5,
                          height: 1.45,
                          color: const Color(0xFF8FA9D8),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          GlassPanel(
            radius: 26,
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Column(
              children: const [
                _StepRow(
                  number: '1',
                  icon: _StepIconView('assets/icons/gear.png'),
                  label: 'Откройте Настройки',
                ),
                SizedBox(height: 12),
                _StepRow(
                  number: '2',
                  icon: _StepIconView('', custom: _StepIcon.globe),
                  label: 'Перейдите в раздел VPN',
                ),
                SizedBox(height: 12),
                _StepRow(
                  number: '3',
                  icon: _StepIconView('', custom: _StepIcon.toggle),
                  label: 'Включите VPN',
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }
}

enum _StepIcon { asset, globe, toggle }

/// Иконка шага: либо картинка из набора, либо нарисованный глобус/тумблер.
class _StepIconView extends StatelessWidget {
  const _StepIconView(this.asset, {this.custom = _StepIcon.asset});

  final String asset;
  final _StepIcon custom;

  @override
  Widget build(BuildContext context) {
    switch (custom) {
      case _StepIcon.globe:
        return const GlobeGlassIcon(size: 30);
      case _StepIcon.toggle:
        return const _MiniToggle();
      case _StepIcon.asset:
        return Image.asset(
          asset,
          width: 30,
          height: 30,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
        );
    }
  }
}

class _MiniToggle extends StatelessWidget {
  const _MiniToggle();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 26,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(13),
        gradient: const LinearGradient(
          colors: [Color(0xFF5AA0FF), Color(0xFF1350E0)],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.55)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2E7BFF).withValues(alpha: 0.55),
            blurRadius: 12,
          ),
        ],
      ),
      child: Align(
        alignment: Alignment.centerRight,
        child: Container(
          width: 20,
          height: 20,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.number,
    required this.icon,
    required this.label,
  });

  final String number;
  final Widget icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF4E93FF), Color(0xFF0E42C8)],
            ),
            border: Border.all(color: Colors.white.withValues(alpha: 0.45)),
          ),
          child: Text(
            number,
            style: inter(size: 13.5, weight: FontWeight.w700),
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(width: 30, height: 30, child: Center(child: icon)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(label, style: inter(size: 14, weight: FontWeight.w500)),
        ),
      ],
    );
  }
}

/// Шаг 3. Выбор темы.
class _ThemeSlide extends StatelessWidget {
  const _ThemeSlide({
    required this.selected,
    required this.onSelect,
    required this.onDone,
  });

  final int selected;
  final ValueChanged<int> onSelect;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    return _SlideLayout(
      scroll: false,
      action: NeonButton(label: 'Готово', onPressed: onDone),
      child: Column(
        children: [
          const SizedBox(height: 4),
          const HeroIcon(asset: 'assets/icons/palette.png', size: 112),
          const SizedBox(height: 14),
          Text('Выберите тему', style: _titleStyle(34)),
          const SizedBox(height: 8),
          Text(
            'Настройте приложение\nпод себя',
            textAlign: TextAlign.center,
            style: inter(
              size: 14.5,
              height: 1.38,
              color: const Color(0xFFB7CCEE),
            ),
          ),
          const SizedBox(height: 18),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.only(bottom: 4),
              itemCount: _themeOrder.length,
              separatorBuilder: (_, _) => const SizedBox(height: 9),
              itemBuilder: (context, index) {
                final paletteIndex = _themeOrder[index];
                final palette = kPalettes[paletteIndex];
                return _ThemeTile(
                  title: palette.name,
                  subtitle: _themeHints[paletteIndex] ?? '',
                  selected: selected == paletteIndex,
                  accent: palette.accent ?? const Color(0xFF3E86FF),
                  onTap: () => onSelect(paletteIndex),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }
}

class _ThemeTile extends StatelessWidget {
  const _ThemeTile({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      radius: 20,
      padding: const EdgeInsets.fromLTRB(16, 11, 14, 11),
      tint: selected ? accent : null,
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: inter(size: 15, weight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: inter(size: 11.5, color: const Color(0xFF8FA9D8)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          _RadioDot(selected: selected, accent: accent),
        ],
      ),
    );
  }
}

class _RadioDot extends StatelessWidget {
  const _RadioDot({required this.selected, required this.accent});

  final bool selected;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? Colors.white : Colors.white.withValues(alpha: 0.45),
          width: 1.6,
        ),
        color: selected
            ? Colors.white.withValues(alpha: 0.16)
            : Colors.transparent,
        boxShadow: [
          if (selected)
            BoxShadow(
              color: accent.withValues(alpha: 0.75),
              blurRadius: 14,
              spreadRadius: 1,
            ),
        ],
      ),
      child: Center(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: selected ? 12 : 0,
          height: selected ? 12 : 0,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

/// Шаг 4. Выбор группы.
class _GroupSlide extends StatelessWidget {
  const _GroupSlide({
    required this.future,
    required this.selected,
    required this.query,
    required this.course,
    required this.saving,
    required this.onRetry,
    required this.onQuery,
    required this.onCourse,
    required this.onSelect,
    required this.onConfirm,
    required this.onSkip,
  });

  final Future<List<CollegeGroup>>? future;
  final CollegeGroup? selected;
  final String query;
  final int? course;
  final bool saving;
  final VoidCallback onRetry;
  final ValueChanged<String> onQuery;
  final ValueChanged<int?> onCourse;
  final ValueChanged<CollegeGroup> onSelect;
  final VoidCallback onConfirm;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    return _SlideLayout(
      scroll: false,
      action: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          NeonButton(
            label: saving ? 'Сохраняем…' : 'Продолжить',
            onPressed: selected == null || saving ? null : onConfirm,
          ),
          const SizedBox(height: 2),
          TextButton(
            onPressed: saving ? null : onSkip,
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFFB7CCEE),
              minimumSize: const Size(0, 44),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: const EdgeInsets.symmetric(horizontal: 16),
            ),
            child: Text(
              'Пропустить',
              style: inter(
                size: 14.5,
                weight: FontWeight.w600,
                color: const Color(0xFFB7CCEE),
              ),
            ),
          ),
        ],
      ),
      child: Column(
        children: [
          const SizedBox(height: 2),
          const GroupsGlassIcon(size: 104),
          const SizedBox(height: 10),
          Text('Выберите вашу группу', style: _titleStyle(28)),
          const SizedBox(height: 7),
          Text(
            'Найдите группу, например ОМ-26',
            textAlign: TextAlign.center,
            style: inter(size: 13.5, color: const Color(0xFFB7CCEE)),
          ),
          const SizedBox(height: 16),
          GlassPanel(
            radius: 24,
            padding: EdgeInsets.zero,
            child: TextField(
              onChanged: onQuery,
              textCapitalization: TextCapitalization.characters,
              style: inter(size: 14.5),
              cursorColor: const Color(0xFF6FD6FF),
              decoration: InputDecoration(
                hintText: 'Найти группу, например ОМ-26',
                hintStyle: inter(size: 13.5, color: const Color(0xFF7F98C6)),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  size: 22,
                  color: Color(0xFFB7CCEE),
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 17,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _CourseChip(
                  label: 'Все',
                  selected: course == null,
                  onTap: () => onCourse(null),
                ),
                for (var value = 1; value <= 4; value++)
                  _CourseChip(
                    label: '$value курс',
                    selected: course == value,
                    onTap: () => onCourse(value),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: FutureBuilder<List<CollegeGroup>>(
              future: future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const _GroupsLoading();
                }
                if (snapshot.hasError) {
                  return _GroupsError(
                    message: snapshot.error.toString(),
                    onRetry: onRetry,
                  );
                }

                final all = snapshot.data ?? const <CollegeGroup>[];
                final search = query.trim().toLowerCase();
                final filtered = all.where((group) {
                  if (course != null && group.course != course) return false;
                  if (search.isEmpty) return true;
                  return group.name.toLowerCase().contains(search);
                }).toList();

                if (filtered.isEmpty) {
                  return Center(
                    child: Text(
                      'Ничего не нашли.\nПопробуйте, например, «ОМ».',
                      textAlign: TextAlign.center,
                      style: inter(
                        size: 12.5,
                        height: 1.5,
                        color: const Color(0xFF8FA9D8),
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.only(bottom: 4),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final group = filtered[index];
                    final showHeader =
                        index == 0 ||
                        filtered[index - 1].course != group.course;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (showHeader)
                          Padding(
                            padding: EdgeInsets.only(
                              left: 4,
                              top: index == 0 ? 0 : 12,
                              bottom: 8,
                            ),
                            child: Text(
                              '${group.course} КУРС',
                              style: inter(
                                size: 10.5,
                                weight: FontWeight.w700,
                                letterSpacing: 1.4,
                                color: const Color(0xFF8FA9D8),
                              ),
                            ),
                          ),
                        _GroupTile(
                          group: group,
                          selected: selected?.id == group.id,
                          onTap: () => onSelect(group),
                        ),
                        const SizedBox(height: 8),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CourseChip extends StatelessWidget {
  const _CourseChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 17),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(19),
            gradient: selected
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF56A0FF), Color(0xFF0F46D4)],
                  )
                : null,
            color: selected ? null : Colors.white.withValues(alpha: 0.07),
            border: Border.all(
              color: Colors.white.withValues(alpha: selected ? 0.55 : 0.20),
            ),
            boxShadow: [
              if (selected)
                BoxShadow(
                  color: const Color(0xFF2E7BFF).withValues(alpha: 0.5),
                  blurRadius: 16,
                  spreadRadius: -2,
                ),
            ],
          ),
          child: Text(
            label,
            style: inter(
              size: 13,
              weight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? Colors.white : const Color(0xFFB7CCEE),
            ),
          ),
        ),
      ),
    );
  }
}

class _GroupTile extends StatelessWidget {
  const _GroupTile({
    required this.group,
    required this.selected,
    required this.onTap,
  });

  final CollegeGroup group;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final details = [
      '${group.course} курс',
      if (group.study.isNotEmpty) group.study.toLowerCase(),
      if (!group.hasSchedule) 'нет расписания',
    ].join(' · ');

    return GlassPanel(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(16, 11, 12, 11),
      tint: selected ? const Color(0xFF3E86FF) : null,
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  group.displayName,
                  style: inter(size: 15.5, weight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  details,
                  style: inter(size: 11, color: const Color(0xFF8FA9D8)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            Icons.chevron_right_rounded,
            size: 24,
            color: Colors.white.withValues(alpha: selected ? 0.95 : 0.6),
          ),
        ],
      ),
    );
  }
}

class _GroupsLoading extends StatelessWidget {
  const _GroupsLoading();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              color: Color(0xFF6FD6FF),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Получаю список групп…',
            style: inter(size: 12, color: const Color(0xFF8FA9D8)),
          ),
        ],
      ),
    );
  }
}

class _GroupsError extends StatelessWidget {
  const _GroupsError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.cloud_off_rounded,
            size: 34,
            color: Color(0xFFF0A36B),
          ),
          const SizedBox(height: 12),
          Text(
            'Не удалось получить группы',
            textAlign: TextAlign.center,
            style: inter(size: 15, weight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: inter(size: 11, height: 1.4, color: const Color(0xFF8FA9D8)),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Повторить'),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFFB7CCEE),
              side: BorderSide(color: Colors.white.withValues(alpha: 0.3)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Шаг 5. Уведомления.
class _NotifySlide extends StatelessWidget {
  const _NotifySlide({
    required this.enabled,
    required this.busy,
    required this.onToggle,
    required this.onNext,
  });

  final bool enabled;
  final bool busy;
  final ValueChanged<bool> onToggle;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return _SlideLayout(
      action: NeonButton(
        label: busy ? 'Запрашиваем…' : 'Продолжить',
        onPressed: busy ? null : onNext,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 4),
          const HeroIcon(asset: 'assets/icons/bell.png', size: 142),
          const SizedBox(height: 16),
          Text(
            'Разрешить\nуведомления',
            textAlign: TextAlign.center,
            style: _titleStyle(33),
          ),
          const SizedBox(height: 10),
          Text(
            'Получайте важные уведомления\nот приложения',
            textAlign: TextAlign.center,
            style: inter(
              size: 14.5,
              height: 1.38,
              color: const Color(0xFFB7CCEE),
            ),
          ),
          const SizedBox(height: 26),
          GlassPanel(
            radius: 26,
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Row(
              children: [
                Image.asset(
                  'assets/icons/bell.png',
                  width: 42,
                  height: 42,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Уведомления',
                        style: inter(size: 15, weight: FontWeight.w600),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Оповещения о событиях, новостях и обновлениях',
                        style: inter(
                          size: 11,
                          height: 1.35,
                          color: const Color(0xFF8FA9D8),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                PillSwitch(value: enabled, onChanged: onToggle),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

/// Шаг 6. Финал.
class _FinishSlide extends StatelessWidget {
  const _FinishSlide({required this.finishing, required this.onFinish});

  final bool finishing;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    return _SlideLayout(
      action: NeonButton(
        label: finishing ? 'Сохраняем…' : 'Завершить настройку',
        onPressed: finishing ? null : onFinish,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 4),
          const HeroIcon(asset: 'assets/icons/check.png', size: 156),
          const SizedBox(height: 20),
          Text('Все готово!', style: _titleStyle(35)),
          const SizedBox(height: 10),
          Text(
            'Настройки успешно\nсохранены',
            textAlign: TextAlign.center,
            style: inter(
              size: 14.5,
              height: 1.38,
              color: const Color(0xFFB7CCEE),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
