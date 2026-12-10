import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web/web.dart' as web;

import '../models/schedule.dart';
import 'college_api.dart';

/// Долгая подписка на изменения расписания.
///
/// В браузере сервер «Звонка» держит WebSocket и присылает событие,
/// как только на сайте появилось новое расписание. Пока вкладка открыта,
/// показываем системное уведомление через Service Worker.
class ScheduleWatcher {
  ScheduleWatcher._();

  static final ScheduleWatcher instance = ScheduleWatcher._();

  static const _kGroup = 'watch.group.v1';
  static const _kPrint = 'watch.print.v1';

  web.WebSocket? _socket;
  Timer? _retry;
  Timer? _ping;
  bool _running = false;

  Future<void> start() async {
    if (!kIsWeb || _running) return;
    _running = true;
    await registerServiceWorker();
    // На статическом хостинге (GitHub Pages) сервера «Звонка» нет —
    // WebSocket не открываем, чтобы не крутить бесконечные переподключения.
    if (CollegeApi.useStaticData) return;
    _connect();
  }

  /// Сообщает серверу, за какой группой следить.
  Future<void> watch(CollegeGroup group) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kGroup, '${group.id}');
    if (!kIsWeb) return;
    await registerServiceWorker();
    if (CollegeApi.useStaticData) return;
    await httpPost('/api/watch', {
      'groupId': group.id,
      'name': group.name,
    });
  }

  /// Отпечаток расписания группы — чтобы заметить изменения без сервера.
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
        buffer
          ..write(lesson.slot)
          ..write('|')
          ..write(lesson.subject)
          ..write('|')
          ..write(lesson.room)
          ..write('|')
          ..write(lesson.teacher)
          ..write(lesson.week)
          ..write(';');
      }
    }
    return buffer.toString();
  }

  Future<void> remember(String fingerprint) async {
    if (!kIsWeb) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kPrint, fingerprint);
  }

  void _connect() {
    _retry?.cancel();
    final location = web.window.location;
    final scheme = location.protocol == 'https:' ? 'wss' : 'ws';
    final uri = '${scheme}://${location.host}/api/ws';
    try {
      _socket = web.WebSocket(uri);
      _socket!.onMessage.listen((event) {
        final data = event.data.dartify();
        if (data is String) unawaited(_onMessage(data));
      });
      _socket!.onClose.listen((_) => _scheduleRetry());
      _socket!.onError.listen((_) => _scheduleRetry());
    } catch (_) {
      _scheduleRetry();
      return;
    }
    _ping?.cancel();
    _ping = Timer.periodic(const Duration(seconds: 40), (_) {
      try {
        _socket?.send('ping'.toJS);
      } catch (_) {
        // Сокет уже закрыт — переподключимся по onClose.
      }
    });
  }

  void _scheduleRetry() {
    _retry?.cancel();
    _retry = Timer(const Duration(seconds: 10), _connect);
  }

  Future<void> _onMessage(String message) async {
    try {
      final data = jsonDecode(message) as Map<String, dynamic>;
      if (data['type'] == 'schedule') {
        await _onRemoteSchedule(data);
      }
    } catch (error) {
      debugPrint('Событие расписания: $error');
    }
  }

  Future<void> _onRemoteSchedule(Map<String, dynamic> data) async {
    final name = data['group'] as String? ?? '';
    final first = data['first'] == true;
    await showWebNotification(
      title: first ? 'Доступно расписание' : 'Расписание обновлено',
      body: first
          ? 'гр. $name — пары на эту неделю уже на сайте'
          : 'гр. $name — появились изменения',
    );
  }

  /// Показывает уведомление через Service Worker. Работает и в установленной
  /// на главный экран PWA — пока приложение открыто.
  static Future<void> showWebNotification({
    required String title,
    required String body,
  }) async {
    if (!kIsWeb) return;
    try {
      final granted = await web.Notification.requestPermission().toDart;
      if (granted.toDart != 'granted') return;
      await registerServiceWorker();
      swRegistration?.showNotification(
        title,
        web.NotificationOptions(
          body: body,
          icon: './icons/Icon-192.png',
          tag: 'zvonok-schedule',
        ),
      );
    } catch (error) {
      debugPrint('Web-уведомление: $error');
    }
  }

  /// Спрашивает разрешение на уведомления в браузере.
  static Future<void> requestWebPermission() async {
    if (!kIsWeb) return;
    try {
      await web.Notification.requestPermission().toDart;
    } catch (error) {
      debugPrint('Разрешение на уведомления: $error');
    }
  }

  /// Регистрирует Service Worker для push и уведомлений.
  static web.ServiceWorkerRegistration? swRegistration;

  static Future<void> registerServiceWorker() async {
    if (!kIsWeb) return;
    try {
      swRegistration = await web.window.navigator.serviceWorker
          .register('zvonok-sw.js'.toJS)
          .toDart;
      // На статическом хостинге сервера push нет — подписка не нужна.
      if (CollegeApi.useStaticData) return;
      final key = await fetchVapidKey();
      if (key == null || key.isEmpty) return;
      final subscription = await swRegistration!.pushManager
          .subscribe(
            web.PushSubscriptionOptionsInit(
              userVisibleOnly: true,
              applicationServerKey: base64Url
                  .decode(key.replaceAll('=', ''))
                  .toJS,
            ),
          )
          .toDart;
      await httpPost('/api/subscribe', {
        'endpoint': subscription.endpoint,
        'keys': {
          'p256dh': subscription.getKey('p256dh')?.toDart,
          'auth': subscription.getKey('auth')?.toDart,
        },
      });
    } catch (error) {
      debugPrint('Service Worker: $error');
    }
  }

  static Future<String?> fetchVapidKey() async {
    try {
      final response = await http.get(Uri.base.resolve('api/vapid'));
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return data['key'] as String?;
    } catch (_) {
      return null;
    }
  }

  static Future<void> httpPost(String path, Map<String, dynamic> body) async {
    try {
      await http.post(
        Uri.base.resolve(path.replaceFirst(RegExp(r'^/'), '')),
        headers: const {'content-type': 'application/json'},
        body: jsonEncode(body),
      );
    } catch (error) {
      debugPrint('Запрос $path: $error');
    }
  }
}
