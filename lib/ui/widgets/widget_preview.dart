import 'dart:ui';

import 'package:flutter/material.dart';

import '../../models/schedule.dart';
import '../../theme/app_theme.dart';
import '../../utils/date_ru.dart';
import '../../utils/schedule_math.dart';

/// Живой предпросмотр домашнего виджета — один в один с нативной версией.
class WidgetPreview extends StatelessWidget {
  const WidgetPreview({
    super.key,
    required this.schedule,
    required this.settings,
    required this.now,
    this.appearance = const AppearanceSettings(),
  });

  final Schedule schedule;
  final WidgetSettings settings;
  final AppearanceSettings appearance;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final snapshot = ScheduleMath.snapshot(now, schedule);
    final header = snapshot.current ?? snapshot.next;
    final after = snapshot.current != null
        ? snapshot.next
        : snapshot.afterNext;
    // Превью должно совпадать с нативным виджетом: берём цвет из настроек
    // виджета, а не из темы приложения.
    final accent = Color(settings.accent);
    final textScale = switch (settings.textSize) {
      0 => 0.92,
      2 => 1.1,
      _ => 1.0,
    };

    final hsl = HSLColor.fromColor(accent);
    final light = hsl
        .withLightness((hsl.lightness + 0.18).clamp(0.0, 0.86))
        .withSaturation((hsl.saturation + 0.08).clamp(0.0, 0.95))
        .toColor();
    final deep = hsl
        .withLightness((hsl.lightness * 0.32).clamp(0.06, 0.24))
        .withSaturation((hsl.saturation * 0.9).clamp(0.0, 0.9))
        .toColor();

    final dayLabel = header == null
        ? ''
        : sameDay(header.start, now)
        ? '${kWeekdaysShort[header.start.weekday - 1]} · ${shortDate(header.start)}'
        : sameDay(header.start, now.add(const Duration(days: 1)))
        ? 'ЗАВТРА · ${header.bell.startLabel}'
        : '${kWeekdaysShort[header.start.weekday - 1]} · '
            '${shortDate(header.start)}';

    final chip = _chip(snapshot, now);
    final nowTitle = snapshot.current?.lesson.subject ?? 'Свободное время';
    final nowSubtitle = snapshot.current != null
        ? 'до ${snapshot.current!.bell.endLabel}'
        : 'Занятий сейчас нет';

    return AspectRatio(
      aspectRatio: 1.92,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scale = (constraints.maxWidth / 340).clamp(0.82, 1.2);
          double s(double value) => value * scale * textScale;
          return Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28 * scale),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.22),
              ),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [light, accent, deep],
                stops: const [0, 0.48, 1],
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.42),
                  blurRadius: 34,
                  offset: const Offset(0, 18),
                ),
                BoxShadow(
                  color: accent.withValues(alpha: 0.26),
                  blurRadius: 44,
                  spreadRadius: -12,
                  offset: const Offset(0, 14),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28 * scale),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Positioned(
                    top: -70 * scale,
                    right: -30 * scale,
                    child: _Orb(
                      color: Colors.white.withValues(alpha: 0.28),
                      size: 190 * scale,
                    ),
                  ),
                  Positioned(
                    bottom: -90 * scale,
                    left: -50 * scale,
                    child: _Orb(
                      color: deep.withValues(alpha: 0.65),
                      size: 220 * scale,
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.all(14 * scale),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          flex: settings.showNowNext ? 58 : 100,
                          child: _LeftColumn(
                            headerLabel: snapshot.current != null
                                ? 'СЕЙЧАС ИДЁТ'
                                : 'СЛЕДУЮЩАЯ ПАРА',
                            dayLabel: settings.showDate ? dayLabel : '',
                            subject: header?.lesson.subject ?? 'Пар нет',
                            meta: header == null
                                ? 'Свободный день'
                                : header.lesson.room.isEmpty
                                ? header.lesson.kind.label
                                : '${header.lesson.kind.label} · '
                                    'ауд. ${header.lesson.room}',
                            timeStart: header?.bell.startLabel ?? '—',
                            timeEnd: header?.bell.endLabel ?? '',
                            chip: chip,
                            s: s,
                          ),
                        ),
                        if (settings.showNowNext) ...[
                          SizedBox(width: 10 * scale),
                          Expanded(
                            flex: 42,
                            child: _NowNextPanel(
                              nowTitle: nowTitle,
                              nowSubtitle: nowSubtitle,
                              afterSubject: after?.lesson.subject ?? '—',
                              afterTime: after == null
                                  ? ''
                                  : '${after.bell.startLabel} — '
                                      '${after.bell.endLabel}',
                              showDots: settings.showWeekDots,
                              todayIndex: now.weekday - 1,
                              hasLessons: [
                                for (var day = 1; day <= 7; day++)
                                  schedule
                                      .lessonsFor(day, on: now)
                                      .isNotEmpty,
                              ],
                              liquid: settings.liquidGlass,
                              s: s,
                              accent: accent,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  String _chip(ScheduleSnapshot snapshot, DateTime now) {
    if (snapshot.current != null) {
      final left = snapshot.current!.minutesLeft(now).clamp(0, 600);
      return 'ещё $left ${pluralMinutes(left)}';
    }
    final next = snapshot.next;
    if (next == null) return 'свободный день';
    final minutes = next.minutesUntil(now);
    if (sameDay(next.start, now) && minutes <= 180) {
      return 'через $minutes ${pluralMinutes(minutes)}';
    }
    if (sameDay(next.start, now)) {
      return 'сегодня в ${next.bell.startLabel}';
    }
    if (sameDay(next.start, now.add(const Duration(days: 1)))) {
      return 'завтра в ${next.bell.startLabel}';
    }
    return '${kWeekdaysShort[next.start.weekday - 1]}, '
        '${shortDate(next.start)}';
  }

  static bool sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class _LeftColumn extends StatelessWidget {
  const _LeftColumn({
    required this.headerLabel,
    required this.dayLabel,
    required this.subject,
    required this.meta,
    required this.timeStart,
    required this.timeEnd,
    required this.chip,
    required this.s,
  });

  final String headerLabel;
  final String dayLabel;
  final String subject;
  final String meta;
  final String timeStart;
  final String timeEnd;
  final String chip;
  final double Function(double) s;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: s(5),
              height: s(5),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.82),
                shape: BoxShape.circle,
              ),
            ),
            SizedBox(width: s(6)),
            Expanded(
              child: Text(
                headerLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: inter(
                  size: s(8.6),
                  weight: FontWeight.w600,
                  letterSpacing: 1.15,
                  color: Colors.white.withValues(alpha: 0.78),
                ),
              ),
            ),
          ],
        ),
        if (dayLabel.isNotEmpty) ...[
          SizedBox(height: s(3)),
          Text(
            dayLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: inter(
              size: s(9.6),
              weight: FontWeight.w500,
              color: Colors.white.withValues(alpha: 0.92),
            ),
          ),
        ],
        SizedBox(height: s(9)),
        Row(
          children: [
            Container(
              width: s(31),
              height: s(31),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(s(9)),
                color: Colors.white.withValues(alpha: 0.18),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.22),
                ),
              ),
              child: Text(
                initials(subject),
                style: inter(
                  size: s(11),
                  weight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
            SizedBox(width: s(8)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    subject,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: inter(
                      size: s(12.6),
                      weight: FontWeight.w600,
                      color: Colors.white,
                      height: 1.15,
                    ),
                  ),
                  SizedBox(height: s(1.5)),
                  Text(
                    meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: inter(
                      size: s(8.6),
                      weight: FontWeight.w400,
                      color: Colors.white.withValues(alpha: 0.68),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const Spacer(),
        Text(
          timeEnd.isEmpty ? timeStart : '$timeStart — $timeEnd',
          maxLines: 1,
          style: inter(
            size: s(18.5),
            weight: FontWeight.w600,
            color: Colors.white,
            height: 1,
            letterSpacing: -0.2,
          ).copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        SizedBox(height: s(7)),
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: s(9),
            vertical: s(4.5),
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(s(20)),
            color: Colors.white.withValues(alpha: 0.16),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.16),
            ),
          ),
          child: Text(
            chip,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: inter(
              size: s(9.2),
              weight: FontWeight.w500,
              color: Colors.white.withValues(alpha: 0.92),
            ),
          ),
        ),
      ],
    );
  }
}

class _NowNextPanel extends StatelessWidget {
  const _NowNextPanel({
    required this.nowTitle,
    required this.nowSubtitle,
    required this.afterSubject,
    required this.afterTime,
    required this.showDots,
    required this.todayIndex,
    required this.hasLessons,
    required this.liquid,
    required this.s,
    required this.accent,
  });

  final String nowTitle;
  final String nowSubtitle;
  final String afterSubject;
  final String afterTime;
  final bool showDots;
  final int todayIndex;
  final List<bool> hasLessons;
  final bool liquid;
  final double Function(double) s;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: EdgeInsets.fromLTRB(s(10), s(10), s(10), s(9)),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(s(18)),
        color: Colors.white.withValues(alpha: liquid ? 0.10 : 0.14),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.20),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _MiniLabel('СЕЙЧАС', accent: accent, s: s),
          SizedBox(height: s(4)),
          Text(
            nowTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: inter(
              size: s(11.2),
              weight: FontWeight.w600,
              color: Colors.white,
              height: 1.15,
            ),
          ),
          SizedBox(height: s(2)),
          Text(
            nowSubtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: inter(
              size: s(8.2),
              height: 1.3,
              color: Colors.white.withValues(alpha: 0.62),
            ),
          ),
          SizedBox(height: s(7)),
          Divider(
            height: 1,
            color: Colors.white.withValues(alpha: 0.14),
          ),
          SizedBox(height: s(7)),
          _MiniLabel('ДАЛЬШЕ', accent: accent, s: s),
          SizedBox(height: s(3)),
          Text(
            afterSubject,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: inter(
              size: s(10.2),
              weight: FontWeight.w500,
              color: Colors.white.withValues(alpha: 0.94),
            ),
          ),
          if (afterTime.isNotEmpty) ...[
            SizedBox(height: s(1.5)),
            Text(
              afterTime,
              maxLines: 1,
              style: inter(
                size: s(8.2),
                color: Colors.white.withValues(alpha: 0.6),
              ).copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
          const Spacer(),
          if (showDots)
            Row(
              children: [
                for (var index = 0; index < 7; index++)
                  Expanded(
                    child: Container(
                      height: s(3),
                      margin: EdgeInsets.only(right: index == 6 ? 0 : s(2.5)),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(3),
                        color: index == todayIndex
                            ? Colors.white.withValues(alpha: 0.9)
                            : hasLessons[index]
                            ? Colors.white.withValues(alpha: 0.34)
                            : Colors.white.withValues(alpha: 0.14),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );

    if (!liquid) return content;
    return ClipRRect(
      borderRadius: BorderRadius.circular(s(18)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: content,
      ),
    );
  }
}

class _MiniLabel extends StatelessWidget {
  const _MiniLabel(this.text, {required this.accent, required this.s});

  final String text;
  final Color accent;
  final double Function(double) s;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: s(4.2),
          height: s(4.2),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.85),
            shape: BoxShape.circle,
          ),
        ),
        SizedBox(width: s(4.5)),
        Text(
          text,
          style: inter(
            size: s(7.2),
            weight: FontWeight.w600,
            letterSpacing: 0.9,
            color: Colors.white.withValues(alpha: 0.66),
          ),
        ),
      ],
    );
  }
}

class _Orb extends StatelessWidget {
  const _Orb({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color, color.withValues(alpha: 0)],
        ),
      ),
    );
  }
}
