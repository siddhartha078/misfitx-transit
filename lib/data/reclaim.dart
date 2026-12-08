import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;

class Bus {
  final String id, plate, rno, org, dst, type, depot;
  final double lat, lon;
  final int spd;
  final int fix;
  double? dist;
  Bus(this.id, this.plate, this.lat, this.lon, this.spd, this.fix, this.rno, this.org, this.dst, this.type, this.depot);
}

class Etas {
  final int t;
  final Map<String, List<(String, int, int)>> b;
  Etas(this.t, this.b);
}

double haversine(double a, double b, double c, double d) {
  const r = math.pi / 180;
  final x = math.pow(math.sin((c - a) * r / 2), 2) + math.cos(a * r) * math.cos(c * r) * math.pow(math.sin((d - b) * r / 2), 2);
  return 12742 * math.asin(math.sqrt(x));
}

/// Live TGSRTC feeds from reclaim.city (open data, ODbL 1.0).
class Reclaim {
  static final Reclaim I = Reclaim._();
  Reclaim._();

  static const _base = 'https://maps.reclaim.city/tgsrtc/live';
  final _http = http.Client();
  (DateTime, List<Bus>, int)? _buses;
  (DateTime, Etas)? _etas;

  Future<dynamic> _get(String f) async {
    final r = await _http.get(Uri.parse('$_base/$f'), headers: const {'User-Agent': 'Mozilla/5.0 (Android) misfitx-transit'}).timeout(const Duration(seconds: 25));
    if (r.statusCode != 200) throw Exception('Bus feed HTTP ${r.statusCode}');
    return jsonDecode(utf8.decode(r.bodyBytes));
  }

  Future<(List<Bus>, int)> buses({bool fresh = false}) async {
    final c = _buses;
    if (!fresh && c != null && DateTime.now().difference(c.$1).inSeconds < 30) return (c.$2, c.$3);
    final res = await Future.wait([_get('vehicles.json'), _get('routelink.json')]);
    final v = res[0] as Map, rl = res[1] as Map;
    final cols = (v['cols'] as List).map((e) => '$e').toList();
    int ix(String k) => cols.indexOf(k);
    final iId = ix('id'), iVeh = ix('veh'), iLat = ix('lat'), iLon = ix('lon'), iSpd = ix('spd'), iT = ix('t'), iType = ix('type'), iDepot = ix('depot');
    String s(List r, int i) => i >= 0 && i < r.length && r[i] != null ? '${r[i]}' : '';
    double d(List r, int i) => double.tryParse(s(r, i)) ?? 0;
    final out = <Bus>[];
    for (final row in (v['buses'] as List? ?? const [])) {
      final r = row as List;
      final id = s(r, iId);
      final link = rl[id];
      final l = link is List ? link : const [];
      String li(int i) => i < l.length && l[i] != null ? '${l[i]}' : '';
      out.add(Bus(id, s(r, iVeh), d(r, iLat), d(r, iLon), d(r, iSpd).round(), int.tryParse(s(r, iT)) ?? 0, li(0), li(3), li(4),
          li(5).isNotEmpty ? li(5) : s(r, iType), li(2).isNotEmpty ? li(2) : s(r, iDepot)));
    }
    final t = int.tryParse('${v['t']}') ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;
    _buses = (DateTime.now(), out, t);
    return (out, t);
  }

  Future<Etas> etas({bool fresh = false}) async {
    final c = _etas;
    if (!fresh && c != null && DateTime.now().difference(c.$1).inSeconds < 30) return c.$2;
    final e = await _get('etas.json') as Map;
    final m = <String, List<(String, int, int)>>{};
    (e['buses'] as Map? ?? const {}).forEach((k, val) {
      if (val is List && val.length > 4 && val[4] is List) {
        m['$k'] = (val[4] as List).whereType<List>().map((x) => ('${x.isNotEmpty ? x[0] : ''}', int.tryParse('${x.length > 1 ? x[1] : 0}') ?? 0, int.tryParse('${x.length > 2 ? x[2] : 0}') ?? 0)).toList();
      }
    });
    final out = Etas(int.tryParse('${e['t']}') ?? DateTime.now().millisecondsSinceEpoch ~/ 1000, m);
    _etas = (DateTime.now(), out);
    return out;
  }
}
