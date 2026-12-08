import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../data/prefs.dart';
import '../data/tt.dart';
import '../services/tracker.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/shapes.dart';
import '../widgets/ui.dart';

/// "Which train are you on?" — number or name; [pre] are the trains on the current board.
Future<void> inTrainAsk(BuildContext context, {List<(String, String, String)> pre = const [], String at = ''}) async {
  await TT.trains();
  if (!context.mounted) return;
  final q = TextEditingController();
  final no = await showDialog<String>(
    context: context,
    builder: (c) => StatefulBuilder(builder: (c, set) {
      final list = q.text.trim().isEmpty
          ? pre
          : TT.searchTrains(q.text).map((n) {
              final r = TT.tarr!.firstWhere((x) => '${x[0]}' == n);
              return (n, '${r[1]}', daysTxt(r[4]));
            }).toList();
      return AlertDialog(
        backgroundColor: C.c1,
        title: Text('Which train are you on?', style: ts(22, w: FontWeight.w600)),
        contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        content: SizedBox(
          width: 420,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text('Enter the train number. Your position is tracked by GPS along its route, even without internet.',
                  style: ts(14.5, c: C.ink2, h: 1.4)),
            ),
            const SizedBox(height: 12),
            Container(
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(color: C.c2, borderRadius: BorderRadius.circular(999)),
              child: Row(children: [
                Icon(Icons.train_rounded, color: C.ink2),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: q,
                    autofocus: true,
                    onChanged: (_) => set(() {}),
                    style: ts(17),
                    decoration: InputDecoration(border: InputBorder.none, isCollapsed: true, hintText: 'Train number or name', hintStyle: ts(17, c: C.ink2)),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 8),
            if (q.text.trim().isEmpty && pre.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(8, 6, 8, 2), child: Text('At ${at.isEmpty ? 'this station' : at}', style: ts(13, c: C.ink2))),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 320),
              child: list.isEmpty && q.text.trim().isNotEmpty
                  ? Padding(padding: const EdgeInsets.all(18), child: Text('No train matches', textAlign: TextAlign.center, style: ts(16, w: FontWeight.w600)))
                  : ListView(shrinkWrap: true, children: [
                      for (final (n, nm, sub) in list.take(30))
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                          leading: Cookie(n.length > 3 ? n.substring(n.length - 3) : n, size: 44),
                          title: Text(nm, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(16, w: FontWeight.w600)),
                          subtitle: Text('$n${sub.isNotEmpty ? '  ·  $sub' : ''}', style: ts(13.5, c: C.ink2)),
                          onTap: () => Navigator.pop(c, n),
                        ),
                    ]),
            ),
          ]),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: Text('Cancel', style: ts(15, w: FontWeight.w600, c: C.pri)))],
      );
    }),
  );
  if (no != null && context.mounted) openInTrain(context, no);
}

/// Start (or reopen) tracking [no] and show the tracking screen.
void openInTrain(BuildContext context, String no) {
  if (Tracker.I.active && Tracker.I.no != no) toast(context, 'Stopped tracking ${Tracker.I.no}.');
  Tracker.I.start(no);
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => InTrainScreen(no: no)));
}

/// Where-is-my-Train style tracking screen. The tracking itself lives in [Tracker] and carries on when
/// you leave: Back asks whether to keep tracking in the background or stop.
class InTrainScreen extends StatefulWidget {
  final String no;
  const InTrainScreen({super.key, required this.no});
  /// true while this screen is showing (the shell hides its tracking bar then).
  static final showing = ValueNotifier<bool>(false);
  @override
  State<InTrainScreen> createState() => _InTrainScreenState();
}

class _InTrainScreenState extends State<InTrainScreen> {
  final _curKey = GlobalKey();
  bool _scrolled = false;
  Tracker get T => Tracker.I;

  @override
  void initState() {
    super.initState();
    InTrainScreen.showing.value = true;
  }

  @override
  void dispose() {
    InTrainScreen.showing.value = false;
    super.dispose();
  }

  String _e(int x) => istHm(DateTime.fromMillisecondsSinceEpoch(x * 1000, isUtc: true));

  Future<void> _back() async {
    if (!T.active || T.done || T.err != null) {
      if (T.done || T.err != null) await T.stop();
      if (mounted) Navigator.pop(context);
      return;
    }
    final keep = await dlg<bool>(context, 'Keep tracking ${T.no}?', [
      pText("You're leaving the tracking screen. Keep tracking in the background (a bar stays above the tabs and your stop alarm still rings), or stop now."),
    ], [('Stop tracking', false), ('Keep tracking', true)]);
    if (keep == null) return;
    if (!keep) await T.stop();
    if (mounted) {
      Navigator.pop(context);
      if (keep) toast(context, 'Tracking in the background.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) {
        if (!did) _back();
      },
      child: Scaffold(
        body: ListenableBuilder(
          listenable: T,
          builder: (c, _) {
            if (!_scrolled && T.km != null) {
              _scrolled = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                final k = _curKey.currentContext;
                if (k != null) Scrollable.ensureVisible(k, alignment: 0.4, duration: const Duration(milliseconds: 400));
              });
            }
            return ListView(padding: EdgeInsets.fromLTRB(16, mq.padding.top + 6, 16, mq.padding.bottom + 30), children: [
              Row(children: [
                IconButton(onPressed: _back, icon: Icon(Icons.arrow_back_rounded, color: C.ink), iconSize: 26),
                const SizedBox(width: 6),
                Expanded(child: Text('${widget.no} · ${T.name}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(21, w: FontWeight.w500))),
              ]),
              const SizedBox(height: 8),
              if (T.err != null) Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(T.err!, style: ts(16, c: C.salmon))),
              if (T.h.isNotEmpty) ...[
                _card(),
                const SizedBox(height: 14),
                // right under the status card, not at the end of the timeline
                BigBtn('Stop tracking', () async {
                  await T.stop();
                  if (c.mounted) Navigator.pop(c);
                }, bg: C.ton, fg: C.onTon),
                Padding(padding: const EdgeInsets.only(top: 8), child: Text('Leaving this screen keeps tracking in the background', textAlign: TextAlign.center, style: ts(13, c: C.dim))),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 18, 4, 10),
                  child: Text('Tap a station to set it as your stop${Prefs.t['wake'] == true ? '' : ' · turn on the wake-up alarm in Train settings'}', style: ts(13.5, c: C.dim)),
                ),
                ..._timeline(),
              ],
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 14, 4, 0),
                child: Text("Position comes from your phone's GPS, matched to the train's route (straight lines between stations). No internet needed.", style: ts(13, c: C.dim)),
              ),
            ]);
          },
        ),
      ),
    );
  }

  Widget _card() {
    final h = T.h, last = h.length - 1, total = h.last.km == 0 ? 1.0 : h.last.km;
    final km = T.shownKm, gps = T.gpsTrusted;
    final seg = T.segOf(km);
    final at = gps ? h.indexWhere((x) => (x.km - km).abs() < 0.35) : -1;
    final nx = (at >= 0 ? at + 1 : seg + 1).clamp(0, last);
    final prev = at >= 0 ? at : seg;
    final d = T.delay;
    final now = Tracker.now;
    final (head, hc) = T.ntesStatus.isNotEmpty
        ? (T.ntesStatus, C.salmon)
        : T.done
            ? ('Reached', C.salmon)
            : T.km == null && T.lastFix == 0 && !T.stale
                ? ('Finding you…', C.ink)
                : !gps && d == null
                    ? ('Estimated', C.ink2)
                    : (d ?? 0) > 1
                        ? (lateTxt(d!), C.amber)
                        : ('On time', C.green);
    final pos = T.done
        ? 'At ${h.last.n}'
        : at >= 0
            ? 'At ${h[at].n}${T.v < 2 ? ' · halted' : ''}'
            : '${gps ? 'Left' : 'Probably past'} ${h[prev].n}${gps ? ' · ${fmtDist(km - h[prev].km)} ago' : ''}';
    final toNx = h[nx].km - km;
    final my = T.mine != null ? h[T.mine!] : null;
    // honest freshness, Bogie-style
    final notes = <String>[
      if (!gps && T.offRoute) "Off this train's route (${fmtDist(T.off)} away): check the train number. Showing the timetable estimate.",
      if (!gps && !T.offRoute && T.gpsOff) 'GPS off${T.lastFix > 0 ? ' · no fix since ${_e(T.lastFix)}' : ''}. Estimated from the timetable${T.ntesDelay != null ? ' and live NTES delay' : ''}.',
      if (!gps && !T.offRoute && !T.gpsOff && T.lastFix > 0) 'No GPS fix since ${_e(T.lastFix)}. Estimated from the timetable${T.ntesDelay != null ? ' and live NTES delay' : ''}.',
      if (gps) 'Updated ${now - T.lastFix < 60 ? 'just now' : '${((now - T.lastFix) / 60).round()} min ago'} · GPS${T.acc > 100 ? ' · low accuracy' : ''}${T.ntesDelay != null && d != null && (T.ntesDelay! - d).abs() > 20 ? ' · NTES says ${lateTxt(T.ntesDelay!)}' : ''}',
      if (T.runFromNtes) 'Run picked from live NTES',
    ];
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
      decoration: BoxDecoration(color: C.c1, borderRadius: BorderRadius.circular(30)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(head, style: ts(36, w: FontWeight.w700, c: hc, ls: -0.8)))),
          const SizedBox(width: 8),
          Padding(padding: const EdgeInsets.only(top: 8), child: StatusChip(gps ? 'GPS' : 'Estimated', fg: C.ink, bg: C.ton)),
        ]),
        const SizedBox(height: 8),
        Text(pos, style: ts(17)),
        if (!T.done) Padding(padding: const EdgeInsets.only(top: 4), child: Text('Next: ${h[nx].n} · ${fmtDist(toNx < 0 ? 0 : toNx)} · ETA ${_e(T.etaAt(nx))}', style: ts(16, c: C.ink2))),
        const SizedBox(height: 14),
        Row(children: [
          _stat(gps ? '${T.v.round()}' : '—', 'km/h'),
          _stat('${km.round()}', 'of ${total.round()} km'),
          _stat(gps ? '± ${T.acc.round()} m' : '—', 'accuracy', small: true),
        ]),
        if (my != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(children: [
              Icon(Icons.notifications_active_rounded, size: 18, color: C.pri),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                    'Your stop: ${my.n}${my.km > km ? ' · ${fmtDist(my.km - km)} · ${_e(T.etaAt(T.mine!))}' : ' · passed'}${Prefs.t['wake'] == true ? ' · alarm ${Prefs.t['wakeDist']} km before' : ''}',
                    style: ts(15, c: C.pri)),
              ),
            ]),
          ),
        const SizedBox(height: 14),
        Wave(p: km / total, color: hc),
        const SizedBox(height: 6),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('${h.first.c} ${m2t(h.first.d)}', style: ts(15, c: C.ink2)),
          Text('${h.last.c} ${m2t(h.last.a)}', style: ts(15, c: C.ink2)),
        ]),
        const SizedBox(height: 10),
        for (final n in notes) Padding(padding: const EdgeInsets.only(top: 2), child: Text(n, style: ts(13.5, c: n.startsWith('Updated') || n.startsWith('Run') ? C.dim : C.amber))),
      ]),
    );
  }

  Widget _stat(String b, String s, {bool small = false}) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(b, style: ts(small ? 17 : 24, w: FontWeight.w700)),
          Text(s, style: ts(13, c: C.ink2)),
        ]),
      );

  List<Widget> _timeline() {
    final h = T.h, last = h.length - 1;
    final km = T.shownKm, gps = T.gpsTrusted;
    final seg = T.segOf(km);
    final at = gps ? h.indexWhere((x) => (x.km - km).abs() < 0.35) : -1;
    return [
      for (var i = 0; i < h.length; i++)
        (() {
          final x = h[i];
          final passed = x.km < km - 0.35 || (T.done && i < last);
          final cur = i == at || (at < 0 && i == seg);
          final sch = m2t(i > 0 ? x.a : x.d);
          final exp = T.etaAt(i);
          final eT = _e(exp);
          final dl = ((exp - T.schedE(x.km)) / 60).round();
          return GestureDetector(
            key: cur ? _curKey : null,
            behavior: HitTestBehavior.opaque,
            onTap: () {
              T.setMine(T.mine == i ? null : i);
              if (T.mine != null) toast(context, Prefs.t['wake'] == true ? 'Alarm set for this stop.' : 'Stop set. Turn on the wake-up alarm in Train settings.');
            },
            child: Container(
              decoration: T.mine == i ? BoxDecoration(color: C.c1, borderRadius: BorderRadius.circular(18)) : null,
              child: TLRow(
                times: [(i > 0 ? 'ARR' : 'DEP', sch, eT, dl > 1)],
                name: x.n,
                meta: [
                  Text(x.c, style: ts(14, c: C.ink2)),
                  Text('${x.km.round()} km', style: ts(14, c: C.ink2)),
                  if (i > 0 && i < last && x.d - x.a > 0) Text('${x.d - x.a} min halt', style: ts(14, c: C.ink2)),
                  if (T.mine == i) Text('Your stop', style: ts(14, c: C.pri, w: FontWeight.w600)),
                ],
                state: cur ? 2 : passed ? 1 : 0,
                first: i == 0,
                last: i == last,
              ),
            ),
          );
        })(),
    ];
  }
}
