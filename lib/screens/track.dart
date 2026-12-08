import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import '../data/packs.dart';
import '../data/prefs.dart';
import '../data/route.dart';
import '../data/tt.dart';
import '../services/geo.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/shapes.dart';
import '../widgets/tmap.dart';
import '../widgets/ui.dart';

/// Bus trip tracking: your own GPS along the From → To road route, with ETA, speed
/// and the wake-up alarm. Keeps running with the screen off (notification).
class TrackScreen extends StatefulWidget {
  final Map<String, dynamic> from, to;
  const TrackScreen({super.key, required this.from, required this.to});
  @override
  State<TrackScreen> createState() => _TrackScreenState();
}

class _TrackScreenState extends State<TrackScreen> {
  MapKit? _kit;
  LL? _a, _b, _me;
  RouteRes? _r;
  List<double>? _cum;
  int _trips = 0;
  String? _err;
  StreamSubscription<Position>? _sub;
  double _km = 0, _v = 0, _avg = 30, _off = 0;
  bool _follow = true, _warned = false, _arrived = false, _fix = false;
  bool _styled = false;

  String get fromN => titleCase(bbase('${widget.from['label']}'));
  String get toN => titleCase(bbase('${widget.to['label']}'));

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _init() async {
    final r = await Future.wait([TT.placeCoord('${widget.from['key']}'), TT.placeCoord('${widget.to['key']}')]);
    if (r[0] == null || r[1] == null) {
      setState(() => _err = 'No map position for these stops.');
      return;
    }
    _a = r[0];
    _b = r[1];
    TT.busPairs('${widget.from['key']}', '${widget.to['key']}').then((p) {
      if (mounted) setState(() => _trips = p.length);
    }).catchError((_) {});
    final route = await Routing.route('car', _a!, _b!);
    if (!mounted) return;
    setState(() {
      _r = route;
      _cum = cumKm(route.pts);
    });
    _draw();
    final e = await Geo.ensure();
    if (e != null) {
      if (mounted) setState(() => _err = e);
      return;
    }
    await Alerts.askNotifications();
    _sub = Geo.stream(bg: Prefs.b['bgTrack'] == true, title: 'Tracking your bus trip', text: '$fromN → $toN').listen(_onFix, onError: (Object e) {
      if (mounted) setState(() => _err = 'Location stopped: $e');
    });
  }

  Future<void> _draw() async {
    final k = _kit, r = _r;
    if (k == null || r == null || !_styled) return;
    if (r.real) await k.route(r.pts, C.pri); // no road route: no line at all, never a made-up one
    await k.pin(_a!, color: C.pri, r: 7);
    await k.pin(_b!);
    await k.fit(r.real ? r.pts : [_a!, _b!], top: 130, bottom: 360);
  }

  void _onFix(Position p) {
    final r = _r, cum = _cum;
    if (r == null || cum == null) return;
    final me = (p.latitude, p.longitude);
    final total = cum.last;
    final (along, off) = r.real ? snapToLine(r.pts, cum, me, from: _fix ? _km - 1.5 : -1, to: _fix ? _km + 40 : 1e9) : (0.0, 0.0);
    final spd = p.speed > 0 ? p.speed * 3.6 : _v * 0.6;
    setState(() {
      _me = me;
      _off = off;
      _v = spd;
      if (spd > 4) _avg = _avg * 0.92 + spd * 0.08;
      if (off < 0.6 && along >= _km - 0.3) _km = along;
      _fix = true;
    });
    _kit?.me(me);
    if (_follow) _kit?.center(me, zoom: 14.5);
    final left = r.real ? (total - _km) * (r.km / total) : hav(me.$1, me.$2, _b!.$1, _b!.$2);
    final wake = Prefs.b['wake'] == true, wd = (Prefs.b['wakeDist'] as num).toDouble();
    if (wake && !_warned && left <= wd) {
      _warned = true;
      Alerts.buzz([400, 200, 400, 200, 800]);
      Alerts.notify(2, 'Wake up — $toN is ${fmtDist(left)} away', 'Get ready to get off.', loud: true);
      Alerts.say('Wake up. $toN is ${fmtDist(left).replaceAll('km', 'kilometres').replaceAll(' m', ' metres')} away.');
    }
    if (!_arrived && left < 0.15) {
      _arrived = true;
      if (Prefs.b['vibrate'] == true) Alerts.buzz([400]);
      if (Prefs.b['nextStop'] == true || Prefs.b['voice'] == true) Alerts.say('You have reached $toN.');
      Alerts.notify(3, 'You have reached $toN', '$fromN → $toN');
    }
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final r = _r, cum = _cum;
    final total = cum?.last ?? 1;
    final roadKm = r?.km ?? 0;
    final left = r == null
        ? 0.0
        : r.real
            ? ((total - _km) * (roadKm / total)).clamp(0.0, 1e9)
            : hav((_me ?? _a!).$1, (_me ?? _a!).$2, _b!.$1, _b!.$2);
    final mins = (left / (_avg < 5 ? 5 : _avg) * 60).round();
    final eta = _arrived ? 'Arrived' : !_fix ? 'Waiting for GPS…' : left < 0.2 ? 'Arriving' : 'Arrive ${istHm(nowUtc().add(Duration(minutes: mins)))}';
    final offline = Packs.routingIds.isNotEmpty;
    return Scaffold(
      body: Stack(children: [
        Positioned.fill(
          child: TMap(
            center: _a ?? (17.9837, 79.5306),
            zoom: 11,
            onCreated: (c) => _kit = MapKit(c),
            onStyle: () {
              _styled = true;
              _draw();
              if (_me != null) _kit?.me(_me!);
            },
          ),
        ),
        Positioned(
          top: mq.padding.top + 10,
          left: 12,
          right: 12,
          child: Row(children: [
            MapBtn(Icons.arrow_back_rounded, () => Navigator.pop(context), tip: 'Back'),
            const SizedBox(width: 10),
            Expanded(
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(color: C.c2, borderRadius: BorderRadius.circular(999)),
                child: Row(children: [
                  Icon(Icons.navigation_rounded, size: 16, color: C.pri),
                  const SizedBox(width: 8),
                  Expanded(child: Text('Tracking · $fromN → $toN', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(14.5, w: FontWeight.w500))),
                ]),
              ),
            ),
            const SizedBox(width: 10),
            MapBtn(Icons.my_location_rounded, () {
              setState(() => _follow = true);
              if (_me != null) _kit?.center(_me!, zoom: 15);
            }, tip: 'Recenter'),
          ]),
        ),
        Positioned(right: 16, bottom: mq.padding.bottom + 330, child: SpeedBubble(_v)),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            padding: EdgeInsets.fromLTRB(20, 12, 20, mq.padding.bottom + 16),
            decoration: BoxDecoration(color: C.c1, borderRadius: const BorderRadius.vertical(top: Radius.circular(28))),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(child: Container(width: 36, height: 4, margin: const EdgeInsets.only(bottom: 14), decoration: BoxDecoration(color: C.ton, borderRadius: BorderRadius.circular(2)))),
              if (_err != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(_err!, style: ts(15, c: C.salmon))),
              Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                Expanded(child: Text(eta, style: ts(28, w: FontWeight.w700, ls: -0.5))),
                if (_fix && !_arrived && left >= 0.2) Text('${dur(mins)} · ${left.toStringAsFixed(1)} km', style: ts(15, c: C.ink2)),
              ]),
              const SizedBox(height: 4),
              Text(_off > 0.6 && _fix ? 'You are ${fmtDist(_off)} off the route' : '${titleCase(widget.from['label'])} → ${titleCase(widget.to['label'])}', style: ts(15.5, c: _off > 0.6 && _fix ? C.amber : C.ink2)),
              const SizedBox(height: 14),
              Wave(p: r == null ? 0 : r.real ? _km / total : (1 - left / (r.km == 0 ? 1 : r.km)).clamp(0.0, 1.0), color: _arrived ? C.salmon : C.amber),
              const SizedBox(height: 6),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(fromN, style: ts(15, c: C.ink2)), Text(toN, style: ts(15, c: C.ink2))]),
              const SizedBox(height: 14),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  StatusChip(offline ? 'Offline districts ready' : 'Online map', fg: C.ink, bg: C.ton),
                  const SizedBox(width: 8),
                  StatusChip(Prefs.b['bgTrack'] == true ? 'Keeps tracking with screen off' : 'Tracks while open', fg: C.ink, bg: C.c3),
                  if (Prefs.b['wake'] == true) ...[
                    const SizedBox(width: 8),
                    StatusChip('Alarm ${(Prefs.b['wakeDist'] as num) < 1 ? '500 m' : '${Prefs.b['wakeDist']} km'} before', fg: C.ink, bg: C.c3),
                  ],
                  if (_trips > 0) ...[const SizedBox(width: 8), StatusChip('$_trips timetabled trips', fg: C.ink, bg: C.c3)],
                  if (r != null && !r.real) ...[const SizedBox(width: 8), StatusChip('No road route · distance in a straight line', fg: C.amber, bg: C.amberBg)],
                ]),
              ),
              const SizedBox(height: 14),
              BigBtn('Stop tracking', () => Navigator.pop(context), bg: C.ton, fg: C.onTon),
            ]),
          ),
        ),
      ]),
    );
  }
}
