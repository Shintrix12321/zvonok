import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Локальные уведомления о появлении или обновлении расписания.
class NotificationService {
  const NotificationService._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static bool _requesting = false;
  static Future<void>? _initializing;

  /// Инициализация плагина. Повторные вызовы ждут один и тот же запуск,
  /// поэтому гонка между стартом приложения и онбордингом безопасна.
  static Future<void> init() {
    if (kIsWeb || _ready) return Future<void>.value();
    return _initializing ??= _initialize();
  }

  static Future<void> _initialize() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const settings = InitializationSettings(
      android: android,
      iOS: darwin,
      macOS: darwin,
    );
    try {
      await _plugin.initialize(settings: settings);
      _ready = true;
    } catch (error) {
      debugPrint('Уведомления не запустились: $error');
    } finally {
      _initializing = null;
    }
  }

  /// Спрашивает разрешение. На Android 13+ это системный диалог.
  ///
  /// Повторные вызовы безопасны: если разрешение уже выдано, диалог
  /// не показывается. Раньше здесь стоял флаг «спросили один раз», из-за
  /// которого запрос мог потеряться (например, если первый вызов пришёлся
  /// на запуск приложения до появления активности).
  static Future<void> requestPermission() async {
    if (kIsWeb || _requesting) return;
    await init();
    if (!_ready) return;
    _requesting = true;
    try {
      if (Platform.isAndroid) {
        final android = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        final enabled = await android?.areNotificationsEnabled();
        if (enabled == true) return;
        await android?.requestNotificationsPermission();
      } else if (Platform.isIOS || Platform.isMacOS) {
        await _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, badge: true, sound: true);
      }
    } catch (error) {
      debugPrint('Не удалось запросить разрешение на уведомления: $error');
    } finally {
      _requesting = false;
    }
  }

  static Future<void> scheduleAvailable({
    required String group,
    required bool justAppeared,
  }) async {
    if (kIsWeb || !_ready) return;
    const android = AndroidNotificationDetails(
      'schedule_updates',
      'Расписание',
      channelDescription: 'Появление и обновление расписания с сайта колледжа',
      importance: Importance.high,
      priority: Priority.high,
      color: Color(0xFFD49A35),
      icon: '@mipmap/ic_launcher',
    );
    const details = NotificationDetails(
      android: android,
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );
    try {
      await _plugin.show(
        id: justAppeared ? 1001 : 1002,
        title: justAppeared ? 'Доступно расписание' : 'Расписание обновлено',
        body: justAppeared
            ? 'гр. $group — пары на эту неделю уже на сайте'
            : 'гр. $group — появились изменения. Открой приложение',
        notificationDetails: details,
      );
    } catch (error) {
      debugPrint('Не удалось показать уведомление: $error');
    }
  }
}
