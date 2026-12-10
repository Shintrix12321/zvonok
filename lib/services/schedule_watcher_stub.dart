class ScheduleWatcher {
  ScheduleWatcher._();
  static final ScheduleWatcher instance = ScheduleWatcher._();

  Future<void> start() async {}
  Future<void> watch(dynamic group) async {}
  static String fingerprint(dynamic schedule) => '';
  Future<void> remember(String fingerprint) async {}
  static Future<void> registerServiceWorker() async {}
}
