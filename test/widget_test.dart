import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zvonok/data/demo_data.dart';
import 'package:zvonok/models/schedule.dart';
import 'package:zvonok/services/college_api.dart';
import 'package:zvonok/services/update_service.dart';
import 'package:zvonok/services/widget_service.dart';
import 'package:zvonok/utils/schedule_math.dart';
import 'package:zvonok/version.g.dart';

void main() {
  test('демо-расписание содержит пары и считает статистику', () {
    final schedule = DemoData.schedule();
    final stats = ScheduleStats.fromSchedule(schedule);
    expect(stats.totalLessons, 40);
    expect(stats.maxPerDay, 8);
    expect(stats.freeDays, [7]);
  });

  test('снимок находит следующую пару', () {
    final schedule = DemoData.schedule();
    final monday = DateTime(2026, 12, 7, 8, 0);
    final snapshot = ScheduleMath.snapshot(monday, schedule);
    expect(snapshot.current, isNull);
    expect(snapshot.next, isNotNull);
    expect(snapshot.next!.lesson.subject, 'Высшая математика');
    expect(snapshot.next!.start.hour, 9);
  });

  test('во время пары она определяется как текущая', () {
    final schedule = DemoData.schedule();
    final wednesday = DateTime(2026, 12, 9, 9, 10);
    final snapshot = ScheduleMath.snapshot(wednesday, schedule);
    expect(snapshot.current, isNotNull);
    expect(snapshot.current!.lesson.slot, 1);
  });

  test('разбирает страницу группы с сайта колледжа', () {
    final raw = File('test/fixtures/om26_2026-12-09.html').readAsStringSync();
    final schedule = CollegeApi.parseHtml(
      raw,
      date: DateTime(2026, 12, 9),
      groupId: 549,
    );
    final full = Schedule(
      bells: schedule.bells,
      lessons: schedule.lessons,
      groupName: schedule.groupName,
      upperWeekStart: schedule.upperWeekStart,
    );
    expect(schedule.groupName, 'ОМ-26');
    expect(schedule.bells.first.start, 510);
    expect(schedule.bells.first.end, 590);
    expect(schedule.upperWeekStart, DateTime(2026, 12, 7));

    final mondayUpper = full.lessonsFor(1, on: DateTime(2026, 12, 7));
    expect(mondayUpper.map((lesson) => lesson.subject), contains('Физика'));
    expect(mondayUpper.first.slot, 1);
    expect(mondayUpper.first.week, 1);

    final mondayLower = full.lessonsFor(1, on: DateTime(2026, 12, 14));
    expect(mondayLower.map((lesson) => lesson.subject), contains('География'));
    expect(mondayLower.first.week, 2);

    final wednesday = full.lessonsFor(3, on: DateTime(2026, 12, 9));
    expect(wednesday.map((lesson) => lesson.subject), contains('Химия'));
    expect(
      wednesday.every((lesson) => !lesson.subject.startsWith('~')),
      isTrue,
    );
  });

  test('разбирает список групп с сайта колледжа', () {
    final raw = File('test/fixtures/groups.json').readAsStringSync();
    final groups = CollegeApi.parseGroups(raw);
    expect(groups.length, greaterThan(50));
    final om26 = groups.where((group) => group.id == 549).single;
    expect(om26.name, 'ОМ-26');
    expect(om26.course, 1);
    expect(om26.hasSchedule, isTrue);
    expect(groups.first.course, lessThanOrEqualTo(groups.last.course));
  });

  test('сравнивает версии обновлений', () {
    expect(UpdateService.isNewer('1.0.32', '1.0.31'), isTrue);
    expect(UpdateService.isNewer('v1.0.32', '1.0.32'), isFalse);
    expect(UpdateService.isNewer('1.0.31', '1.0.32'), isFalse);
    expect(UpdateService.compare('1.0.9', '1.0.10'), lessThan(0));
    expect(UpdateService.compare('1.1', '1.0.99'), greaterThan(0));
    expect(UpdateService.compare('v1.0.32+32', '1.0.32'), 0);
  });

  test('версия приложения совпадает с pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(
      r'^version:\s*([0-9.]+)',
      multiLine: true,
    ).firstMatch(pubspec);
    expect(match, isNotNull);
    expect(kAppVersion, match!.group(1));
  });

  test('цвет виджета попадает в данные для главного экрана', () {
    final payload = WidgetService.buildPayload(
      DateTime(2026, 12, 7, 8),
      schedule: DemoData.schedule(),
      settings: const WidgetSettings(accent: 0xFF6EA8E8),
    );
    expect(payload['accent'], '#6EA8E8');
  });
}
