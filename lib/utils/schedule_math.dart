import '../models/schedule.dart';

/// Пара, привязанная к конкретной календарной дате.
class LessonMoment {
  const LessonMoment({
    required this.lesson,
    required this.bell,
    required this.start,
    required this.end,
  });

  final Lesson lesson;
  final Bell bell;
  final DateTime start;
  final DateTime end;

  bool isNow(DateTime now) => !now.isBefore(start) && now.isBefore(end);

  bool isPast(DateTime now) => !now.isBefore(end);

  int minutesUntil(DateTime now) => start.difference(now).inMinutes;

  int minutesLeft(DateTime now) => end.difference(now).inMinutes;
}

class ScheduleSnapshot {
  const ScheduleSnapshot({
    required this.now,
    this.current,
    this.next,
    this.afterNext,
  });

  final DateTime now;

  /// Пара, которая идёт прямо сейчас.
  final LessonMoment? current;

  /// Ближайшая пара, до которой ещё есть время.
  final LessonMoment? next;

  /// Пара после ближайшей — для блока «Дальше».
  final LessonMoment? afterNext;

  bool get isFree => current == null;

  int? get minutesToNext => next?.minutesUntil(now);
}

class ScheduleMath {
  const ScheduleMath._();

  static DateTime _momentFor(DateTime day, Bell bell) {
    return DateTime(
      day.year,
      day.month,
      day.day,
      bell.start ~/ 60,
      bell.start % 60,
    );
  }

  static LessonMoment? _lessonAt(
    DateTime day,
    Schedule schedule,
    Lesson lesson,
  ) {
    final bell = schedule.bellFor(lesson.slot);
    if (bell == null) return null;
    return LessonMoment(
      lesson: lesson,
      bell: bell,
      start: _momentFor(day, bell),
      end: _momentFor(day, bell).add(Duration(minutes: bell.end - bell.start)),
    );
  }

  /// Проходит по календарю вперёд и собирает ближайшие пары.
  static List<LessonMoment> upcoming(
    DateTime now,
    Schedule schedule, {
    int days = 8,
  }) {
    final result = <LessonMoment>[];
    final today = DateTime(now.year, now.month, now.day);
    for (var offset = 0; offset < days; offset++) {
      final day = today.add(Duration(days: offset));
      final moments = <LessonMoment>[];
      for (final lesson in schedule.lessonsFor(day.weekday, on: day)) {
        final moment = _lessonAt(day, schedule, lesson);
        if (moment != null) moments.add(moment);
      }
      moments.sort((a, b) => a.start.compareTo(b.start));
      for (final moment in moments) {
        if (moment.isNow(now) || moment.start.isAfter(now)) {
          result.add(moment);
        }
      }
    }
    return result;
  }

  static ScheduleSnapshot snapshot(DateTime now, Schedule schedule) {
    final moments = upcoming(now, schedule);
    LessonMoment? current;
    for (final moment in moments) {
      if (moment.isNow(now)) {
        current = moment;
        break;
      }
    }
    final future = moments.where((moment) => moment.start.isAfter(now)).toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    final next = future.isNotEmpty ? future.first : null;
    final afterNext = future.length > 1 ? future[1] : null;
    return ScheduleSnapshot(
      now: now,
      current: current,
      next: next,
      afterNext: afterNext,
    );
  }

  /// Пары выбранного дня, включая прошедшие.
  static List<LessonMoment> forDay(
    DateTime day,
    Schedule schedule,
  ) {
    final result = <LessonMoment>[];
    for (final lesson in schedule.lessonsFor(day.weekday, on: day)) {
      final moment = _lessonAt(day, schedule, lesson);
      if (moment != null) result.add(moment);
    }
    result.sort((a, b) => a.start.compareTo(b.start));
    return result;
  }

  /// Время окончания последней пары дня.
  static DateTime? lastLessonEnd(DateTime day, Schedule schedule) {
    final moments = forDay(day, schedule);
    if (moments.isEmpty) return null;
    return moments.last.end;
  }

  /// Ближайший учебный день, в котором есть пары (включая сегодня).
  static DateTime? nextStudyDay(DateTime from, Schedule schedule) {
    final today = DateTime(from.year, from.month, from.day);
    for (var offset = 0; offset < 14; offset++) {
      final day = today.add(Duration(days: offset));
      if (schedule.lessonsFor(day.weekday, on: day).isNotEmpty) return day;
    }
    return null;
  }
}

class DayLoad {
  const DayLoad({required this.weekday, required this.count});

  final int weekday;
  final int count;
}

class ScheduleStats {
  const ScheduleStats({
    required this.totalLessons,
    required this.totalMinutes,
    required this.maxPerDay,
    required this.freeDays,
    required this.busiestWeekday,
    required this.loads,
  });

  final int totalLessons;
  final int totalMinutes;
  final int maxPerDay;
  final List<int> freeDays;
  final int? busiestWeekday;
  final List<DayLoad> loads;

  static ScheduleStats fromSchedule(Schedule schedule, {DateTime? on}) {
    final date = on ?? DateTime.now();
    var total = 0;
    var minutes = 0;
    var maxCount = 0;
    int? busiest;
    final free = <int>[];
    final loads = <DayLoad>[];
    for (var weekday = 1; weekday <= 7; weekday++) {
      final lessons = schedule.lessonsFor(weekday, on: date);
      final count = lessons.length;
      loads.add(DayLoad(weekday: weekday, count: count));
      total += count;
      if (count > maxCount) {
        maxCount = count;
        busiest = weekday;
      }
      if (count == 0) free.add(weekday);
      for (final lesson in lessons) {
        final bell = schedule.bellFor(lesson.slot);
        minutes += bell == null ? 45 : bell.end - bell.start;
      }
    }
    return ScheduleStats(
      totalLessons: total,
      totalMinutes: minutes,
      maxPerDay: maxCount,
      freeDays: free,
      busiestWeekday: busiest,
      loads: loads,
    );
  }
}
