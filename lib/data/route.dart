import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../services/geo.dart';
import 'packs.dart';
import 'prefs.dart';

class RStep {
  final String type, mod, name;
  final double dist; // metres of this step
  RStep(this.type, this.mod, this.name, this.dist);
}

class RouteRes {
  final List<LL> pts;
  final double km, min;
  final List<RStep>? steps;
  /// false = no road route: [pts] is empty, [km] is the straight-line distance and [note] says why.
  final bool real;
  final bool offline; // worked out on the phone (Valhalla) rather than online (OSRM)
  final String? note;
  RouteRes(this.pts, this.km, this.min, this.steps, this.real, {this.offline = false, this.note});
}

List<LL> decodePoly6(String s) {
  final pts = <LL>[];
  var i = 0, la = 0, lo = 0;
  while (i < s.length) {
    for (var k = 0; k < 2; k++) {
      var r = 0, sh = 0, b = 0;
      do {
        b = s.codeUnitAt(i++) - 63;
        r |= (b & 31) << sh;
        sh += 5;
      } while (b >= 32);
      final dl = (r & 1) != 0 ? ~(r >> 1) : r >> 1;
      if (k == 1) {
        lo += dl;
      } else {
        la += dl;
      }
    }
    pts.add((la / 1e6, lo / 1e6));
  }
  return pts;
}

/// Directions. Inside downloaded districts the phone works them out itself (Valhalla on the district
/// packs, no internet). Elsewhere: OSRM on OpenStreetMap data (FOSSGIS servers), and routes fetched once
/// are kept, so the same trip works offline later. There is never a made-up line: with no road route
/// the result says so and carries the straight-line distance.
class Routing {
  static final _http = http.Client();
  static final _mem = <String, RouteRes>{};
  static const _ch = MethodChannel('misfitx/valhalla');

  static String _k(String mode, LL a, LL b) =>
      '$mode:${a.$1.toStringAsFixed(3)},${a.$2.toStringAsFixed(3)}>${b.$1.toStringAsFixed(3)},${b.$2.toStringAsFixed(3)}';

  static RouteRes _parse(Map j, String mode, {bool offline = false}) {
    final r = (j['routes'] as List).first as Map;
    final pts = decodePoly6('${r['geometry']}');
    final steps = <RStep>[];
    for (final leg in (r['legs'] as List? ?? const [])) {
      for (final s in ((leg as Map)['steps'] as List? ?? const [])) {
        final m = (s as Map)['maneuver'] as Map? ?? const {};
        steps.add(RStep('${m['type'] ?? ''}', '${m['modifier'] ?? ''}', '${s['name'] ?? ''}', (s['distance'] as num? ?? 0).toDouble()));
      }
    }
    final km = (r['distance'] as num).toDouble() / 1000, sec = (r['duration'] as num).toDouble();
    // OSRM's demo car profile is optimistic on Indian roads: pad car times a little
    final min = mode == 'walk' ? sec / 60 : (offline ? sec / 60 * 1.1 : sec / 60 * 1.3) + 1;
    return RouteRes(pts, km, min, steps, true, offline: offline);
  }

  /// No road route: no line, just the straight-line distance and the reason.
  static RouteRes none(String mode, LL a, LL b, String why) {
    final km = hav(a.$1, a.$2, b.$1, b.$2);
    return RouteRes(const [], km, mode == 'walk' ? km / 4.8 * 60 : km / 28 * 60, null, false, note: why);
  }

  /// Walkers can use any road, on either side: a walk is never a longer detour than the drive.
  static Future<RouteRes> route(String mode, LL a, LL b) async {
    if (mode != 'walk') return _one('car', a, b);
    final r = await Future.wait([_one('walk', a, b), _one('car', a, b)]);
    final w = r[0], c = r[1];
    if (c.real && (!w.real || c.km < w.km - 0.05)) return RouteRes(c.pts, c.km, c.km / 4.8 * 60, c.steps, true, offline: c.offline);
    return w;
  }

  static Future<RouteRes> _one(String mode, LL a, LL b) async {
    final k = _k(mode, a, b);
    final hit = _mem[k];
    if (hit != null) return hit;
    final covered = Packs.routingCovers(a.$1, a.$2) && Packs.routingCovers(b.$1, b.$2);
    String? offErr;
    if (covered) {
      try {
        return _mem[k] = await _valhalla(mode, a, b);
      } on PlatformException catch (e) {
        offErr = '${e.message}';
      } catch (e) {
        offErr = '$e';
      }
    }
    final prof = mode == 'walk' ? 'routed-foot' : 'routed-car';
    try {
      final u = Uri.parse('https://routing.openstreetmap.de/$prof/route/v1/driving/${a.$2},${a.$1};${b.$2},${b.$1}?overview=full&geometries=polyline6&steps=true');
      final r = await _http.get(u, headers: const {'User-Agent': "misfitxs-transit/3 (Android)"}).timeout(const Duration(seconds: 15));
      if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
      final j = jsonDecode(r.body) as Map;
      if ((j['routes'] as List?)?.isEmpty ?? true) return none(mode, a, b, 'No road route found between these points.');
      final res = _parse(j, mode);
      _mem[k] = res;
      final c = Map<String, dynamic>.from(Prefs.getJ('rcache', {}) as Map);
      c[k] = j;
      if (c.length > 40) c.remove(c.keys.first);
      Prefs.setJ('rcache', c);
      return res;
    } catch (_) {
      final c = Prefs.getJ('rcache', {}) as Map;
      final j = c[k];
      if (j is Map) return _mem[k] = _parse(j, mode);
      return none(mode, a, b, _why(a, b, covered, offErr));
    }
  }

  /// Which pack is missing, in words.
  static String _why(LL a, LL b, bool covered, String? offErr) {
    if (covered) {
      final code = RegExp(r'code=(\d+)').firstMatch(offErr ?? '')?.group(1);
      return code == '442' || code == '443' ? 'No road connects these points in the downloaded maps.' : 'No road route found near these points.';
    }
    final miss = <String>{};
    for (final p in [a, b]) {
      final d = Packs.districtAt(p.$1, p.$2);
      if (d != null && !Packs.hasRouting(d.id)) miss.add(d.name);
      if (d == null) return 'Offline directions only work inside downloaded Telangana districts.';
    }
    return 'You\'re offline. Download ${miss.join(' and ')} in Bus settings → Offline maps for directions without internet.';
  }

  static Future<RouteRes> _valhalla(String mode, LL a, LL b) async {
    final req = jsonEncode({
      'locations': [
        {'lat': a.$1, 'lon': a.$2},
        {'lat': b.$1, 'lon': b.$2},
      ],
      'costing': mode == 'walk' ? 'pedestrian' : 'auto',
      'format': 'osrm',
      'shape_format': 'polyline6',
      'units': 'kilometers',
      'language': 'en-US',
    });
    final out = await _ch.invokeMethod<String>('route', {'tiles': Packs.tilesDir, 'request': req});
    final j = jsonDecode(out!) as Map;
    if ((j['routes'] as List?)?.isEmpty ?? true) throw Exception('no route');
    return _parse(j, mode, offline: true);
  }
}

const _mang = {'left': -90.0, 'slight left': -45.0, 'sharp left': -135.0, 'right': 90.0, 'slight right': 45.0, 'sharp right': 135.0, 'uturn': 180.0, 'straight': 0.0};
double stepAngle(RStep s) => _mang[s.mod] ?? 0;

String stepTxt(RStep s) {
  final onto = s.name.isNotEmpty ? ' onto ${s.name}' : '';
  if (s.type == 'arrive') return 'Arrive at destination';
  if (s.type == 'depart') return 'Head out${s.name.isNotEmpty ? ' on ${s.name}' : ''}';
  if (s.type.contains('roundabout') || s.type.contains('rotary')) return 'At the roundabout, take the exit$onto';
  if (s.type == 'new name' || s.type == 'continue' || s.mod == 'straight') return 'Continue${onto.isEmpty ? ' straight' : onto}';
  if (s.type == 'fork') return 'Keep ${s.mod.replaceAll('slight ', '')}$onto';
  if (s.type == 'merge') return 'Merge$onto';
  if (s.type.contains('ramp')) return 'Take the ramp$onto';
  final m = s.mod.isEmpty ? 'straight' : s.mod;
  final v = m == 'uturn'
      ? 'Make a U-turn'
      : m.startsWith('slight')
          ? 'Bear ${m.substring(7)}'
          : m.startsWith('sharp')
              ? 'Sharp ${m.substring(6)}'
              : 'Turn $m';
  return '$v$onto';
}

String compass(double deg) => const ['north', 'northeast', 'east', 'southeast', 'south', 'southwest', 'west', 'northwest'][((deg / 45).round()) % 8];

// ------------------------------------------------------------------ places
class Place {
  final String name, sub;
  final double lat, lon;
  Place(this.name, this.sub, this.lat, this.lon);
  Map<String, dynamic> toJson() => {'n': name, 's': sub, 'la': lat, 'lo': lon};
  static Place fromJson(Map j) => Place('${j['n']}', '${j['s'] ?? ''}', (j['la'] as num).toDouble(), (j['lo'] as num).toDouble());
}

class Photon {
  static final _http = http.Client();
  static Future<List<Place>> search(String q, LL near) async {
    final u = Uri.parse('https://photon.komoot.io/api/').replace(queryParameters: {
      'q': q,
      'limit': '10',
      'lat': near.$1.toStringAsFixed(4),
      'lon': near.$2.toStringAsFixed(4),
    });
    final r = await _http.get(u, headers: const {'User-Agent': "misfitx-transit/2 (Android)"}).timeout(const Duration(seconds: 10));
    if (r.statusCode != 200) return const [];
    final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map;
    final out = <Place>[];
    for (final f in (j['features'] as List? ?? const [])) {
      final p = (f as Map)['properties'] as Map? ?? const {};
      if ('${p['countrycode'] ?? ''}'.toUpperCase() != 'IN') continue;
      final c = ((f['geometry'] as Map)['coordinates'] as List);
      final name = '${p['name'] ?? p['street'] ?? ''}';
      if (name.isEmpty) continue;
      final sub = [p['district'] ?? p['locality'], p['city'] ?? p['county'], p['state']].where((e) => e != null && '$e'.isNotEmpty && '$e' != name).take(2).join(', ');
      out.add(Place(name, sub, (c[1] as num).toDouble(), (c[0] as num).toDouble()));
    }
    return out;
  }
}

/// Google Maps place / directions links -> a destination. Short links (maps.app.goo.gl) are followed online.
class GLink {
  static Place? parse(String u) {
    u = u.trim();
    if (u.isEmpty) return null;
    final m = RegExp(r'!3d(-?\d+\.\d+)!4d(-?\d+\.\d+)').firstMatch(u) ??
        RegExp(r'[?&](?:q|query|destination|daddr|ll)=(-?\d+\.\d+),\s*(-?\d+\.\d+)').firstMatch(u) ??
        RegExp(r'@(-?\d+\.\d+),(-?\d+\.\d+)').firstMatch(u) ??
        RegExp(r'/search/(-?\d+\.\d+),\+?(-?\d+\.\d+)').firstMatch(u);
    if (m == null) return null;
    final nm = RegExp(r'/place/([^/@?]+)').firstMatch(u) ?? RegExp(r'[?&](?:q|query|destination|daddr)=([^&]+)').firstMatch(u);
    var name = nm == null ? '' : Uri.decodeComponent(nm.group(1)!.replaceAll('+', ' '));
    if (RegExp(r'^-?\d+\.\d+,\s*-?\d+\.\d+$').hasMatch(name)) name = '';
    return Place(name.isEmpty ? 'Dropped pin' : name, 'From Google Maps link', double.parse(m.group(1)!), double.parse(m.group(2)!));
  }

  static Future<Place?> resolve(String u) async {
    final p = parse(u);
    if (p != null) return p;
    final link = RegExp(r'https?://\S+').firstMatch(u)?.group(0);
    if (link == null) return null;
    var cur = Uri.parse(link);
    final c = http.Client();
    try {
      for (var i = 0; i < 5; i++) {
        final req = http.Request('GET', cur)
          ..followRedirects = false
          ..headers['User-Agent'] = 'Mozilla/5.0 (Linux; Android 14) misfitx-transit';
        final r = await c.send(req).timeout(const Duration(seconds: 10));
        final loc = r.headers['location'];
        if (loc == null) {
          final body = await r.stream.bytesToString();
          final m = RegExp(r'(?:@|center=|ll=)(-?\d+\.\d+)(?:,|%2C)(-?\d+\.\d+)').firstMatch(body);
          if (m != null) return Place('Dropped pin', 'From Google Maps link', double.parse(m.group(1)!), double.parse(m.group(2)!));
          return null;
        }
        cur = cur.resolve(loc);
        final p2 = parse(Uri.decodeFull(cur.toString()));
        if (p2 != null) return p2;
      }
    } catch (_) {
      return null;
    } finally {
      c.close();
    }
    return null;
  }
}

double clampD(double v, double a, double b) => math.max(a, math.min(b, v));
