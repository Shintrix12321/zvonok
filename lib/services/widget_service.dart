import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

import '../models/schedule.dart';
import '../utils/date_ru.dart';
import '../utils/schedule_math.dart';

/// Собирает данные для домашнего виджета и передаёт их в нативную часть.
class WidgetService {
  const WidgetService._();

  static const String appGroupId = 'group.ru.zvonok.zvonok';
  static const String androidWidget = 'ScheduleWidgetProvider';
  static const String iosWidget = 'ZvonokWidget';

  static Future<void> sync({
    required Schedule schedule,
    required WidgetSettings settings,
    required AppearanceSettings appearance,
  }) async {
    if (kIsWeb) return;
    try {
      final payload = buildPayload(
        DateTime.now(),
        schedule: schedule,
        settings: settings,
        appearance: appearance,
      );
      await HomeWidget.setAppGroupId(appGroupId);
      await HomeWidget.saveWidgetData<String>('payload', jsonEncode(payload));
      // Цвет дублируем отдельным ключом: нативная часть читает его сразу,
      // не дожидаясь разбора payload. Это делает смену цвета мгновенной.
      await HomeWidget.saveWidgetData<String>(
        'accent',
        colorToHex(settings.accent),
      );
      await HomeWidget.updateWidget(
        androidName: androidWidget,
        iOSName: iosWidget,
      );
    } catch (error) {
      debugPrint('Виджет не обновился: $error');
    }
  }

  static Map<String, dynamic> buildPayload(
    DateTime now, {
    required Schedule schedule,
    required WidgetSettings settings,
    AppearanceSettings appearance = const AppearanceSettings(),
  }) {
    final snapshot = ScheduleMath.snapshot(now, schedule);
    final header = snapshot.current ?? snapshot.next;
    final after = snapshot.current != null ? snapshot.next : snapshot.afterNext;

    var headerLabel = 'СЛЕДУЮЩАЯ ПАРА';
    if (snapshot.current != null) {
      headerLabel = 'СЕЙЧАС ИДЁТ';
    } else if (header == null) {
      headerLabel = 'РАСПИСАНИЕ';
    }

    final dayLabel = header == null
        ? ''
        : sameDay(header.start, now)
        ? kWeekdaysShort[header.start.weekday - 1]
        : sameDay(header.start, now.add(const Duration(days: 1)))
        ? 'ЗАВТРА'
        : '${kWeekdaysShort[header.start.weekday - 1]}';

    final dateLabel = header == null ? '' : shortDate(header.start);

    String chip;
    if (snapshot.current != null) {
      final left = snapshot.current!.minutesLeft(now).clamp(0, 600);
      chip = 'ещё $left ${pluralMinutes(left)}';
    } else if (snapshot.next != null) {
      final next = snapshot.next!;
      final minutes = next.minutesUntil(now);
      if (sameDay(next.start, now) && minutes <= 180) {
        chip = 'через $minutes ${pluralMinutes(minutes)}';
      } else if (sameDay(next.start, now)) {
        chip = 'сегодня в ${next.bell.startLabel}';
      } else if (sameDay(next.start, now.add(const Duration(days: 1)))) {
        chip = 'завтра в ${next.bell.startLabel}';
      } else {
        chip =
            '${kWeekdaysShort[next.start.weekday - 1]}, '
            '${shortDate(next.start)}';
      }
    } else {
      chip = 'добавь пары в приложении';
    }

    final nowTitle = snapshot.current?.lesson.subject ?? 'Свободное время';
    final nowSubtitle = snapshot.current != null
        ? 'до ${snapshot.current!.bell.endLabel}'
              '${snapshot.current!.lesson.room.isEmpty ? '' : ' · ауд. ${snapshot.current!.lesson.room}'}'
        : snapshot.next != null
        ? 'Занятий сейчас нет'
        : 'Сегодня пар больше нет';

    final afterSubject = after?.lesson.subject ?? '—';
    final afterTime = after?.bell == null
        ? ''
        : '${after!.bell.startLabel} — ${after.bell.endLabel}';

    final dots = <bool>[];
    for (var weekday = 1; weekday <= 7; weekday++) {
      dots.add(schedule.lessonsFor(weekday, on: now).isNotEmpty);
    }

    return {
      'v': 1,
      'updated': now.millisecondsSinceEpoch,
      // Цвет из настроек виджета — тот же, что читает Kotlin из
      // `flutter.widget_color`. iOS и веб-предпросмотр берут его отсюда.
      'accent': colorToHex(settings.accent),
      'liquid': settings.liquidGlass,
      'showNowNext': settings.showNowNext,
      'showDate': settings.showDate,
      'showDots': settings.showWeekDots,
      'textSize': settings.textSize,
      'header': headerLabel,
      'day': dayLabel,
      'date': dateLabel,
      'subject': header?.lesson.subject ?? 'Пар нет',
      'meta': header == null
          ? 'Свободный день'
          : [
              if (header.lesson.subgroup != null) header.lesson.subgroupLabel,
              if (header.lesson.room.isEmpty)
                header.lesson.kind.label
              else
                '${header.lesson.kind.label} · ауд. ${header.lesson.room}',
            ].join(' · '),
      'timeStart': header?.bell.startLabel ?? '—',
      'timeEnd': header?.bell.endLabel ?? '',
      'chip': chip,
      'nowTitle': nowTitle,
      'nowSubtitle': nowSubtitle,
      'afterSubject': afterSubject,
      'afterTime': afterTime,
      'dots': dots,
      'todayIndex': now.weekday - 1,
      'hasNext': header != null,
      'nowIsLesson': snapshot.current != null,
      'minutes':
          snapshot.current?.minutesLeft(now) ??
          snapshot.next?.minutesUntil(now) ??
          0,
    };
  }

  /// Просит Android-лончер закрепить виджет. На iOS возвращает false.
  static Future<bool> requestPin() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      final supported = await HomeWidget.isRequestPinWidgetSupported();
      if (supported != true) return false;
      await HomeWidget.requestPinWidget(androidName: androidWidget);
      return true;
    } catch (error) {
      debugPrint('Не удалось закрепить виджет: $error');
      return false;
    }
  }

  static String colorToHex(int color) {
    final value = color & 0xFFFFFF;
    return '#${value.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  static bool sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
