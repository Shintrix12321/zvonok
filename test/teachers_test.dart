import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zvonok/services/college_api.dart';

void main() {
  test('разбирает страницу преподавателя', () {
    final raw = File(
      'test/fixtures/staff_353_2026-12-09.html',
    ).readAsStringSync();
    final day = CollegeApi.parseTeacherDay(raw);
    expect(day.slots, isNotEmpty);
    final first = day.slots.first;
    expect(first.room, isNotEmpty);
    expect(first.subject, isNotEmpty);
    expect(first.group, isNotEmpty);
  });

  test('разбирает список преподавателей', () {
    final raw = File('test/fixtures/staffs.json').readAsStringSync();
    final teachers = CollegeApi.parseTeachers(raw);
    expect(teachers.length, greaterThan(50));
    expect(teachers.any((teacher) => teacher.id != null), isTrue);
    expect(teachers.any((teacher) => teacher.name.contains(' ')), isTrue);
  });
}
