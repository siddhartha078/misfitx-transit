import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/painting.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:geolocator_android/geolocator_android.dart';
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:vibration/vibration.dart';

double hav(double a, double b, double c, double d) {
  const r = math.pi / 180;
  final x = math.pow(math.sin((c - a) * r / 2), 2) + math.cos(a * r) * math.cos(c * r) * math.pow(math.sin((d - b) * r / 2), 2);
  return 12742 * math.asin(math.sqrt(x));
}

double bearing((double, double) a, (double, double) b) {
  const r = math.pi / 180;
  final y = math.sin((b.$2 - a.$2) * r) * math.cos(b.$1 * r);
  final x = math.cos(a.$1 * r) * math.sin(b.$1 * r) - math.sin(a.$1 * r) * math.cos(b.$1 * r) * math.cos((b.$2 - a.$2) * r);
  return (math.atan2(y, x) / r + 360) % 360;
}

typedef LL = (double, double);

/// Distance along a polyline (km) of the point closest to [p], plus the cross-track error (km).
/// [from]/[to] limit the search window by along-track km (keeps tracking monotonic).
(double along, double off) snapToLine(List<LL> pts, List<double> cum, LL p, {double from = -1, double to = 1e9}) {
  var best = double.infinity, bestAlong = 0.0;
  final kx = 111.32 * math.cos(p.$1 * math.pi / 180), ky = 110.57;
  for (var i = 0; i < pts.length - 1; i++) {
    if (cum[i + 1] < from || cum[i] > to) continue;
    final ax = (pts[i].$2 - p.$2) * kx, ay = (pts[i].$1 - p.$1) * ky;
    final bx = (pts[i + 1].$2 - p.$2) * kx, by = (pts[i + 1].$1 - p.$1) * ky;
    final dx = bx - ax, dy = by - ay, l2 = dx * dx + dy * dy;
    var t = l2 == 0 ? 0.0 : -(ax * dx + ay * dy) / l2;
    t = t.clamp(0.0, 1.0);
    final cx = ax + t * dx, cy = ay + t * dy, d = math.sqrt(cx * cx + cy * cy);
    if (d < best) {
      best = d;
      bestAlong = cum[i] + t * (cum[i + 1] - cum[i]);
    }
  }
  return (bestAlong, best);
}

List<double> cumKm(List<LL> pts) {
  final out = <double>[0];
  for (var i = 1; i < pts.length; i++) {
    out.add(out.last + hav(pts[i - 1].$1, pts[i - 1].$2, pts[i].$1, pts[i].$2));
  }
  return out;
}

LL pointAt(List<LL> pts, List<double> cum, double km) {
  for (var i = 1; i < pts.length; i++) {
    if (cum[i] >= km) {
      final s = cum[i] - cum[i - 1];
      final f = s == 0 ? 0.0 : (km - cum[i - 1]) / s;
      return (pts[i - 1].$1 + (pts[i].$1 - pts[i - 1].$1) * f, pts[i - 1].$2 + (pts[i].$2 - pts[i - 1].$2) * f);
    }
  }
  return pts.last;
}

/// GPS / network location with an optional foreground-service notification so
/// tracking continues with the screen off.
class Geo {
  static final _g = GeolocatorPlatform.instance;

  /// Returns null when allowed, otherwise a message for the user.
  static Future<String?> ensure() async {
    if (!await _g.isLocationServiceEnabled()) return 'Turn on location (GPS) to track.';
    var p = await _g.checkPermission();
    if (p == LocationPermission.denied) p = await _g.requestPermission();
    if (p == LocationPermission.denied) return 'Location permission is needed to track.';
    if (p == LocationPermission.deniedForever) return 'Location is blocked for this app. Allow it in Android settings.';
    return null;
  }

  static Future<Position?> current({bool coarse = false}) async {
    try {
      final last = await _g.getLastKnownPosition();
      if (coarse && last != null) return last;
      return await _g.getCurrentPosition(
          locationSettings: AndroidSettings(accuracy: coarse ? LocationAccuracy.medium : LocationAccuracy.high, timeLimit: const Duration(seconds: 12)));
    } catch (_) {
      try {
        return await _g.getLastKnownPosition();
      } catch (_) {
        return null;
      }
    }
  }

  static Future<bool> serviceOn() => _g.isLocationServiceEnabled();

  /// GPS only (no network/cell-tower location: it needs internet, so it can't track offline).
  /// [bg] shows a notification and keeps updates coming with the screen off. [interval] in seconds.
  static Stream<Position> stream({bool bg = true, int interval = 2, String title = "misfitx's transit", String text = 'Tracking your trip'}) {
    return _g.getPositionStream(
      locationSettings: AndroidSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: 0,
        intervalDuration: Duration(seconds: interval),
        foregroundNotificationConfig: bg
            ? ForegroundNotificationConfig(
                notificationTitle: title,
                notificationText: text,
                notificationChannelName: 'Trip tracking',
                enableWakeLock: true,
                setOngoing: true,
                notificationIcon: const AndroidResource(name: 'ic_notif', defType: 'drawable'),
                color: const Color(0xFFD0BCFF),
              )
            : null,
      ),
    );
  }
}

/// Speech, vibration and heads-up notifications. Everything is off unless the user turned it on.
class Alerts {
  static final _tts = FlutterTts();
  static final _n = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static Future<void> init() async {
    if (_ready) return;
    _ready = true;
    try {
      await _n.initialize(settings: const InitializationSettings(android: AndroidInitializationSettings('ic_notif')));
      await _tts.setLanguage('en-IN');
      await _tts.setSpeechRate(0.5);
    } catch (_) {}
  }

  static Future<void> askNotifications() async {
    try {
      await _n.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
    } catch (_) {}
  }

  static Future<void> say(String t) async {
    try {
      await _tts.stop();
      await _tts.speak(t);
    } catch (_) {}
  }

  static Future<void> buzz(List<int> pattern) async {
    try {
      if (pattern.length == 1) {
        await Vibration.vibrate(duration: pattern[0]);
      } else {
        await Vibration.vibrate(pattern: [0, ...pattern]);
      }
    } catch (_) {}
  }

  static Future<void> notify(int id, String title, String body, {bool loud = false}) async {
    try {
      await _n.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            loud ? 'alarm' : 'alerts',
            loud ? 'Wake-up alarm' : 'Trip alerts',
            importance: loud ? Importance.max : Importance.high,
            priority: Priority.max,
            category: loud ? AndroidNotificationCategory.alarm : AndroidNotificationCategory.navigation,
            fullScreenIntent: loud,
            playSound: true,
            enableVibration: true,
            icon: 'ic_notif',
          ),
        ),
      );
    } catch (_) {}
  }
}
