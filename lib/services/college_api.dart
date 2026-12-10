import 'dart:async';
import 'dart:convert';

import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;

import '../models/schedule.dart';

/// Группа колледжа из списка на сайте.
class CollegeGroup {
  const CollegeGroup({
    required this.id,
    required this.name,
    required this.course,
    this.study = '',
    this.specialty = '',
    this.hasSchedule = true,
  });

  final int id;
  final String name;
  final int course;
  final String study;
  final String specialty;
  final bool hasSchedule;

  String get displayName => name.trim();

  String get courseLabel => '$course курс';
}

/// Одна пара преподавателя в расписании колледжа.
class TeacherSlot {
  const TeacherSlot({
    required this.weekday,
    required this.slot,
    required this.room,
    required this.subject,
    this.group = '',
    this.week = 0,
  });

  /// 1 — понедельник … 6 — суббота.
  final int weekday;
  final int slot;
  final String room;
  final String subject;
  final String group;

  /// 0 — каждую неделю, 1 — верхняя, 2 — нижняя.
  final int week;

  TeacherSlot copyWith({
    int? weekday,
    int? slot,
    String? room,
    String? subject,
    String? group,
    int? week,
  }) {
    return TeacherSlot(
      weekday: weekday ?? this.weekday,
      slot: slot ?? this.slot,
      room: room ?? this.room,
      subject: subject ?? this.subject,
      group: group ?? this.group,
      week: week ?? this.week,
    );
  }

  Map<String, dynamic> toJson() => {
    'weekday': weekday,
    'slot': slot,
    'room': room,
    'subject': subject,
    if (group.isNotEmpty) 'group': group,
    if (week != 0) 'week': week,
  };

  factory TeacherSlot.fromJson(Map<String, dynamic> json) {
    return TeacherSlot(
      weekday: (json['weekday'] as num?)?.toInt() ?? 1,
      slot: (json['slot'] as num?)?.toInt() ?? 1,
      room: json['room'] as String? ?? '',
      subject: json['subject'] as String? ?? '',
      group: json['group'] as String? ?? '',
      week: (json['week'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Преподаватель с кабинетами и парами по дням.
class CollegeTeacher {
  const CollegeTeacher({
    required this.name,
    required this.slots,
    this.id,
    this.shortNameText = '',
  });

  final String name;
  final List<TeacherSlot> slots;

  /// ID на сайте: `/site/schedule/staff/<id>/<дата>`.
  final int? id;

  /// «Валеева А. Р.» из списка сайта.
  final String shortNameText;

  List<TeacherSlot> get lessons => slots;

  /// Кабинеты, в которых он(а) ведёт пары.
  List<String> get rooms {
    final unique = slots
        .map((slot) => slot.room.trim())
        .where((room) => room.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    return unique;
  }

  Map<int, List<TeacherSlot>> get byDay {
    final map = <int, List<TeacherSlot>>{};
    for (final slot in slots) {
      map.putIfAbsent(slot.weekday, () => []).add(slot);
    }
    for (final list in map.values) {
      list.sort((a, b) => a.slot.compareTo(b.slot));
    }
    return map;
  }

  /// Инициалы: «Мукалляпова А. И.» → «МА».
  String get shortName {
    final parts = name
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    final first = parts.first.substring(0, 1).toUpperCase();
    final rest = parts
        .skip(1)
        .map((part) => part.replaceAll('.', '').trim())
        .where((part) => part.isNotEmpty)
        .map((part) => part.substring(0, 1).toUpperCase())
        .join();
    return '$first$rest';
  }
}

/// Расписание, разобранное с сайта колледжа.
class CollegeSchedule {
  const CollegeSchedule({
    required this.bells,
    required this.lessons,
    required this.groupName,
    required this.upperWeekStart,
    required this.publishedDays,
  });

  final List<Bell> bells;
  final Map<int, List<Lesson>> lessons;
  final String groupName;
  final DateTime upperWeekStart;
  final Set<int> publishedDays;
}

class CollegeApiException implements Exception {
  const CollegeApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Клиент расписания Ишимбайского нефтяного колледжа.
///
/// На телефоне запросы идут напрямую на ishnk.ru. В веб-предпросмотре —
/// через локальный прокси `/api/ishnk`, потому что браузер блокирует CORS.
class CollegeApi {
  const CollegeApi._();

  static const String site = 'http://www.ishnk.ru/2025';

  /// В вебе данные читаются из статического среза `/data/*.json`,
  /// который готовит GitHub Actions: так браузер не упирается в CORS
  /// и в блокировку HTTP-запросов со страницы HTTPS.
  static bool useStaticData = false;

  /// Локальный предпросмотр: запросы идут через `/api/ishnk`.
  static bool useLocalProxy = false;

  /// Для инструментов вне Flutter (скрипт среза данных).
  static Uri? staticBaseOverride;

  static void configure({
    required bool staticData,
    required bool localProxy,
  }) {
    useStaticData = staticData;
    useLocalProxy = localProxy;
  }

  static const List<Bell> _fallbackBells = [
    Bell(start: 510, end: 590), // 08:30 — 09:50
    Bell(start: 600, end: 680), // 10:00 — 11:20
    Bell(start: 695, end: 775), // 11:35 — 12:55
    Bell(start: 805, end: 885), // 13:25 — 14:45
    Bell(start: 895, end: 975), // 14:55 — 16:15
    Bell(start: 990, end: 1070), // 16:30 — 17:50
    Bell(start: 1080, end: 1160), // 18:00 — 19:20
    Bell(start: 1170, end: 1250), // 19:30 — 20:50
  ];

  static Uri _uri(String path) {
    if (useLocalProxy) {
      final base = Uri.base;
      return Uri(
        scheme: base.scheme,
        host: base.host,
        port: base.hasPort ? base.port : null,
        path: '/api/ishnk$path',
      );
    }
    return Uri.parse('$site$path');
  }

  /// Адрес файла статического среза. Параметр `v` сбрасывает кэш браузера.
  static Uri _dataUri(String name) {
    final base = staticBaseOverride ?? Uri.base;
    final stamp = DateTime.now().millisecondsSinceEpoch ~/ 60000;
    return base.resolve('data/$name').replace(
      queryParameters: {'v': '$stamp'},
    );
  }

  static Future<http.Response> _getStatic(
    String name, {
    String? missing,
  }) async {
    final response = await http
        .get(_dataUri(name))
        .timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) {
      if (response.statusCode == 404 && missing != null) {
        throw CollegeApiException(missing);
      }
      throw CollegeApiException(
        'Данные расписания ещё готовятся (${response.statusCode})',
      );
    }
    return response;
  }

  static Future<http.Response> _get(String path) async {
    final response = await http
        .get(_uri(path), headers: const {'Accept': 'text/html'})
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      throw CollegeApiException(
        'Сайт колледжа ответил ${response.statusCode}',
      );
    }
    return response;
  }

  /// Список всех групп. Сайт отдаёт JSON только XHR-запросам.
  static Future<List<CollegeGroup>> fetchGroups() async {
    if (useStaticData) {
      try {
        final response = await _getStatic('groups.json');
        return parseGroups(utf8.decode(response.bodyBytes));
      } catch (error) {
        throw CollegeApiException(
          'Список групп ещё готовится на сервере. '
          'Попробуй через минуту.',
        );
      }
    }
    final client = http.Client();
    try {
      final response = await client
          .get(
            _uri('/json/groups'),
            headers: const {
              'X-Requested-With': 'XMLHttpRequest',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) {
        throw CollegeApiException(
          'Не удалось получить список групп (${response.statusCode})',
        );
      }
      return parseGroups(utf8.decode(response.bodyBytes));
    } on TimeoutException {
      throw const CollegeApiException('Сайт колледжа не отвечает');
    } finally {
      client.close();
    }
  }

  /// Разбирает JSON со списком групп. Вынесено отдельно для тестов.
  static List<CollegeGroup> parseGroups(String body) {
    final raw = jsonDecode(body);
    if (raw is! Map<String, dynamic>) {
      throw const CollegeApiException('Неожиданный ответ сайта');
    }
    final groupsRaw = raw['groups'];
    if (groupsRaw is! Map<String, dynamic>) {
      throw const CollegeApiException('В ответе сайта нет групп');
    }
    final groups = <int, CollegeGroup>{};
    for (final value in groupsRaw.values) {
      if (value is! Map<String, dynamic>) continue;
      final id = (value['id'] as num?)?.toInt() ??
          (value['idGroup'] as num?)?.toInt();
      if (id == null || id <= 0) continue;
      final name = (value['Name'] as String?)?.trim() ??
          (value['outName'] as String?)?.trim() ??
          'Группа $id';
      final course = (value['realCourse'] as num?)?.toInt() ??
          (value['Kurs'] as num?)?.toInt() ??
          0;
      groups[id] = CollegeGroup(
        id: id,
        name: name.replaceFirst(RegExp(r'^гр\.\s*'), ''),
        course: course,
        study: (value['Study'] as String?) ?? '',
        specialty: (value['idSpecialty'] as num?)?.toString() ?? '',
        hasSchedule: (value['isSchedule'] as num?)?.toInt() != 0,
      );
    }
    final list = groups.values.toList()
      ..sort((a, b) {
        final byCourse = a.course.compareTo(b.course);
        if (byCourse != 0) return byCourse;
        return a.name.compareTo(b.name);
      });
    if (list.isEmpty) {
      throw const CollegeApiException('Сайт не вернул ни одной группы');
    }
    return list;
  }

  static _TeacherCache? _teachersCache;
  static DateTime? _teacherUpperWeekStart;
  static Map<int, CollegeTeacher> _teachersById = const {};

  static String _subjectFromColumn(Element column) {
    final node = column.querySelector('.px-3.py-1.h5 b, .changesPair b');
    final subject = _clean(node?.text ?? '');
    return _isPlaceholder(subject) ? '' : subject;
  }

  /// Список преподавателей с сайта: `/2025/json/staffs`.
  static Future<List<CollegeTeacher>> fetchTeachers({
    void Function(int done, int total)? onProgress,
  }) async {
    final cached = _teachersCache;
    if (cached != null &&
        DateTime.now().difference(cached.at) < const Duration(hours: 6)) {
      return cached.teachers;
    }
    if (useStaticData) {
      try {
        final response = await _getStatic('teachers.json');
        final parsed = _parseStaticTeachers(utf8.decode(response.bodyBytes));
        _teachersCache = _TeacherCache(DateTime.now(), parsed.teachers);
        _teacherUpperWeekStart = parsed.upperWeekStart;
        _teachersById = {
          for (final teacher in parsed.teachers)
            if (teacher.id != null) teacher.id!: teacher,
        };
        onProgress?.call(parsed.teachers.length, parsed.teachers.length);
        return parsed.teachers;
      } catch (error) {
        throw const CollegeApiException(
          'Преподаватели ещё готовятся на сервере. Попробуй через минуту.',
        );
      }
    }
    final client = http.Client();
    try {
      final response = await client
          .post(
            _uri('/json/staffs'),
            headers: const {
              'X-Requested-With': 'XMLHttpRequest',
              'Content-Type': 'application/x-www-form-urlencoded',
              'Accept': 'application/json',
            },
            body: 'search=',
          )
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) {
        throw CollegeApiException(
          'Не удалось получить преподавателей (${response.statusCode})',
        );
      }
      final teachers = parseTeachers(utf8.decode(response.bodyBytes));
      onProgress?.call(teachers.length, teachers.length);
      _teachersCache = _TeacherCache(DateTime.now(), teachers);
      _teachersById = {
        for (final teacher in teachers)
          if (teacher.id != null) teacher.id!: teacher,
      };
      return teachers;
    } on TimeoutException {
      throw const CollegeApiException('Сайт колледжа не отвечает');
    } finally {
      client.close();
    }
  }

  static _StaticTeachers _parseStaticTeachers(String body) {
    final raw = jsonDecode(body);
    final map = raw is Map<String, dynamic>
        ? raw
        : <String, dynamic>{'teachers': raw};
    final list = (map['teachers'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(
          (item) => CollegeTeacher(
            id: (item['id'] as num?)?.toInt(),
            name: item['name'] as String? ?? '',
            shortNameText: item['shortNameText'] as String? ?? '',
            slots: (item['slots'] as List<dynamic>? ?? const [])
                .whereType<Map<String, dynamic>>()
                .map(TeacherSlot.fromJson)
                .toList(),
          ),
        )
        .where((teacher) => teacher.name.isNotEmpty)
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    if (list.isEmpty) {
      throw const CollegeApiException('В срезе нет преподавателей');
    }
    final anchor = DateTime.tryParse(
      map['upperWeekStart'] as String? ?? '',
    );
    return _StaticTeachers(
      teachers: list,
      upperWeekStart: anchor == null
          ? null
          : DateTime(anchor.year, anchor.month, anchor.day),
    );
  }

  /// Разбирает JSON преподавателей. Вынесено отдельно для тестов.
  static List<CollegeTeacher> parseTeachers(String body) {
    final raw = jsonDecode(body);
    if (raw is! Map<String, dynamic>) {
      throw const CollegeApiException('Неожиданный ответ сайта');
    }
    final staffsRaw = raw['staffs'];
    if (staffsRaw is! Map<String, dynamic>) {
      throw const CollegeApiException('В ответе сайта нет преподавателей');
    }
    final list = <CollegeTeacher>[];
    for (final value in staffsRaw.values) {
      if (value is! Map<String, dynamic>) continue;
      final id = (value['id'] as num?)?.toInt();
      final family = (value['Family'] as String?)?.trim() ?? '';
      if (id == null || family.isEmpty) continue;
      final name = (value['Name'] as String?)?.trim() ?? '';
      final father = (value['Father'] as String?)?.trim() ?? '';
      final full = [family, name, father]
          .where((part) => part.isNotEmpty)
          .join(' ');
      final initials = [
        if (name.isNotEmpty) '${name[0]}.',
        if (father.isNotEmpty) '${father[0]}.',
      ].join(' ');
      list.add(
        CollegeTeacher(
          id: id,
          name: full,
          shortNameText: '$family $initials'.trim(),
          slots: const [],
        ),
      );
    }
    list.sort((a, b) => a.name.compareTo(b.name));
    if (list.isEmpty) {
      throw const CollegeApiException('Сайт не вернул преподавателей');
    }
    return list;
  }

  /// Расписание одного преподавателя на день [date].
  static Future<TeacherDay> fetchTeacherDay(int id, DateTime date) async {
    if (useStaticData) {
      try {
        await fetchTeachers();
        final teacher = _teachersById[id];
        if (teacher != null) {
          final parity = _parityFor(date);
          final slots = teacher.slots
              .where(
                (slot) =>
                    slot.weekday == date.weekday &&
                    (slot.week == 0 || parity == 0 || slot.week == parity),
              )
              .toList()
            ..sort((a, b) => a.slot.compareTo(b.slot));
          return TeacherDay(
            header: teacher.name,
            slots: slots,
            closed: false,
          );
        }
      } catch (_) {
        // Ниже пробуем живую страницу — вдруг локальный сервер доступен.
      }
    }
    final response = await _get('/site/schedule/staff/$id/${_dateOnly(date)}');
    return parseTeacherDay(response.body);
  }

  static int _parityFor(DateTime date) {
    final anchor = _teacherUpperWeekStart;
    if (anchor == null) return 0;
    final day = DateTime(date.year, date.month, date.day);
    final monday = day.subtract(Duration(days: day.weekday - 1));
    final weeks = (monday.difference(anchor).inDays / 7).floor();
    return weeks.isEven ? Lesson.upperWeek : Lesson.lowerWeek;
  }

  /// Разбирает страницу преподавателя: пары с кабинетом и группой.
  static TeacherDay parseTeacherDay(String raw) {
    final doc = html_parser.parse(raw);
    final header = _clean(doc.querySelector('.header3')?.text ?? '');
    final slots = <TeacherSlot>[];
    for (final card in doc.querySelectorAll('div.card.myCard')) {
      final pairLabel = _clean(
        card.querySelector('.card-header span.h3')?.text ?? '',
      );
      final pair = _romanToInt(pairLabel);
      if (pair == null) continue;
      for (final row in card.querySelectorAll('.d-flex.flex-column')) {
        final room = _labelAfter(row, 'ауд');
        final group = _labelAfter(row, 'гр');
        final subject = _subjectFromColumn(row);
        if (subject.isEmpty) continue;
        slots.add(
          TeacherSlot(
            weekday: 0,
            slot: pair,
            room: room,
            subject: subject,
            group: group,
          ),
        );
      }
    }
    final closed = header.contains('Закрыто') ||
        _clean(doc.querySelector('.miniInfo')?.text ?? '').contains('Закрыто');
    return TeacherDay(header: header, slots: slots, closed: closed);
  }

  /// Достаёт подпись после «ауд.» или «гр.» в строке карточки.
  static String _labelAfter(Element row, String label) {
    final own = _clean(row.text.replaceAll(RegExp(r'\s+'), ' '));
    final pattern = RegExp(
      '(?:^|\\s)$label\\.?\\s*([^\\s]+)',
      caseSensitive: false,
    );
    final match = pattern.firstMatch(own);
    return match?.group(1) ?? '';
  }

  /// Загружает расписание группы на неделю, в которой находится [date].
  ///
  /// Сайт отдаёт полную таблицу на семестр (верхняя и нижняя недели) плюс
  /// уточнения на конкретный день. Мы берём базу один раз и накладываем
  /// опубликованные дни недели.
  ///
  /// [weekdays] позволяет скачать не все шесть дней, а только нужные —
  /// так срез для веба обновляется быстрее и не грузит сайт колледжа.
  static Future<CollegeSchedule> fetchWeek(
    int groupId,
    DateTime date, {
    Set<int>? weekdays,
  }) async {
    if (useStaticData) {
      try {
        final response = await _getStatic(
          'group_$groupId.json',
          missing: 'У этой группы пока нет расписания на сайте колледжа',
        );
        return _scheduleFromJson(
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>,
        );
      } on CollegeApiException {
        rethrow;
      } catch (error) {
        throw const CollegeApiException(
          'Расписание этой группы ещё готовится на сервере. '
          'Попробуй через минуту.',
        );
      }
    }

    final monday = DateTime(
      date.year,
      date.month,
      date.day,
    ).subtract(Duration(days: date.weekday - 1));
    final days = (weekdays ?? {1, 2, 3, 4, 5, 6}).toList()..sort();

    final pages = <DateTime, String>{};
    try {
      await Future.wait([
        for (final weekday in days)
          _get(
            '/site/schedule/group/$groupId/'
            '${_dateOnly(monday.add(Duration(days: weekday - 1)))}',
          ).then((response) {
            pages[monday.add(Duration(days: weekday - 1))] = response.body;
          }),
      ]);
    } on TimeoutException {
      throw const CollegeApiException('Сайт колледжа не отвечает');
    }

    CollegeSchedule? base;
    final lessons = <int, List<Lesson>>{};
    final published = <int>{};

    for (final weekday in days) {
      final day = monday.add(Duration(days: weekday - 1));
      final raw = pages[day];
      if (raw == null) continue;
      final parsed = _parseDay(raw, day, groupId);
      if (base == null) {
        base = parsed.base;
        for (final entry in parsed.base.lessons.entries) {
          lessons[entry.key] = List<Lesson>.of(entry.value);
        }
      }
      if (parsed.dayLessons != null) {
        published.add(day.weekday);
        final current = lessons[day.weekday] ?? <Lesson>[];
        final parity = parsed.parity;
        // Заменяем только пары этой недели, вторую неделю не трогаем.
        lessons[day.weekday] = [
          ...current.where((lesson) => lesson.week != parity),
          ...parsed.dayLessons!,
        ];
      }
    }

    if (base == null) {
      throw const CollegeApiException('Не удалось прочитать расписание');
    }

    return CollegeSchedule(
      bells: base.bells,
      lessons: lessons,
      groupName: base.groupName,
      upperWeekStart: base.upperWeekStart,
      publishedDays: published,
    );
  }

  /// Восстанавливает расписание из статического JSON-среза.
  static CollegeSchedule _scheduleFromJson(Map<String, dynamic> json) {
    final schedule = Schedule.fromJson(json);
    final published = (json['publishedDays'] as List<dynamic>? ?? const [])
        .whereType<num>()
        .map((value) => value.toInt())
        .toSet();
    return CollegeSchedule(
      bells: schedule.bells,
      lessons: schedule.lessons,
      groupName: schedule.groupName,
      upperWeekStart: schedule.upperWeekStart ?? DateTime.now(),
      publishedDays: published,
    );
  }

  /// Разбирает сохранённую страницу группы. Полезно для тестов и импорта.
  static CollegeSchedule parseHtml(
    String raw, {
    required DateTime date,
    int groupId = 0,
  }) {
    final parsed = _parseDay(raw, date, groupId);
    final lessons = <int, List<Lesson>>{};
    for (final entry in parsed.base.lessons.entries) {
      lessons[entry.key] = List<Lesson>.of(entry.value);
    }
    final dayLessons = parsed.dayLessons;
    if (dayLessons != null) {
      final current = lessons[date.weekday] ?? <Lesson>[];
      lessons[date.weekday] = [
        ...current.where((lesson) => lesson.week != parsed.parity),
        ...dayLessons,
      ];
    }
    return CollegeSchedule(
      bells: parsed.base.bells,
      lessons: lessons,
      groupName: parsed.base.groupName,
      upperWeekStart: parsed.base.upperWeekStart,
      publishedDays: dayLessons == null ? const {} : {date.weekday},
    );
  }

  static _ParsedPage _parseDay(String raw, DateTime date, int groupId) {    final doc = html_parser.parse(raw);
    final bodyText = _clean(doc.body?.text ?? '').replaceAll(RegExp(r'\s+'), ' ');
    if (bodyText.contains('Страничка не найдена')) {
      throw const CollegeApiException('Группа не найдена на сайте');
    }

    final bells = _parseBells(doc) ?? _fallbackBells;
    final table = _findBaseTable(doc);
    if (table == null) {
      throw const CollegeApiException(
        'На сайте нет общего расписания для этой группы',
      );
    }

    final lessons = _parseBaseTable(table);
    final groupName = _parseGroupName(doc) ?? 'Группа $groupId';
    final parity = bodyText.contains('эта неделя нижняя')
        ? Lesson.lowerWeek
        : Lesson.upperWeek;
    final monday = DateTime(
      date.year,
      date.month,
      date.day,
    ).subtract(Duration(days: date.weekday - 1));
    final upperWeekStart = parity == Lesson.upperWeek
        ? monday
        : monday.subtract(const Duration(days: 7));

    final base = CollegeSchedule(
      bells: bells,
      lessons: lessons,
      groupName: groupName,
      upperWeekStart: upperWeekStart,
      publishedDays: const {},
    );

    List<Lesson>? dayLessons;
    final notPublished = RegExp(
      r'Расписание занятий группы .{0,80}?не опубликовано',
      dotAll: true,
    ).hasMatch(bodyText);
    if (!notPublished) {
      final cards = _parseDayCards(doc, date, parity);
      if (cards != null) dayLessons = cards;
    }

    return _ParsedPage(base: base, dayLessons: dayLessons, parity: parity);
  }

  static String? _parseGroupName(Document doc) {
    final header = doc.querySelector('.header3');
    if (header == null) return null;
    final text = _clean(header.text).replaceAll(RegExp(r'\s+'), ' ');
    final match = RegExp(r'группы\s+(.+?)(?:на\s|$)').firstMatch(text);
    if (match == null) return null;
    return match.group(1)?.trim();
  }

  static Element? _findBaseTable(Document doc) {
    for (final table in doc.querySelectorAll('table')) {
      final text = _clean(table.text);
      if (text.contains('верхняя неделя') && text.contains('нижняя неделя')) {
        return table;
      }
    }
    return null;
  }

  static List<Bell>? _parseBells(Document doc) {
    final rows = doc.querySelectorAll('.outCalls .d-flex');
    final byNumber = <int, Bell>{};
    for (final row in rows) {
      final pair = row.querySelector('.pair');
      if (pair == null) continue;
      final number = _romanToInt(_clean(pair.text));
      if (number == null) continue;
      final timeCell = row.querySelector('.text-nowrap');
      if (timeCell == null) continue;
      final match = RegExp(
        r'(\d{2})\s*(\d{2})\s*[-—]\s*(\d{2})\s*(\d{2})',
      ).firstMatch(_clean(timeCell.text).replaceAll(RegExp(r'\s+'), ' '));
      if (match == null) continue;
      final start =
          int.parse(match.group(1)!) * 60 + int.parse(match.group(2)!);
      final end = int.parse(match.group(3)!) * 60 + int.parse(match.group(4)!);
      byNumber[number] = Bell(start: start, end: end);
    }
    if (byNumber.isEmpty) return null;
    final max = byNumber.keys.reduce((a, b) => a > b ? a : b);
    return [
      for (var index = 1; index <= max; index++)
        byNumber[index] ??
            (index <= _fallbackBells.length
                ? _fallbackBells[index - 1]
                : _fallbackBells.last),
    ];
  }

  static Map<int, List<Lesson>> _parseBaseTable(Element table) {
    final result = <int, List<Lesson>>{};
    var weekday = 0;
    var upperPair = 0;
    var lowerPair = 0;
    var index = 0;

    for (final row in table.querySelectorAll('tr')) {
      final rawCells = row.children
          .where((element) => element.localName == 'td')
          .toList();
      if (rawCells.isEmpty) continue;

      var cells = rawCells;
      final dayCell = rawCells.first.querySelector('.verticalText');
      if (dayCell != null) {
        final parsedDay = _weekdayFromText(_clean(dayCell.text));
        if (parsedDay != null) weekday = parsedDay;
        cells = rawCells.sublist(1);
      }
      if (weekday == 0 || cells.length < 8) continue;

      final upperHasPair = _romanToInt(_clean(cells.first.text)) != null;
      final upperSize = upperHasPair ? 5 : 4;
      if (cells.length < upperSize + 4) continue;
      final upper = cells.sublist(0, upperSize);
      final lower = cells.sublist(upperSize);
      final lowerHasPair =
          lower.isNotEmpty && _romanToInt(_clean(lower.first.text)) != null;
      if (lower.length < (lowerHasPair ? 5 : 4)) continue;

      if (upperHasPair) {
        upperPair = _romanToInt(_clean(upper[0].text)) ?? upperPair;
      }
      if (lowerHasPair) {
        lowerPair = _romanToInt(_clean(lower[0].text)) ?? lowerPair;
      }

      final upperLesson = _lessonFromCells(
        cells: upper,
        hasPairCell: upperHasPair,
        pair: upperPair,
        weekday: weekday,
        week: Lesson.upperWeek,
        idSeed: 'u${index++}',
      );
      if (upperLesson != null) {
        result.putIfAbsent(weekday, () => []).add(upperLesson);
      }
      final lowerLesson = _lessonFromCells(
        cells: lower,
        hasPairCell: lowerHasPair,
        pair: lowerPair,
        weekday: weekday,
        week: Lesson.lowerWeek,
        idSeed: 'l${index++}',
      );
      if (lowerLesson != null) {
        result.putIfAbsent(weekday, () => []).add(lowerLesson);
      }
    }
    return result;
  }

  static Lesson? _lessonFromCells({
    required List<Element> cells,
    required bool hasPairCell,
    required int pair,
    required int weekday,
    required int week,
    required String idSeed,
  }) {
    final offset = hasPairCell ? 1 : 0;
    if (cells.length < offset + 4 || pair == 0) return null;
    final subjectCell = cells[offset + 1];
    final subject = _subjectFromCell(subjectCell);
    if (subject.isEmpty) return null;
    final subgroupText = _clean(cells[offset].text);
    final subgroup = int.tryParse(
      RegExp(r'\d+').firstMatch(subgroupText)?.group(0) ?? '',
    );
    final room = _clean(cells[offset + 2].text).replaceAll(RegExp(r'\s+'), ' ');
    final teacher = _teacherFromCell(cells[offset + 3]);
    return Lesson(
      id: 'site-$weekday-$week-$idSeed-${pair}-${subgroup ?? 0}',
      subject: subject,
      slot: pair,
      room: room,
      teacher: teacher,
      subgroup: subgroup,
      week: week,
      kind: _kindFromText(subject),
    );
  }

  static List<Lesson>? _parseDayCards(
    Document doc,
    DateTime date,
    int parity,
  ) {
    final cards = <Element>[];
    for (final card in doc.querySelectorAll('div.card.myCard')) {
      final header = card.querySelector('.card-header');
      if (header == null) continue;
      if (header.querySelector('span.h3') == null) continue;
      cards.add(card);
    }
    if (cards.isEmpty) return null;

    final result = <Lesson>[];
    var index = 0;
    for (final card in cards) {
      final header = card.querySelector('.card-header');
      if (header == null) continue;
      final pairLabel = _clean(header.querySelector('span.h3')?.text ?? '');
      final pair = _romanToInt(pairLabel) ?? 0;
      if (pair == 0) continue;
      final kindText = _clean(
        card.querySelector('.card-body > .text-right.font-italic.small')?.text ??
            '',
      );

      final columns = card.querySelectorAll('.card-body > .d-flex.flex-column');
      if (columns.isEmpty) {
        final lesson = _lessonFromCard(
          card,
          pair: pair,
          weekday: date.weekday,
          week: parity,
          idSeed: 'card${index++}',
          kindText: kindText,
        );
        if (lesson != null) result.add(lesson);
      } else {
        for (final column in columns) {
          final lesson = _lessonFromCard(
            column,
            pair: pair,
            weekday: date.weekday,
            week: parity,
            idSeed: 'card${index++}',
            withSubgroup: true,
            kindText: kindText,
          );
          if (lesson != null) result.add(lesson);
        }
      }
    }
    return result;
  }

  static Lesson? _lessonFromCard(
    Element element, {
    required int pair,
    required int weekday,
    required int week,
    required String idSeed,
    bool withSubgroup = false,
    String kindText = '',
  }) {
    final subjectNode = element.querySelector(
      '.px-3.py-1.h5 .d-md-block b, .px-3.py-1.h5 .d-none.d-md-block b',
    );
    final subject = _clean(subjectNode?.text ?? '');
    if (_isPlaceholder(subject)) return null;

    final room = _roomFromCard(element);

    final teacherNode = element.querySelector('span.Staff');
    final teacher = _clean(
      teacherNode?.attributes['title'] ?? teacherNode?.text ?? '',
    );

    var subgroup = _clean(
      element.querySelector('span.rounded .h5')?.text ?? '',
    );
    if (!withSubgroup) subgroup = '';
    final subgroupValue = int.tryParse(
      RegExp(r'\d+').firstMatch(subgroup)?.group(0) ?? '',
    );

    final kind = _kindFromText(kindText);

    return Lesson(
      id: 'day-$weekday-$week-$idSeed-$pair-${subgroupValue ?? 0}',
      subject: subject,
      slot: pair,
      room: room,
      teacher: teacher,
      subgroup: subgroupValue,
      week: week,
      kind: kind,
    );
  }

  static String _roomFromCard(Element element) {
    for (final span in element.querySelectorAll('.h5')) {
      final parentText = _clean(span.parent?.text ?? '');
      if (parentText.toLowerCase().contains('ауд')) {
        return _clean(span.text);
      }
    }
    return '';
  }

  static String _subjectFromCell(Element cell) {
    final title = cell.attributes['title']?.trim();
    final subject = title != null && title.isNotEmpty
        ? _clean(title)
        : _clean(cell.text);
    if (_isPlaceholder(subject)) return '';
    return subject;
  }

  static bool _isPlaceholder(String value) {
    return value.isEmpty || value.replaceAll(RegExp(r'[.~\s]'), '').isEmpty;
  }

  static String _teacherFromCell(Element cell) {
    final staff = cell.querySelector('span.Staff');
    if (staff != null) {
      final title = staff.attributes['title']?.trim();
      if (title != null && title.isNotEmpty) return _clean(title);
      return _clean(staff.text);
    }
    return _clean(cell.text);
  }

  static LessonKind _kindFromText(String text) {
    final lower = text.toLowerCase();
    if (lower.contains('лаб')) return LessonKind.lab;
    if (lower.contains('практ') || lower.contains('п/з')) {
      return LessonKind.practice;
    }
    if (lower.contains('контр') || lower.contains('зачёт') ||
        lower.contains('зачет')) {
      return LessonKind.test;
    }
    if (lower.contains('лекц')) return LessonKind.lecture;
    return LessonKind.other;
  }

  static String _clean(String value) {
    return value
        .replaceAll('\u00a0', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String _dateOnly(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  static int? _weekdayFromText(String text) {
    const names = {
      'понедельник': DateTime.monday,
      'вторник': DateTime.tuesday,
      'среда': DateTime.wednesday,
      'четверг': DateTime.thursday,
      'пятница': DateTime.friday,
      'суббота': DateTime.saturday,
      'воскресенье': DateTime.sunday,
    };
    return names[text.toLowerCase()];
  }

  static int? _romanToInt(String value) {
    const map = {
      'I': 1,
      'II': 2,
      'III': 3,
      'IV': 4,
      'V': 5,
      'VI': 6,
      'VII': 7,
      'VIII': 8,
      'IX': 9,
      'X': 10,
    };
    return map[value.trim().toUpperCase()];
  }
}

/// Расписание преподавателя на один день.
class TeacherDay {
  const TeacherDay({
    required this.header,
    required this.slots,
    required this.closed,
  });

  final String header;
  final List<TeacherSlot> slots;

  /// Сайт пишет «Закрыто», если расписание скрыто.
  final bool closed;

  bool get isEmpty => slots.isEmpty;
}

class _TeacherCache {
  const _TeacherCache(this.at, this.teachers);

  final DateTime at;
  final List<CollegeTeacher> teachers;
}

class _StaticTeachers {
  const _StaticTeachers({required this.teachers, this.upperWeekStart});

  final List<CollegeTeacher> teachers;
  final DateTime? upperWeekStart;
}

class _ParsedPage {
  const _ParsedPage({
    required this.base,
    required this.dayLessons,
    required this.parity,
  });

  final CollegeSchedule base;
  final List<Lesson>? dayLessons;
  final int parity;
}
