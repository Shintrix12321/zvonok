import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';

import '../../app.dart';
import '../../models/schedule.dart';
import '../../services/college_api.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/date_ru.dart';
import '../../utils/schedule_math.dart';
import '../widgets/chrome.dart';
import '../widgets/glass_card.dart';
import 'group_picker_screen.dart';

class ScheduleScreen extends StatelessWidget {
  const ScheduleScreen({super.key, required this.onOpenWidget});

  final VoidCallback onOpenWidget;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return ValueListenableBuilder<DateTime>(
      valueListenable: state.clock,
      builder: (context, now, _) => _build(context, state, now),
    );
  }

  Widget _build(BuildContext context, AppState state, DateTime now) {
    final accent = Theme.of(context).colorScheme.primary;
    final selectedWeekday = state.selectedWeekday;
    final selectedDate = state.selectedDate;
    final lessons = state.schedule.lessonsFor(
      selectedWeekday,
      on: selectedDate,
    );
    final moments = ScheduleMath.forDay(selectedDate, state.schedule);
    final snapshot = ScheduleMath.snapshot(now, state.schedule);
    final isToday =
        selectedWeekday == now.weekday && state.weekOffset == 0;
    String? live;
    if (isToday) {
      if (snapshot.current != null) {
        live = 'Сейчас идёт · ${snapshot.current!.lesson.subject} · '
            'до ${snapshot.current!.bell.endLabel}';
      } else if (snapshot.next != null &&
          sameDate(snapshot.next!.start, now)) {
        live = 'Дальше · ${snapshot.next!.lesson.subject} · '
            '${snapshot.next!.bell.startLabel}';
      } else if (lessons.isNotEmpty) {
        live = 'На сегодня пар больше нет';
      }
    }
    final nowWeek = state.schedule.weekFor(now);
    final startLabel = lessons.isEmpty
        ? null
        : state.schedule.bellFor(lessons.first.slot)?.startLabel;
    final endLabel = lessons.isEmpty
        ? null
        : state.schedule.bellFor(lessons.last.slot)?.endLabel;

    return RefreshIndicator(
      color: accent,
      backgroundColor: const Color(0xFF12202B),
      onRefresh: () => state.refreshSchedule(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 130),
        children: [
          Entrance(
            index: 0,
            child: ScreenHeader(
              title: 'Расписание',
              subtitle: state.hasGroup
                  ? 'гр. ${state.schedule.groupName} · '
                        '${state.schedule.weekLabel(selectedDate)}'
                  : 'Подключи группу',              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  HeaderButton(
                    icon: state.syncing
                        ? Icons.cloud_sync_rounded
                        : Icons.search_rounded,
                    tooltip: state.syncing
                        ? 'Обновляю с сайта…'
                        : 'Найти другую группу',
                    onTap: state.syncing
                        ? () {}
                        : () => _openGroupPicker(context),
                  ),
                  const SizedBox(width: 8),
                  HeaderButton(
                    icon: Icons.today_rounded,
                    tooltip: 'К сегодняшнему дню',
                    onTap: () => state.selectWeekday(now.weekday, weekOffset: 0),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (state.hasGroup)
            Entrance(
              index: 1,
              child: _WeekSwitcher(
                value: selectedDate,
                week: nowWeek,
                onChanged: (nextWeek) => state.selectWeekday(
                  selectedWeekday,
                  weekOffset: nextWeek * 7,
                ),
              ),
          ),
          if (!state.hasGroup) ...[
            const SizedBox(height: 14),
            Entrance(
              index: 1,
              child: _ConnectCard(
                onTap: () => _openGroupPicker(context),
              ),
            ),
          ],
          if (state.syncError != null && state.hasGroup) ...[
            const SizedBox(height: 12),
            _SyncErrorBanner(
              message: state.syncError!,
              onRetry: state.syncing ? null : () => state.refreshSchedule(),
            ),
          ],
          const SizedBox(height: 18),
          Entrance(
            index: 1,
            child: _DaySummary(
              date: selectedDate,
              count: lessons.length,
              start: startLabel,
              end: endLabel,
              isToday: isToday,
              live: live,
              progress: isToday ? _dayProgress(now, moments) : 0,
            ),
          ),
          const SizedBox(height: 16),
          Entrance(
            index: 2,
            child: _WeekStrip(
              now: now,
              selected: selectedWeekday,
              lessons: state.schedule,
              onSelect: state.selectWeekday,
              offset: state.weekOffset,
            ),
          ),
        const SizedBox(height: 16),
        Entrance(
          index: 3,
          child: Row(
            children: [
              Expanded(
                flex: 6,
                child: SizedBox(
                  height: 52,
                  child: FilledButton.icon(
                    onPressed: () => _openGroupPicker(context),
                    icon: const Icon(Icons.groups_2_rounded, size: 20),
                    label: const Text('Группа'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: kOnAccent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 5,
                child: GlassCard(
                  padding: EdgeInsets.zero,
                  radius: 18,
                  onTap: () => _openTeacherSearch(context),
                  child: SizedBox(
                    height: 52,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.person_search_rounded,
                          size: 18,
                          color: kTextSecondary,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          'Преподы',
                          style: inter(
                            size: 12.5,
                            weight: FontWeight.w500,
                            color: kTextSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 52,
                height: 52,
                child: GlassCard(
                  padding: EdgeInsets.zero,
                  radius: 18,
                  onTap: () => _syncNow(context),
                  child: Icon(
                    state.syncing
                        ? Icons.cloud_sync_rounded
                        : Icons.cloud_download_rounded,
                    color: state.syncing
                        ? Theme.of(context).colorScheme.primary
                        : kTextSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        SectionLabel(
          'Занятия · ${lessons.length}',
          trailing: lessons.isEmpty
              ? null
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.schedule_rounded,
                      size: 12,
                      color: kTextMuted,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '$startLabel — $endLabel',
                      style: inter(
                        size: 10.5,
                        weight: FontWeight.w500,
                        color: kTextMuted,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ],
                ),
        ),
        if (lessons.isEmpty)
          const Entrance(index: 4, child: _EmptyDay())
        else
          for (var index = 0; index < moments.length; index++)
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Entrance(
                index: 4 + index,
                child: _LessonTile(
                  moment: moments[index],
                  today: isToday,
                  now: now,
                  onTap: () => _showLessonInfo(context, moments[index]),
                ),
              ),
            ),
      ],
      ),
    );
  }

  double _dayProgress(DateTime now, List<LessonMoment> moments) {
    if (moments.isEmpty) return 0;
    final start = moments.first.start;
    final end = moments.last.end;
    final total = end.difference(start).inMinutes;
    if (total <= 0) return 0;
    final passed = now.difference(start).inMinutes;
    return (passed / total).clamp(0.0, 1.0);
  }

  void _showLessonInfo(BuildContext context, LessonMoment moment) {
    final lesson = moment.lesson;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      useSafeArea: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: GlassCard(
          radius: 26,
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(9),
                      color: Colors.white.withValues(alpha: 0.07),
                    ),
                    child: Text(
                      '${moment.bell.startLabel} — ${moment.bell.endLabel}',
                      style: inter(size: 11, weight: FontWeight.w600),
                    ),
                  ),
                  const Spacer(),
                  if (moment.isNow(DateTime.now()))
                    AccentPill(
                      text: 'сейчас',
                      icon: Icons.graphic_eq_rounded,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                lesson.subject,
                style: inter(size: 20, weight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Text(
                [
                  if (lesson.kind.label.isNotEmpty) lesson.kind.label,
                  if (lesson.room.isNotEmpty) 'ауд. ${lesson.room}',
                  if (lesson.subgroup != null) lesson.subgroupLabel,
                ].join(' · '),
                style: inter(size: 12, color: kTextMuted),
              ),
              if (lesson.teacher.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  lesson.teacher,
                  style: inter(size: 13, weight: FontWeight.w500),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openGroupPicker(BuildContext context) async {
    final picked = await Navigator.of(context).push<CollegeGroup>(
      MaterialPageRoute<CollegeGroup>(
        builder: (_) => const GroupPickerScreen(),
      ),
    );
    if (picked == null || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Гр. ${picked.name} выбрана — загружаю расписание'),
      ),
    );
  }

  Future<void> _syncNow(BuildContext context) async {
    final state = AppScope.of(context);
    final ok = await state.refreshSchedule();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Расписание обновлено с сайта колледжа'
              : state.syncError ?? 'Не удалось обновить расписание',
        ),
      ),
    );
  }

  Future<void> _openTeacherSearch(BuildContext context) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const GroupPickerScreen(showTeachers: true),
      ),
    );
  }
}

class _DaySummary extends StatelessWidget {
  const _DaySummary({
    required this.date,
    required this.count,
    required this.start,
    required this.end,
    required this.isToday,
    required this.live,
    required this.progress,
  });

  final DateTime date;
  final int count;
  final String? start;
  final String? end;
  final bool isToday;
  final String? live;
  final double? progress;
  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(18, 18, 16, 18),
      glow: accent,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isToday ? 'ТВОЙ УЧЕБНЫЙ ДЕНЬ' : 'ВЫБРАННЫЙ ДЕНЬ',
                  style: inter(
                    size: 9.5,
                    weight: FontWeight.w600,
                    letterSpacing: 1.6,
                    color: kTextMuted,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  fullDate(date),
                  style: inter(
                    size: 22,
                    weight: FontWeight.w600,
                    height: 1.15,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 7),
                Row(
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 13,
                      color: kTextMuted,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      count == 0
                          ? 'Занятий нет'
                          : '$start — $end',
                      style: inter(
                        size: 12,
                        weight: FontWeight.w500,
                        color: kTextSecondary,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
                if (live != null && count > 0) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: accent,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: accent.withValues(alpha: 0.6),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 7),
                      Flexible(
                        child: Text(
                          live!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: inter(
                            size: 11,
                            weight: FontWeight.w500,
                            color: kTextSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          _CountBadge(count: count, accent: accent, progress: progress),
        ],
      ),
    );
  }
}

/// Круг «сколько пар» справа в карточке дня: дуга — прогресс дня.
class _CountBadge extends StatelessWidget {
  const _CountBadge({
    required this.count,
    required this.accent,
    required this.progress,
  });

  final int count;
  final Color accent;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 62,
      height: 62,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: 0.28),
                  blurRadius: 18,
                  spreadRadius: 1,
                ),
              ],
            ),
          ),
          SizedBox(
            width: 58,
            height: 58,
            child: CircularProgressIndicator(
              value: progress ?? 0,
              strokeWidth: 2.6,
              backgroundColor: Colors.white.withValues(alpha: 0.07),
              color: accent,
              strokeCap: StrokeCap.round,
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$count',
                style: inter(
                  size: 21,
                  weight: FontWeight.w600,
                  color: kTextPrimary,
                  height: 1,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                count == 1 ? 'пара' : 'пар',
                style: inter(size: 8.5, color: kTextMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Переключатель «Эта неделя / Следующая» — как сегменты в макете.
class _WeekSwitcher extends StatelessWidget {
  const _WeekSwitcher({
    required this.value,
    required this.week,
    required this.onChanged,
  });

  final DateTime value;
  final int week;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    // value — дата выбранного дня: смещение кратно неделям.
    final current = value.difference(startOfWeek(DateTime.now())).inDays >= 7;
    final selectedIndex = current ? 1 : 0;
    return GlassCard(
      radius: 18,
      padding: const EdgeInsets.all(4),
      blur: 14,
      child: Row(
        children: [
          for (final option in const [(0, 'Эта неделя'), (1, 'Следующая')])
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(option.$1),
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    color: selectedIndex == option.$1
                        ? accent.withValues(alpha: 0.16)
                        : Colors.transparent,
                    border: Border.all(
                      color: selectedIndex == option.$1
                          ? accent.withValues(alpha: 0.3)
                          : Colors.transparent,
                    ),
                  ),
                  child: Text(
                    option.$2,
                    style: inter(
                      size: 12,
                      weight: selectedIndex == option.$1
                          ? FontWeight.w600
                          : FontWeight.w500,
                      color: selectedIndex == option.$1
                          ? accent
                          : kTextMuted,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _WeekStrip extends StatelessWidget {
  const _WeekStrip({
    required this.now,
    required this.selected,
    required this.lessons,
    required this.onSelect,
    this.offset = 0,
  });

  final DateTime now;
  final int selected;
  final Schedule lessons;
  final ValueChanged<int> onSelect;
  final int offset;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final weekStart = startOfWeek(now).add(Duration(days: offset));
    return Row(
      children: [
        for (var weekday = 1; weekday <= 7; weekday++)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: weekday == 7 ? 0 : 5),
              child: _DayChip(
                weekday: weekday,
                date: weekStart.add(Duration(days: weekday - 1)),
                selected: weekday == selected,
                today: weekday == now.weekday && offset == 0,
                count: lessons
                    .lessonsFor(
                      weekday,
                      on: weekStart.add(Duration(days: weekday - 1)),
                    )
                    .length,
                accent: accent,
                onTap: () => onSelect(weekday),
              ),
            ),
          ),
      ],
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({
    required this.weekday,
    required this.date,
    required this.selected,
    required this.today,
    required this.count,
    required this.accent,
    required this.onTap,
  });

  final int weekday;
  final DateTime date;
  final bool selected;
  final bool today;
  final int count;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? kOnAccent : kTextSecondary;
    return Semantics(
      button: true,
      selected: selected,
      label: '${kWeekdaysFull[weekday - 1]}, ${date.day}',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          height: 70,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(19),
            gradient: selected
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      accent,
                      Color.lerp(accent, const Color(0xFF0A2C34), 0.42)!,
                    ],
                  )
                : LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white.withValues(alpha: 0.06),
                      Colors.white.withValues(alpha: 0.02),
                    ],
                  ),
            border: Border.all(
              color: selected
                  ? Colors.white.withValues(alpha: 0.26)
                  : today
                  ? accent.withValues(alpha: 0.35)
                  : Colors.white.withValues(alpha: 0.07),
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.38),
                      blurRadius: 22,
                      offset: const Offset(0, 10),
                    ),
                  ]
                : null,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  kWeekdaysShort[weekday - 1].toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  softWrap: false,
                  style: inter(
                    size: 8,
                    weight: FontWeight.w600,
                    letterSpacing: 0.3,
                    color: selected
                        ? kOnAccent.withValues(alpha: 0.7)
                        : kTextMuted,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${date.day}',
                  style: inter(
                    size: 16,
                    weight: FontWeight.w600,
                    color: foreground,
                    height: 1,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  width: 4,
                  height: 4,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: count == 0
                        ? Colors.transparent
                        : selected
                        ? kOnAccent.withValues(alpha: 0.65)
                        : accent.withValues(alpha: 0.75),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LessonTile extends StatelessWidget {
  const _LessonTile({
    required this.moment,
    required this.today,
    required this.now,
    required this.onTap,
  });

  final LessonMoment moment;
  final bool today;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final isNow = today && moment.isNow(now);
    final isPast = today && moment.isPast(now);
    final kindColor = _kindColor(moment.lesson.kind, accent);
    final roomLine = [
      if (moment.lesson.room.isNotEmpty) 'ауд. ${moment.lesson.room}',
      moment.lesson.kind.label,
      if (moment.lesson.subgroup != null) moment.lesson.subgroupLabel,
    ].join(' · ');
    final teacherLine = moment.lesson.teacher.trim();
    final isSubgroup = moment.lesson.subgroup != null;
    final status = isNow
        ? 'идёт'
        : isPast
        ? 'прошла'
        : null;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          if (isSubgroup && !isPast)
            BoxShadow(
              color: Colors.white.withValues(alpha: 0.22),
              blurRadius: 20,
              spreadRadius: 1,
            ),
          if (isNow) ...[
            BoxShadow(
              color: accent.withValues(alpha: 0.34),
              blurRadius: 26,
              spreadRadius: 1,
            ),
            BoxShadow(
              color: accent.withValues(alpha: 0.14),
              blurRadius: 44,
              spreadRadius: 4,
            ),
          ],
        ],
      ),
      child: GlassCard(
        radius: 20,
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        tint: isNow ? accent : (isSubgroup ? Colors.white : null),
        borderOpacity: isNow
            ? 0.34
            : isSubgroup
            ? 0.32
            : 0.08,
        onTap: onTap,
        child: Opacity(
          opacity: isPast ? 0.46 : 1,
          child: Row(
            children: [
              SizedBox(
                width: 50,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      moment.bell.startLabel,
                      style: inter(
                        size: 13,
                        weight: FontWeight.w600,
                        color: isNow ? accent : kTextPrimary,
                        height: 1.1,
                      ).copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      moment.bell.endLabel,
                      style: inter(
                        size: 10.5,
                        weight: FontWeight.w400,
                        color: kTextMuted,
                        height: 1.1,
                      ).copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 2.5,
                height: 46,
                margin: const EdgeInsets.only(right: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      isPast
                          ? kTextMuted.withValues(alpha: 0.35)
                          : isNow
                          ? accent
                          : kindColor,
                      (isNow ? accent : kindColor).withValues(alpha: 0.18),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            moment.lesson.subject,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: inter(
                              size: 14.5,
                              weight: FontWeight.w500,
                              height: 1.15,
                              color: isPast ? kTextSecondary : kTextPrimary,
                            ),
                          ),
                        ),
                        if (isSubgroup && !isNow) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              color: Colors.white.withValues(alpha: 0.9),
                            ),
                            child: Text(
                              moment.lesson.subgroupLabel,
                              style: inter(
                                size: 9,
                                weight: FontWeight.w600,
                                color: kOnAccent,
                              ),
                            ),
                          ),
                        ],
                        if (isNow) ...[
                          const SizedBox(width: 6),
                          AccentPill(
                            text: 'сейчас',
                            icon: Icons.graphic_eq_rounded,
                            color: accent,
                          ),
                        ] else if (status != null) ...[
                          const SizedBox(width: 6),
                          Text(
                            status,
                            style: inter(
                              size: 9.5,
                              weight: FontWeight.w500,
                              color: kTextMuted.withValues(alpha: 0.8),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      roomLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: inter(
                        size: 11,
                        weight: FontWeight.w500,
                        color: isNow ? kTextSecondary : kTextMuted,
                      ),
                    ),
                    if (teacherLine.isNotEmpty) ...[
                      const SizedBox(height: 1),
                      Text(
                        teacherLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: inter(
                          size: 10.5,
                          color: kTextMuted.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: kTextMuted.withValues(alpha: 0.55),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _kindColor(LessonKind kind, Color accent) {
    return switch (kind) {
      LessonKind.lecture => const Color(0xFF8FB9FF),
      LessonKind.practice => accent,
      LessonKind.lab => const Color(0xFFC3A6FF),
      LessonKind.test => const Color(0xFFF0A36B),
      LessonKind.other => const Color(0xFF9AAEBE),
    };
  }
}

class _EmptyDay extends StatelessWidget {
  const _EmptyDay();

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return GlassCard(
      padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 22),
      child: Column(
        children: [
          Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  accent.withValues(alpha: 0.18),
                  accent.withValues(alpha: 0.02),
                ],
              ),
              border: Border.all(color: accent.withValues(alpha: 0.15)),
            ),
            child: Icon(Icons.ac_unit_rounded, color: accent, size: 26),
          ),
          const SizedBox(height: 14),
          Text(
            'Свободный день',
            style: inter(size: 16, weight: FontWeight.w600),
          ),
          const SizedBox(height: 5),
          Text(
            'Можно отдохнуть или добавить пары вручную.',
            textAlign: TextAlign.center,
            style: inter(size: 11.5, height: 1.5, color: kTextMuted),
          ),
          Text(
            'Расписание приходит с сайта колледжа — если пар нет, значит, '
            'их нет и в учебной части.',
            textAlign: TextAlign.center,
            style: inter(size: 11.5, height: 1.5, color: kTextMuted),
          ),
        ],
      ),
    );
  }
}

/// Карточка-приглашение подключить расписание с сайта колледжа.
class _ConnectCard extends StatelessWidget {
  const _ConnectCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return GlassCard(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      glow: accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SoftIcon(
                Icons.cloud_download_rounded,
                color: accent,
                size: 36,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  'Расписание с сайта колледжа',
                  style: inter(size: 15, weight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Выбери свою группу — приложение загрузит пары с ishnk.ru '
            'на верхнюю и нижнюю недели и будет обновлять их само.',
            style: inter(size: 11.5, height: 1.55, color: kTextMuted),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onTap,
              icon: const Icon(Icons.groups_2_rounded, size: 18),
              label: const Text('Выбрать группу'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 46),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SyncErrorBanner extends StatelessWidget {
  const _SyncErrorBanner({required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(14, 11, 10, 11),
      tint: kDanger,
      borderOpacity: 0.16,
      child: Row(
        children: [
          const Icon(Icons.cloud_off_rounded, size: 18, color: kDanger),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              message,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: inter(size: 11, height: 1.4, color: kTextSecondary),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 34),
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            child: const Text('Ещё раз'),
          ),
        ],
      ),
    );
  }
}