/// Выбирает реализацию службы расписания под платформу.
///
/// В браузере доступны Service Worker и WebSocket, а `package:web`
/// не собирается под Android — поэтому импорт условный.
export 'schedule_watcher_stub.dart'
    if (dart.library.js_interop) 'schedule_watcher_web.dart';
