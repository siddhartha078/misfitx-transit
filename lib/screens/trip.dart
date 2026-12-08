import 'package:material_ui/material_ui.dart';
import '../data/bus_data.dart';
import '../data/prefs.dart';
import '../data/reclaim.dart';
import '../data/tt.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/shapes.dart';
import '../widgets/ui.dart';
import 'buses.dart';
import 'more_content.dart';
import 'track.dart';

String istE(int e) => istHm(DateTime.fromMillisecondsSinceEpoch(e * 1000, isUtc: true));

typedef Stop = Map<String, dynamic>; // {label, key}

const _popular = [
  ('Hanamkonda', 'HANAMKONDA', 'Karimnagar', 'KARIMNAGAR'),
  ('Karimnagar', 'KARIMNAGAR', 'JBS', 'JBS'),
  ('Kazipet', 'KAZIPET', 'Hanamkonda', 'HANAMKONDA'),
  ('Koti', 'KOTI', 'Secunderabad', 'SECUNDERABAD'),
  ('Ameerpet', 'AMEERPET', 'Kukatpally', 'KUKATPALLY'),
];

class _Live {
  final Bus b;
  final int etaF;
  final int? etaT;
  final bool exact, via;
  _Live(this.b, this.etaF, this.etaT, this.exact, this.via);
}

class _Res {
  final List<BusPair> pairs;
  final bool savedCopy;
  final (List<Bus>, int)? buses;
  final Etas? etas;
  final Object? liveErr;
  _Res(this.pairs, this.savedCopy, this.buses, this.etas, this.liveErr);
}

/// Other screens can open a From → To here (full-day view).
final tripOpen = ValueNotifier<(Stop, Stop)?>(null);

class TripPage extends StatefulWidget {
  const TripPage({super.key});
  @override
  State<TripPage> createState() => _TripPageState();
}

class _TripPageState extends State<TripPage> {
  String _mode = 'stops';
  Stop? _f = Prefs.bf, _t = Prefs.bt;
  String? _pick;
  bool _day = false;
  final Set<String> _types = {};
  final _q = TextEditingController();
  final _rq = TextEditingController();
  Future<_Res>? _fut;
  Future<(List<Bus>, int)>? _all;

  @override
  void initState() {
    super.initState();
    _run();
    tripOpen.addListener(_ext);
    TT.busReady.addListener(_busArrived);
  }

  // the timetable finished downloading after the first search gave up waiting: search again with it
  void _busArrived() {
    if (TT.busReady.value && mounted) _run();
  }

  @override
  void dispose() {
    tripOpen.removeListener(_ext);
    TT.busReady.removeListener(_busArrived);
    super.dispose();
  }

  void _ext() {
    final v = tripOpen.value;
    if (v == null) return;
    tripOpen.value = null;
    _set(v.$1, v.$2, day: true);
  }

  void _set(Stop? f, Stop? t, {bool day = false}) {
    _f = f;
    _t = t;
    Prefs.bf = f;
    Prefs.bt = t;
    _day = day;
    _types.clear();
    _pick = null;
    _run();
  }

  void _run({bool fresh = false}) {
    final f = _f, t = _t;
    setState(() => _fut = (f == null || t == null) ? null : _load('${f['key']}', '${t['key']}', fresh));
  }

  static Future<_Res> _load(String fk, String tk, bool fresh) async {
    // the whole TGSRTC timetable is on the phone once Buses has opened online. Live buses don't wait on it:
    // they're fetched at the same time, and a slow or failed timetable check only holds them for 3 s at most.
    final live = Future.wait([Reclaim.I.buses(fresh: fresh), Reclaim.I.etas(fresh: fresh)]);
    live.ignore();
    await BusData.ensure().timeout(const Duration(seconds: 3), onTimeout: () {});
    final pairs = BusData.ready ? await TT.busPairs(fk, tk) : <BusPair>[];
    const saved = false;
    try {
      final r = await live;
      return _Res(pairs, saved, r[0] as (List<Bus>, int), r[1] as Etas, null);
    } catch (e) {
      return _Res(pairs, saved, null, null, e);
    }
  }

  static Map<String, String> _routeTypes(List<Bus> all) {
    final m = <String, Map<String, int>>{};
    for (final b in all) {
      if (b.rno.isEmpty) continue;
      final c = m.putIfAbsent(b.rno.toUpperCase(), () => {});
      c[b.type] = (c[b.type] ?? 0) + 1;
    }
    return {for (final e in m.entries) e.key: (e.value.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key};
  }

  static List<_Live> _live(String fk, String tk, List<BusPair> pairs, List<Bus> buses, Etas e) {
    final byId = {for (final b in buses) b.id: b};
    final routes = pairs.map((p) => p.short.toUpperCase()).toSet();
    final out = <_Live>[];
    e.b.forEach((id, list) {
      final i = list.indexWhere((x) => x.$2 >= e.t - 60 && bkey(x.$1).contains(fk));
      if (i < 0) return;
      final b = byId[id];
      if (b == null) return;
      var j = -1;
      for (var q = i + 1; q < list.length; q++) {
        if (bkey(list[q].$1).contains(tk)) {
          j = q;
          break;
        }
      }
      final exact = b.dst.isNotEmpty && bkey(b.dst).contains(tk);
      final via = b.rno.isNotEmpty && routes.contains(b.rno.toUpperCase());
      if (j < 0 && !exact && !via) return;
      out.add(_Live(b, list[i].$2, j >= 0 ? list[j].$2 : null, exact, via));
    });
    out.sort((x, y) => x.etaF.compareTo(y.etaF));
    return out;
  }

  // ------------------------------------------------------------------ UI
  @override
  Widget build(BuildContext context) {
    final can = _f != null && _t != null;
    return RefreshIndicator(
      color: C.pri,
      backgroundColor: C.c2,
      onRefresh: () async {
        if (_mode == 'number') {
          setState(() => _all = Reclaim.I.buses(fresh: true));
        } else {
          _run(fresh: true);
        }
      },
      child: ListView(padding: EdgeInsets.only(top: topPad(context), bottom: botPad(context)), children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Hello('Bus trip', _mode == 'number' ? 'Service number, route or town' : 'Live buses between two stops', size: 40)),
              if (_mode == 'stops')
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: PillBtn('Track', Icons.navigation_rounded, can ? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => TrackScreen(from: _f!, to: _t!))) : null),
                ),
            ]),
            ChipRow([
              Chip2('Between stops', on: _mode == 'stops', onTap: () => setState(() => _mode = 'stops')),
              Chip2('Route number', on: _mode == 'number', onTap: () => setState(() {
                    _mode = 'number';
                    _all ??= Reclaim.I.buses();
                  })),
            ]),
            const SizedBox(height: 16),
            // first open of Buses: the whole TGSRTC timetable comes down once (~1 MB)
            ValueListenableBuilder<double?>(
              valueListenable: BusData.progress,
              builder: (_, p, _) => ValueListenableBuilder<String?>(
                valueListenable: BusData.error,
                builder: (_, e, _) => p != null
                    ? NoteCard('Getting the TGSRTC timetable… ${(p * 100).round()}%. It stays on your phone after this.', icon: Icons.download_rounded, progress: p)
                    : e != null && !BusData.ready
                        ? NoteCard(e, icon: Icons.cloud_off_rounded, fg: C.salmon, action: ('Retry', () => BusData.ensure(force: true).then((_) => _run())))
                        : const SizedBox(),
              ),
            ),
          ]),
        ),
        if (_mode == 'number') ..._number(context) else ..._stops(context),
        const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 0), child: OffNote(busCard)),
      ]),
    );
  }

  // ----------------------------- route number (live search)
  List<Widget> _number(BuildContext context) => [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: PillSearch(icon: Icons.route_rounded, hint: 'e.g. 1355, Karimnagar, JBS', controller: _rq, onChanged: (_) => setState(() {})),
        ),
        FutureBuilder<(List<Bus>, int)>(
          future: _all,
          builder: (c, s) {
            if (!s.hasData) {
              return s.hasError ? Empty("Couldn't load buses", sub: '${s.error}', onRetry: () => setState(() => _all = Reclaim.I.buses(fresh: true))) : const Loading();
            }
            final all = s.data!.$1;
            final q = _rq.text.trim().toUpperCase().replaceAll(' ', '');
            if (q.isEmpty) {
              final cnt = <String, int>{};
              for (final b in all) {
                if (b.org.isNotEmpty && b.dst.isNotEmpty) {
                  final k = '${titleCase(b.org)} → ${titleCase(b.dst)}';
                  cnt[k] = (cnt[k] ?? 0) + 1;
                }
              }
              final top = cnt.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(padding: const EdgeInsets.fromLTRB(18, 4, 18, 12), child: Text('Busiest right now', style: ts(24, w: FontWeight.w700))),
                Sheet(children: [
                  for (final e in top.take(10))
                    BRow(
                      leading: Cookie(ini(e.key.split(' → ').last)),
                      title: e.key,
                      trailing: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text('${e.value}', style: ts(19, w: FontWeight.w600)), Text('buses', style: ts(14, c: C.ink2))]),
                      onTap: () => setState(() => _rq.text = e.key.split(' → ').last),
                    ),
                ]),
              ]);
            }
            final out = all
                .where((b) =>
                    (b.rno.isNotEmpty && b.rno.toUpperCase().startsWith(q)) ||
                    b.org.toUpperCase().replaceAll(' ', '').contains(q) ||
                    b.dst.toUpperCase().replaceAll(' ', '').contains(q) ||
                    b.plate.toUpperCase().contains(q))
                .toList();
            if (out.isEmpty) return const Empty('No live buses match', sub: 'Try a town or a service number.');
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(padding: const EdgeInsets.fromLTRB(18, 4, 18, 12), child: Text(out.length > 60 ? 'First 60 of ${out.length} live buses' : '${out.length} live buses', style: ts(24, w: FontWeight.w700))),
              Sheet(children: [
                for (final b in out.take(60))
                  busRow(c, b, b.rno.isEmpty ? null : Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text(b.rno, style: ts(16, w: FontWeight.w600)), Text('service', style: ts(14, c: C.ink2))])),
              ]),
            ]);
          },
        ),
      ];

  // ----------------------------- between stops
  Widget _field(String k, IconData icon, Stop? v) {
    final editing = _pick == k;
    return Container(
      height: 64,
      padding: const EdgeInsets.fromLTRB(22, 0, 6, 0),
      decoration: BoxDecoration(color: C.c2, borderRadius: BorderRadius.circular(999)),
      child: Row(children: [
        Icon(icon, color: C.ink2, size: 24),
        const SizedBox(width: 16),
        Expanded(
          child: editing
              ? TextField(
                  controller: _q,
                  autofocus: true,
                  onChanged: (_) => setState(() {}),
                  style: ts(17),
                  decoration: InputDecoration(border: InputBorder.none, isCollapsed: true, hintText: k == 'from' ? 'From stop or town' : 'To stop or town', hintStyle: ts(17, c: C.ink2)),
                )
              : GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() {
                    _pick = k;
                    _q.clear();
                  }),
                  child: Text(v == null ? (k == 'from' ? 'From' : 'To') : titleCase(v['label']), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(17, c: v == null ? C.ink2 : C.ink)),
                ),
        ),
        if (editing || v != null)
          IconButton(
            onPressed: () => setState(() {
              if (editing) {
                _pick = null;
              } else {
                if (k == 'from') {
                  _f = null;
                  Prefs.bf = null;
                } else {
                  _t = null;
                  Prefs.bt = null;
                }
                _fut = null;
              }
            }),
            icon: Icon(Icons.close_rounded, color: C.ink2),
          ),
      ]),
    );
  }

  List<Widget> _stops(BuildContext context) {
    final head = Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
      child: Row(children: [
        Expanded(child: Column(children: [_field('from', Icons.trip_origin_rounded, _f), const SizedBox(height: 6), _field('to', Icons.location_on_rounded, _t)])),
        const SizedBox(width: 12),
        SizedBox(
          width: 56,
          height: 56,
          child: IconButton.filled(
            style: IconButton.styleFrom(backgroundColor: C.ton, foregroundColor: C.ink),
            onPressed: () => _set(_t, _f),
            icon: const Icon(Icons.swap_vert_rounded),
          ),
        ),
      ]),
    );
    if (_pick != null) return [head, _picker()];
    if (_f == null || _t == null) return [head, ..._savedAndPopular()];
    return [
      head,
      FutureBuilder<_Res>(
        future: _fut,
        builder: (c, s) {
          if (s.connectionState == ConnectionState.waiting) return const Loading();
          if (s.hasError) return Empty("Couldn't load the timetable", sub: '${s.error}', onRetry: _run);
          return _results(c, s.data!);
        },
      ),
    ];
  }

  Widget _picker() => FutureBuilder<List<List>>(
        future: TT.places(),
        builder: (c, s) {
          final q = _q.text.trim();
          final k = bkey(q);
          if (k.length < 2) return Padding(padding: const EdgeInsets.fromLTRB(20, 4, 20, 0), child: Text('Type a stop, area or town — e.g. Hanamkonda, JBS, Koti.', style: ts(14, c: C.dim)));
          if (!s.hasData) return const Loading();
          final all = s.data!.where((p) => '${p[1]}'.contains(k)).toList();
          if (all.isEmpty) return Empty('No stop matches “$q”');
          void set(Stop v) {
            FocusScope.of(c).unfocus();
            if (_pick == 'from') {
              _set(v, _t);
            } else {
              _set(_f, v);
            }
          }

          return Sheet(children: [
            if (all.length > 1)
              BRow(leading: Cookie(ini(q), color: C.pri), title: 'All stops matching “$q”', sub: Text('${all.length} stops'), onTap: () => set({'label': q, 'key': k})),
            for (final p in all.take(14))
              BRow(
                leading: Cookie(ini(p[0])),
                title: titleCase(p[0]),
                sub: Text('${p[3]} trips a day${(p[2] as int) > 1 ? ' · ${p[2]} stops' : ''}'),
                onTap: () => set({'label': '${p[0]}', 'key': '${p[1]}'}),
              ),
          ]);
        },
      );

  List<Widget> _savedAndPopular() {
    final saved = Prefs.savedB;
    return [
      Padding(padding: const EdgeInsets.fromLTRB(18, 4, 18, 12), child: Text('Saved routes', style: ts(24, w: FontWeight.w700))),
      if (saved.isEmpty)
        Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 22), child: Text('Pick a From and To, then tap the bookmark to save the route here.', style: ts(15, c: C.ink2)))
      else
        Padding(
          padding: const EdgeInsets.only(bottom: 22),
          child: Sheet(children: [
            for (var i = 0; i < saved.length; i++)
              BRow(
                leading: Cookie(ini((saved[i]['t'] as Map)['label'])),
                title: '${titleCase((saved[i]['f'] as Map)['label'])} → ${titleCase((saved[i]['t'] as Map)['label'])}',
                sub: const Text('Tap for live buses'),
                trailing: IconButton(
                  onPressed: () => setState(() => Prefs.savedB = Prefs.savedB..removeAt(i)),
                  icon: Icon(Icons.close_rounded, color: C.ink2),
                ),
                onTap: () => _set(Map<String, dynamic>.from(saved[i]['f'] as Map), Map<String, dynamic>.from(saved[i]['t'] as Map)),
              ),
          ]),
        ),
      Padding(padding: const EdgeInsets.fromLTRB(18, 4, 18, 12), child: Text('Popular trips', style: ts(24, w: FontWeight.w700))),
      Sheet(children: [
        for (final (a, ak, b, bk) in _popular)
          BRow(
            leading: Cookie(ini(b)),
            title: '$a → $b',
            trailing: Icon(Icons.chevron_right_rounded, color: C.ink),
            onTap: () => _set({'label': a, 'key': ak}, {'label': b, 'key': bk}),
          ),
      ]),
    ];
  }

  void _bookmark(bool isSaved) {
    final f = _f!, t = _t!;
    final l = Prefs.savedB;
    if (isSaved) {
      l.removeWhere((x) => (x['f'] as Map)['key'] == f['key'] && (x['t'] as Map)['key'] == t['key']);
      toast(context, 'Removed from saved routes.');
    } else {
      l.insert(0, {'f': f, 't': t});
      toast(context, 'Saved. It shows under the trip planner.');
    }
    Prefs.savedB = l;
    setState(() {});
  }

  Widget _results(BuildContext c, _Res r) {
    final f = _f!, t = _t!;
    final fk = '${f['key']}', tk = '${t['key']}';
    final saved = Prefs.savedB;
    final isSaved = saved.any((x) => (x['f'] as Map)['key'] == fk && (x['t'] as Map)['key'] == tk);
    final others = [for (var i = 0; i < saved.length; i++) if (!((saved[i]['f'] as Map)['key'] == fk && (saved[i]['t'] as Map)['key'] == tk)) i];
    final rt = r.buses != null ? _routeTypes(r.buses!.$1) : <String, String>{};
    final nowM = nowIstMin();
    final from = titleCase(f['label']), to = titleCase(t['label']);

    Widget header(String h, String sub, bool day) => Padding(
          padding: const EdgeInsets.fromLTRB(18, 4, 16, 12),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(h, style: ts(26, w: FontWeight.w700)),
                if (sub.isNotEmpty) Text(sub, style: ts(14, c: C.dim)),
              ]),
            ),
            IB2(Icon(isSaved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, color: isSaved ? C.pri : C.ink), () => _bookmark(isSaved), tip: isSaved ? 'Saved' : 'Save route'),
            const SizedBox(width: 8),
            IB2(Icon(day ? Icons.sensors_rounded : Icons.schedule_rounded, color: C.ink), () => setState(() => _day = !day), tip: day ? 'Show live buses' : 'Full-day schedule'),
          ]),
        );

    Widget typeChips(List<String> cats) {
      final cnt = <String, int>{};
      for (final x in cats) {
        cnt[x] = (cnt[x] ?? 0) + 1;
      }
      final list = cnt.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
      if (list.length < 2 && _types.isEmpty) return const SizedBox();
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Wrap(children: [
          CheckChip('All', _types.isEmpty, () => setState(_types.clear), count: cats.length),
          for (final e in list)
            CheckChip(e.key, _types.contains(e.key), () => setState(() => _types.contains(e.key) ? _types.remove(e.key) : _types.add(e.key)), count: e.value),
        ]),
      );
    }

    String typeLbl() => _types.isEmpty ? '' : _types.length > 2 ? ' ${_types.length}-type' : ' ${_types.join(' + ')}';
    bool ok(String cat) => _types.isEmpty || _types.contains(cat);

    final savedRow = others.isEmpty
        ? const SizedBox()
        : Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: ChipRow([
              for (final i in others)
                Chip2('${titleCase((saved[i]['f'] as Map)['label'])} → ${titleCase((saved[i]['t'] as Map)['label'])}',
                    onTap: () => _set(Map<String, dynamic>.from(saved[i]['f'] as Map), Map<String, dynamic>.from(saved[i]['t'] as Map))),
            ]),
          );

    final live = (!_day && r.buses != null && r.etas != null) ? _live(fk, tk, r.pairs, r.buses!.$1, r.etas!) : null;
    if (_day || live == null) {
      final cats = r.pairs.map((p) => busCat(rt[p.short.toUpperCase()] ?? '')).toList();
      _types.removeWhere((x) => !cats.contains(x));
      final pairs = [for (var i = 0; i < r.pairs.length; i++) if (ok(cats[i])) r.pairs[i]];
      final first = pairs.indexWhere((p) => p.dep % 1440 >= nowM);
      final left = pairs.where((p) => p.dep % 1440 >= nowM).length;
      final note = !_day && r.liveErr != null ? 'Live buses unavailable (no connection) · ' : '';
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        savedRow,
        header('All day', '$note${pairs.length}${typeLbl()} trips · ${left > 0 ? '$left still to go' : 'none left today'}${r.savedCopy ? ' · offline copy' : ''}', true),
        typeChips(cats),
        if (pairs.isEmpty)
          Empty('No direct buses in the timetable', sub: 'No TGSRTC trip calls at $from and then $to. Try a nearby stop or “All stops matching”.')
        else
          Sheet(children: [
            for (var i = 0; i < pairs.length; i++)
              Opacity(
                opacity: pairs[i].dep % 1440 < nowM ? 0.5 : 1,
                child: BRow(
                  leading: Cookie(pairs[i].short.length > 4 ? pairs[i].short.substring(0, 4) : pairs[i].short),
                  title: titleCase(pairs[i].long),
                  sub: Text('Route ${pairs[i].short}  ·  ${busCat(rt[pairs[i].short.toUpperCase()] ?? '')}  ·  ${dur(pairs[i].arr - pairs[i].dep)}'),
                  sub2: pairs[i].dep % 1440 < nowM ? 'Departed' : i == first ? 'Next departure' : '+${dur(pairs[i].dep % 1440 - nowM)}',
                  trailing: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [TimeLine('DEP', m2t(pairs[i].dep), ''), TimeLine('ARR', m2t(pairs[i].arr), '')]),
                ),
              ),
          ]),
      ]);
    }
    final e = r.etas!;
    final lcats = live.map((x) => busCat(x.b.type)).toList();
    _types.removeWhere((x) => !lcats.contains(x));
    final shown = [for (var i = 0; i < live.length; i++) if (ok(lcats[i])) live[i]];
    final nextSched = r.pairs.where((p) => p.dep % 1440 >= nowM).take(3).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      savedRow,
      header('Live now', '${shown.length}${typeLbl()} bus${shown.length == 1 ? '' : 'es'} coming to $from', false),
      typeChips(lcats),
      if (shown.isEmpty) ...[
        Empty('No live bus is about to reach $from for $to', sub: nextSched.isEmpty ? null : 'Next in the timetable: ${nextSched.map((p) => '${m2t(p.dep)} (${p.short})').join(', ')}.'),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: BigBtn('See the full-day schedule', () => setState(() => _day = true), icon: Icons.schedule_rounded, bg: C.ton, fg: C.onTon)),
      ] else
        Sheet(children: [
          for (final x in shown)
            BRow(
              leading: Cookie(x.b.rno.isNotEmpty ? (x.b.rno.length > 4 ? x.b.rno.substring(0, 4) : x.b.rno) : ini(x.b.dst)),
              title: x.b.org.isNotEmpty || x.b.dst.isNotEmpty ? '${titleCase(x.b.org)} → ${titleCase(x.b.dst)}' : 'Not on a trip',
              sub: Text.rich(TextSpan(children: [
                TextSpan(text: x.b.type.isEmpty ? 'Bus' : titleCase(x.b.type), style: TextStyle(color: svcColor(x.b.type))),
                TextSpan(text: '  ·  ${x.b.spd > 2 ? '${x.b.spd} km/h' : 'Stopped'}'),
              ])),
              sub2: x.etaT != null ? 'Reaches $to ${istE(x.etaT!)}' : x.exact ? 'Goes to ${titleCase(x.b.dst)}' : 'Route ${x.b.rno} runs via $to',
              trailing: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(istE(x.etaF), style: ts(19, w: FontWeight.w600)),
                Text(((x.etaF - e.t) / 60).round() > 0 ? '+${dur(((x.etaF - e.t) / 60).round())}' : 'Now', style: ts(13.5, c: C.ink2)),
              ]),
              onTap: () => openBus(c, x.b),
            ),
        ]),
    ]);
  }
}
