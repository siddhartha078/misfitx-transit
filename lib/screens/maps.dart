import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import '../data/packs.dart';
import '../data/prefs.dart';
import '../data/search.dart';
import '../data/route.dart';
import '../data/store.dart';
import '../data/tt.dart';
import '../services/geo.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/shapes.dart';
import '../widgets/tmap.dart';
import '../widgets/ui.dart';

const _nitw = (17.9837, 79.5306);

class _Bus {
  final String? at, route, stop;
  final int? dur;
  final bool none;
  _Bus({this.at, this.route, this.stop, this.dur, this.none = false});
}

/// Maps tab: place search (local stops + stations + OpenStreetMap), Google Maps links,
/// Car / Walk / Bus times and turn-by-turn navigation.
class MapsPage extends StatefulWidget {
  const MapsPage({super.key});
  @override
  State<MapsPage> createState() => _MapsPageState();
}

class _MapsPageState extends State<MapsPage> {
  // Kept across visits: the map is rebuilt each time the Maps tab opens (it's heavy to keep alive in the
  // background), so it reopens where you left it instead of flashing the default view and then jumping.
  static LL? _lastMe;
  static (LL, double)? _lastCam;
  MapKit? _kit;
  bool _styled = false;
  LL _me = _lastMe ?? _nitw;
  bool _haveMe = _lastMe != null;
  final _q = TextEditingController();
  final _focus = FocusNode();
  Timer? _deb;
  List<Place> _sug = [];
  bool _searching = false;
  String? _hint; // why the list is empty (e.g. which district to download)
  Place? _dest;
  String _mode = 'car';
  RouteRes? _car, _walk;
  _Bus? _bus;

  @override
  void initState() {
    super.initState();
    _locate();
  }

  @override
  void dispose() {
    _deb?.cancel();
    try {
      final cp = _kit?.c.cameraPosition;
      if (cp != null) _lastCam = ((cp.target.latitude, cp.target.longitude), cp.zoom);
    } catch (_) {}
    super.dispose();
  }

  Future<void> _locate({bool move = false}) async {
    final e = await Geo.ensure();
    if (e != null) {
      if (move && mounted) toast(context, e);
      return;
    }
    final p = await Geo.current(coarse: !move);
    if (p == null || !mounted) return;
    final first = !_haveMe;
    setState(() {
      _me = (p.latitude, p.longitude);
      _haveMe = true;
      _lastMe = _me;
    });
    if (_styled) _kit?.me(_me);
    // only move the camera on the first fix or when asked; a returning visit keeps the view you left
    if ((move || (first && _dest == null && _lastCam == null)) && _styled) _kit?.center(_me, zoom: 14.5);
  }

  void _onQuery(String q) {
    _deb?.cancel();
    setState(() {});
    if (q.trim().length < 2) {
      setState(() => _sug = []);
      return;
    }
    _deb = Timer(const Duration(milliseconds: 350), () => _search(q.trim()));
  }

  Future<void> _search(String q) async {
    setState(() {
      _searching = true;
      _hint = null;
    });
    final k = bkey(q);
    final seen = <String>{};
    final out = <Place>[];
    void add(Place p) {
      if (seen.add('${p.name.toLowerCase()}|${p.lat.toStringAsFixed(2)}')) out.add(p);
    }

    // downloaded districts (works offline): every named place, POI and street
    for (final p in OfflineSearch.search(q, _me, limit: 12)) {
      add(p);
    }
    // railway stations (built into the app)
    var n = 0;
    for (final c in Store.searchStations(q, 6)) {
      final v = Store.stations[c];
      if (v == null || v.$2 == 0 || hav(_me.$1, _me.$2, v.$2, v.$3) > 400 || n >= 3) continue;
      add(Place('${titleCase(v.$1)} railway station', c, v.$2, v.$3));
      n++;
    }
    // TGSRTC stops (once the bus timetable is on the phone)
    try {
      var m = 0;
      for (final p in await TT.places()) {
        if (m >= 6) break;
        if (p.length > 5 && p[4] != null && '${p[1]}'.contains(k)) {
          add(Place(titleCase(p[0]), '${p[3]} buses a day', (p[4] as num).toDouble(), (p[5] as num).toDouble()));
          m++;
        }
      }
    } catch (_) {}
    if (mounted && _q.text.trim() == q) setState(() => _sug = List.of(out));
    // OpenStreetMap online (Photon allows search-as-you-type under fair use)
    var online = false;
    try {
      final web = await Photon.search(q, _me);
      online = true;
      if (!mounted || _q.text.trim() != q) return;
      for (final p in web) {
        add(p);
      }
      setState(() => _sug = out.take(18).toList());
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _searching = false;
      if (out.isEmpty) {
        final d = OfflineSearch.missingDistrict(q);
        _hint = d != null
            ? 'Download ${d.name} to find places there (Bus settings → Offline maps).'
            : online
                ? null
                : Packs.searchIds.isEmpty
                    ? "You're offline. Download your districts in Bus settings → Offline maps to search without internet."
                    : 'Not in your downloaded districts. If it\'s elsewhere in Telangana, download that district to find it offline.';
      }
    });
  }

  Future<void> _setDest(Place p) async {
    FocusScope.of(context).unfocus();
    setState(() {
      _dest = p;
      _sug = [];
      _q.clear();
      _car = null;
      _walk = null;
      _bus = null;
    });
    await _kit?.clear();
    if (_haveMe) await _kit?.me(_me);
    final d = (p.lat, p.lon);
    final r = await Future.wait([Routing.route('car', _me, d), Routing.route('walk', _me, d)]);
    if (!mounted || _dest != p) return;
    setState(() {
      _car = r[0];
      _walk = r[1];
    });
    _drawRoute();
    _kit?.pin(d);
    final fitPts = [..._car!.pts, ..._walk!.pts];
    _kit?.fit(fitPts.isEmpty ? [_me, d] : fitPts, top: 110, bottom: 380, side: 50);
    _busTime(d);
  }

  Future<void> _busTime(LL d) async {
    try {
      final P = await TT.places();
      List? near(LL x) {
        List? best;
        var bd = 1.5;
        for (final p in P) {
          if (p.length < 6 || p[4] == null) continue;
          final h = hav(x.$1, x.$2, (p[4] as num).toDouble(), (p[5] as num).toDouble());
          if (h < bd) {
            bd = h;
            best = p;
          }
        }
        return best;
      }

      final a = near(_me), b = near(d);
      if (a == null || b == null || a[1] == b[1]) {
        if (mounted) setState(() => _bus = _Bus(none: true));
        return;
      }
      final pairs = await TT.busPairs('${a[1]}', '${b[1]}');
      final nowM = nowIstMin();
      final nx = pairs.where((p) => p.dep % 1440 >= nowM).firstOrNull;
      if (mounted) {
        setState(() => _bus = nx == null
            ? _Bus(none: true, stop: titleCase(a[0]))
            : _Bus(at: m2t(nx.dep), dur: nx.arr - nx.dep, route: nx.short, stop: '${titleCase(a[0])} → ${titleCase(b[0])}'));
      }
    } catch (_) {
      if (mounted) setState(() => _bus = _Bus(none: true));
    }
  }

  Future<void> _drawRoute() async {
    final r = _mode == 'walk' ? _walk : _car;
    if (r == null) return;
    // no road route: draw nothing rather than a made-up line
    await _kit?.route(r.real ? r.pts : const [], _mode == 'bus' ? C.amber : _mode == 'walk' ? C.green : C.pri);
  }

  Future<void> _link() async {
    final t = TextEditingController();
    final clip = await Clipboard.getData('text/plain');
    if ((clip?.text ?? '').contains('google') || (clip?.text ?? '').contains('goo.gl')) t.text = clip!.text!;
    if (!mounted) return;
    final ok = await dlg<bool>(context, 'Open a Google Maps link', [
      pText('Paste a place or directions link from Google Maps.'),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(color: C.c2, borderRadius: BorderRadius.circular(999)),
        child: Row(children: [
          Icon(Icons.link_rounded, color: C.ink2),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: t,
              autofocus: true,
              style: ts(15),
              decoration: InputDecoration(border: InputBorder.none, hintText: 'https://maps.app.goo.gl/…', hintStyle: ts(15, c: C.ink2)),
            ),
          ),
        ]),
      ),
    ], [('Cancel', false), ('Open', true)]);
    if (ok != true || !mounted) return;
    final p = await GLink.resolve(t.text);
    if (!mounted) return;
    if (p == null) {
      toast(context, "Couldn't find a place in that link.");
      return;
    }
    _setDest(p);
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final d = _dest;
    final sheetBottom = mq.padding.bottom + 96;
    return Stack(children: [
      Positioned.fill(
        child: TMap(
          center: _lastCam?.$1 ?? _me,
          zoom: _lastCam?.$2 ?? (_haveMe ? 14.5 : 13.5),
          onCreated: (c) => _kit = MapKit(c),
          onStyle: () {
            _styled = true;
            if (_haveMe) _kit?.me(_me);
          },
        ),
      ),
      Positioned(
        top: mq.padding.top + 10,
        left: 12,
        right: 12,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: Container(
                height: 54,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                decoration: BoxDecoration(color: C.c2, borderRadius: BorderRadius.circular(999), boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 12)]),
                child: Row(children: [
                  Icon(Icons.search_rounded, color: C.ink),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _q,
                      focusNode: _focus,
                      onChanged: _onQuery,
                      style: ts(17),
                      decoration: InputDecoration(border: InputBorder.none, isCollapsed: true, hintText: 'Search places', hintStyle: ts(17, c: C.ink2)),
                    ),
                  ),
                  if (_q.text.isNotEmpty)
                    GestureDetector(
                      onTap: () {
                        _q.clear();
                        _onQuery('');
                      },
                      child: Icon(Icons.close_rounded, color: C.ink2),
                    ),
                ]),
              ),
            ),
            const SizedBox(width: 10),
            MapBtn(Icons.link_rounded, _link, tip: 'Open a Google Maps link'),
          ]),
          if (_q.text.trim().length >= 2)
            Container(
              margin: const EdgeInsets.only(top: 8),
              constraints: BoxConstraints(maxHeight: mq.size.height * 0.5),
              decoration: BoxDecoration(color: C.c1, borderRadius: BorderRadius.circular(24), boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 16)]),
              child: _sug.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(_searching ? 'Searching…' : 'No place found', textAlign: TextAlign.center, style: ts(16, w: FontWeight.w600)),
                        if (!_searching && _hint != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_hint!, textAlign: TextAlign.center, style: ts(14, c: C.ink2))),
                      ]))
                  : ListView(padding: const EdgeInsets.all(8), shrinkWrap: true, children: [
                      for (final p in _sug)
                        BRow(
                          leading: Cookie(ini(p.name), size: 46),
                          title: p.name,
                          sub: Text('${p.sub.isEmpty ? '' : '${p.sub} · '}${hav(_me.$1, _me.$2, p.lat, p.lon).toStringAsFixed(1)} km'),
                          onTap: () => _setDest(p),
                        ),
                    ]),
            ),
        ]),
      ),
      Positioned(right: 14, bottom: sheetBottom + (d != null ? 290 : 14), child: MapBtn(Icons.my_location_rounded, () => _locate(move: true), tip: 'My location')),
      if (d != null)
        Positioned(
          left: 10,
          right: 10,
          bottom: sheetBottom,
          child: Container(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            decoration: BoxDecoration(color: C.c1, borderRadius: BorderRadius.circular(28), boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 20)]),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(d.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(21, w: FontWeight.w600)),
                    Text(
                        _car == null
                            ? 'Working out routes…'
                            : (_mode == 'walk' ? _walk! : _car!).real
                                ? '${(_mode == 'walk' ? _walk! : _car!).km.toStringAsFixed(1)} km by road${(_mode == 'walk' ? _walk! : _car!).offline ? ' · offline' : ''} · from ${_haveMe ? 'your location' : 'NIT Warangal'}'
                                : '${(_mode == 'walk' ? _walk! : _car!).km.toStringAsFixed(1)} km in a straight line · no road route. ${(_mode == 'walk' ? _walk! : _car!).note ?? ''}',
                        style: ts(14.5, c: C.ink2)),
                  ]),
                ),
                IconButton(
                  onPressed: () async {
                    setState(() => _dest = null);
                    await _kit?.clear();
                    if (_haveMe) _kit?.me(_me);
                  },
                  icon: Icon(Icons.close_rounded, color: C.ink2),
                ),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                _modeBtn('car', Icons.directions_car_rounded, _car == null ? '…' : dur(_car!.min), 'Car'),
                const SizedBox(width: 8),
                _modeBtn('walk', Icons.directions_walk_rounded, _walk == null ? '…' : dur(_walk!.min), 'Walk'),
                const SizedBox(width: 8),
                _modeBtn('bus', Icons.directions_bus_rounded, _bus == null ? '…' : _bus!.none ? (_bus!.stop == null ? 'No stop near' : 'None today') : '${_bus!.at} · ${dur(_bus!.dur!)}', 'Bus', small: true),
              ]),
              if (_mode == 'bus' && _bus != null && !_bus!.none)
                Padding(padding: const EdgeInsets.only(top: 10), child: Text('Next TGSRTC bus: route ${_bus!.route} at ${_bus!.at}, ${_bus!.stop}.', style: ts(14, c: C.ink2))),
              const SizedBox(height: 12),
              BigBtn('Start', () {
                final r = _mode == 'walk' ? _walk : _car;
                if (r == null) return;
                if (!r.real) {
                  toast(context, r.note ?? 'No road route to navigate.');
                  return;
                }
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => NavScreen(dest: d, mode: _mode, from: _me)));
              }, icon: Icons.navigation_rounded),
            ]),
          ),
        ),
    ]);
  }

  Widget _modeBtn(String m, IconData ic, String big, String lab, {bool small = false}) => Expanded(
        child: Material(
          color: _mode == m ? C.pri : C.c2,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () {
              setState(() => _mode = m);
              _drawRoute();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
              child: Column(children: [
                Icon(ic, size: 22, color: _mode == m ? C.onPri : C.ink),
                const SizedBox(height: 4),
                Text(big, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(small ? 13 : 16, w: FontWeight.w700, c: _mode == m ? C.onPri : C.ink)),
                Text(lab, style: ts(12.5, c: _mode == m ? C.onPri2 : C.ink2)),
              ]),
            ),
          ),
        ),
      );
}

/// Turn-by-turn navigation following your GPS.
class NavScreen extends StatefulWidget {
  final Place dest;
  final String mode;
  final LL from;
  const NavScreen({super.key, required this.dest, required this.mode, required this.from});
  @override
  State<NavScreen> createState() => _NavScreenState();
}

class _NavScreenState extends State<NavScreen> {
  MapKit? _kit;
  bool _styled = false;
  RouteRes? _r;
  List<double>? _cum;
  List<double> _starts = [];
  StreamSubscription<Position>? _sub;
  LL? _me;
  double _along = 0, _v = 0;
  int _step = -1, _offCount = 0;
  bool _follow = true, _arrived = false, _rerouting = false;
  String? _err;

  bool get walk => widget.mode == 'walk';
  LL get d => (widget.dest.lat, widget.dest.lon);

  @override
  void initState() {
    super.initState();
    _start(widget.from);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _start(LL from) async {
    final r = await Routing.route(walk ? 'walk' : 'car', from, d);
    if (!mounted) return;
    final starts = <double>[];
    var acc = 0.0;
    for (final s in r.steps ?? <RStep>[]) {
      starts.add(acc / 1000);
      acc += s.dist;
    }
    setState(() {
      _r = r;
      _cum = cumKm(r.pts);
      _starts = starts;
      _step = -1;
    });
    _draw();
    if (_sub == null) {
      final e = await Geo.ensure();
      if (e != null) {
        setState(() => _err = e);
        return;
      }
      await Alerts.askNotifications();
      _sub = Geo.stream(bg: Prefs.b['bgTrack'] == true, title: 'Navigating to ${widget.dest.name}', text: walk ? 'Walking' : 'Driving').listen(_onFix);
    }
  }

  Future<void> _draw() async {
    final r = _r;
    if (r == null || !_styled || _kit == null) return;
    await _kit!.clear();
    if (_me != null) await _kit!.me(_me!);
    await _kit!.route(r.pts, widget.mode == 'bus' ? C.amber : const Color(0xFF4C8DF6), width: walk ? 7 : 9);
    await _kit!.pin(d);
  }

  Future<void> _onFix(Position p) async {
    final r = _r, cum = _cum;
    if (r == null || cum == null) return;
    final me = (p.latitude, p.longitude);
    final (along, off) = snapToLine(r.pts, cum, me);
    setState(() {
      _me = me;
      _v = p.speed > 0 ? p.speed * 3.6 : _v * 0.6;
      _along = along;
    });
    _kit?.me(me);
    final ahead = pointAt(r.pts, cum, (along + 0.04).clamp(0, cum.last));
    if (_follow) _kit?.follow(me, bearing: p.heading > 0 && _v > 5 ? p.heading : bearing(me, ahead), zoom: walk ? 17 : 16.3);
    final left = cum.last - along;
    if (!_arrived && (left < 0.03 || hav(me.$1, me.$2, d.$1, d.$2) < 0.03)) {
      setState(() => _arrived = true);
      if (Prefs.b['vibrate'] == true) Alerts.buzz([400]);
      if (Prefs.b['voice'] == true) Alerts.say('You have arrived at ${widget.dest.name}');
      return;
    }
    // re-route when you leave the line for a while
    if (off > (walk ? 0.06 : 0.08)) {
      _offCount++;
      if (_offCount >= 4 && !_rerouting) {
        _rerouting = true;
        _offCount = 0;
        await _start(me);
        _rerouting = false;
        if (Prefs.b['voice'] == true) Alerts.say('Rerouting');
      }
    } else {
      _offCount = 0;
    }
    final steps = r.steps;
    if (steps != null && steps.isNotEmpty) {
      var i = _starts.indexWhere((s) => s > along * (r.km / cum.last) + 0.005);
      if (i < 0) i = steps.length - 1;
      if (i != _step) {
        _step = i;
        final dist = (_starts[i] - along * (r.km / cum.last)).clamp(0, 1e9).toDouble();
        if (Prefs.b['voice'] == true) {
          Alerts.say('${dist > 0.05 ? 'In ${fmtDist(dist).replaceAll('km', 'kilometres').replaceAll(' m', ' metres')}, ' : ''}${stepTxt(steps[i])}');
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final r = _r, cum = _cum;
    final scale = r == null || cum == null || cum.last == 0 ? 1.0 : r.km / cum.last;
    final total = r?.km ?? 0;
    final left = r == null ? 0.0 : (total - _along * scale).clamp(0.0, 1e9);
    final mins = r == null || total == 0 ? 0 : (left / total * r.min).ceil().clamp(1, 100000);
    String txt = 'Starting…', big = '—', then = '';
    double rot = 0;
    var isArr = false;
    if (r != null) {
      final steps = r.steps;
      if (steps != null && steps.isNotEmpty) {
        final i = _step < 0 ? 0 : _step;
        final s = steps[i];
        final dist = i < _starts.length ? (_starts[i] - _along * scale).clamp(0, 1e9).toDouble() : 0.0;
        txt = stepTxt(s);
        big = dist > 0 ? fmtDist(dist) : txt;
        rot = stepAngle(s);
        isArr = s.type == 'arrive';
        if (i + 1 < steps.length && steps[i].dist < 250 && stepTxt(steps[i + 1]) != txt) {
          final n = stepTxt(steps[i + 1]);
          then = 'Then ${n[0].toLowerCase()}${n.substring(1)}';
        }
      } else {
        final h = _me == null ? 0.0 : bearing(_me!, d);
        txt = left < 0.3 ? 'Arriving at ${widget.dest.name}' : 'Head ${compass(h)} toward ${widget.dest.name}';
        big = fmtDist(left);
      }
    }
    if (_arrived) {
      txt = 'You have arrived';
      big = txt;
      isArr = true;
    }
    return Scaffold(
      body: Stack(children: [
        Positioned.fill(
          child: TMap(
            center: widget.from,
            zoom: walk ? 17 : 16,
            tilt: 50,
            onCreated: (c) => _kit = MapKit(c),
            onStyle: () {
              _styled = true;
              _draw();
            },
          ),
        ),
        Positioned(
          top: mq.padding.top + 10,
          left: 12,
          right: 12,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 18, 14),
              decoration: BoxDecoration(color: C.pri, borderRadius: BorderRadius.circular(26), boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 14)]),
              child: Row(children: [
                Transform.rotate(angle: isArr ? 0 : rot * 3.14159 / 180, child: Icon(isArr ? Icons.place_rounded : Icons.navigation_rounded, size: 40, color: C.onPri)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(big, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(26, w: FontWeight.w700, c: C.onPri)),
                    Text(big == txt ? widget.dest.name : txt, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(15.5, c: C.onPri)),
                  ]),
                ),
              ]),
            ),
            if (then.isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.only(top: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(color: C.onPri2, borderRadius: BorderRadius.circular(16)),
                  child: Text(then, style: ts(14, c: C.light ? C.onPri : C.pri)),
                ),
              ),
            if (r != null && !r.real)
              Padding(padding: const EdgeInsets.only(top: 6), child: Align(alignment: Alignment.centerLeft, child: StatusChip(r.note ?? 'No road route', fg: C.amber, bg: C.amberBg))),
            if (_err != null) Padding(padding: const EdgeInsets.only(top: 6), child: StatusChip(_err!, fg: C.salmon, bg: C.c2)),
          ]),
        ),
        Positioned(left: 16, bottom: mq.padding.bottom + 120, child: SpeedBubble(_v)),
        Positioned(
          right: 14,
          bottom: mq.padding.bottom + 126,
          child: MapBtn(Icons.my_location_rounded, () {
            setState(() => _follow = true);
            if (_me != null) _kit?.follow(_me!);
          }, tip: 'Recenter'),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            padding: EdgeInsets.fromLTRB(22, 16, 16, mq.padding.bottom + 16),
            decoration: BoxDecoration(color: C.c1, borderRadius: const BorderRadius.vertical(top: Radius.circular(28))),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_arrived ? 'Arrived' : r == null ? '…' : dur(mins), style: ts(26, w: FontWeight.w700, c: C.green)),
                  Text(_arrived ? widget.dest.name : '${fmtDist(left)} · arrive ${istHm(nowUtc().add(Duration(minutes: mins)))}', style: ts(15, c: C.ink2)),
                ]),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context),
                style: FilledButton.styleFrom(backgroundColor: C.salmon, foregroundColor: C.bg, padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 16), shape: const StadiumBorder()),
                child: Text('Exit', style: ts(17, w: FontWeight.w600, c: C.bg)),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
