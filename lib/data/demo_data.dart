import '../models/schedule.dart';

/// Стартовое расписание до выбора группы.
///
/// Пар здесь нет — только звонки, чтобы экран не был пустым, пока
/// приложение загружает список групп с сайта колледжа.
class DemoData {
  const DemoData._();

  static Schedule schedule() => const Schedule(
    bells: [
      Bell(start: 510, end: 590), // 08:30 — 09:50
      Bell(start: 600, end: 680), // 10:00 — 11:20
      Bell(start: 695, end: 775), // 11:35 — 12:55
      Bell(start: 805, end: 885), // 13:25 — 14:45
      Bell(start: 895, end: 975), // 14:55 — 16:15
      Bell(start: 990, end: 1070), // 16:30 — 17:50
      Bell(start: 1080, end: 1160), // 18:00 — 19:20
      Bell(start: 1170, end: 1250), // 19:30 — 20:50
    ],
    lessons: {},
    source: 'demo',
  );
}
