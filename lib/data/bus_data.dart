import 'dart:io';
import 'package:flutter/foundation.dart';
import 'db.dart';
import 'remote.dart';
import 'store.dart';
import 'tt.dart';

/// The TGSRTC timetable: downloaded the first time Buses opens (~1 MB), then kept on the phone.
/// Refreshed quietly about once a week when online; the file is replaced whole.
class BusData {
  static final progress = ValueNotifier<double?>(null);
  static final error = ValueNotifier<String?>(null);
  static Future<void>? _run;
  static int _failedAt = 0;

  static bool get ready => Dbs.bus != null;

  static Future<void> ensure({bool force = false}) => _run ??= _ensure(force).whenComplete(() => _run = null);

  static Future<void> _ensure(bool force) async {
    final last = Store.p.getInt('busCheck') ?? 0;
    final stale = DateTime.now().millisecondsSinceEpoch - last > const Duration(days: 7).inMilliseconds;
    if (ready && !stale) return;
    // don't hit the server again on every search right after it failed (Retry still forces it)
    if (!force && DateTime.now().millisecondsSinceEpoch - _failedAt < 120000) return;
    error.value = null;
    final m = await Remote.manifest(fresh: true);
    final b = (m?['bus'] as Map?)?.cast<String, dynamic>();
    if (b == null) {
      _failedAt = DateTime.now().millisecondsSinceEpoch;
      if (!ready) {
        final st = Remote.lastStatus;
        error.value = st == null
            ? "No internet right now. Bus timetables download once (about 1 MB) the next time you're online. Live buses need internet too."
            : st == 404 || m != null
                ? "Bus timetables aren't published on the data server yet, so only live buses show for now."
                : "The timetable server answered with an error ($st). Live buses still work; tap Retry later.";
      }
      return;
    }
    Store.p.setInt('busCheck', DateTime.now().millisecondsSinceEpoch);
    final ver = '${b['version']}';
    if (ready && Dbs.meta(Dbs.bus, 'version') == ver) return;
    try {
      if (!ready) progress.value = 0;
      final f = await Remote.download('${b['url']}', File('${Dbs.dir.path}/offline/${b['file']}'),
          sha256Hex: '${b['sha256']}', size: (b['bytes'] as num?)?.toInt(), onProgress: ready ? null : (p) => progress.value = p * 0.9);
      await Dbs.installBus(await f.readAsBytes(), ver);
      await f.delete();
      TT.busChanged();
    } catch (e) {
      if (!ready) error.value = 'Bus timetable download failed: $e';
    } finally {
      progress.value = null;
    }
  }
}
