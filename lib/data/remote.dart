import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'db.dart';

/// Offline data hosted on GitHub: misfitx-transit-data publishes Releases and a manifest.json.
/// The manifest is read from raw.githubusercontent.com (no GitHub API, no rate limit).
class Remote {
  static const repo = 'siddhartha078/misfitx-transit-data';
  static const manifestUrl = 'https://raw.githubusercontent.com/$repo/main/manifest.json';
  static const userAgent = "misfitxs-transit/3.0 (Android; +https://github.com/siddhartha078/misfitx-transit)";
  static const state = 'telangana';
  static final _http = http.Client();

  static File get _cache => File('${Dbs.dir.path}/offline/manifest.json');
  static Map<String, dynamic>? _m;

  /// HTTP status of the last manifest fetch: null = no answer (offline / timed out), 404 = not published yet.
  static int? lastStatus;

  /// The state's part of the manifest. Online: fetched (at most every 10 minutes). Offline: the last copy.
  static Future<Map<String, dynamic>?> manifest({bool fresh = false}) async {
    if (_m != null && !fresh) return _state(_m!);
    try {
      lastStatus = null;
      final r = await _http.get(Uri.parse(manifestUrl), headers: const {'User-Agent': userAgent}).timeout(const Duration(seconds: 12));
      lastStatus = r.statusCode;
      if (r.statusCode == 200) {
        _m = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
        await _cache.writeAsBytes(r.bodyBytes, flush: true);
        return _state(_m!);
      }
    } catch (_) {}
    try {
      _m = jsonDecode(await _cache.readAsString()) as Map<String, dynamic>;
      return _state(_m!);
    } catch (_) {
      return null;
    }
  }

  static Map<String, dynamic>? cached() {
    if (_m == null) {
      try {
        _m = jsonDecode(_cache.readAsStringSync()) as Map<String, dynamic>;
      } catch (_) {}
    }
    return _m == null ? null : _state(_m!);
  }

  static Map<String, dynamic>? _state(Map<String, dynamic> m) => ((m['states'] as Map?)?[state] as Map?)?.cast<String, dynamic>();

  /// Downloads [url] to [dest], resuming a partial file. Always re-requests the stable
  /// /releases/download/<tag>/<file> URL (GitHub's signed CDN link expires in ~5 min) with
  /// Range + If-Range (ETag), then checks the SHA-256.
  static Future<File> download(String url, File dest, {String? sha256Hex, int? size, void Function(double)? onProgress, bool Function()? cancelled}) async {
    final part = File('${dest.path}.part');
    final tagF = File('${dest.path}.etag');
    for (var attempt = 0; attempt < 4; attempt++) {
      final have = part.existsSync() ? part.lengthSync() : 0;
      final etag = tagF.existsSync() ? tagF.readAsStringSync() : '';
      final req = http.Request('GET', Uri.parse(url))..headers['User-Agent'] = userAgent;
      if (have > 0 && etag.isNotEmpty) {
        req.headers['Range'] = 'bytes=$have-';
        req.headers['If-Range'] = etag;
      }
      try {
        final res = await _http.send(req).timeout(const Duration(seconds: 30));
        if (res.statusCode == 416) {
          // asked past the end: the part file is complete or stale
          if (size != null && have == size) break;
          part.deleteSync();
          continue;
        }
        if (res.statusCode != 200 && res.statusCode != 206) throw HttpException('HTTP ${res.statusCode}');
        final append = res.statusCode == 206;
        final et = res.headers['etag'];
        if (et != null) tagF.writeAsStringSync(et);
        final total = size ?? ((res.contentLength ?? 0) + (append ? have : 0));
        final sink = part.openWrite(mode: append ? FileMode.append : FileMode.write);
        var got = append ? have : 0;
        try {
          await for (final chunk in res.stream.timeout(const Duration(seconds: 45))) {
            if (cancelled?.call() == true) throw const _Cancelled();
            sink.add(chunk);
            got += chunk.length;
            if (total > 0) onProgress?.call((got / total).clamp(0.0, 1.0));
          }
        } finally {
          await sink.close();
        }
        break;
      } on _Cancelled {
        rethrow;
      } catch (e) {
        if (attempt == 3) rethrow;
        await Future.delayed(Duration(seconds: 2 + attempt * 3));
      }
    }
    if (sha256Hex != null && sha256Hex.isNotEmpty) {
      final d = await sha256.bind(part.openRead()).first;
      if ('$d' != sha256Hex) {
        part.deleteSync();
        if (tagF.existsSync()) tagF.deleteSync();
        throw const FormatException('The download was corrupted. Try again.');
      }
    }
    if (dest.existsSync()) dest.deleteSync();
    part.renameSync(dest.path);
    if (tagF.existsSync()) tagF.deleteSync();
    return dest;
  }

  static bool isCancel(Object e) => e is _Cancelled;
}

class _Cancelled implements Exception {
  const _Cancelled();
  @override
  String toString() => 'Cancelled';
}
