import 'dart:typed_data';

import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'models.dart';
import 'strings.dart';

class Notifier {
  static final FlutterLocalNotificationsPlugin plugin = FlutterLocalNotificationsPlugin();

  static const String alarmChannel = 'alarm_v1';
  static const String normalChannel = 'normal_v1';
  static const String infoChannel = 'info_v1';

  static Future<void> init(DidReceiveNotificationResponseCallback onResponse) async {
    tzdata.initializeTimeZones();
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await plugin.initialize(settings, onDidReceiveNotificationResponse: onResponse);

    final android = plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await android?.createNotificationChannel(AndroidNotificationChannel(
      alarmChannel,
      'Alarm reminders',
      description: 'Loud repeating reminders',
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
      vibrationPattern: Int64List.fromList(<int>[0, 800, 400, 800, 400, 800]),
      audioAttributesUsage: AudioAttributesUsage.alarm,
    ));
    await android?.createNotificationChannel(const AndroidNotificationChannel(
      normalChannel,
      'Reminders',
      description: 'Normal reminders',
      importance: Importance.high,
      playSound: true,
      enableVibration: true,
    ));
    await android?.createNotificationChannel(const AndroidNotificationChannel(
      infoChannel,
      'Alerts',
      description: 'Budget alerts',
      importance: Importance.high,
    ));
  }

  static Future<void> requestPermissions() async {
    final android = plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    try {
      await android?.requestNotificationsPermission();
    } catch (_) {}
    try {
      await android?.requestExactAlarmsPermission();
    } catch (_) {}
  }

  static NotificationDetails _details({
    required bool strong,
    required bool insistent,
    required bool full,
    required bool actions,
  }) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        strong ? alarmChannel : normalChannel,
        strong ? 'Alarm reminders' : 'Reminders',
        importance: Importance.max,
        priority: Priority.max,
        category: strong ? AndroidNotificationCategory.alarm : AndroidNotificationCategory.reminder,
        fullScreenIntent: full,
        audioAttributesUsage: strong ? AudioAttributesUsage.alarm : AudioAttributesUsage.notification,
        additionalFlags: insistent ? Int32List.fromList(<int>[4]) : null,
        visibility: NotificationVisibility.public,
        actions: actions
            ? <AndroidNotificationAction>[
                AndroidNotificationAction('done', tr('done'), showsUserInterface: true, cancelNotification: true),
                AndroidNotificationAction('snooze', '${tr('snooze')} 10', showsUserInterface: true, cancelNotification: true),
              ]
            : null,
      ),
    );
  }

  static Future<void> _at(int id, DateTime when, String title, String body, NotificationDetails details, String payload) async {
    if (!when.isAfter(DateTime.now())) return;
    final u = when.toUtc();
    final t = tz.TZDateTime.utc(u.year, u.month, u.day, u.hour, u.minute, u.second);
    try {
      await plugin.zonedSchedule(
        id,
        title,
        body,
        t,
        details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        payload: payload,
      );
    } on PlatformException {
      try {
        await plugin.zonedSchedule(
          id,
          title,
          body,
          t,
          details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
          payload: payload,
        );
      } catch (_) {}
    } catch (_) {}
  }

  // ---- Tasks: ids = taskId*20 + k (k 0..9 repeats, 10 early reminder)

  static Future<void> cancelTask(int taskId) async {
    for (var k = 0; k <= 10; k++) {
      await plugin.cancel(taskId * 20 + k);
    }
  }

  static Future<void> scheduleTask(Task t, {DateTime? from}) async {
    await cancelTask(t.id);
    if (t.done) return;
    final base = from ?? t.due;
    final reps = t.high ? 10 : 3;
    final details = _details(strong: t.high, insistent: t.high, full: t.high, actions: true);
    final payload = 'task:${t.id}';
    for (var k = 0; k < reps; k++) {
      final when = base.add(Duration(minutes: 5 * k));
      final body = k == 0
          ? (t.note.isEmpty ? tr('task_due_now') : t.note)
          : tr('task_pending');
      await _at(t.id * 20 + k, when, k == 0 ? t.title : '⏰ ${t.title}', body, details, payload);
    }
    if (from == null && t.preMin > 0) {
      final early = _details(strong: false, insistent: false, full: false, actions: false);
      await _at(t.id * 20 + 10, t.due.subtract(Duration(minutes: t.preMin)), t.title,
          '${tr('task_early')} · ${t.preMin} ${tr('minutes')}', early, payload);
    }
  }

  // ---- Home items: ids = 500000 + itemId*4 + k

  static Future<void> cancelItem(int itemId) async {
    for (var k = 0; k < 4; k++) {
      await plugin.cancel(500000 + itemId * 4 + k);
    }
  }

  static Future<void> scheduleItem(HomeItem it) async {
    await cancelItem(it.id);
    final due = it.dueDate;
    if (due == null) return;
    final base = 500000 + it.id * 4;
    final details = _details(strong: true, insistent: false, full: false, actions: false);
    final payload = 'item:${it.id}';
    final nineDue = DateTime(due.year, due.month, due.day, 9, 0);
    if (it.remindBefore > 0) {
      final before = nineDue.subtract(Duration(days: it.remindBefore));
      await _at(base, before, tr('item_due_title'), '${it.name} · ${daysLeftText(it.remindBefore)}', details, payload);
    }
    await _at(base + 1, nineDue, tr('item_due_title'), '${it.name} · ${daysLeftText(0)}', details, payload);
    final next = nineDue.add(const Duration(days: 1));
    await _at(base + 2, next, tr('item_due_title'), '${it.name} · ${daysLeftText(-1)}', details, payload);
  }

  // ---- Budget alerts and test

  static Future<void> showBudget(String body) async {
    final id = 900000 + DateTime.now().millisecondsSinceEpoch % 90000;
    const d = NotificationDetails(
      android: AndroidNotificationDetails(
        infoChannel,
        'Alerts',
        importance: Importance.high,
        priority: Priority.high,
      ),
    );
    try {
      await plugin.show(id, tr('budget_alert'), body, d);
    } catch (_) {}
  }

  static Future<void> testAlarm() async {
    final d = _details(strong: true, insistent: true, full: true, actions: false);
    await plugin.cancel(999999);
    await _at(999999, DateTime.now().add(const Duration(seconds: 10)), tr('app_name'), tr('task_due_now'), d, 'test');
  }
}
