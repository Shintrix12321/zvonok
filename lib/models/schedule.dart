import 'package:flutter/material.dart';

/// Тип занятия. Влияет на подпись и цветовую метку в расписании.
enum LessonKind {
  lecture('Лекция'),
  practice('Практика'),
  lab('Лабораторная'),
  test('Контрольная'),
  other('Занятие');

  const LessonKind(this.label);

  final String label;

  static LessonKind fromName(String? value) {
    return LessonKind.values.firstWhere(
      (kind) => kind.name == value,
      orElse: () => LessonKind.other,
    );
  }
}

/// Одна пара в расписании.
class Lesson {
  const Lesson({
    required this.id,
    required this.subject,
    required this.slot,
    this.room = '',
    this.kind = LessonKind.other,
    this.teacher = '',
    this.subgroup,
    this.week = 0,
  });

  /// Пара идёт каждую неделю.
  static const int everyWeek = 0;

  /// Верхняя неделя (нечётная).
  static const int upperWeek = 1;

  /// Нижняя неделя (чётная).
  static const int lowerWeek = 2;

  final String id;

  /// Короткое или полное название предмета.
  final String subject;

  /// Номер пары: 1 — первая, 2 — вторая и т. д.
  final int slot;

  final String room;
  final LessonKind kind;
  final String teacher;

  /// Подгруппа (1 или 2), если предмет делится на группы.
  final int? subgroup;

  /// [everyWeek], [upperWeek] или [lowerWeek].
  final int week;

  String get subgroupLabel {
    if (subgroup == null) return '';
    return '$subgroup п/гр.';
  }

  Lesson copyWith({
    String? subject,
    int? slot,
    String? room,
    LessonKind? kind,
    String? teacher,
    int? subgroup,
    bool clearSubgroup = false,
    int? week,
  }) {
    return Lesson(
      id: id,
      subject: subject ?? this.subject,
      slot: slot ?? this.slot,
      room: room ?? this.room,
      kind: kind ?? this.kind,
      teacher: teacher ?? this.teacher,
      subgroup: clearSubgroup ? null : subgroup ?? this.subgroup,
      week: week ?? this.week,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'subject': subject,
    'slot': slot,
    'room': room,
    'kind': kind.name,
    'teacher': teacher,
    if (subgroup != null) 'subgroup': subgroup,
    if (week != everyWeek) 'week': week,
  };

  factory Lesson.fromJson(Map<String, dynamic> json) {
    return Lesson(
      id: json['id'] as String? ?? UniqueKey().toString(),
      subject: json['subject'] as String? ?? 'Занятие',
      slot: (json['slot'] as num?)?.toInt() ?? 1,
      room: json['room'] as String? ?? '',
      kind: LessonKind.fromName(json['kind'] as String?),
      teacher: json['teacher'] as String? ?? '',
      subgroup: (json['subgroup'] as num?)?.toInt(),
      week: (json['week'] as num?)?.toInt() ?? everyWeek,
    );
  }
}

/// Время одной пары.
class Bell {
  const Bell({required this.start, required this.end});

  /// Минуты от начала суток.
  final int start;
  final int end;

  String get startLabel => formatMinutes(start);
  String get endLabel => formatMinutes(end);

  Map<String, dynamic> toJson() => {'start': start, 'end': end};

  factory Bell.fromJson(Map<String, dynamic> json) {
    return Bell(
      start: (json['start'] as num?)?.toInt() ?? 540,
      end: (json['end'] as num?)?.toInt() ?? 585,
    );
  }

  static String formatMinutes(int value) {
    final hours = (value ~/ 60) % 24;
    final minutes = value % 60;
    return '${hours.toString().padLeft(2, '0')}:'
        '${minutes.toString().padLeft(2, '0')}';
  }
}

/// Параметры внешнего вида приложения.
class AppearanceSettings {
  const AppearanceSettings({
    this.palette = 0,
    this.accent = 0xFF6FE3D2,
    this.glass = true,
    this.animations = true,
    this.snow = true,
  });

  /// Индекс фоновой палитры.
  final int palette;
  final int accent;
  final bool glass;
  final bool animations;

  /// Идёт ли снег на фоне.
  final bool snow;

  AppearanceSettings copyWith({
    int? palette,
    int? accent,
    bool? glass,
    bool? animations,
    bool? snow,
  }) {
    return AppearanceSettings(
      palette: palette ?? this.palette,
      accent: accent ?? this.accent,
      glass: glass ?? this.glass,
      animations: animations ?? this.animations,
      snow: snow ?? this.snow,
    );
  }

  Map<String, dynamic> toJson() => {
    'palette': palette,
    'accent': accent,
    'glass': glass,
    'animations': animations,
    'snow': snow,
  };

  factory AppearanceSettings.fromJson(Map<String, dynamic> json) {
    return AppearanceSettings(
      palette: (json['palette'] as num?)?.toInt() ?? 0,
      accent: (json['accent'] as num?)?.toInt() ?? 0xFF6FE3D2,
      glass: json['glass'] as bool? ?? true,
      animations: json['animations'] as bool? ?? true,
      snow: json['snow'] as bool? ?? true,
    );
  }
}

/// Настройки домашнего виджета.
class WidgetSettings {
  const WidgetSettings({
    this.accent = 0xFFD49A35,
    this.liquidGlass = true,
    this.showNowNext = true,
    this.showDate = true,
    this.showWeekDots = true,
    this.textSize = 1,
  });

  final int accent;
  final bool liquidGlass;
  final bool showNowNext;
  final bool showDate;
  final bool showWeekDots;

  /// 0 — маленький, 1 — обычный, 2 — крупный.
  final int textSize;

  WidgetSettings copyWith({
    int? accent,
    bool? liquidGlass,
    bool? showNowNext,
    bool? showDate,
    bool? showWeekDots,
    int? textSize,
  }) {
    return WidgetSettings(
      accent: accent ?? this.accent,
      liquidGlass: liquidGlass ?? this.liquidGlass,
      showNowNext: showNowNext ?? this.showNowNext,
      showDate: showDate ?? this.showDate,
      showWeekDots: showWeekDots ?? this.showWeekDots,
      textSize: textSize ?? this.textSize,
    );
  }

  Map<String, dynamic> toJson() => {
    'accent': accent,
    'liquidGlass': liquidGlass,
    'showNowNext': showNowNext,
    'showDate': showDate,
    'showWeekDots': showWeekDots,
    'textSize': textSize,
  };

  factory WidgetSettings.fromJson(Map<String, dynamic> json) {
    return WidgetSettings(
      accent: (json['accent'] as num?)?.toInt() ?? 0xFFD49A35,
      liquidGlass: json['liquidGlass'] as bool? ?? true,
      showNowNext: json['showNowNext'] as bool? ?? true,
      showDate: json['showDate'] as bool? ?? true,
      showWeekDots: json['showWeekDots'] as bool? ?? true,
      textSize: (json['textSize'] as num?)?.toInt() ?? 1,
    );
  }
}

/// Дорога до колледжа и обратно.
class RoadSettings {
  const RoadSettings({
    this.busWait = 0,
    this.busRide = 0,
    this.walkHome = 0,
    this.otherTransport = 0,
    this.autoShow = true,
    this.walkCollege = 0,
    this.walkStop = 0,
    this.walkMinutes = 1,
    this.walkSpeed = 1,
    this.walkHomeEnabled = false,
  });

  final int busWait;
  final int busRide;
  final int walkHome;
  final int otherTransport;
  final bool autoShow;

  /// Пешком от дома до колледжа, минут.
  final int walkCollege;

  /// Пешком от дома до остановки, минут.
  final int walkStop;

  /// Минут на 1 км шагом (по умолчанию 12).
  final int walkMinutes;

  /// Скорость шага: 0 — медленно, 1 — обычно, 2 — быстро.
  final int walkSpeed;

  /// Считать дорогу домой пешком.
  final bool walkHomeEnabled;

  double get walkMultiplier => switch (walkSpeed) {
    0 => 1.25,
    2 => 0.82,
    _ => 1.0,
  };

  /// Минуты пешком по расстоянию с учётом темпа.
  int walkFor(double kilometers) {
    if (kilometers <= 0) return 0;
    return (kilometers * walkMinutes * walkMultiplier).round();
  }

  int get total =>
      busWait + busRide + walkHome + otherTransport + walkStop;

  RoadSettings copyWith({
    int? busWait,
    int? busRide,
    int? walkHome,
    int? otherTransport,
    bool? autoShow,
    int? walkCollege,
    int? walkStop,
    int? walkMinutes,
    int? walkSpeed,
    bool? walkHomeEnabled,
  }) {
    return RoadSettings(
      busWait: busWait ?? this.busWait,
      busRide: busRide ?? this.busRide,
      walkHome: walkHome ?? this.walkHome,
      otherTransport: otherTransport ?? this.otherTransport,
      autoShow: autoShow ?? this.autoShow,
      walkCollege: walkCollege ?? this.walkCollege,
      walkStop: walkStop ?? this.walkStop,
      walkMinutes: walkMinutes ?? this.walkMinutes,
      walkSpeed: walkSpeed ?? this.walkSpeed,
      walkHomeEnabled: walkHomeEnabled ?? this.walkHomeEnabled,
    );
  }

  Map<String, dynamic> toJson() => {
    'busWait': busWait,
    'busRide': busRide,
    'walkHome': walkHome,
    'otherTransport': otherTransport,
    'autoShow': autoShow,
    'walkCollege': walkCollege,
    'walkStop': walkStop,
    'walkMinutes': walkMinutes,
    'walkSpeed': walkSpeed,
    'walkHomeEnabled': walkHomeEnabled,
  };

  factory RoadSettings.fromJson(Map<String, dynamic> json) {
    return RoadSettings(
      busWait: (json['busWait'] as num?)?.toInt() ?? 0,
      busRide: (json['busRide'] as num?)?.toInt() ?? 0,
      walkHome: (json['walkHome'] as num?)?.toInt() ?? 0,
      otherTransport: (json['otherTransport'] as num?)?.toInt() ?? 0,
      autoShow: json['autoShow'] as bool? ?? true,
      walkCollege: (json['walkCollege'] as num?)?.toInt() ?? 0,
      walkStop: (json['walkStop'] as num?)?.toInt() ?? 0,
      walkMinutes: (json['walkMinutes'] as num?)?.toInt() ?? 12,
      walkSpeed: (json['walkSpeed'] as num?)?.toInt() ?? 1,
      walkHomeEnabled: json['walkHomeEnabled'] as bool? ?? false,
    );
  }
}

/// Всё расписание целиком: звонки и пары по дням недели (1 — понедельник).
class Schedule {
  const Schedule({
    required this.bells,
    required this.lessons,
    this.groupId,
    this.groupName = '',
    this.upperWeekStart,
    this.updatedAt,
    this.source = 'demo',
  });

  final List<Bell> bells;
  final Map<int, List<Lesson>> lessons;

  /// ID группы на сайте колледжа.
  final int? groupId;

  /// Название группы, например «ОМ-26».
  final String groupName;

  /// Понедельник любой верхней (нечётной) недели.
  final DateTime? upperWeekStart;

  /// Когда расписание последний раз загружали с сайта.
  final DateTime? updatedAt;

  /// `demo`, `site` или `manual`.
  final String source;

  bool get hasGroup => groupId != null;

  /// Номер учебной недели: 1 — верхняя, 2 — нижняя, 0 — неизвестно.
  int weekFor(DateTime date) {
    final anchor = upperWeekStart;
    if (anchor == null) return 0;
    final day = DateTime(date.year, date.month, date.day);
    final monday = day.subtract(Duration(days: day.weekday - 1));
    final start = DateTime(anchor.year, anchor.month, anchor.day);
    final weeks = (monday.difference(start).inDays / 7).floor();
    return weeks.isEven ? Lesson.upperWeek : Lesson.lowerWeek;
  }

  String weekLabel(DateTime date) {
    switch (weekFor(date)) {
      case Lesson.upperWeek:
        return 'верхняя неделя';
      case Lesson.lowerWeek:
        return 'нижняя неделя';
      default:
        return '';
    }
  }

  List<Lesson> lessonsFor(
    int weekday, {
    DateTime? on,
    bool allWeeks = false,
  }) {
    final parity = allWeeks || upperWeekStart == null
        ? 0
        : weekFor(on ?? DateTime.now());
    final source = lessons[weekday] ?? const <Lesson>[];
    final list = parity == 0
        ? List<Lesson>.of(source)
        : source
              .where(
                (lesson) =>
                    lesson.week == Lesson.everyWeek || lesson.week == parity,
              )
              .toList();
    list.sort((a, b) {
      final bySlot = a.slot.compareTo(b.slot);
      if (bySlot != 0) return bySlot;
      return (a.subgroup ?? 0).compareTo(b.subgroup ?? 0);
    });
    return list;
  }

  Bell? bellFor(int slot) {
    if (slot < 1 || slot > bells.length) return null;
    return bells[slot - 1];
  }

  Schedule copyWith({
    List<Bell>? bells,
    Map<int, List<Lesson>>? lessons,
    int? groupId,
    String? groupName,
    DateTime? upperWeekStart,
    DateTime? updatedAt,
    String? source,
  }) {
    return Schedule(
      bells: bells ?? this.bells,
      lessons: lessons ?? this.lessons,
      groupId: groupId ?? this.groupId,
      groupName: groupName ?? this.groupName,
      upperWeekStart: upperWeekStart ?? this.upperWeekStart,
      updatedAt: updatedAt ?? this.updatedAt,
      source: source ?? this.source,
    );
  }

  Map<String, dynamic> toJson() => {
    'bells': bells.map((bell) => bell.toJson()).toList(),
    'lessons': lessons.map(
      (weekday, list) =>
          MapEntry(weekday.toString(), list.map((lesson) => lesson.toJson()).toList()),
    ),
    if (groupId != null) 'groupId': groupId,
    if (groupName.isNotEmpty) 'groupName': groupName,
    if (upperWeekStart != null)
      'upperWeekStart': _dateOnly(upperWeekStart!),
    if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
    'source': source,
  };

  factory Schedule.fromJson(Map<String, dynamic> json) {
    final rawBells = (json['bells'] as List<dynamic>? ?? const []);
    final rawLessons = (json['lessons'] as Map<String, dynamic>? ?? const {});
    return Schedule(
      bells: rawBells
          .map((item) => Bell.fromJson(item as Map<String, dynamic>))
          .toList(),
      lessons: rawLessons.map(
        (key, value) => MapEntry(
          int.tryParse(key) ?? 1,
          (value as List<dynamic>)
              .map((item) => Lesson.fromJson(item as Map<String, dynamic>))
              .toList(),
        ),
      ),
      groupId: (json['groupId'] as num?)?.toInt(),
      groupName: json['groupName'] as String? ?? '',
      upperWeekStart: DateTime.tryParse(json['upperWeekStart'] as String? ?? ''),
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? ''),
      source: json['source'] as String? ?? 'demo',
    );
  }

  static String _dateOnly(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }
}
