import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'store.dart';

/// JSON-backed settings: theme, per-module alert prefs, offline timetables, saved bus routes.
class Prefs {
  static dynamic getJ(String k, dynamic d) {
    final s = Store.p.getString('j:$k');
    if (s == null) return d;
    try {
      return jsonDecode(s);
    } catch (_) {
      return d;
    }
  }

  static void setJ(String k, dynamic v) => Store.p.setString('j:$k', jsonEncode(v));

  // ---------------- theme ----------------
  static final themeRev = ValueNotifier<int>(0);
  /// Trains (0) and Buses (1) are separate apps: each keeps its own theme, accent and text size.
  static int module = 0;
  static final _themes = <Map<String, dynamic>>[{}, {}];
  static Map<String, dynamic> get theme => _themes[module];
  static String get mode => '${theme['mode'] ?? 'dark'}';
  static String get accent => '${theme['accent'] ?? 'lavender'}';
  static String get size => '${theme['size'] ?? 'default'}';
  static bool get you => theme['you'] == true;
  static double get textScale => size == 'small' ? 0.92 : size == 'large' ? 1.1 : 1.0;
  static void setTheme(String k, dynamic v) {
    theme[k] = v;
    setJ('theme:$module', theme);
    themeRev.value++;
  }

  static void setModule(int m) {
    if (module == m) return;
    module = m;
    themeRev.value++;
  }

  // ---------------- train + bus prefs (all alerts off by default) ----------------
  static Map<String, dynamic> t = {};
  static Map<String, dynamic> b = {};
  static const _tDef = {'wake': false, 'wakeDist': 3, 'stationAnn': false, 'vibrate': false, 'bgTrack': true, 'preBoard': false};
  static const _bDef = {'voice': false, 'nextStop': false, 'wake': false, 'wakeDist': 1.0, 'vibrate': false, 'bgTrack': true};
  static void setT(String k, dynamic v) {
    t[k] = v;
    setJ('tprefs', t);
  }

  static void setB(String k, dynamic v) {
    b[k] = v;
    setJ('prefs', b);
  }

  static void init() {
    final old = Map<String, dynamic>.from(getJ('theme', {}) as Map); // round 2 shared one theme
    for (var i = 0; i < 2; i++) {
      _themes[i] = Map<String, dynamic>.from(getJ('theme:$i', old) as Map);
    }
    module = Store.module;
    t = {..._tDef, ...Map<String, dynamic>.from(getJ('tprefs', {}) as Map)};
    b = {..._bDef, ...Map<String, dynamic>.from(getJ('prefs', {}) as Map)};
  }

  // ---------------- saved trains (for a date) ----------------
  /// [{no, nm, date: 'yyyy-mm-dd', from?, to?}]
  static List<Map<String, dynamic>> get savedT => (getJ('savedT', []) as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  static set savedT(List<Map<String, dynamic>> v) => setJ('savedT', v.length > 60 ? v.sublist(v.length - 60) : v);

  // ---------------- one-time "Before you start" per app ----------------
  static bool acked(int m) => Store.p.getBool('ack:$m') ?? false;
  static void ack(int m) => Store.p.setBool('ack:$m', true);

  // ---------------- saved bus routes ----------------
  static List<Map<String, dynamic>> get savedB => (getJ('savedB', []) as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  static set savedB(List<Map<String, dynamic>> v) => setJ('savedB', v.take(20).toList());

  // ---------------- bus trip from/to ----------------
  static Map<String, dynamic>? get bf => (getJ('bf', null) as Map?)?.cast<String, dynamic>();
  static set bf(Map<String, dynamic>? v) => setJ('bf', v);
  static Map<String, dynamic>? get bt => (getJ('bt', null) as Map?)?.cast<String, dynamic>();
  static set bt(Map<String, dynamic>? v) => setJ('bt', v);

  // ---------------- in-train "your stop" ----------------
  static int? itStop(String no) => Store.p.getInt('itstop:$no');
  static void setItStop(String no, int? i) => i == null ? Store.p.remove('itstop:$no') : Store.p.setInt('itstop:$no', i);
}
