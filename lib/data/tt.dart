import 'package:flutter/foundation.dart';
import 'db.dart';
import 'phon.dart';

/// Timetables on the phone.
/// Trains: the whole Indian Railways timetable, built into the app (trains.db, see db.dart).
/// Buses: the whole TGSRTC timetable, downloaded the first time Buses opens (bus.db).
class TT {
  // ---------------------------------------------------------------- trains
  static const _dow = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
  static String daysOf(int mask) => [for (var i = 0; i < 7; i++) if (mask & (1 << i) != 0) _dow[i]].join('-');

  /// no -> [no, name, src code, dst code, days "Mon-Tue-…", valid_from yyyymmdd, valid_to yyyymmdd]
  static Map<String, List>? _tidx;
  static List<List>? tarr;
  static Future<Map<String, List>> trains() async {
    if (_tidx != null) return _tidx!;
    final db = Dbs.trains!;
    final rs = db.select('SELECT t.no, t.name, a.code, b.code, t.days, t.valid_from, t.valid_to FROM train t '
        'JOIN station a ON a.id = t.src JOIN station b ON b.id = t.dst ORDER BY t.no');
    final a = [for (final r in rs) [r[0], r[1], r[2], r[3], daysOf(r[4] as int), r[5], r[6]]];
    tarr = a;
    return _tidx = {for (final r in a) '${r[0]}': r};
  }

  static void reset() {
    _tidx = null;
    tarr = null;
    _st = null;
    _alias = null;
  }

  /// When the community timetable was collected (shown in the "not official" notice).
  static String get dataDate => Dbs.meta(Dbs.trains, 'data_date');
  static String get source => Dbs.meta(Dbs.trains, 'source');

  /// [[code, arrMin, depMin, km], …] — minutes from 00:00 of the day the train leaves its origin.
  static Future<List<List>> sched(String no) async {
    final rs = Dbs.trains!.select('SELECT s.code, p.arr, p.dep, p.km FROM stop p JOIN train t ON t.id = p.tid '
        'JOIN station s ON s.id = p.sid WHERE t.no = ? ORDER BY p.seq', [no]);
    return [for (final r in rs) [r[0], r[1], r[2], r[3]]];
  }

  /// [[trainNo, arrMin, depMin, haltIndex, lastIndex], …] for every train calling at [code].
  static Future<List<List>> stidx(String code) async {
    final rs = Dbs.trains!.select('SELECT t.no, p.arr, p.dep, p.seq, (SELECT max(seq) FROM stop x WHERE x.tid = p.tid) '
        'FROM stop p JOIN train t ON t.id = p.tid WHERE p.sid = (SELECT id FROM station WHERE code = ?)', [code]);
    return [for (final r in rs) [r[0], r[1], r[2], r[3], r[4]]];
  }

  /// Every train that calls at [f] and later at [t]: [no, name, days, dep at f, arr at t, dst code, src code].
  static List<List> between(String f, String t) {
    final rs = Dbs.trains!.select('''
      SELECT tr.no, tr.name, tr.days, a.dep, b.arr, d.code, s.code
      FROM stop a JOIN stop b ON b.tid = a.tid AND b.seq > a.seq
      JOIN train tr ON tr.id = a.tid JOIN station d ON d.id = tr.dst JOIN station s ON s.id = tr.src
      WHERE a.sid = (SELECT id FROM station WHERE code = ?) AND b.sid = (SELECT id FROM station WHERE code = ?)''', [f, t]);
    return [for (final r in rs) [r[0], r[1], daysOf(r[2] as int), r[3], r[4], r[5], r[6]]];
  }

  /// Train search: number prefix, else name prefix before name contains.
  static List<String> searchTrains(String q, [int limit = 30]) {
    final a = tarr;
    if (a == null) return const [];
    final Q = q.trim().toUpperCase();
    if (Q.isEmpty) return const [];
    if (RegExp(r'^\d+$').hasMatch(Q)) {
      return [for (final r in a) if ('${r[0]}'.startsWith(Q)) '${r[0]}'].take(limit).toList();
    }
    final pre = <String>[], has = <String>[];
    for (final r in a) {
      final n = '${r[1]}'.toUpperCase();
      if (n.startsWith(Q)) {
        pre.add('${r[0]}');
      } else if (n.contains(Q)) {
        has.add('${r[0]}');
      }
    }
    return [...pre, ...has].take(limit).toList();
  }

  // ---------------------------------------------------------------- stations
  static List<_St>? _st;
  static Map<String, List<String>>? _alias;

  static void _loadStations() {
    if (_st != null) return;
    final db = Dbs.trains!;
    _st = [for (final r in db.select('SELECT code, name, ntrains, phon FROM station')) _St('${r[0]}', '${r[1]}', r[2] as int, '${r[3]}')];
    _alias = {};
    for (final r in db.select('SELECT alias, code FROM station_alias')) {
      (_alias!['${r[0]}'] ??= []).add('${r[1]}');
    }
  }

  /// code -> (name, lat, lon) for every station.
  static Map<String, (String, double, double)> stationMap() {
    final m = <String, (String, double, double)>{};
    for (final r in Dbs.trains!.select('SELECT code, name, lat, lon FROM station')) {
      m['${r[0]}'] = ('${r[1]}', (r[2] as num?)?.toDouble() ?? 0, (r[3] as num?)?.toDouble() ?? 0);
    }
    return m;
  }

  /// Ranked like Bogie, plus WIMT-style aliases and a phonetic match so misspellings and old names work:
  /// exact code > code prefix > name prefix (and aliases) > name contains > phonetic;
  /// ties go to the station with more trains, then the shorter name.
  static List<String> searchStations(String q, [int limit = 12]) {
    _loadStations();
    final Q = q.trim().toUpperCase();
    if (Q.isEmpty) return const [];
    final nk = normKey(Q), ph = phon(Q);
    final aliasHits = <String>{};
    _alias!.forEach((a, codes) {
      if (nk.length >= 3 && a.startsWith(nk)) aliasHits.addAll(codes);
    });
    final scored = <(int, _St)>[];
    for (final s in _st!) {
      int? tier;
      final name = s.name.toUpperCase();
      if (s.code == Q) {
        tier = 0;
      } else if (s.code.startsWith(Q)) {
        tier = 1;
      } else if (name.startsWith(Q) || aliasHits.contains(s.code)) {
        tier = 2;
      } else if (name.contains(Q) || (nk.length >= 3 && normKey(name).contains(nk))) {
        tier = 3;
      } else if (ph.length >= 3 && s.phon.startsWith(ph)) {
        tier = 4;
      }
      if (tier != null) scored.add((tier, s));
    }
    scored.sort((a, b) {
      final t = a.$1.compareTo(b.$1);
      if (t != 0) return t;
      final n = b.$2.ntrains.compareTo(a.$2.ntrains);
      return n != 0 ? n : a.$2.name.length.compareTo(b.$2.name.length);
    });
    return [for (final x in scored.take(limit)) x.$2.code];
  }

  // ---------------------------------------------------------------- buses
  static final busReady = ValueNotifier<bool>(false);
  static void busChanged() {
    _places = null;
    busReady.value = Dbs.bus != null;
  }

  static String get busBuilt => Dbs.meta(Dbs.bus, 'built');

  /// [[label, key, nStops, tripsPerDay, lat, lon], …]
  static List<List>? _places;
  static Future<List<List>> places() async {
    final db = Dbs.bus;
    if (db == null) throw StateError("The bus timetable isn't on this phone yet.");
    return _places ??= [for (final r in db.select('SELECT label, key, nstops, trips, lat, lon FROM place ORDER BY id')) [r[0], r[1], r[2], r[3], r[4], r[5]]];
  }

  static Future<List<BusPair>> busPairs(String fk, String tk) async {
    final db = Dbs.bus;
    if (db == null) throw StateError("The bus timetable isn't on this phone yet.");
    List<int> ids(String k) => [for (final r in db.select('SELECT id FROM place WHERE key LIKE ? ORDER BY trips DESC LIMIT 40', ['%$k%'])) r[0] as int];
    final fa = ids(fk), ta = ids(tk);
    if (fa.isEmpty || ta.isEmpty) return const [];
    final keys = <int, String>{for (final r in db.select('SELECT id, key FROM place WHERE id IN (${[...fa, ...ta].join(',')})')) r[0] as int: '${r[1]}'};
    final rs = db.select('''
      SELECT a.trip, a.min, a.seq, a.pid, b.min, b.seq, b.pid, ro.short, ro.long
      FROM call a JOIN call b ON b.trip = a.trip AND b.seq > a.seq
      JOIN trip t ON t.id = a.trip JOIN route ro ON ro.id = t.route
      WHERE a.pid IN (${fa.join(',')}) AND b.pid IN (${ta.join(',')})''');
    // per trip: the earliest call at From and the latest call at To
    final best = <int, List>{};
    for (final r in rs) {
      final t = r[0] as int;
      final c = best[t];
      if (c == null) {
        best[t] = [r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8]];
        continue;
      }
      if ((r[2] as int) < (c[1] as int)) {
        c[0] = r[1];
        c[1] = r[2];
        c[2] = r[3];
      }
      if ((r[5] as int) > (c[4] as int)) {
        c[3] = r[4];
        c[4] = r[5];
        c[5] = r[6];
      }
    }
    final out = [for (final c in best.values) BusPair(c[0] as int, c[3] as int, '${c[6] ?? ''}', '${c[7] ?? ''}', keys[c[2]] ?? fk, keys[c[5]] ?? tk)];
    out.sort((x, y) => x.dep.compareTo(y.dep));
    return out;
  }

  static Future<(double, double)?> placeCoord(String key) async {
    final db = Dbs.bus;
    if (db == null) return null;
    var r = db.select('SELECT lat, lon FROM place WHERE key = ? AND lat IS NOT NULL LIMIT 1', [key]);
    if (r.isEmpty) r = db.select('SELECT lat, lon FROM place WHERE key LIKE ? AND lat IS NOT NULL ORDER BY trips DESC LIMIT 1', ['%$key%']);
    if (r.isEmpty) return null;
    return ((r.first[0] as num).toDouble(), (r.first[1] as num).toDouble());
  }
}

class _St {
  final String code, name, phon;
  final int ntrains;
  _St(this.code, this.name, this.ntrains, this.phon);
}

class BusPair {
  final int dep, arr;
  final String short, long, from, to;
  BusPair(this.dep, this.arr, this.short, this.long, this.from, this.to);
}

/* bus stop names: drop the "twd X" (towards) suffix, fold spelling variants */
const _balias = [
  ['HANUMAKONDA', 'HANAMKONDA'], ['HANMAKONDA', 'HANAMKONDA'], ['HANAMAKONDA', 'HANAMKONDA'], ['SECUNDRABAD', 'SECUNDERABAD'],
  ['JUBILEEBUSSTATION', 'JBS'], ['MAHATMAGANDHIBUSSTATION', 'MGBS'], ['KARIMNAGARAM', 'KARIMNAGAR'],
];
String bbase(String n) => n.split(RegExp(r'\s+twd\s+', caseSensitive: false)).first.trim();
final _kc = <String, String>{};
String bkey(String n) {
  final c = _kc[n];
  if (c != null) return c;
  var k = bbase(n).toUpperCase().replaceAll(RegExp(r'[^A-Z]'), '');
  for (final a in _balias) {
    k = k.split(a[0]).join(a[1]);
  }
  return _kc[n] = k;
}

/// Bus category for filters: keep electric (e-) variants separate.
String busCat(String t) {
  var u = t.toUpperCase().replaceAll(RegExp(r'[-_]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  if (u.isEmpty) return 'Unlisted';
  final e = u.startsWith('E ');
  if (e) u = u.substring(2);
  if (u.startsWith('LAHARI')) {
    u = 'LAHARI SLEEPER';
  } else if (u.contains('PALLEVELUGU')) {
    u = 'PALLE VELUGU';
  } else if (u == 'SEMI DELUXE') {
    u = 'DELUXE';
  } else if (u.startsWith('GARUDA')) {
    u = 'GARUDA';
  }
  final tc = u.toLowerCase().split(' ').map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1)).join(' ').replaceAll(RegExp(r'\bAc\b'), 'AC');
  return (e ? 'E-' : '') + tc;
}
