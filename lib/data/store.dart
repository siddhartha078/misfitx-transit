import 'package:shared_preferences/shared_preferences.dart';
import 'tt.dart';

/// Small on-device state: recents, pinned station, marked coaches, tracked trains.
class Store {
  static late SharedPreferences _p;
  static Map<String, (String, double, double)> stations = {};

  /// Call after Dbs.init(): station names and positions come from the bundled timetable.
  static Future<void> init() async {
    _p = await SharedPreferences.getInstance();
    stations = TT.stationMap();
  }

  static SharedPreferences get p => _p;

  static (double, double)? coord(String code) {
    final s = stations[code];
    if (s == null || (s.$2 == 0 && s.$3 == 0)) return null;
    return (s.$2, s.$3);
  }

  static String sname(String code) => stations[code]?.$1 ?? code;

  static List<String> searchStations(String q, [int limit = 12]) => TT.searchStations(q, limit);

  static List<String> get recent => _p.getStringList('recent') ?? const [];
  static void addRecent(String no) {
    final l = recent.where((e) => e != no).toList()..insert(0, no);
    _p.setStringList('recent', l.take(12).toList());
  }

  static String get station => _p.getString('station') ?? 'KZJ';
  static set station(String v) {
    _p.setString('station', v);
    final l = stationHistory.where((e) => e != v).toList()..insert(0, v);
    _p.setStringList('stationHistory', l.take(8).toList());
  }

  static List<String> get stationHistory => _p.getStringList('stationHistory') ?? const [];

  static String coach(String no) => _p.getString('coach:$no') ?? '';
  static void setCoach(String no, String c) => _p.setString('coach:$no', c);

  static bool tracking(String no) => _p.getBool('track:$no') ?? false;
  static void setTracking(String no, bool v) => _p.setBool('track:$no', v);

  static String get bwFrom => _p.getString('bwFrom') ?? 'KZJ';
  static set bwFrom(String v) => _p.setString('bwFrom', v);
  static String get bwTo => _p.getString('bwTo') ?? 'SC';
  static set bwTo(String v) => _p.setString('bwTo', v);

  static int get place => _p.getInt('place') ?? -1;
  static set place(int v) => _p.setInt('place', v);

  static int get module => _p.getInt('module') ?? 0;
  static set module(int v) => _p.setInt('module', v);
}
