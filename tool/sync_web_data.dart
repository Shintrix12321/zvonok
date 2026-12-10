// Готовит статический срез расписания для веб-версии на GitHub Pages.
//
//   dart run tool/sync_web_data.dart --out build/web/data
//
// GitHub Pages умеет отдавать только статику, а сайт колледжа не разрешает
// CORS и работает по HTTP. Поэтому GitHub Actions раз в несколько минут
// скачивает расписание и кладёт компактный JSON рядом с приложением.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:zvonok/services/college_api.dart';

Future<void> main(List<String> args) async {
  final outPath = _option(args, '--out') ?? 'build/web/data';
  final out = Directory(outPath);
  await out.create(recursive: true);

  // Ишимбай живёт в UTC+5, а раннер GitHub Actions — в UTC.
  final now = DateTime.now().toUtc().add(const Duration(hours: 5));
  final weekdays = <int>{1};
  if (now.weekday <= 6) weekdays.add(now.weekday);

  CollegeApi.configure(staticData: false, localProxy: false);

  stdout.writeln('Срез расписания на ${_dateOnly(now)}');
  final groups = await CollegeApi.fetchGroups();
  final withSchedule = groups.where((group) => group.hasSchedule).toList();
  stdout.writeln(
    'Групп: ${groups.length}, с расписанием: ${withSchedule.length}',
  );

  // Список групп для выбора.
  await _write(
    out,
    'groups.json',
    jsonEncode({
      'success': 1,
      'groups': {
        for (final group in groups)
          '${group.id}': {
            'id': group.id,
            'Name': group.name,
            'outName': group.name,
            'realCourse': group.course,
            'Study': group.study,
            'isSchedule': group.hasSchedule ? 1 : 0,
          },
      },
    }),
  );

  final schedules = <int, CollegeSchedule>{};
  final failed = <int>[];
  var done = 0;
  await _pool(withSchedule, 4, (group) async {
    try {
      final schedule = await CollegeApi.fetchWeek(
        group.id,
        now,
        weekdays: weekdays,
      );
      schedules[group.id] = schedule;
      final json = <String, dynamic>{
        'bells': [for (final bell in schedule.bells) bell.toJson()],
        'lessons': {
          for (final entry in schedule.lessons.entries)
            '${entry.key}': [
              for (final lesson in entry.value) lesson.toJson(),
            ],
        },
        'groupName': schedule.groupName,
        'upperWeekStart': _dateOnly(schedule.upperWeekStart),
        'publishedDays': schedule.publishedDays.toList()..sort(),
        'syncedAt': now.toIso8601String(),
      };
      await _write(
        out,
        'group_${group.id}.json',
        jsonEncode(json),
      );
    } catch (error) {
      failed.add(group.id);
      stderr.writeln('  ${group.name}: $error');
    } finally {
      done++;
      if (done % 10 == 0 || done == withSchedule.length) {
        stdout.writeln('  $done / ${withSchedule.length}');
      }
    }
  });

  // Преподаватели + пары из расписаний групп.
  final staffs = await CollegeApi.fetchTeachers();
  final byName = <String, CollegeTeacher>{
    for (final teacher in staffs) _norm(teacher.name): teacher,
  };
  final slots = <int, List<TeacherSlot>>{};
  DateTime? anchor;
  for (final schedule in schedules.values) {
    anchor ??= schedule.upperWeekStart;
    for (final entry in schedule.lessons.entries) {
      final weekday = entry.key;
      for (final lesson in entry.value) {
        final teacher = byName[_norm(lesson.teacher)];
        final id = teacher?.id;
        if (id == null || lesson.slot < 1 || lesson.slot > 8) continue;
        slots.putIfAbsent(id, () => []).add(
          TeacherSlot(
            weekday: weekday,
            slot: lesson.slot,
            room: lesson.room,
            subject: lesson.subject,
            group: schedule.groupName,
            week: lesson.week,
          ),
        );
      }
    }
  }

  final teachers = [
    for (final teacher in staffs)
      {
        'id': teacher.id,
        'name': teacher.name,
        'shortNameText': teacher.shortNameText,
        'slots': _uniqueSlots(slots[teacher.id] ?? const []),
      },
  ]..sort((a, b) => (a['name'] as String).compareTo(b['name'] as String));

  await _write(
    out,
    'teachers.json',
    jsonEncode({
      'updatedAt': now.toIso8601String(),
      if (anchor != null) 'upperWeekStart': _dateOnly(anchor),
      'teachers': teachers,
    }),
  );

  await _write(
    out,
    'meta.json',
    jsonEncode({
      'updatedAt': now.toIso8601String(),
      'groups': groups.length,
      'schedules': schedules.length,
      'failed': failed,
      'teachers': teachers.length,
    }),
  );

  stdout.writeln(
    'Готово: расписаний ${schedules.length}, преподавателей ${teachers.length}',
  );
}

List<Map<String, dynamic>> _uniqueSlots(List<TeacherSlot> source) {
  final seen = <String>{};
  final result = <Map<String, dynamic>>[];
  for (final slot in source) {
    final key = '${slot.weekday}|${slot.slot}|${slot.week}|'
        '${slot.room}|${slot.subject}|${slot.group}';
    if (!seen.add(key)) continue;
    result.add(slot.toJson());
  }
  result.sort((a, b) {
    final day = (a['weekday'] as num).compareTo(b['weekday'] as num);
    if (day != 0) return day;
    return (a['slot'] as num).compareTo(b['slot'] as num);
  });
  return result;
}

Future<void> _write(Directory dir, String name, String body) async {
  await File('${dir.path}${Platform.pathSeparator}$name').writeAsString(body);
}

Future<void> _pool<T>(
  List<T> items,
  int limit,
  Future<void> Function(T item) job,
) async {
  var next = 0;
  Future<void> worker() async {
    while (true) {
      final index = next++;
      if (index >= items.length) return;
      await job(items[index]);
    }
  }

  await Future.wait(
    List.generate(math.min(limit, items.length), (_) => worker()),
  );
}

String? _option(List<String> args, String name) {
  final index = args.indexOf(name);
  if (index >= 0 && index + 1 < args.length) return args[index + 1];
  return null;
}

String _norm(String value) => value
    .toLowerCase()
    .replaceAll('ё', 'е')
    .replaceAll(RegExp(r'[^а-яa-z0-9]'), '');

String _dateOnly(DateTime date) {
  return '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
