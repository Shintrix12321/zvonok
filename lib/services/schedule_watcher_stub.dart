import 'college_api.dart';

/// Долгая подписка на изменения расписания.
///
/// На мобильных платформах сервера «Звонка» нет: расписание обновляется
/// обычными запросами к сайту колледжа, поэтому здесь пустая заглушка.
/// Реализация для браузера лежит в `schedule_watcher_web.dart`.
class ScheduleWatcher {
  ScheduleWatcher._();

  static final ScheduleWatcher instance = ScheduleWatcher._();

  Future<void> start() async {}

  /// Сообщает серверу, за какой группой следить.
  Future<void> watch(CollegeGroup group) async {}

  Future<void> remember(String fingerprint) async {}

  /// Локальное уведомление в браузере. На телефоне не используется.
  static Future<void> showWebNotification({
    required String title,
    required String body,
  }) async {}

  /// Разрешение на уведомления в браузере.
  static Future<void> requestWebPermission() async {}
}
