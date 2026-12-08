import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import '../data/ntes.dart';
import '../data/prefs.dart';
import '../data/store.dart';
import '../data/tt.dart';
import '../util.dart';
import 'alarm.dart';
import 'geo.dart';

class Halt {
  final String c, n;
  final int a, d; // minutes from 00:00 IST of the day the run started
  final double km;
  final LL? ll;
  Halt(this.c, this.n, this.a, this.d, this.km, this.ll);
}

/// "On my train": GPS-first tracking along the train's route (straight lines between station
/// positions, like Bogie and Live Train). No cell-tower database and no uploads.
///
/// Lives outside the screen: leaving the tracking screen does not stop it. While it runs, the
/// geolocator foreground service (ongoing notification) keeps location coming with the screen off.
class Tracker extends ChangeNotifier {
  static final I = Tracker._();
  Tracker._();

  String? no;
  String name = '';
  List<Halt> h = [];
  final List<LL> _pts = [];
  final List<double> _ptKm = [];
  String? err;

  // position
  double? km; // along-route km of the last good fix
  double v = 0, acc = 0, off = 0;
  int lastFix = 0; // epoch s of the last fix
  int lastGood = 0; // epoch s of the last on-route fix
  bool offRoute = false, gpsOff = false;
  int? startMid; // epoch s of 00:00 IST on the day this run started
  bool runFromNtes = false;
  int? ntesDelay; // minutes, from live NTES (null offline)
  String ntesStatus = ''; // 'Cancelled', 'Diverted', 'Rescheduled'
  final Map<int, int> act = {}; // halt index -> actual arrival epoch
  int? mine;
  bool warned = false, done = false, preWarned = false;
  StreamSubscription<Position>? _sub;
  Timer? _tick, _ntesT;
  bool _near = true; // GPS interval mode

  bool get active => no != null;
  static int get now => DateTime.now().millisecondsSinceEpoch ~/ 1000;

  /// Fix too old (or location switched off): show the timetable estimate instead of a GPS delay.
  bool get stale => lastFix == 0 || now - lastFix > 150 || gpsOff;
  bool get gpsTrusted => km != null && !stale && !offRoute;

  // ---------------------------------------------------------------- start / stop
  Future<void> start(String trainNo) async {
    if (no == trainNo) return;
    await stop();
    no = trainNo;
    err = null;
    km = null;
    v = acc = off = 0;
    lastFix = lastGood = 0;
    offRoute = gpsOff = done = warned = preWarned = false;
    act.clear();
    ntesDelay = null;
    ntesStatus = '';
    runFromNtes = false;
    _pts.clear();
    _ptKm.clear();
    mine = Prefs.itStop(trainNo);
    notifyListeners();
    try {
      final t = await TT.trains();
      final meta = t[trainNo];
      name = meta != null ? titleCase(meta[1]) : trainNo;
      final seq = await TT.sched(trainNo);
      if (seq.length < 2) {
        err = "Train $trainNo isn't in the timetable, so there's nothing to match your GPS to.";
        notifyListeners();
        return;
      }
      final last = seq.length - 1;
      h = [
        for (var i = 0; i < seq.length; i++)
          Halt('${seq[i][0]}', titleCase(Store.sname('${seq[i][0]}')), i > 0 ? seq[i][1] as int : seq[i][2] as int, i < last ? seq[i][2] as int : seq[i][1] as int,
              (seq[i][3] as num).toDouble(), Store.coord('${seq[i][0]}')),
      ];
      for (final x in h) {
        if (x.ll != null) {
          _pts.add(x.ll!);
          _ptKm.add(x.km);
        }
      }
      if (_pts.length < 2) {
        err = 'No map positions for the stations on this route.';
        notifyListeners();
        return;
      }
      _days = meta != null ? '${meta[4]}' : '';
      startMid = _guessRunByClock();
      notifyListeners();
      _pollNtes();
      _ntesT = Timer.periodic(const Duration(minutes: 2), (_) => _pollNtes());
      _tick = Timer.periodic(const Duration(seconds: 15), (_) => _onTick());
      final e = await Geo.ensure();
      if (e != null) {
        err = e;
        gpsOff = true;
        notifyListeners();
        return;
      }
      await Alerts.askNotifications();
      _listen(near: true);
    } catch (e) {
      err = '$e';
      notifyListeners();
    }
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    _tick?.cancel();
    _ntesT?.cancel();
    _tick = _ntesT = null;
    await Alarm.cancel(Alarm.trainStop);
    await Alarm.tripEnd();
    no = null;
    h = [];
    notifyListeners();
  }

  void _listen({required bool near}) {
    _near = near;
    _sub?.cancel();
    _sub = Geo.stream(
      bg: Prefs.t['bgTrack'] == true,
      interval: near ? 3 : 20,
      title: 'Tracking train $no',
      text: name,
    ).listen(_onFix, onError: (Object e) {
      gpsOff = true;
      notifyListeners();
    });
  }

  String _days = '';

  // ---------------------------------------------------------------- which run?
  int get journeyDays => h.isEmpty ? 0 : h.last.a ~/ 1440;

  bool _runsOn(int sm) {
    if (_days.isEmpty) return true;
    final dow = DateTime.fromMillisecondsSinceEpoch((sm + 19800) * 1000, isUtc: true).weekday % 7;
    return _days.split('-').contains(dows[dow]);
  }

  /// Before any GPS fix: the run whose timetable puts it on the line now.
  int _guessRunByClock() {
    final today = istToday().millisecondsSinceEpoch ~/ 1000 - 19800;
    for (var dd = 0; dd <= journeyDays + 1; dd++) {
      final sm = today - dd * 86400;
      if (!_runsOn(sm)) continue;
      final m = (now - sm) / 60;
      if (m >= h.first.d - 60 && m <= h.last.a + 240) return sm;
    }
    return today;
  }

  /// With a GPS position: test start dates −(journey days+1) … +1, snap to the route, work out the
  /// implied delay, reject off-route or delays outside −2 h … +38 h, keep the smallest |delay|.
  int? _pickRun(double along) {
    final today = istToday().millisecondsSinceEpoch ~/ 1000 - 19800;
    int? best;
    var bd = 1 << 30;
    for (var dd = -(journeyDays + 1); dd <= 1; dd++) {
      final sm = today + dd * 86400;
      if (!_runsOn(sm)) continue;
      final delay = ((now - sm) / 60 - schedAt(along)).round();
      if (delay < -120 || delay > 38 * 60) continue;
      if (delay.abs() < bd) {
        bd = delay.abs();
        best = sm;
      }
    }
    return best;
  }

  // ---------------------------------------------------------------- timetable maths
  /// Scheduled minute (from start-day midnight) at a point on the route, interpolated inside a segment.
  double schedAt(double k) {
    for (var i = 0; i < h.length - 1; i++) {
      if (k <= h[i + 1].km) {
        final span = h[i + 1].km - h[i].km;
        final f = span == 0 ? 0.0 : ((k - h[i].km) / span).clamp(0.0, 1.0);
        return h[i].d + f * (h[i + 1].a - h[i].d);
      }
    }
    return h.last.a.toDouble();
  }

  /// Route km the timetable gives for minute m (halts included).
  double kmAtMin(double m) {
    for (var i = 0; i < h.length - 1; i++) {
      if (m <= h[i].d) return h[i].km;
      if (m <= h[i + 1].a) return h[i].km + (m - h[i].d) / math.max(1, h[i + 1].a - h[i].d) * (h[i + 1].km - h[i].km);
    }
    return h.last.km;
  }

  int schedE(double k) => (startMid ?? 0) + (schedAt(k) * 60).round();

  int segOf(double k) {
    var i = 0;
    while (i < h.length - 1 && h[i + 1].km <= k) {
      i++;
    }
    return i;
  }

  /// Off-route limit grows with the segment (straight lines between stations cut corners):
  /// max(8 km, 15 % of the segment), at most 25 km.
  double limitAt(double k) {
    final i = segOf(k).clamp(0, h.length - 2);
    final seg = (h[i + 1].km - h[i].km).abs();
    return math.min(25, math.max(8, seg * 0.15));
  }

  /// Where we show the train: GPS when trusted, otherwise the timetable (+ live NTES delay if known).
  double get shownKm {
    if (gpsTrusted) return km!;
    if (startMid == null) return 0;
    final m = (now - startMid!) / 60 - (ntesDelay ?? 0);
    return kmAtMin(m).clamp(0, h.isEmpty ? 0 : h.last.km);
  }

  /// Delay in minutes for the headline: GPS-derived when trusted, else live NTES, else unknown.
  int? get delay {
    if (gpsTrusted) return ((now - schedE(km!)) / 60).round();
    return ntesDelay;
  }

  // ---------------------------------------------------------------- updates
  void _onFix(Position p) {
    final me = (p.latitude, p.longitude);
    final t = now;
    lastFix = t;
    gpsOff = false;
    acc = p.accuracy;
    v = p.speed > 0 ? p.speed * 3.6 : v * 0.5;
    final prev = km;
    final (along, o) = snapToLine(_pts, _ptKm, me, from: prev == null ? -1 : prev - 15, to: prev == null ? 1e9 : prev + 250);
    off = o;
    offRoute = o > limitAt(along);
    if (offRoute) {
      notifyListeners();
      return; // far from this train's line: keep the train where it was
    }
    if (prev == null && !runFromNtes) {
      final sm = _pickRun(along);
      if (sm != null) startMid = sm;
    }
    final nk = prev == null ? along : (along < prev - 1.0 ? prev : along);
    if (prev != null) {
      for (var i = 0; i < h.length; i++) {
        final hk = h[i].km;
        if (hk > prev + 0.1 && hk <= nk + 0.35 && !act.containsKey(i)) {
          act[i] = t;
          if (i < h.length - 1 && Prefs.t['stationAnn'] == true) Alerts.say('Arriving ${h[i].n}');
          if (mine == i) {
            if (Prefs.t['vibrate'] == true) Alerts.buzz([400]);
            Alerts.notify(5, "You've reached ${h[i].n}", 'Train $no · $name');
          }
        }
      }
    }
    km = nk;
    lastGood = t;
    if (nk >= h.last.km - 0.4) done = true;
    _checkAlarm();
    _notify();
    notifyListeners();
  }

  void _notify({bool force = false}) {
    if (h.isEmpty || no == null) return;
    Alarm.tripUpdate('$no · $name', sub(), (shownKm / (h.last.km == 0 ? 1 : h.last.km)).clamp(0.0, 1.0), color: const Color(0xFFD0BCFF), force: force);
  }

  void _onTick() async {
    try {
      gpsOff = !await Geo.serviceOn() || gpsOff && now - lastFix > 30;
    } catch (_) {}
    if (done && now - lastGood > 1800) {
      await stop();
      return;
    }
    _checkAlarm();
    _notify();
    notifyListeners();
  }

  Future<void> _pollNtes() async {
    final n = no;
    if (n == null) return;
    try {
      final ins = await Ntes.I.instances(n);
      final list = jlist(ins['vInstanceList']);
      final i = list.where((x) => '${x['trainStatus']}' == '1').firstOrNull;
      if (i == null || no != n) return;
      final sd = startDate('${i['startDate']}');
      if (sd != null && (km == null || stale)) {
        startMid = sd.millisecondsSinceEpoch ~/ 1000 - 19800;
        runFromNtes = true;
      }
      final l = await Ntes.I.live(n, '${i['startDate']}');
      ntesDelay = delayMin(l['LDEL']);
      ntesStatus = '${l['isTrainCancelled'] ?? ''}' == 'true' ? 'Cancelled' : '${l['isDiverted'] ?? ''}' == 'true' ? 'Diverted' : '';
      notifyListeners();
    } catch (_) {
      // offline: GPS and the timetable carry on
    }
  }

  // ---------------------------------------------------------------- your stop + alarm
  void setMine(int? i) {
    mine = i;
    warned = false;
    preWarned = false;
    if (no != null) Prefs.setItStop(no!, i);
    _checkAlarm();
    notifyListeners();
  }

  int etaAt(int i) => (act[i] ?? schedE(h[i].km) + math.max(0, delay ?? 0) * 60);

  /// Alarm ~[wakeDist] km before your stop. While GPS is good we check every fix; a backup exact
  /// alarm is also scheduled for the ETA there, so it still rings if Android stops the app.
  void _checkAlarm() {
    final m = mine;
    if (m == null || Prefs.t['wake'] != true || h.isEmpty || warned) {
      if (m == null || Prefs.t['wake'] != true) Alarm.cancel(Alarm.trainStop);
      return;
    }
    final wd = (Prefs.t['wakeDist'] as num).toDouble();
    final k = shownKm;
    final left = h[m].km - k;
    if (left <= 0) return;
    if (left <= wd && (gpsTrusted || stale)) {
      warned = true;
      Alarm.cancel(Alarm.trainStop);
      Alarm.ringNow(Alarm.trainStop, 'Wake up — ${h[m].n} is ${fmtDist(left)} away', 'Train $no · get ready to get off.');
      Alerts.say('Wake up. ${h[m].n} is coming up.');
      return;
    }
    // backup: when the timetable (with today's delay) says the train is wd km before the stop
    final at = (startMid ?? 0) + ((schedAt(math.max(0, h[m].km - wd)) + math.max(0, delay ?? 0)) * 60).round();
    if (at > now + 60) Alarm.schedule(Alarm.trainStop, at, 'Wake up — ${h[m].n} is coming up', 'Train $no · alarm set by misfitx\'s transit.');
    // far from the stop: slower GPS saves battery; close to it, every few seconds
    final near = left < wd + 30;
    if (near != _near && _sub != null) _listen(near: near);
  }

  /// One-line status for the tracking bar and notification.
  String sub() {
    if (h.isEmpty) return err ?? 'Starting…';
    if (done) return 'Reached ${h.last.n}';
    final k = shownKm;
    final nx = math.min(h.length - 1, segOf(k) + 1);
    return 'Next: ${h[nx].n} · ${fmtDist(math.max(0, h[nx].km - k))}${gpsTrusted ? '' : ' · estimated'}';
  }
}
