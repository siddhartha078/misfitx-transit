import 'packs.dart';
import 'phon.dart';
import 'route.dart';
import '../services/geo.dart';

/// Offline place search in the downloaded districts (SQLite FTS5 packs): every named OSM place,
/// POI and street. English and Telugu, with phonetic matching for misspellings.
class OfflineSearch {
  static const _kinds = {
    'station': 'Railway station', 'halt': 'Railway halt', 'bus_station': 'Bus station', 'bus_stop': 'Bus stop', 'aerodrome': 'Airport',
    'city': 'City', 'town': 'Town', 'village': 'Village', 'suburb': 'Area', 'neighbourhood': 'Area', 'hamlet': 'Hamlet', 'quarter': 'Area',
    'hospital': 'Hospital', 'clinic': 'Clinic', 'university': 'University', 'college': 'College', 'school': 'School',
    'place_of_worship': 'Temple / place of worship', 'police': 'Police', 'street': 'Street', 'building': 'Building',
  };

  static String kindLabel(String k) => _kinds[k] ?? (k.isEmpty ? 'Place' : k[0].toUpperCase() + k.substring(1).replaceAll('_', ' '));

  static String _q(String t) => '"${t.replaceAll('"', '')}"*';

  /// [near] orders equal-ranked results by distance.
  static List<Place> search(String q, LL near, {int limit = 20}) {
    final text = q.trim();
    if (text.length < 2) return const [];
    final toks = text.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    final te = toks.any(_isTe);
    final parts = <String>['(${toks.map(_q).join(' AND ')})'];
    // Telugu typed: also match the Latin transliterations stored with Telugu names, and English names phonetically
    final latin = te ? teToLatin(text) : text;
    final ph = phonWords(latin);
    if (ph.isNotEmpty) parts.add('(${ph.map((p) => 'ph : ${_q(p)}').join(' AND ')})');
    if (te) parts.add('(${latin.split(RegExp(r'\s+')).where((t) => t.length > 1).map(_q).join(' AND ')})');
    final expr = parts.where((p) => p != '()').join(' OR ');
    final out = <(int, double, Place)>[];
    for (final id in Packs.searchIds) {
      final db = OfflineSearchDbs.get(id);
      if (db == null) continue;
      try {
        final rs = db.select(
            'SELECT p.name, p.name_en, p.kind, p.addr, p.lat, p.lon, p.rank FROM place_fts f JOIN place p ON p.id = f.rowid '
            'WHERE place_fts MATCH ? ORDER BY p.rank DESC, bm25(place_fts) LIMIT 40',
            [expr]);
        final dn = Packs.byId(id)?.name ?? '';
        for (final r in rs) {
          final la = (r[4] as num).toDouble(), lo = (r[5] as num).toDouble();
          final name = '${r[1] ?? ''}'.isNotEmpty && _isTe('${r[0]}') ? '${r[1]}' : '${r[0]}';
          final sub = [kindLabel('${r[2]}'), if ('${r[3] ?? ''}'.isNotEmpty) '${r[3]}', dn].join(' · ');
          out.add((r[6] as int, hav(near.$1, near.$2, la, lo), Place(name, sub, la, lo)));
        }
      } catch (_) {}
    }
    // exact-name hits first, then rank, then distance
    final lq = text.toLowerCase();
    out.sort((a, b) {
      final ea = a.$3.name.toLowerCase().startsWith(lq) ? 0 : 1, eb = b.$3.name.toLowerCase().startsWith(lq) ? 0 : 1;
      if (ea != eb) return ea - eb;
      final r = b.$1.compareTo(a.$1);
      if (r != 0) return r;
      return a.$2.compareTo(b.$2);
    });
    final seen = <String>{};
    final res = <Place>[];
    for (final x in out) {
      final k = '${x.$3.name}|${x.$3.lat.toStringAsFixed(3)}|${x.$3.lon.toStringAsFixed(3)}';
      if (seen.add(k)) res.add(x.$3);
      if (res.length >= limit) break;
    }
    return res;
  }

  /// When nothing matched offline: a downloadable district the query names, else null.
  static District? missingDistrict(String q) {
    final k = normKey(q), p = phon(q);
    for (final d in Packs.districts) {
      if (Packs.hasSearch(d.id)) continue;
      final n = normKey(d.name);
      if ((k.length >= 4 && (n.startsWith(k) || k.startsWith(n))) || (p.length >= 3 && phon(d.name).startsWith(p)) || (d.nameTe.isNotEmpty && q.contains(d.nameTe))) return d;
    }
    return null;
  }

  static bool _isTe(String s) => s.runes.any((c) => c >= 0x0C00 && c <= 0x0C7F);
}

// Telugu -> Latin, the same table as the data repo's common.te_to_latin.
const _v = {0x0C05: 'a', 0x0C06: 'aa', 0x0C07: 'i', 0x0C08: 'ee', 0x0C09: 'u', 0x0C0A: 'oo', 0x0C0B: 'ru', 0x0C0E: 'e', 0x0C0F: 'e', 0x0C10: 'ai', 0x0C12: 'o', 0x0C13: 'o', 0x0C14: 'au'};
const _m = {0x0C3E: 'aa', 0x0C3F: 'i', 0x0C40: 'ee', 0x0C41: 'u', 0x0C42: 'oo', 0x0C43: 'ru', 0x0C46: 'e', 0x0C47: 'e', 0x0C48: 'ai', 0x0C4A: 'o', 0x0C4B: 'o', 0x0C4C: 'au'};
const _c = {
  0x0C15: 'k', 0x0C16: 'kh', 0x0C17: 'g', 0x0C18: 'gh', 0x0C19: 'ng', 0x0C1A: 'ch', 0x0C1B: 'chh', 0x0C1C: 'j', 0x0C1D: 'jh', 0x0C1E: 'ny', 0x0C1F: 't', 0x0C20: 'th',
  0x0C21: 'd', 0x0C22: 'dh', 0x0C23: 'n', 0x0C24: 't', 0x0C25: 'th', 0x0C26: 'd', 0x0C27: 'dh', 0x0C28: 'n', 0x0C2A: 'p', 0x0C2B: 'ph', 0x0C2C: 'b', 0x0C2D: 'bh',
  0x0C2E: 'm', 0x0C2F: 'y', 0x0C30: 'r', 0x0C31: 'r', 0x0C32: 'l', 0x0C33: 'l', 0x0C35: 'v', 0x0C36: 'sh', 0x0C37: 'sh', 0x0C38: 's', 0x0C39: 'h',
};

String teToLatin(String t) {
  final r = t.runes.toList();
  final b = StringBuffer();
  for (var i = 0; i < r.length; i++) {
    final ch = r[i], nx = i + 1 < r.length ? r[i + 1] : 0;
    if (_c.containsKey(ch)) {
      b.write(_c[ch]);
      if (nx == 0x0C4D) {
        i++;
      } else if (_m.containsKey(nx)) {
        b.write(_m[nx]);
        i++;
      } else {
        b.write('a');
      }
    } else if (_v.containsKey(ch)) {
      b.write(_v[ch]);
    } else if (ch == 0x0C02) {
      b.write(_c.containsKey(nx) ? 'n' : 'm');
    } else if (ch == 0x0C03) {
      b.write('h');
    } else if (ch != 0x200C && ch != 0x200D) {
      b.writeCharCode(ch);
    }
  }
  return b.toString().toLowerCase();
}
