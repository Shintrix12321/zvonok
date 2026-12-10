import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/schedule.dart';
import 'college_api.dart';

/// Долгая подписка на изменения расписания (работает только в браузере).
class ScheduleWatcher {
  ScheduleWatcher._();

  static final ScheduleWatcher instance = ScheduleWatcher._();

  Future<void> start() async {
    // Заглушка для Android. В браузере работает через Service Worker.
  }

  Future<void> watch(CollegeGroup group) async {
    // Заглушка для Android.
  }

  static String fingerprint(Schedule schedule) {
    final buffer = StringBuffer();
    final days = schedule.lessons.keys.toList()..sort();
    for (final day in days) {
      final list = List<Lesson>.of(schedule.lessons[day] ?? const [])
        ..sort((a, b) {
          final bySlot = a.slot.compareTo(b.slot);
          if (bySlot != 0) return bySlot;
          return (a.subgroup ?? 0).compareTo(b.subgroup ?? 0);
        });
      buffer.write('$day:');
      for (final lesson in list) {
        buffer.write(lesson.slot);
      }
    }
    return buffer.toString();
  }

  Future<void> remember(String fingerprint) async {}

  static Future<void> registerServiceWorker() async {}
}
