import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app.dart';
import '../../services/college_api.dart';
import '../../services/notification_service.dart';
import '../../theme/app_theme.dart';
import '../widgets/aurora_background.dart';
import '../widgets/glass_card.dart';
import '../widgets/zvonok_logo.dart';

/// Приветственный экран первого запуска.
///
/// Четыре шага в [PageView]: VPN, группа, уведомления и финал.
/// Факт прохождения хранится в SharedPreferences (см. `AppState`).
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _pagesCount = 4;

  final PageController _pages = PageController();
  Future<List<CollegeGroup>>? _groups;
  CollegeGroup? _group;
  bool _notifying = false;
  bool _finishing = false;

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

  Future<void> _confirmGroup(CollegeGroup group) async {
    final state = AppScope.of(context);
    setState(() => _group = group);
    try {
      // Разрешение на уведомления спросим отдельным шагом, не здесь.
      await state.selectGroup(group, requestNotifications: false);
    } catch (error) {
      debugPrint('Не удалось сохранить группу: $error');
    }
    if (!mounted) return;
    _goTo(2);
  }

  Future<void> _allowNotifications() async {
    if (_notifying) return;
    setState(() => _notifying = true);
    await NotificationService.requestPermission();
    if (!mounted) return;
    setState(() => _notifying = false);
    _goTo(3);
  }

  Future<void> _finish() async {
    if (_finishing) return;
    setState(() => _finishing = true);
    final state = AppScope.of(context);
    await state.completeOnboarding();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final palette = AppTheme.paletteFor(state.appearance);
    final accent = Theme.of(context).colorScheme.primary;

    return AuroraBackground(
      palette: palette,
      animate: state.appearance.animations,
      snow: state.appearance.snow,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              const _BrandBar(),
              Expanded(
                child: PageView(
                  controller: _pages,
                  physics: const BouncingScrollPhysics(),
                  children: [
                    _VpnSlide(onDone: () => _goTo(1)),
                    _GroupSlide(
                      future: _groups,
                      onRetry: _reloadGroups,
                      onConfirm: _confirmGroup,
                    ),
                    _NotifySlide(
                      busy: _notifying,
                      onAllow: _allowNotifications,
                      onSkip: () => _goTo(3),
                    ),
                    _FinishSlide(
                      groupName: _group?.displayName,
                      finishing: _finishing,
                      onFinish: _finish,
                    ),
                  ],
                ),
              ),
              _PageDots(controller: _pages, count: _pagesCount, accent: accent),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _BrandBar extends StatelessWidget {
  const _BrandBar();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 10, 22, 0),
      child: Row(
        children: [
          const ZvonokLogo(size: 34, showClock: false),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Звонок',
                style: inter(
                  size: 15,
                  weight: FontWeight.w600,
                  letterSpacing: -0.2,
                ),
              ),
              Text(
                'расписание колледжа',
                style: inter(size: 10, color: kTextMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SlideHeading extends StatelessWidget {
  const _SlideHeading({
    required this.step,
    required this.title,
    required this.subtitle,
  });

  final int step;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 16,
              height: 1.4,
              color: accent.withValues(alpha: 0.5),
            ),
            const SizedBox(width: 7),
            Text(
              'ШАГ $step ИЗ 4',
              style: inter(
                size: 9.5,
                weight: FontWeight.w600,
                letterSpacing: 1.8,
                color: accent.withValues(alpha: 0.85),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          title,
          style: inter(
            size: 30,
            weight: FontWeight.w600,
            height: 1.06,
            letterSpacing: -0.7,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          subtitle,
          style: inter(size: 12.5, height: 1.5, color: kTextMuted),
        ),
      ],
    );
  }
}

/// Шаг 1. Ползунок вместо кнопки: экран меняется, когда его дотянули.
class _VpnSlide extends StatefulWidget {
  const _VpnSlide({required this.onDone});

  final VoidCallback onDone;

  @override
  State<_VpnSlide> createState() => _VpnSlideState();
}

class _VpnSlideState extends State<_VpnSlide> {
  double _progress = 0;

  bool get _dragging => _progress > 0.02;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SlideHeading(
            step: 1,
            title: 'Включите VPN',
            subtitle: 'Сайт колледжа открывается не у всех провайдеров. '
                'Включите VPN — и приложение загрузит расписание.',
          ),
          Expanded(
            child: Center(
              child: _VpnCard(progress: _progress, accent: accent),
            ),
          ),
          SizedBox(
            height: 42,
            child: Center(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: Text(
                  _dragging
                      ? 'Включите VPN для загрузки расписания'
                      : 'Потяните ползунок вправо, когда VPN включён',
                  key: ValueKey<bool>(_dragging),
                  textAlign: TextAlign.center,
                  style: inter(
                    size: 12,
                    height: 1.35,
                    weight: _dragging ? FontWeight.w600 : FontWeight.w400,
                    color: _dragging ? accent : kTextMuted,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _SlideToUnlock(
            accent: accent,
            label: 'Потяните вправо',
            onProgress: (value) {
              if ((value - _progress).abs() < 0.001) return;
              setState(() => _progress = value);
            },
            onCompleted: widget.onDone,
          ),
        ],
      ),
    );
  }
}

class _VpnCard extends StatelessWidget {
  const _VpnCard({required this.progress, required this.accent});

  final double progress;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final connected = progress > 0.55;
    final status = connected
        ? 'Подключено'
        : progress > 0.02
        ? 'Подключение…'
        : 'Не подключено';

    return GlassCard(
      radius: 26,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      glow: progress > 0.05 ? accent : null,
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(15),
                  color: accent.withValues(alpha: 0.14),
                  border: Border.all(color: accent.withValues(alpha: 0.24)),
                ),
                child: Icon(Icons.shield_rounded, size: 23, color: accent),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'VPN',
                      style: inter(size: 15, weight: FontWeight.w600),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      status,
                      style: inter(
                        size: 11,
                        color: connected ? accent : kTextMuted,
                      ),
                    ),
                  ],
                ),
              ),
              _MiniSwitch(value: progress, accent: accent),
            ],
          ),
          const SizedBox(height: 14),
          Container(height: 1, color: Colors.white.withValues(alpha: 0.07)),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.public_rounded, size: 15, color: kTextMuted),
              const SizedBox(width: 8),
              Text(
                'Сайт колледжа',
                style: inter(size: 12, color: kTextSecondary),
              ),
              const Spacer(),
              Text(
                'ishnk.ru',
                style: inter(
                  size: 11.5,
                  weight: FontWeight.w500,
                  color: kTextMuted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniSwitch extends StatelessWidget {
  const _MiniSwitch({required this.value, required this.accent});

  final double value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final t = value.clamp(0.0, 1.0).toDouble();
    return Container(
      width: 52,
      height: 32,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: Color.lerp(
          Colors.white.withValues(alpha: 0.10),
          accent.withValues(alpha: 0.90),
          t,
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
      ),
      child: Align(
        alignment: Alignment(-1 + 2 * t, 0),
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: Container(
            width: 26,
            height: 26,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 5,
                  offset: Offset(0, 2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Ползунок «потяни вправо» в стиле iOS.
class _SlideToUnlock extends StatefulWidget {
  const _SlideToUnlock({
    required this.accent,
    required this.label,
    required this.onCompleted,
    this.onProgress,
  });

  final Color accent;
  final String label;
  final VoidCallback onCompleted;
  final ValueChanged<double>? onProgress;

  @override
  State<_SlideToUnlock> createState() => _SlideToUnlockState();
}

class _SlideToUnlockState extends State<_SlideToUnlock>
    with SingleTickerProviderStateMixin {
  static const double _height = 62;
  static const double _padding = 4;
  static const double _knob = _height - _padding * 2;

  late final AnimationController _settle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
  );

  double _progress = 0;
  double _dragStartX = 0;
  double _dragStartProgress = 0;
  double _from = 0;
  double _to = 0;

  @override
  void initState() {
    super.initState();
    _settle.addListener(_onSettleTick);
  }

  void _onSettleTick() {
    final value = Curves.easeOutCubic.transform(_settle.value);
    _apply(_from + (_to - _from) * value);
  }

  @override
  void dispose() {
    _settle.dispose();
    super.dispose();
  }

  void _apply(double value) {
    final next = value.clamp(0.0, 1.0).toDouble();
    if ((next - _progress).abs() < 0.0005) return;
    setState(() => _progress = next);
    widget.onProgress?.call(next);
  }

  Future<void> _animateTo(double target) async {
    _from = _progress;
    _to = target;
    try {
      await _settle.forward(from: 0).orCancel;
    } catch (_) {
      // Ползунок перехватили или экран закрыли — просто оставляем значение.
    }
  }

  Future<void> _release() async {
    if (_progress >= 0.9) {
      HapticFeedback.mediumImpact();
      await _animateTo(1);
      if (!mounted) return;
      widget.onCompleted();
    } else {
      await _animateTo(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final rawTravel = constraints.maxWidth - _knob - _padding * 2;
        final travel = rawTravel > 1 ? rawTravel.toDouble() : 1.0;
        final offset = travel * _progress;
        final hintOpacity = (1 - _progress * 2.2).clamp(0.0, 1.0).toDouble();

        return Semantics(
          slider: true,
          label: 'Потяните вправо, чтобы продолжить',
          value: '${(_progress * 100).round()}%',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (details) {
              _settle.stop();
              _dragStartX = details.localPosition.dx;
              _dragStartProgress = _progress;
            },
            onHorizontalDragUpdate: (details) {
              final delta = details.localPosition.dx - _dragStartX;
              _apply(_dragStartProgress + delta / travel);
            },
            onHorizontalDragEnd: (_) => unawaited(_release()),
            onHorizontalDragCancel: () => unawaited(_animateTo(0)),
            child: Container(
              height: _height,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(_height / 2),
                color: Colors.white.withValues(alpha: 0.055),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.09),
                ),
              ),
              child: Stack(
                children: [
                  if (_progress > 0)
                    Positioned(
                      left: _padding,
                      top: _padding,
                      bottom: _padding,
                      width: _knob + offset,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(_knob / 2),
                          gradient: LinearGradient(
                            colors: [
                              widget.accent.withValues(alpha: 0.10),
                              widget.accent.withValues(alpha: 0.32),
                            ],
                          ),
                        ),
                      ),
                    ),
                  Center(
                    child: Opacity(
                      opacity: hintOpacity,
                      child: Text(
                        widget.label,
                        style: inter(
                          size: 13,
                          weight: FontWeight.w500,
                          color: kTextSecondary,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: _padding + offset,
                    top: _padding,
                    width: _knob,
                    height: _knob,
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color.lerp(
                              widget.accent,
                              Colors.white,
                              0.22,
                            )!,
                            widget.accent,
                          ],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: widget.accent.withValues(alpha: 0.35),
                            blurRadius: 16,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Icon(
                        _progress > 0.85
                            ? Icons.check_rounded
                            : Icons.arrow_forward_rounded,
                        size: 24,
                        color: kOnAccent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Шаг 2. Выбор группы колледжа.
class _GroupSlide extends StatefulWidget {
  const _GroupSlide({
    required this.future,
    required this.onRetry,
    required this.onConfirm,
  });

  final Future<List<CollegeGroup>>? future;
  final VoidCallback onRetry;
  final ValueChanged<CollegeGroup> onConfirm;

  @override
  State<_GroupSlide> createState() => _GroupSlideState();
}

class _GroupSlideState extends State<_GroupSlide> {
  String _query = '';
  CollegeGroup? _selected;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SlideHeading(
            step: 2,
            title: 'Выберите вашу группу',
            subtitle: 'Расписание подтянем с сайта колледжа. '
                'Группу можно поменять в настройках.',
          ),
          const SizedBox(height: 16),
          TextField(
            textCapitalization: TextCapitalization.characters,
            style: inter(size: 13.5),
            onChanged: (value) =>
                setState(() => _query = value.trim().toLowerCase()),
            decoration: const InputDecoration(
              hintText: 'Поиск: ОМ-26',
              prefixIcon: Icon(Icons.search_rounded, size: 19),
              isDense: true,
              contentPadding: EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 15,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: FutureBuilder<List<CollegeGroup>>(
              future: widget.future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const _Loader(message: 'Получаю список групп…');
                }
                if (snapshot.hasError) {
                  return _LoadError(
                    message: snapshot.error.toString(),
                    onRetry: widget.onRetry,
                  );
                }
                final groups = snapshot.data ?? const <CollegeGroup>[];
                final filtered = _query.isEmpty
                    ? groups
                    : groups
                          .where(
                            (group) =>
                                group.name.toLowerCase().contains(_query),
                          )
                          .toList();

                if (filtered.isEmpty) {
                  return Center(
                    child: Text(
                      'Ничего не нашли.\nПопробуйте, например, «ОМ».',
                      textAlign: TextAlign.center,
                      style: inter(size: 12, height: 1.5, color: kTextMuted),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.only(bottom: 4),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 7),
                  itemBuilder: (context, index) {
                    final group = filtered[index];
                    return _GroupTile(
                      group: group,
                      accent: accent,
                      selected: group.id == _selected?.id,
                      onTap: () => setState(() => _selected = group),
                    );
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _selected == null
                  ? null
                  : () => widget.onConfirm(_selected!),
              child: const Text('Подтвердить'),
            ),
          ),
        ],
      ),
    );
  }
}

class _GroupTile extends StatelessWidget {
  const _GroupTile({
    required this.group,
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  final CollegeGroup group;
  final Color accent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final details = [
      '${group.course} курс',
      if (group.study.isNotEmpty) group.study.toLowerCase(),
    ].join(' · ');

    return GlassCard(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(14, 11, 12, 11),
      tint: selected ? accent : null,
      onTap: onTap,
      child: Row(
        children: [
          SoftIcon(
            Icons.groups_2_rounded,
            color: selected ? accent : kTextSecondary,
            size: 36,
            iconSize: 18,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  group.displayName,
                  style: inter(size: 14, weight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(details, style: inter(size: 10.5, color: kTextMuted)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected ? accent : Colors.transparent,
              border: Border.all(
                color: selected
                    ? accent
                    : Colors.white.withValues(alpha: 0.22),
                width: 1.4,
              ),
            ),
            child: selected
                ? const Icon(Icons.check_rounded, size: 14, color: kOnAccent)
                : null,
          ),
        ],
      ),
    );
  }
}

/// Шаг 3. Системное разрешение на уведомления.
class _NotifySlide extends StatelessWidget {
  const _NotifySlide({
    required this.busy,
    required this.onAllow,
    required this.onSkip,
  });

  final bool busy;
  final VoidCallback onAllow;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SlideHeading(
            step: 3,
            title: 'Разрешите уведомления',
            subtitle: 'Чтобы не пропускать изменения в расписании, '
                'разрешите отправку уведомлений.',
          ),
          Expanded(
            child: Center(
              child: _PulseIcon(
                icon: Icons.notifications_active_rounded,
                accent: accent,
              ),
            ),
          ),
          Text(
            'Android покажет системное окно — это нормально. '
            'Отказаться можно в любой момент в настройках.',
            style: inter(size: 11, height: 1.5, color: kTextMuted),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: busy ? null : onAllow,
              child: busy
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: kOnAccent,
                      ),
                    )
                  : const Text('Разрешить'),
            ),
          ),
          const SizedBox(height: 2),
          Center(
            child: TextButton(
              onPressed: busy ? null : onSkip,
              child: const Text('Не сейчас'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Шаг 4. Финал.
class _FinishSlide extends StatelessWidget {
  const _FinishSlide({
    required this.groupName,
    required this.finishing,
    required this.onFinish,
  });

  final String? groupName;
  final bool finishing;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SlideHeading(
            step: 4,
            title: 'Всё готово!',
            subtitle: 'Настройка завершена. Пары, звонки и виджет уже ждут.',
          ),
          Expanded(
            child: Center(
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: 1),
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeOutBack,
                builder: (context, value, child) => Opacity(
                  opacity: value.clamp(0.0, 1.0).toDouble(),
                  child: Transform.scale(
                    scale: 0.86 + 0.14 * value,
                    child: child,
                  ),
                ),
                child: _PulseIcon(
                  icon: Icons.check_rounded,
                  accent: accent,
                  size: 148,
                ),
              ),
            ),
          ),
          if (groupName != null) ...[
            GlassCard(
              radius: 20,
              padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
              child: Row(
                children: [
                  SoftIcon(Icons.school_rounded, color: accent, size: 38),
                  const SizedBox(width: 12),
                  Text(
                    'Ваша группа',
                    style: inter(size: 12.5, color: kTextSecondary),
                  ),
                  const Spacer(),
                  Text(
                    groupName!,
                    style: inter(size: 14, weight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: finishing ? null : onFinish,
              child: finishing
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: kOnAccent,
                      ),
                    )
                  : const Text('Завершить настройку'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Круглая иконка с мягким свечением — общий элемент шагов 3 и 4.
class _PulseIcon extends StatelessWidget {
  const _PulseIcon({
    required this.icon,
    required this.accent,
    this.size = 132,
  });

  final IconData icon;
  final Color accent;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            accent.withValues(alpha: 0.28),
            accent.withValues(alpha: 0.04),
          ],
        ),
        border: Border.all(color: accent.withValues(alpha: 0.30)),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.20),
            blurRadius: 40,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Center(
        child: Container(
          width: size * 0.58,
          height: size * 0.58,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: accent.withValues(alpha: 0.16),
            border: Border.all(color: accent.withValues(alpha: 0.40)),
          ),
          child: Icon(icon, size: size * 0.28, color: accent),
        ),
      ),
    );
  }
}

class _Loader extends StatelessWidget {
  const _Loader({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(height: 14),
          Text(message, style: inter(size: 12, color: kTextMuted)),
        ],
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SoftIcon(
            Icons.cloud_off_rounded,
            color: Color(0xFFF0A36B),
            size: 54,
            iconSize: 24,
          ),
          const SizedBox(height: 14),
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
            style: inter(size: 11, height: 1.4, color: kTextMuted),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 17),
            label: const Text('Повторить'),
          ),
        ],
      ),
    );
  }
}

/// Пагинация точками: активная растягивается и подсвечивается акцентом.
class _PageDots extends StatelessWidget {
  const _PageDots({
    required this.controller,
    required this.count,
    required this.accent,
  });

  final PageController controller;
  final int count;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final page = controller.hasClients &&
                controller.position.hasContentDimensions
            ? controller.page ?? 0
            : 0.0;
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var index = 0; index < count; index++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3.5),
                child: _Dot(
                  active: (1 - (page - index).abs()).clamp(0.0, 1.0).toDouble(),
                  accent: accent,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.active, required this.accent});

  final double active;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final t = Curves.easeOutCubic.transform(
      active.clamp(0.0, 1.0).toDouble(),
    );
    return Container(
      width: 7 + 19 * t,
      height: 7,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        color: Color.lerp(Colors.white.withValues(alpha: 0.22), accent, t),
        boxShadow: [
          if (t > 0.05)
            BoxShadow(
              color: accent.withValues(alpha: 0.45 * t),
              blurRadius: 10,
              spreadRadius: 1,
            ),
        ],
      ),
    );
  }
}
