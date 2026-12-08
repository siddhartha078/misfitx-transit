import 'dart:convert';
import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;
import 'package:sqlite3/sqlite3.dart';
import 'db.dart';
import 'prefs.dart';
import 'remote.dart';

class Asset {
  final String file, url, sha256;
  final int bytes;
  Asset(this.file, this.url, this.sha256, this.bytes);
  static Asset? of(dynamic j) => j is Map ? Asset('${j['file']}', '${j['url']}', '${j['sha256']}', (j['bytes'] as num?)?.toInt() ?? 0) : null;
}

class MapPart {
  final double w, s, e, n;
  final int minz, maxz, tiles;
  MapPart(this.w, this.s, this.e, this.n, this.minz, this.maxz, this.tiles);
  static MapPart of(Map j) {
    final b = (j['bbox'] as List).map((x) => (x as num).toDouble()).toList();
    return MapPart(b[0], b[1], b[2], b[3], (j['minz'] as num).toInt(), (j['maxz'] as num).toInt(), (j['tiles'] as num).toInt());
  }

  /// OpenFreeMap vector tiles here average ~7 KB (cities more, villages less): an estimate only.
  int get estBytes => tiles * 7 * 1024;
  bool contains(double la, double lo) => la >= s && la <= n && lo >= w && lo <= e;
}

class District {
  final String id, name, nameTe;
  final MapPart box;
  final List<MapPart> parts;
  final Asset? routing, search;
  District(this.id, this.name, this.nameTe, this.box, this.parts, this.routing, this.search);
  static District of(Map j) {
    final b = (j['bbox'] as List).map((x) => (x as num).toDouble()).toList();
    return District('${j['id']}', '${j['name']}', '${j['name_te'] ?? ''}', MapPart(b[0], b[1], b[2], b[3], 5, 14, 0),
        [for (final p in ((j['map'] as Map?)?['parts'] as List? ?? const [])) MapPart.of(p as Map)], Asset.of(j['routing']), Asset.of(j['search']));
  }
}

/// What a district download is doing right now.
class Job {
  final String id;
  final int part;
  double p = 0;
  String step = 'Starting…';
  bool cancel = false;
  Job(this.id, this.part);
}

/// Offline districts: one "Download district" = map (from OpenFreeMap, within its limits) + place search
/// + offline routes, each removable on its own in Storage. Telangana only in round 3.
class Packs {
  static List<District> districts = [];
  static MapPart? overview;
  static Asset? base;
  static String tag = '';
  static final rev = ValueNotifier<int>(0); // bumps when anything installed changes
  static final jobs = ValueNotifier<Map<String, Job>>({});

  static String get tilesDir => '${Dbs.dir.path}/offline/tiles';
  static String searchPath(String id) => '${Dbs.dir.path}/offline/search/$id.db';

  /// installed: {'base': {bytes, files[]}, 'd': {id: {'routing': {bytes, files[]}, 'search': {bytes}, 'map': {'0': {region, bytes}}}}, 'overview': {region, bytes}}
  static Map<String, dynamic> get _inst => Map<String, dynamic>.from(Prefs.getJ('offline3', {'d': {}}) as Map);
  static void _save(Map<String, dynamic> m) {
    Prefs.setJ('offline3', m);
    rev.value++;
  }

  static Map<String, dynamic> _d(Map<String, dynamic> m, String id) => Map<String, dynamic>.from(((m['d'] as Map?) ?? {})[id] as Map? ?? {});

  static Future<void> init() async {
    // bundled copy first (so the list shows offline), then the live manifest when online
    try {
      _load(jsonDecode(await rootBundle.loadString('assets/offline/manifest.json')) as Map);
    } catch (_) {}
    final c = Remote.cached();
    if (c != null) _loadState(c);
    Remote.manifest().then((m) {
      if (m != null) {
        _loadState(m);
        rev.value++;
      }
    });
    try {
      ml.setOfflineTileCountLimit(400000);
    } catch (_) {}
  }

  static void _load(Map m) {
    final s = ((m['states'] as Map?)?[Remote.state] as Map?);
    if (s != null) _loadState(s.cast<String, dynamic>());
  }

  static void _loadState(Map<String, dynamic> s) {
    if (s['districts'] is! List) return;
    districts = [for (final d in s['districts'] as List) District.of(d as Map)];
    overview = s['overview'] is Map ? MapPart.of(s['overview'] as Map) : null;
    base = Asset.of(s['routing_base']);
    tag = '${s['tag'] ?? ''}';
  }

  static District? byId(String id) => districts.where((d) => d.id == id).firstOrNull;

  // ---------------------------------------------------------------- status
  static bool hasRouting(String id) => _d(_inst, id)['routing'] != null;
  static bool hasSearch(String id) => _d(_inst, id)['search'] != null && File(searchPath(id)).existsSync();
  static Set<int> mapParts(String id) => {for (final k in ((_d(_inst, id)['map'] as Map?) ?? {}).keys) int.parse('$k')};
  static bool hasAny(String id) => hasRouting(id) || hasSearch(id) || mapParts(id).isNotEmpty;
  static bool complete(String id) {
    final d = byId(id);
    return d != null && hasRouting(id) && hasSearch(id) && mapParts(id).length == d.parts.length;
  }

  static List<String> get installedIds => [for (final k in ((_inst['d'] as Map?) ?? {}).keys) '$k'];
  static List<String> get routingIds => installedIds.where(hasRouting).toList();
  static List<String> get searchIds => installedIds.where(hasSearch).toList();
  static bool get overviewReady => _inst['overview'] != null;

  static int routingBytes(String id) => ((_d(_inst, id)['routing'] as Map?)?['bytes'] as num?)?.toInt() ?? 0;
  static int searchBytes(String id) => ((_d(_inst, id)['search'] as Map?)?['bytes'] as num?)?.toInt() ?? 0;
  static int mapBytes(String id) => (((_d(_inst, id)['map'] as Map?) ?? {}).values).fold(0, (a, v) => a + (((v as Map)['bytes'] as num?)?.toInt() ?? 0));
  static int get baseBytes => ((_inst['base'] as Map?)?['bytes'] as num?)?.toInt() ?? 0;
  static int get overviewBytes => ((_inst['overview'] as Map?)?['bytes'] as num?)?.toInt() ?? 0;
  static int get totalBytes => baseBytes + overviewBytes + installedIds.fold(0, (a, id) => a + routingBytes(id) + searchBytes(id) + mapBytes(id));

  /// Download size for the next tap on this district (part [part] of the map, plus routes + search if missing).
  static int sizeFor(District d, int part) {
    var b = d.parts.isEmpty ? 0 : d.parts[part].estBytes;
    if (!hasRouting(d.id)) b += (d.routing?.bytes ?? 0) + (_inst['base'] == null ? (base?.bytes ?? 0) : 0);
    if (!hasSearch(d.id)) b += d.search?.bytes ?? 0;
    return b;
  }

  /// The district a point is in (bbox test; nearest centre wins where boxes overlap).
  static District? districtAt(double la, double lo) {
    District? best;
    var bd = 1e9;
    for (final d in districts) {
      if (!d.box.contains(la, lo)) continue;
      final c = ((d.box.s + d.box.n) / 2 - la).abs() + ((d.box.w + d.box.e) / 2 - lo).abs();
      if (c < bd) {
        bd = c;
        best = d;
      }
    }
    return best;
  }

  static bool routingCovers(double la, double lo) {
    final d = districtAt(la, lo);
    return d != null && hasRouting(d.id);
  }

  // ---------------------------------------------------------------- download
  static void _setJob(Job j) => jobs.value = {...jobs.value, j.id: j};
  static void _endJob(String id) => jobs.value = {...jobs.value}..remove(id);

  /// One tap: routes + search (if missing) and map part [part]. Returns null or an error message.
  static Future<String?> download(District d, {int part = 0}) async {
    if (jobs.value.containsKey(d.id)) return null;
    final j = Job(d.id, part);
    _setJob(j);
    try {
      final total = sizeFor(d, part).toDouble().clamp(1, double.infinity);
      var doneB = 0.0;
      void prog(double p, int bytes, String step) {
        j.p = ((doneB + p * bytes) / total).clamp(0.0, 1.0);
        j.step = step;
        jobs.value = {...jobs.value};
      }

      await Directory(tilesDir).create(recursive: true);
      await Directory('${Dbs.dir.path}/offline/search').create(recursive: true);
      if (!hasRouting(d.id) && d.routing != null) {
        if (_inst['base'] == null && base != null) {
          final files = await _fetchTar(base!, (p) => prog(p, base!.bytes, 'Main roads'), j);
          final m = _inst;
          m['base'] = {'bytes': _sizeOf(files), 'files': files, 'tag': tag};
          _save(m);
          doneB += base!.bytes;
        }
        final r = d.routing!;
        final files = await _fetchTar(r, (p) => prog(p, r.bytes, 'Routes'), j);
        final m = _inst;
        final dd = _d(m, d.id)..['routing'] = {'bytes': _sizeOf(files), 'files': files, 'tag': tag};
        (m['d'] as Map)[d.id] = dd;
        _save(m);
        doneB += r.bytes;
        await _resetEngine();
      }
      if (!hasSearch(d.id) && d.search != null) {
        final s = d.search!;
        final gz = await Remote.download(s.url, File('${Dbs.dir.path}/offline/${s.file}'), sha256Hex: s.sha256, size: s.bytes,
            onProgress: (p) => prog(p, s.bytes, 'Place search'), cancelled: () => j.cancel);
        final out = File(searchPath(d.id));
        await gz.openRead().transform(gzip.decoder).pipe(out.openWrite());
        await gz.delete();
        final m = _inst;
        final dd = _d(m, d.id)..['search'] = {'bytes': out.lengthSync(), 'tag': tag};
        (m['d'] as Map)[d.id] = dd;
        _save(m);
        doneB += s.bytes;
      }
      if (d.parts.isNotEmpty && !mapParts(d.id).contains(part)) {
        final p = d.parts[part];
        final bytes = await _fetchMap(p, {'id': d.id, 'part': part}, (x) => prog(x, p.estBytes, d.parts.length > 1 ? 'Map, part ${part + 1} of ${d.parts.length}' : 'Map'), j);
        final m = _inst;
        final dd = _d(m, d.id);
        final mp = Map<String, dynamic>.from((dd['map'] as Map?) ?? {});
        mp['$part'] = {'region': bytes.$1, 'bytes': bytes.$2};
        dd['map'] = mp;
        (m['d'] as Map)[d.id] = dd;
        _save(m);
      }
      return null;
    } catch (e) {
      if (Remote.isCancel(e)) return 'Download cancelled.';
      return 'Download failed: $e';
    } finally {
      _endJob(d.id);
    }
  }

  static Future<String?> downloadOverview() async {
    final o = overview;
    if (o == null || overviewReady) return null;
    final j = Job('overview', 0);
    _setJob(j);
    try {
      final r = await _fetchMap(o, {'id': 'overview'}, (x) {
        j.p = x;
        j.step = 'Map';
        jobs.value = {...jobs.value};
      }, j);
      final m = _inst;
      m['overview'] = {'region': r.$1, 'bytes': r.$2};
      _save(m);
      return null;
    } catch (e) {
      return 'Download failed: $e';
    } finally {
      _endJob('overview');
    }
  }

  static int _sizeOf(List<String> files) => files.fold(0, (a, f) {
        final x = File('$tilesDir/$f');
        return a + (x.existsSync() ? x.lengthSync() : 0);
      });

  static Future<List<String>> _fetchTar(Asset a, void Function(double) onP, Job j) async {
    final gz = await Remote.download(a.url, File('${Dbs.dir.path}/offline/${a.file}'), sha256Hex: a.sha256, size: a.bytes, onProgress: (p) => onP(p * 0.85), cancelled: () => j.cancel);
    final names = await compute(_untar, (gz.path, tilesDir));
    await gz.delete();
    onP(1);
    return names;
  }

  /// One OpenFreeMap download (≤ 3,000 tiles; MainActivity keeps it to 4 parallel requests and our User-Agent).
  static Future<(int, int)> _fetchMap(MapPart p, Map<String, dynamic> meta, void Function(double) onP, Job j) async {
    var bytes = 0;
    var done = false;
    Object? err;
    final region = await ml.downloadOfflineRegion(
      ml.OfflineRegionDefinition(
        bounds: ml.LatLngBounds(southwest: ml.LatLng(p.s, p.w), northeast: ml.LatLng(p.n, p.e)),
        mapStyleUrl: mapStyleUrl,
        minZoom: p.minz.toDouble(),
        maxZoom: p.maxz.toDouble(),
      ),
      metadata: {...meta, 'ok': false},
      onEvent: (ev) {
        if (ev is ml.InProgress) {
          bytes = ev.completedResourceSize;
          onP((ev.progress / 100).clamp(0.0, 1.0));
        } else if (ev is ml.Success) {
          done = true;
        } else if (ev is ml.Error) {
          err = ev.cause;
          done = true;
        }
      },
    );
    while (!done) {
      if (j.cancel) {
        await ml.deleteOfflineRegion(region.id);
        throw Exception('Cancelled');
      }
      await Future.delayed(const Duration(milliseconds: 400));
    }
    if (err != null) {
      await ml.deleteOfflineRegion(region.id);
      throw Exception('$err');
    }
    final st = await ml.getOfflineRegionStatus(region.id);
    if (st.completedResourceCount < st.requiredResourceCount) {
      await ml.deleteOfflineRegion(region.id);
      throw Exception('the map download stopped early. Check your connection and try again');
    }
    await ml.updateOfflineRegionMetadata(region.id, {...meta, 'ok': true, 'bytes': bytes});
    return (region.id, bytes);
  }

  static const mapStyleUrl = 'https://tiles.openfreemap.org/styles/positron';

  // ---------------------------------------------------------------- delete
  static Future<void> deleteRouting(String id) async {
    final m = _inst;
    final dd = _d(m, id);
    final mine = ((dd['routing'] as Map?)?['files'] as List? ?? const []).cast<String>();
    dd.remove('routing');
    (m['d'] as Map)[id] = dd;
    // tiles on a border belong to two districts: keep the ones another installed district still needs
    final keep = <String>{};
    for (final o in ((m['d'] as Map).keys)) {
      if (o == id) continue;
      keep.addAll(((_d(m, '$o')['routing'] as Map?)?['files'] as List? ?? const []).cast<String>());
    }
    for (final f in mine) {
      if (!keep.contains(f)) _rm('$tilesDir/$f');
    }
    // the main-roads base goes with the last district that needed it
    if (keep.isEmpty && m['base'] != null) {
      for (final f in ((m['base'] as Map)['files'] as List? ?? const []).cast<String>()) {
        _rm('$tilesDir/$f');
      }
      m.remove('base');
    }
    _tidy(m, id);
    _save(m);
    await _resetEngine();
  }

  static Future<void> deleteSearch(String id) async {
    final m = _inst;
    final dd = _d(m, id)..remove('search');
    (m['d'] as Map)[id] = dd;
    OfflineSearchDbs.close(id);
    _rm(searchPath(id));
    _tidy(m, id);
    _save(m);
  }

  static Future<void> deleteMap(String id) async {
    final m = _inst;
    final dd = _d(m, id);
    for (final v in ((dd['map'] as Map?) ?? {}).values) {
      try {
        await ml.deleteOfflineRegion(((v as Map)['region'] as num).toInt());
      } catch (_) {}
    }
    dd.remove('map');
    (m['d'] as Map)[id] = dd;
    _tidy(m, id);
    _save(m);
  }

  static Future<void> deleteOverview() async {
    final m = _inst;
    final o = m['overview'] as Map?;
    if (o != null) {
      try {
        await ml.deleteOfflineRegion((o['region'] as num).toInt());
      } catch (_) {}
    }
    m.remove('overview');
    _save(m);
  }

  static Future<void> deleteDistrict(String id) async {
    await deleteMap(id);
    await deleteSearch(id);
    await deleteRouting(id);
  }

  static Future<void> deleteAll() async {
    for (final id in installedIds) {
      await deleteDistrict(id);
    }
    await deleteOverview();
    try {
      for (final r in await ml.getListOfRegions()) {
        await ml.deleteOfflineRegion(r.id);
      }
    } catch (_) {}
    final d = Directory(tilesDir);
    if (d.existsSync()) d.deleteSync(recursive: true);
    _save({'d': {}});
    await _resetEngine();
  }

  static void _tidy(Map<String, dynamic> m, String id) {
    if (_d(m, id).isEmpty) (m['d'] as Map).remove(id);
  }

  static void _rm(String p) {
    try {
      final f = File(p);
      if (f.existsSync()) f.deleteSync();
    } catch (_) {}
  }

  static const _ch = MethodChannel('misfitx/valhalla');
  static Future<void> _resetEngine() async {
    try {
      await _ch.invokeMethod('reset');
    } catch (_) {}
  }
}

/// gunzip with the platform's zlib, then unpack the tar; returns the file names inside.
Future<List<String>> _untar((String, String) a) async {
  final (gzPath, outDir) = a;
  final tar = '$gzPath.tar';
  await File(gzPath).openRead().transform(gzip.decoder).pipe(File(tar).openWrite());
  final input = InputFileStream(tar);
  final arc = TarDecoder().decodeStream(input);
  final names = <String>[];
  for (final f in arc) {
    if (!f.isFile) continue;
    final out = File('$outDir/${f.name}');
    out.parent.createSync(recursive: true);
    final os = OutputFileStream(out.path);
    f.writeContent(os);
    os.closeSync();
    names.add(f.name);
  }
  input.closeSync();
  File(tar).deleteSync();
  return names;
}

/// Open handles on the downloaded search packs.
class OfflineSearchDbs {
  static final _open = <String, Database>{};
  static Database? get(String id) {
    final h = _open[id];
    if (h != null) return h;
    final p = Packs.searchPath(id);
    if (!File(p).existsSync()) return null;
    try {
      return _open[id] = sqlite3.open(p, mode: OpenMode.readOnly);
    } catch (_) {
      return null;
    }
  }

  static void close(String id) => _open.remove(id)?.close();
}
