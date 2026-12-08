import 'dart:typed_data';
import 'package:flutter/painting.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Station alarm + the ongoing trip notification.
///
/// The alarm rings on the alarm stream (USAGE_ALARM) and repeats until dismissed (FLAG_INSISTENT),
/// like Live Train's. A backup exact alarm (setAlarmClock) is scheduled for the ETA near your stop,
/// so it rings even if Android stops the app; GPS cancels or rings it earlier when it knows better.
class Alarm {
  static const trainStop = 40, busStop = 41, trip = 7;
  static final _n = FlutterLocalNotificationsPlugin();
  static bool _tz = false;
  static final _sched = <int, int>{}; // id -> epoch s scheduled

  static void _initTz() {
    if (_tz) return;
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
    _tz = true;
  }

  static NotificationDetails get _alarm => NotificationDetails(
        android: AndroidNotificationDetails(
          'stop_alarm_v3',
          'Station alarm',
          channelDescription: 'Rings before your stop until you dismiss it',
          importance: Importance.max,
          priority: Priority.max,
          category: AndroidNotificationCategory.alarm,
          fullScreenIntent: true,
          audioAttributesUsage: AudioAttributesUsage.alarm,
          sound: const UriAndroidNotificationSound('content://settings/system/alarm_alert'),
          playSound: true,
          enableVibration: true,
          vibrationPattern: Int64List.fromList([0, 600, 300, 600, 300, 900]),
          additionalFlags: Int32List.fromList([4]), // FLAG_INSISTENT: repeat until dismissed
          autoCancel: true,
          icon: 'ic_notif',
        ),
      );

  static Future<void> ringNow(int id, String title, String body) async {
    try {
      await _n.show(id: id, title: title, body: body, notificationDetails: _alarm);
    } catch (_) {}
  }

  /// Schedule (or move) the backup alarm. Skips tiny moves to avoid churn.
  static Future<void> schedule(int id, int epochS, String title, String body) async {
    final cur = _sched[id];
    if (cur != null && (cur - epochS).abs() < 120) return;
    try {
      _initTz();
      await _n.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.fromMillisecondsSinceEpoch(tz.local, epochS * 1000),
        notificationDetails: _alarm,
        androidScheduleMode: AndroidScheduleMode.alarmClock,
      );
      _sched[id] = epochS;
    } catch (_) {}
  }

  static Future<void> cancel(int id) async {
    if (!_sched.containsKey(id)) return;
    _sched.remove(id);
    try {
      await _n.cancel(id: id);
    } catch (_) {}
  }

  static int _lastTrip = 0;

  /// Ongoing trip notification; on Android 16 it's promoted to a Live Update with a progress bar.
  static Future<void> tripUpdate(String title, String body, double progress, {required Color color, bool force = false}) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (!force && now - _lastTrip < 15000) return;
    _lastTrip = now;
    try {
      await _n.show(
        id: trip,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'trip_live_v3',
            'Trip progress',
            channelDescription: 'Your train: next station and progress',
            importance: Importance.low,
            priority: Priority.low,
            ongoing: true,
            autoCancel: false,
            onlyAlertOnce: true,
            showWhen: false,
            requestPromotedOngoing: true,
            category: AndroidNotificationCategory.navigation,
            color: color,
            styleInformation: ProgressStyleInformation([ProgressStyleSegment(1000, color: color)], progress: (progress * 1000).round().clamp(0, 1000)),
            icon: 'ic_notif',
          ),
        ),
      );
    } catch (_) {}
  }

  static Future<void> tripEnd() async {
    try {
      await _n.cancel(id: trip);
    } catch (_) {}
  }
}
