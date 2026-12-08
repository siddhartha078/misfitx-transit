import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';
import 'phon.dart';

/// On-device SQLite files, all in permanent app storage (not the cache dir, which Android may clear).
///
/// trains.db is built once from the compact timetable shipped in the APK (assets/tt/trains.tsv.gz,
/// ~0.9 MB) and rebuilt when a newer one arrives. bus.db is built from the TGSRTC timetable the
/// Buses tab downloads the first time it opens. Building takes a second or two, in a background isolate.
class Dbs {
  static late Directory dir;
  static Database? trains, bus;

  static Future<void> init() async {
    dir = await getApplicationSupportDirectory();
    await Directory('${dir.path}/offline').create(recursive: true);
    await openTrains();
    _openBus();
  }

  static String get trainsPath => '${dir.path}/trains.db';
  static String get busPath => '${dir.path}/bus.db';

  /// Opens trains.db, (re)building it from the bundled asset when that asset is newer.
  static Future<void> openTrains() async {
    final bd = await rootBundle.load('assets/tt/trains.tsv.gz');
    final gz = bd.buffer.asUint8List(bd.offsetInBytes, bd.lengthInBytes);
    final assetVer = await _metaVersion(gz);
    final f = File(trainsPath);
    if (f.existsSync()) {
      try {
        final db = sqlite3.open(trainsPath, mode: OpenMode.readOnly);
        final v = db.select("SELECT v FROM meta WHERE k='version'");
        final cur = v.isEmpty ? '' : '${v.first[0]}';
        // keep a newer copy that arrived online; replace an older or broken one
        if (cur.isNotEmpty && cur.compareTo(assetVer) >= 0) {
          trains = db;
          return;
        }
        db.close();
      } catch (_) {}
    }
    await compute(buildTrainsDb, (gz, trainsPath));
    trains = sqlite3.open(trainsPath, mode: OpenMode.readOnly);
  }

  /// Replace trains.db with a newer timetable file (downloaded when online).
  static Future<void> installTrains(Uint8List gz) async {
    final tmp = '$trainsPath.new';
    await compute(buildTrainsDb, (gz, tmp));
    trains?.close();
    File(tmp).renameSync(trainsPath);
    trains = sqlite3.open(trainsPath, mode: OpenMode.readOnly);
  }

  static void _openBus() {
    if (!File(busPath).existsSync()) return;
    try {
      bus = sqlite3.open(busPath, mode: OpenMode.readOnly);
      bus!.select('SELECT count(*) FROM place');
    } catch (_) {
      bus = null;
    }
  }

  static Future<void> installBus(Uint8List gz, String version) async {
    final tmp = '$busPath.new';
    await compute(buildBusDb, (gz, tmp, version));
    bus?.close();
    File(tmp).renameSync(busPath);
    _openBus();
  }

  static String meta(Database? db, String k) {
    if (db == null) return '';
    try {
      final r = db.select('SELECT v FROM meta WHERE k=?', [k]);
      return r.isEmpty ? '' : '${r.first[0]}';
    } catch (_) {
      return '';
    }
  }

  /// "built|data_date" from the first lines of a timetable file: newer build wins.
  static Future<String> _metaVersion(Uint8List gz) async {
    final first = await Stream<List<int>>.value(gz).transform(gzip.decoder).first;
    final head = utf8.decode(first.take(600).toList(), allowMalformed: true);
    String built = '', date = '';
    for (final l in head.split('\n')) {
      final p = l.split('\t');
      if (p.length < 3 || p[0] != 'M') continue;
      if (p[1] == 'built') built = p[2];
      if (p[1] == 'data_date') date = p[2];
    }
    return '$date|$built';
  }
}

// ------------------------------------------------------------------ isolate builders

void buildTrainsDb((Uint8List, String) a) {
  final (gz, path) = a;
  final f = File(path);
  if (f.existsSync()) f.deleteSync();
  final db = sqlite3.open(path);
  db.execute('''
    PRAGMA journal_mode=OFF; PRAGMA synchronous=OFF;
    CREATE TABLE meta(k TEXT PRIMARY KEY, v TEXT) WITHOUT ROWID;
    CREATE TABLE station(id INTEGER PRIMARY KEY, code TEXT NOT NULL UNIQUE, name TEXT NOT NULL, lat REAL, lon REAL, ntrains INTEGER NOT NULL, phon TEXT NOT NULL);
    CREATE TABLE station_alias(alias TEXT NOT NULL, code TEXT NOT NULL, PRIMARY KEY(alias, code)) WITHOUT ROWID;
    CREATE TABLE train(id INTEGER PRIMARY KEY, no TEXT NOT NULL UNIQUE, name TEXT NOT NULL, src INTEGER NOT NULL, dst INTEGER NOT NULL, days INTEGER NOT NULL, valid_from INTEGER, valid_to INTEGER);
    CREATE TABLE stop(tid INTEGER NOT NULL, seq INTEGER NOT NULL, sid INTEGER NOT NULL, arr INTEGER NOT NULL, dep INTEGER NOT NULL, km INTEGER NOT NULL, PRIMARY KEY(tid, seq)) WITHOUT ROWID;
  ''');
  final insM = db.prepare('INSERT INTO meta VALUES (?,?)');
  final insS = db.prepare('INSERT INTO station VALUES (?,?,?,?,?,?,?)');
  final insA = db.prepare('INSERT OR IGNORE INTO station_alias VALUES (?,?)');
  final insT = db.prepare('INSERT INTO train VALUES (?,?,?,?,?,?,?,?)');
  final insP = db.prepare('INSERT INTO stop VALUES (?,?,?,?,?,?)');
  var sid = 0, tid = 0;
  String built = '', date = '';
  db.execute('BEGIN');
  for (final l in const LineSplitter().convert(utf8.decode(gzip.decode(gz)))) {
    if (l.isEmpty) continue;
    final p = l.split('\t');
    switch (p[0]) {
      case 'M':
        insM.execute([p[1], p[2]]);
        if (p[1] == 'built') built = p[2];
        if (p[1] == 'data_date') date = p[2];
      case 'S':
        sid++;
        insS.execute([sid, p[1], p[2], double.tryParse(p[3]), double.tryParse(p[4]), int.parse(p[5]), phon(p[2])]);
      case 'A':
        insA.execute([p[1], p[2]]);
      case 'T':
        tid++;
        insT.execute([tid, p[1], p[2], int.parse(p[3]), int.parse(p[4]), int.parse(p[5]), int.tryParse(p[6]), int.tryParse(p[7])]);
        var dep = 0, km = 0, seq = 0;
        for (final h in p[8].split(';')) {
          final x = h.split(',');
          final arr = dep + int.parse(x[1]);
          dep = arr + int.parse(x[2]);
          km += int.parse(x[3]);
          insP.execute([tid, seq++, int.parse(x[0]), arr, dep, km]);
        }
    }
  }
  insM.execute(['version', '$date|$built']);
  db.execute('COMMIT');
  db.execute('CREATE INDEX stop_sid ON stop(sid, tid)');
  for (final s in [insM, insS, insA, insT, insP]) {
    s.close();
  }
  db.close();
}

void buildBusDb((Uint8List, String, String) a) {
  final (gz, path, version) = a;
  final f = File(path);
  if (f.existsSync()) f.deleteSync();
  final db = sqlite3.open(path);
  db.execute('''
    PRAGMA journal_mode=OFF; PRAGMA synchronous=OFF;
    CREATE TABLE meta(k TEXT PRIMARY KEY, v TEXT) WITHOUT ROWID;
    CREATE TABLE place(id INTEGER PRIMARY KEY, label TEXT NOT NULL, key TEXT NOT NULL, nstops INTEGER, trips INTEGER, lat REAL, lon REAL);
    CREATE TABLE route(id INTEGER PRIMARY KEY, short TEXT, long TEXT);
    CREATE TABLE trip(id INTEGER PRIMARY KEY, route INTEGER NOT NULL);
    CREATE TABLE call(pid INTEGER NOT NULL, trip INTEGER NOT NULL, seq INTEGER NOT NULL, min INTEGER NOT NULL, PRIMARY KEY(pid, trip, seq)) WITHOUT ROWID;
  ''');
  final insM = db.prepare('INSERT OR REPLACE INTO meta VALUES (?,?)');
  final insP = db.prepare('INSERT INTO place VALUES (?,?,?,?,?,?,?)');
  final insR = db.prepare('INSERT INTO route VALUES (?,?,?)');
  final insT = db.prepare('INSERT INTO trip VALUES (?,?)');
  final insC = db.prepare('INSERT OR IGNORE INTO call VALUES (?,?,?,?)');
  var pid = 0, rid = 0, tid = 0;
  db.execute('BEGIN');
  for (final l in const LineSplitter().convert(utf8.decode(gzip.decode(gz)))) {
    if (l.isEmpty) continue;
    final p = l.split('\t');
    switch (p[0]) {
      case 'M':
        insM.execute([p[1], p[2]]);
      case 'P':
        pid++;
        insP.execute([pid, p[1], p[2], int.tryParse(p[3]), int.tryParse(p[4]), double.tryParse(p[5]), double.tryParse(p[6])]);
      case 'R':
        rid++;
        insR.execute([rid, p[1], p.length > 2 ? p[2] : '']);
      case 'T':
        tid++;
        insT.execute([tid, int.parse(p[1])]);
        var m = 0, seq = 0;
        for (final c in p[2].split(';')) {
          final x = c.split(',');
          m += int.parse(x[1]);
          insC.execute([int.parse(x[0]), tid, seq++, m]);
        }
    }
  }
  insM.execute(['version', version]);
  db.execute('COMMIT');
  db.execute('CREATE INDEX place_key ON place(key)');
  for (final s in [insM, insP, insR, insT, insC]) {
    s.close();
  }
  db.close();
}
