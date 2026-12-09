import '../models/schedule.dart';

const List<String> kWeekdaysShort = [
  'Пн',
  'Вт',
  'Ср',
  'Чт',
  'Пт',
  'Сб',
  'Вс',
];

const List<String> kWeekdaysFull = [
  'Понедельник',
  'Вторник',
  'Среда',
  'Четверг',
  'Пятница',
  'Суббота',
  'Воскресенье',
];

const List<String> kMonthsShort = [
  'янв.',
  'февр.',
  'мар.',
  'апр.',
  'мая',
  'июн.',
  'июл.',
  'авг.',
  'сент.',
  'окт.',
  'нояб.',
  'дек.',
];

const List<String> kMonthsNominative = [
  'январь',
  'февраль',
  'март',
  'апрель',
  'май',
  'июнь',
  'июль',
  'август',
  'сентябрь',
  'октябрь',
  'ноябрь',
  'декабрь',
];

const List<String> kMonthsFull = [
  'января',
  'февраля',
  'марта',
  'апреля',
  'мая',
  'июня',
  'июля',
  'августа',
  'сентября',
  'октября',
  'ноября',
  'декабря',
];

/// Понедельник = 1, воскресенье = 7.
int isoWeekday(DateTime date) => date.weekday;

/// Начало недели (понедельник, 00:00).
DateTime startOfWeek(DateTime date) {
  final day = DateTime(date.year, date.month, date.day);
  return day.subtract(Duration(days: day.weekday - 1));
}

DateTime dateForWeekday(DateTime anchor, int weekday) {
  return startOfWeek(anchor).add(Duration(days: weekday - 1));
}

String shortDate(DateTime date) =>
    '${date.day} ${kMonthsShort[date.month - 1]}';

String fullDate(DateTime date) =>
    '${kWeekdaysFull[date.weekday - 1]}, ${date.day} '
    '${kMonthsFull[date.month - 1]}';

bool sameDate(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String timeRange(Bell? bell) {
  if (bell == null) return '—';
  return '${bell.startLabel} — ${bell.endLabel}';
}

int minutesOfDay(DateTime date) => date.hour * 60 + date.minute;

/// Сколько минут осталось до момента [target] (может быть отрицательным).
int minutesBetween(DateTime from, DateTime to) {
  return to.difference(from).inMinutes;
}

String pluralMinutes(int value) {
  final abs = value.abs();
  final tail = abs % 100;
  final last = abs % 10;
  if (tail >= 11 && tail <= 14) return 'минут';
  if (last == 1) return 'минута';
  if (last >= 2 && last <= 4) return 'минуты';
  return 'минут';
}

String pluralLessons(int value) {
  final abs = value.abs();
  final tail = abs % 100;
  final last = abs % 10;
  if (tail >= 11 && tail <= 14) return 'занятий';
  if (last == 1) return 'занятие';
  if (last >= 2 && last <= 4) return 'занятия';
  return 'занятий';
}

String pluralHours(int value) {
  final abs = value.abs();
  final tail = abs % 100;
  final last = abs % 10;
  if (tail >= 11 && tail <= 14) return 'часов';
  if (last == 1) return 'час';
  if (last >= 2 && last <= 4) return 'часа';
  return 'часов';
}

String hoursLabel(int minutes) {
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  if (hours == 0) return '$rest мин';
  if (rest == 0) return '$hours ч';
  return '$hours ч $rest мин';
}

String initials(String subject) {
  final words = subject
      .replaceAll(RegExp(r'[«»"()]'), '')
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .toList();
  if (words.isEmpty) return '—';
  String firstLetters(String word) =>
      word.substring(0, word.length >= 2 ? 2 : 1).toUpperCase();
  if (words.length == 1) return firstLetters(words.first);
  return '${words[0].substring(0, 1)}${words[1].substring(0, 1)}'
      .toUpperCase();
}
