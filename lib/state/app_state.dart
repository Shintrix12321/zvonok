import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/demo_data.dart';
import '../models/schedule.dart';
import '../services/college_api.dart';
import '../services/notification_service.dart';
import '../services/schedule_watcher.dart';
import '../services/widget_service.dart';

class AppState extends ChangeNotifier {
  static const _kSchedule = 'schedule.v1';
  static const _kAppearance = 'appearance.v1';
  static const _kWidget = 'widget.v1';
  static const _kRoad = 'road.v1';

  /// Пройден ли приветственный экран. Первый запуск — `false`.
  static const _kOnboarding = 'onboarding.v1';

  /// Android-виджет читает этот ключ напрямую из FlutterSharedPreferences.
  /// Плагин сам добавляет префикс `flutter.`, поэтому нативно ключ выглядит
  /// как `flutter.widget_color`.
  static const _kWidgetColor = 'widget_color';

  late SharedPreferences _prefs;

  Schedule _schedule = DemoData.schedule();
  AppearanceSettings _appearance = const AppearanceSettings();
  WidgetSettings _widgetSettings = const WidgetSettings();
  RoadSettings _road = const RoadSettings();

  int _selectedWeekday = DateTime.now().weekday;
  int _weekOffset = 0;
  bool _ready = false;
  bool _onboardingDone = false;
  DateTime _now = DateTime.now();
  Timer? _clock;
  bool _syncing = false;
  String? _syncError;
  Timer? _autoTimer;
  String _fingerprint = '';
  DateTime? _lastNotified;

  Schedule get schedule => _schedule;
  AppearanceSettings get appearance => _appearance;
  WidgetSettings get widgetSettings => _widgetSettings;
  RoadSettings get road => _road;
  int get selectedWeekday => _selectedWeekday;
  bool get isReady => _ready;
  bool get onboardingDone => _onboardingDone;
  DateTime get now => _now;
  bool get syncing => _syncing;
  String? get syncError => _syncError;
  bool get hasGroup => _schedule.hasGroup;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    _onboardingDone = _prefs.getBool(_kOnboarding) ?? false;
    try {
      final rawSchedule = _prefs.getString(_kSchedule);
      if (rawSchedule != null) {
        _schedule = Schedule.fromJson(
          jsonDecode(rawSchedule) as Map<String, dynamic>,
        );
      }
      final rawAppearance = _prefs.getString(_kAppearance);
      if (rawAppearance != null) {
        _appearance = AppearanceSettings.fromJson(
          jsonDecode(rawAppearance) as Map<String, dynamic>,
        );
      }
      final rawWidget = _prefs.getString(_kWidget);
      if (rawWidget != null) {
        _widgetSettings = WidgetSettings.fromJson(
          jsonDecode(rawWidget) as Map<String, dynamic>,
        );
      }
      final rawRoad = _prefs.getString(_kRoad);
      if (rawRoad != null) {
        _road = RoadSettings.fromJson(
          jsonDecode(rawRoad) as Map<String, dynamic>,
        );
      }
    } catch (error) {
      debugPrint('Не удалось прочитать сохранённые данные: $error');
    }
    // Дублируем цвет виджета в отдельный ключ: его читает Kotlin-провайдер.
    await _prefs.setInt(_kWidgetColor, _widgetSettings.accent);
    _ready = true;
    _fingerprint = _fingerprintOf(_schedule);
    unawaited(NotificationService.init());
    unawaited(ScheduleWatcher.instance.start());
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      _now = DateTime.now();
      notifyListeners();
    });
    // Каждую минуту проверяем сайт колледжа, пока приложение на экране.
    _autoTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      // Пока приложение открыто или свёрнуто — проверяем сайт.
      if (_schedule.hasGroup && !_syncing) {
        unawaited(refreshSchedule());
      }
    });
    notifyListeners();
    if (_schedule.hasGroup) {
      unawaited(NotificationService.requestPermission());
      unawaited(refreshSchedule(notifyChange: false));
    } else {
      unawaited(_syncWidget());
    }
  }

  @override
  void dispose() {
    _clock?.cancel();
    _autoTimer?.cancel();
    super.dispose();
  }

  void selectWeekday(int weekday, {int? weekOffset}) {
    final offset = weekOffset ?? _weekOffset;
    if (_selectedWeekday == weekday && _weekOffset == offset) return;
    _selectedWeekday = weekday;
    _weekOffset = offset;
    notifyListeners();
  }

  /// Выбирает группу на сайте колледжа и сразу загружает её расписание.
  ///
  /// [requestNotifications] выключают на онбординге: там разрешение
  /// спрашивается отдельным шагом со своей кнопкой.
  Future<void> selectGroup(
    CollegeGroup group, {
    bool requestNotifications = true,
  }) async {
    _schedule = Schedule(
      bells: _schedule.bells,
      lessons: const {},
      groupId: group.id,
      groupName: group.name,
      source: 'site',
    );
    _selectedWeekday = _now.weekday;
    _weekOffset = 0;
    _syncError = null;
    _fingerprint = '';
    await _commit();
    if (requestNotifications) {
      unawaited(NotificationService.requestPermission());
    }
    unawaited(ScheduleWatcher.instance.watch(group));
    unawaited(refreshSchedule());
  }

  /// Завершает приветственный экран: флаг хранится в SharedPreferences.
  Future<void> completeOnboarding() async {
    if (_onboardingDone) return;
    _onboardingDone = true;
    notifyListeners();
    await _prefs.setBool(_kOnboarding, true);
  }

  /// Снова показывает знакомство при следующем запуске (и сразу сейчас).
  Future<void> restartOnboarding() async {
    if (!_onboardingDone) return;
    _onboardingDone = false;
    notifyListeners();
    await _prefs.setBool(_kOnboarding, false);
  }

  /// Обновляет расписание с сайта колледжа.
  ///
  /// Если [notifyChange] включён и расписание реально изменилось,
  /// показываем локальное уведомление «Доступно расписание».
  Future<bool> refreshSchedule({bool notifyChange = true}) async {
    final groupId = _schedule.groupId;
    if (groupId == null || _syncing) return false;
    final previousFingerprint = _fingerprint;
    final previousCount = _countLessons(_schedule);
    _syncing = true;
    _syncError = null;
    notifyListeners();
    try {
      final data = await CollegeApi.fetchWeek(groupId, DateTime.now());
      final updated = Schedule(
        bells: data.bells,
        lessons: data.lessons,
        groupId: groupId,
        groupName: data.groupName,
        upperWeekStart: data.upperWeekStart,
        updatedAt: DateTime.now(),
        source: 'site',
      );
      final nextFingerprint = _fingerprintOf(updated);
      final changed = notifyChange &&
          nextFingerprint != previousFingerprint &&
          _countLessons(updated) > 0;
      if (changed && _canNotify()) {
        _lastNotified = DateTime.now();
        unawaited(
          NotificationService.scheduleAvailable(
            group: updated.groupName,
            justAppeared: previousCount == 0,
          ),
        );
      }
      _fingerprint = nextFingerprint;
      _schedule = updated;
      _syncing = false;
      await _commit();
      unawaited(ScheduleWatcher.instance.remember(nextFingerprint));
      notifyListeners();
      return true;
    } catch (error) {
      _syncError = error is CollegeApiException
          ? error.message
          : 'Не удалось обновить расписание: $error';
      _syncing = false;
      notifyListeners();
      return false;
    }
  }

  bool _canNotify() {
    final last = _lastNotified;
    if (last == null) return true;
    return DateTime.now().difference(last) > const Duration(minutes: 5);
  }

  static int _countLessons(Schedule schedule) {
    return schedule.lessons.values.fold(0, (sum, list) => sum + list.length);
  }

  static String _fingerprintOf(Schedule schedule) {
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
        buffer
          ..write(lesson.slot)
          ..write('|')
          ..write(lesson.subject)
          ..write('|')
          ..write(lesson.room)
          ..write('|')
          ..write(lesson.teacher)
          ..write('|')
          ..write(lesson.week)
          ..write('|')
          ..write(lesson.subgroup ?? 0)
          ..write(';');
      }
    }
    return buffer.toString();
  }

  List<Lesson> lessonsForSelectedDay() => _schedule.lessonsFor(
    _selectedWeekday,
    on: _dateForWeekday(_now, _selectedWeekday),
  );

  /// Смещение выбранной недели от текущей: 0 — эта, 7 — следующая.
  int get weekOffset => _weekOffset;

  DateTime get selectedDate =>
      _dateForWeekday(_now, _selectedWeekday).add(Duration(days: _weekOffset));

  static DateTime _dateForWeekday(DateTime now, int weekday) {
    return DateTime(
      now.year,
      now.month,
      now.day,
    ).add(Duration(days: weekday - now.weekday));
  }

  Future<void> addLesson(int weekday, Lesson lesson) async {
    final map = Map<int, List<Lesson>>.from(_schedule.lessons);
    final list = List<Lesson>.of(map[weekday] ?? const []);
    list.add(lesson);
    list.sort((a, b) => a.slot.compareTo(b.slot));
    map[weekday] = list;
    _schedule = _schedule.copyWith(lessons: map);
    await _commit();
  }

  Future<void> updateLesson(int weekday, Lesson lesson) async {
    final map = Map<int, List<Lesson>>.from(_schedule.lessons);
    final list = List<Lesson>.of(map[weekday] ?? const []);
    final index = list.indexWhere((item) => item.id == lesson.id);
    if (index == -1) return;
    list[index] = lesson;
    list.sort((a, b) => a.slot.compareTo(b.slot));
    map[weekday] = list;
    _schedule = _schedule.copyWith(lessons: map);
    await _commit();
  }

  Future<void> removeLesson(int weekday, String id) async {
    final map = Map<int, List<Lesson>>.from(_schedule.lessons);
    final list = List<Lesson>.of(map[weekday] ?? const [])
      ..removeWhere((item) => item.id == id);
    map[weekday] = list;
    _schedule = _schedule.copyWith(lessons: map);
    await _commit();
  }

  Future<void> copyDay(int from, int to) async {
    if (from == to) return;
    final map = Map<int, List<Lesson>>.from(_schedule.lessons);
    final stamp = DateTime.now().microsecondsSinceEpoch;
    map[to] = _schedule
        .lessonsFor(from, allWeeks: true)
        .asMap()
        .entries
        .map(
          (entry) => Lesson(
            id: '$stamp-${entry.key}',
            subject: entry.value.subject,
            slot: entry.value.slot,
            room: entry.value.room,
            kind: entry.value.kind,
            teacher: entry.value.teacher,
            subgroup: entry.value.subgroup,
            week: entry.value.week,
          ),
        )
        .toList();
    _schedule = _schedule.copyWith(lessons: map);
    await _commit();
  }

  Future<void> clearDay(int weekday) async {
    final map = Map<int, List<Lesson>>.from(_schedule.lessons);
    map[weekday] = [];
    _schedule = _schedule.copyWith(lessons: map);
    await _commit();
  }

  Future<void> updateBell(int index, Bell bell) async {
    final bells = List<Bell>.of(_schedule.bells);
    if (index < 0 || index >= bells.length) return;
    bells[index] = bell;
    _schedule = _schedule.copyWith(bells: bells);
    await _commit();
  }

  Future<void> setAppearance(AppearanceSettings value) async {
    _appearance = value;
    await _commit();
  }

  Future<void> setWidgetSettings(WidgetSettings value) async {
    _widgetSettings = value;
    await _commit();
  }

  Future<void> setRoad(RoadSettings value) async {
    _road = value;
    await _commit();
  }

  Future<void> resetDemo() async {
    _schedule = DemoData.schedule();
    _appearance = const AppearanceSettings();
    _widgetSettings = const WidgetSettings();
    _road = const RoadSettings();
    _selectedWeekday = DateTime.now().weekday;
    _syncError = null;
    _fingerprint = _fingerprintOf(_schedule);
    await _commit();
  }

  Future<void> _commit() async {
    notifyListeners();
    await _prefs.setString(_kSchedule, jsonEncode(_schedule.toJson()));
    await _prefs.setString(_kAppearance, jsonEncode(_appearance.toJson()));
    await _prefs.setString(_kWidget, jsonEncode(_widgetSettings.toJson()));
    await _prefs.setString(_kRoad, jsonEncode(_road.toJson()));
    await _prefs.setInt(_kWidgetColor, _widgetSettings.accent);
    await _syncWidget();
  }

  Future<void> _syncWidget() async {
    await WidgetService.sync(
      schedule: _schedule,
      settings: _widgetSettings,
      appearance: _appearance,
    );
  }

  String exportJson() {
    return const JsonEncoder.withIndent('  ').convert({
      'app': 'zvonok',
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'schedule': _schedule.toJson(),
      'appearance': _appearance.toJson(),
      'widget': _widgetSettings.toJson(),
      'road': _road.toJson(),
    });
  }

  Future<String?> importJson(String raw) async {
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final schedule = data['schedule'];
      if (schedule is! Map<String, dynamic>) {
        return 'В файле нет расписания';
      }
      _schedule = Schedule.fromJson(schedule);
      if (data['appearance'] is Map<String, dynamic>) {
        _appearance = AppearanceSettings.fromJson(
          data['appearance'] as Map<String, dynamic>,
        );
      }
      if (data['widget'] is Map<String, dynamic>) {
        _widgetSettings = WidgetSettings.fromJson(
          data['widget'] as Map<String, dynamic>,
        );
      }
      if (data['road'] is Map<String, dynamic>) {
        _road = RoadSettings.fromJson(data['road'] as Map<String, dynamic>);
      }
      await _commit();
      _fingerprint = _fingerprintOf(_schedule);
      if (_schedule.hasGroup) unawaited(refreshSchedule());
      return null;
    } catch (error) {
      return 'Не удалось прочитать JSON: $error';
    }
  }

  Future<void> copyExportToClipboard() async {
    await Clipboard.setData(ClipboardData(text: exportJson()));
  }

  Future<String?> importFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text == null || data!.text!.trim().isEmpty) {
      return 'Буфер обмена пуст';
    }
    return importJson(data.text!);
  }

  /// Удобный переход к первому свободному слоту выбранного дня.
  int firstFreeSlot(int weekday) {
    final used = _schedule
        .lessonsFor(
          weekday,
          on: _dateForWeekday(_now, weekday),
        )
        .map((lesson) => lesson.slot)
        .toSet();
    for (var slot = 1; slot <= _schedule.bells.length; slot++) {
      if (!used.contains(slot)) return slot;
    }
    return _schedule.bells.length;
  }
}
