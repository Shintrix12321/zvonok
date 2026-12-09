import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';

import '../../app.dart';
import '../../theme/app_theme.dart';
import '../../utils/date_ru.dart';
import '../../utils/schedule_math.dart';
import '../widgets/chrome.dart';
import '../widgets/glass_card.dart';

class OverviewScreen extends StatelessWidget {
  const OverviewScreen({super.key, required this.onAddLesson});

  final VoidCallback onAddLesson;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final stats = ScheduleStats.fromSchedule(state.schedule);
    final accent = Theme.of(context).colorScheme.primary;
    final maxCount = stats.maxPerDay == 0 ? 1 : stats.maxPerDay;
    final freeDays = stats.freeDays.isEmpty
        ? 'нет'
        : stats.freeDays.map((day) => kWeekdaysShort[day - 1]).join(', ');
    final busiest = stats.busiestWeekday == null
        ? '—'
        : kWeekdaysShort[stats.busiestWeekday! - 1];

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 130),
      children: [
        Entrance(
          index: 0,
          child: ScreenHeader(
            title: 'Обзор',
            subtitle: 'Коротко о нагрузке и свободном времени',
            trailing: FlakeHint(),
          ),
        ),
        const SizedBox(height: 18),
        Entrance(
          index: 1,
          child: Row(
            children: [
              Expanded(
                child: _StatCard(
                  value: '${stats.totalLessons}',
                  label: 'занятий',
                  accent: accent,
                  index: 0,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatCard(
                  value: _hoursValue(stats.totalMinutes),
                  label: 'учёбы',
                  accent: accent,
                  index: 1,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatCard(
                  value: '${stats.maxPerDay}',
                  label: 'макс. за день',
                  accent: accent,
                  index: 2,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Entrance(
          index: 2,
          child: GlassCard(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'ЗАНЯТИЯ ПО ДНЯМ',
                        style: inter(
                          size: 9.5,
                          weight: FontWeight.w600,
                          letterSpacing: 1.6,
                          color: kTextMuted,
                        ),
                      ),
                    ),
                    Text(
                      '${stats.totalLessons} '
                      '${pluralLessons(stats.totalLessons)} в неделю',
                      style: inter(size: 10, color: kTextMuted),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                for (var index = 0; index < stats.loads.length; index++)
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: index == stats.loads.length - 1 ? 0 : 10,
                    ),
                    child: _LoadRow(
                      day: stats.loads[index],
                      max: maxCount,
                      accent: accent,
                      index: index,
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Entrance(
          index: 3,
          child: GlassCard(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Column(
              children: [
                _FactRow(
                  icon: Icons.spa_rounded,
                  title: 'Свободные дни: $freeDays',
                  subtitle: stats.freeDays.isEmpty
                      ? 'Учёба каждый день — береги силы'
                      : 'Можно выдохнуть и не ставить будильник',
                  accent: const Color(0xFF8AD9C0),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Divider(
                    height: 1,
                    color: Colors.white.withValues(alpha: 0.07),
                  ),
                ),
                _FactRow(
                  icon: Icons.bolt_rounded,
                  title: 'Самый загруженный день: $busiest',
                  subtitle: stats.maxPerDay == 0
                      ? 'На этой неделе пар пока нет'
                      : '${stats.maxPerDay} '
                            '${pluralLessons(stats.maxPerDay)} — '
                            'лучше лечь пораньше',
                  accent: accent,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        Entrance(
          index: 4,
          child: FilledButton.icon(
            onPressed: onAddLesson,
            icon: const Icon(Icons.tune_rounded, size: 20),
            label: const Text('Изменить группу или преподавателя'),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Статистика считается по текущему расписанию с сайта колледжа. '
          'Обновляется автоматически каждую минуту.',
          textAlign: TextAlign.center,
          style: inter(size: 10.5, height: 1.5, color: kTextMuted),
        ),
      ],
    );
  }

  static String _hoursValue(int minutes) {
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    if (rest == 0) return '${hours}ч';
    return '${hours}ч ${rest}м';
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.value,
    required this.label,
    required this.accent,
    required this.index,
  });

  final String value;
  final String label;
  final Color accent;
  final int index;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 12, 13),
      radius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: inter(
                size: 22,
                weight: FontWeight.w600,
                height: 1,
                letterSpacing: -0.5,
                color: index == 2 ? accent : kTextPrimary,
              ).copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 7),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: inter(size: 9.5, color: kTextMuted),
          ),
        ],
      ),
    );
  }
}

class _LoadRow extends StatelessWidget {
  const _LoadRow({
    required this.day,
    required this.max,
    required this.accent,
    required this.index,
  });

  final DayLoad day;
  final int max;
  final Color accent;
  final int index;

  @override
  Widget build(BuildContext context) {
    final fraction = day.count / max;
    return Row(
      children: [
        SizedBox(
          width: 24,
          child: Text(
            kWeekdaysShort[day.weekday - 1],
            style: inter(
              size: 10.5,
              weight: FontWeight.w500,
              color: day.count == 0 ? kTextMuted : kTextSecondary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 9,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ColoredBox(
                      color: Colors.white.withValues(alpha: 0.055),
                    ),
                  ),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: fraction),
                    duration: Duration(milliseconds: 650 + index * 55),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, _) {
                      return FractionallySizedBox(
                        widthFactor: value,
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(6),
                            gradient: LinearGradient(
                              colors: [
                                Color.lerp(
                                  const Color(0xFFE2B45C),
                                  accent,
                                  index / 6,
                                )!,
                                Color.lerp(
                                  accent,
                                  const Color(0xFF7FB0FF),
                                  0.75,
                                )!,
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 16,
          child: Text(
            '${day.count}',
            textAlign: TextAlign.right,
            style: inter(
              size: 11.5,
              weight: FontWeight.w600,
              color: day.count == 0 ? kTextMuted : kTextPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _FactRow extends StatelessWidget {
  const _FactRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SoftIcon(icon, color: accent, size: 38, iconSize: 18),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: inter(size: 13, weight: FontWeight.w500),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: inter(size: 10.5, height: 1.35, color: kTextMuted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
