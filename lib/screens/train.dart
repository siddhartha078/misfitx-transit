import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../data/ntes.dart';
import '../data/store.dart';
import '../data/tt.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/shapes.dart';
import '../widgets/ui.dart';
import 'intrain.dart';
import 'rows.dart';
import 'runcheck.dart';
import 'saved.dart';

class TrainScreen extends StatefulWidget {
  final String no;
  final String? name, date, type, from, to, flag;
  final DateTime? runDate;
  const TrainScreen({super.key, required this.no, this.name, this.date, this.type, this.runDate, this.from, this.to, this.flag});
  @override
  State<TrainScreen> createState() => _TrainScreenState();
}

class _TrainScreenState extends State<TrainScreen> {
  List<J> _inst = [];
  String? _date;
  bool _tt = false;
  J? _live, _sched;
  Object? _err;
  bool _loading = true;
  Timer? _tick;
  final _curKey = GlobalKey();
  String _type = '';
  RunCheck? _rc; // for a train opened for a date: future / no run / finished hide the live status (it's another run)
  bool _offlineTT = false;

  String get no => widget.no;
  bool get _liveHidden => _rc != null && _rc!.k != RunKind.run;

  @override
  void initState() {
    super.initState();
    _type = widget.type ?? '';
    Store.addRecent(no);
    _init();
    _tick = Timer.periodic(const Duration(seconds: 60), (_) {
      if (!_tt && _date != null && mounted) _loadLive(fresh: true, quiet: true);
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _init() async {
    _loadSched();
    final rd = widget.runDate;
    if (rd != null) {
      final t = await TT.trains();
      final seq = await TT.sched(no);
      _rc = runCheck('${t[no]?[4] ?? ''}', seq, rd, from: widget.from, to: widget.to);
      if (_liveHidden) {
        setState(() {
          _tt = true;
          _loading = false;
        });
        return;
      }
    }
    try {
      final ins = await Ntes.I.instances(no);
      _inst = jlist(ins['vInstanceList']);
      final given = widget.date ?? '';
      _date = given.isNotEmpty ? given : _rc?.k == RunKind.run ? _rc!.ntesDate : Ntes.pickInstance(_inst)?['startDate']?.toString();
      if (_date == null) {
        _tt = true;
        _loading = false;
        if (mounted) setState(() {});
        return;
      }
      await _loadLive();
    } catch (e) {
      _err = e;
      _tt = true;
      _loading = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> _loadSched() async {
    try {
      final s = await Ntes.I.schedule(no);
      if (!mounted) return;
      setState(() {
        _sched = s;
        _offlineTT = false;
        if (_type.isEmpty) _type = titleCase(s['TrainTypeDesc']);
      });
    } catch (_) {
      // offline: the same timetable from the phone, in NTES's shape
      final t = await TT.trains();
      final m = t[no];
      final seq = await TT.sched(no);
      if (!mounted || seq.isEmpty || _sched != null) return;
      final last = seq.length - 1;
      String hm(int x) => '${pad2((x ~/ 60) % 24)}:${pad2(x % 60)}';
      setState(() {
        _offlineTT = true;
        _sched = {
          'TrainName': m?[1] ?? no,
          'SourceName': Store.sname('${m?[2] ?? seq.first[0]}'),
          'DestinationName': Store.sname('${m?[3] ?? seq.last[0]}'),
          'DaysOfRun': m?[4] ?? '',
          'TravelTime': dur((seq[last][1] as int) - (seq[0][2] as int)).replaceAll(' min', 'm'),
          'stations': [
            for (var i = 0; i < seq.length; i++)
              {
                'StationName': Store.sname('${seq[i][0]}'),
                'StationCode': seq[i][0],
                'STA': i > 0 ? hm(seq[i][1] as int) : '',
                'STD': i < last ? hm(seq[i][2] as int) : '',
                'Distance': seq[i][3],
                'Day': '${((i > 0 ? seq[i][1] : seq[i][2]) as int) ~/ 1440 + 1}',
              },
          ],
        };
      });
    }
  }

  Future<void> _bookmark() async {
    final nm = _title.contains(' · ') ? _title.split(' · ').last : _title;
    var d = widget.runDate;
    if (d == null) {
      final (ok, p) = await pickDate(context, null, title: 'Save $no for', allowAny: false);
      if (!ok || p == null) return;
      d = p;
    }
    final added = toggleSaved(no, nm, d, from: widget.runDate != null ? widget.from : null, to: widget.runDate != null ? widget.to : null);
    if (!mounted) return;
    setState(() {});
    toast(context, added ? 'Saved for ${dayLabel(d)}. Find it in the Saved tab.' : 'Removed from Saved.');
  }

  Future<void> _loadLive({bool fresh = false, bool quiet = false}) async {
    if (!quiet) setState(() => _loading = true);
    try {
      final l = await Ntes.I.live(no, _date!, fresh: fresh);
      if (!mounted) return;
      setState(() {
        _live = l;
        _err = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _err = e;
        _loading = false;
      });
    }
  }

  String get _title {
    final n = _live != null ? titleCase(_live!['TNM']) : (widget.name ?? (_sched != null ? titleCase(_sched!['TrainName']) : ''));
    return n.isEmpty ? no : '$no · $n';
  }

  @override
  Widget build(BuildContext context) {
    final showFab = !_tt && _live != null;
    return Scaffold(
      body: Stack(children: [
        RefreshIndicator(
          color: C.pri,
          backgroundColor: C.c2,
          onRefresh: () async => _tt ? _loadSched() : _loadLive(fresh: true),
          child: ListView(padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 6, 16, MediaQuery.of(context).padding.bottom + 110), children: [
            Row(children: [
              IconButton(onPressed: () => Navigator.pop(context), icon: Icon(Icons.arrow_back_rounded, color: C.ink), iconSize: 26),
              const SizedBox(width: 6),
              Expanded(child: Text(_title, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(21, w: FontWeight.w500))),
              IconButton(
                onPressed: _bookmark,
                tooltip: widget.runDate != null ? 'Save for ${dayLabel(widget.runDate!)}' : 'Save for a date',
                icon: Icon(isSaved(no, widget.runDate) ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, color: isSaved(no, widget.runDate) ? C.pri : C.ink),
              ),
              PillBtn('In this train', Icons.gps_fixed_rounded, () => openInTrain(context, no)),
            ]),
            const SizedBox(height: 12),
            ChipRow(_chips()),
            const SizedBox(height: 16),
            if (widget.flag != null) _alert(widget.flag!, 'Check NTES or the station for details before you travel.', C.salmon),
            if (_liveHidden) _alert(_rc!.title, _rc!.msg, _rc!.k == RunKind.no ? C.salmon : C.amber),
            if (_tt && _offlineTT) NoteCard("You're offline: this is the timetable on your phone. Live running status needs internet.", icon: Icons.cloud_off_rounded),
            if (_tt) ..._timetable() else ..._liveView(),
          ]),
        ),
        if (showFab)
          Positioned(
            right: 16,
            bottom: MediaQuery.of(context).padding.bottom + 24,
            child: SizedBox(
              width: 64,
              height: 64,
              child: FloatingActionButton(
                heroTag: 'cur',
                backgroundColor: C.pri,
                foregroundColor: C.onPri,
                shape: const CircleBorder(),
                elevation: 3,
                onPressed: () {
                  final c = _curKey.currentContext;
                  if (c != null) Scrollable.ensureVisible(c, alignment: 0.35, duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic);
                },
                child: const Icon(Icons.arrow_downward_rounded, size: 28),
              ),
            ),
          ),
      ]),
    );
  }

  Widget _alert(String t, String m, Color col) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(color: C.c1, borderRadius: BorderRadius.circular(24)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.info_rounded, size: 22, color: col),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t, style: ts(17, w: FontWeight.w600, c: col)),
              const SizedBox(height: 2),
              Text(m, style: ts(14.5, c: C.ink2, h: 1.45)),
            ]),
          ),
        ]),
      );

  List<Widget> _chips() {
    final out = <Widget>[];
    if (_liveHidden) return [Chip2('Timetable', on: true, onTap: () {})];
    final shown = _inst.where((i) => '${i['trainStatus']}' != '0' || '${i['startDate']}' == _date).take(4);
    for (final i in shown) {
      final sd = '${i['startDate']}';
      final d = startDate(sd);
      final running = '${i['trainStatus']}' == '1';
      final ago = d == null ? 99 : daysAgo(d);
      final label = running ? 'Live' : ago == 0 ? 'Today' : ago == 1 ? 'Yesterday' : ago == -1 ? 'Tomorrow' : d != null ? dayLabel(d) : sd;
      out.add(Chip2(label, on: !_tt && sd == _date, onTap: () {
        setState(() {
          _tt = false;
          _date = sd;
          _live = null;
        });
        _loadLive();
      }));
    }
    out.add(Chip2('Timetable', on: _tt, onTap: () => setState(() => _tt = true)));
    return out;
  }

  List<Widget> _liveView() {
    if (_loading && _live == null) return const [Loading()];
    if (_live == null) {
      return [Empty("Couldn't get live status", sub: '${_err ?? 'No data'}', onRetry: () => _loadLive(fresh: true))];
    }
    final r = _live!;
    final stops = jlist(r['STNS']);
    final arrived = '${r['isArrDSTN']}' == 'true';
    // NTES doesn't flag every passed halt as departed, so anchor on its own "next halt" (NPSTN),
    // falling back to the stop after the last one flagged departed.
    final np = '${r['NPSTN'] ?? ''}';
    var cur = np.isEmpty ? -1 : stops.indexWhere((s) => '${s['SC']}' == np);
    if (cur < 0) {
      final lastDone = stops.lastIndexWhere((s) => '${s['ISD']}' == 'true' || '${s['SC']}' == '${r['LSTN']}');
      cur = lastDone + 1;
    }
    if (arrived || cur < 0 || cur >= stops.length) cur = stops.length - 1;
    final doneKm = cur > 0 ? (num.tryParse('${stops[cur - 1]['DIST']}') ?? 0) : 0;
    final total = num.tryParse('${r['TTLDIST']}') ?? (stops.isEmpty ? 1 : num.tryParse('${stops.last['DIST']}') ?? 1);
    final p = arrived ? 1.0 : (total > 0 ? doneKm / total : 0).toDouble();
    final d = delayMin(r['LDEL']) ?? 0;
    final yet = RegExp('yet to start', caseSensitive: false).hasMatch('${r['CPOS']}');
    final npstn = '${r['NPSTN'] ?? ''}';
    final nxs = stops.where((s) => s['SC'] == npstn).firstOrNull ?? (stops.isEmpty ? <String, dynamic>{} : stops[cur]);
    final sd = _date != null ? startDate(_date!) : null;
    final ago = sd == null ? null : daysAgo(sd);
    final dep = ago == null || yet ? '' : ago <= 0 ? 'Train departed today' : ago == 1 ? 'Train departed yesterday' : 'Train departed $ago days ago';
    final cpos = '${r['CPOS'] ?? ''} ${r['alertMsg'] ?? ''}';
    final (head, hc) = RegExp('cancel', caseSensitive: false).hasMatch(cpos) || widget.flag == 'Cancelled'
        ? ('Cancelled', C.salmon)
        : RegExp('divert', caseSensitive: false).hasMatch(cpos) || widget.flag == 'Diverted'
        ? ('Diverted', C.salmon)
        : RegExp('reschedul', caseSensitive: false).hasMatch(cpos)
        ? ('Rescheduled', C.amber)
        : arrived
        ? ('Arrived', C.salmon)
        : yet
            ? ('Yet to start', C.ink2)
            : d > 0
                ? (lateTxt(d), C.amber)
                : ('On time', C.green);
    final waveC = arrived ? C.salmon : d > 0 ? C.amber : C.green;
    String coach = '';
    for (var i = cur; i >= 0 && coach.isEmpty && i < stops.length; i--) {
      coach = '${stops[i]['departureCoachPosition'] ?? ''}';
    }
    if (coach.isEmpty) {
      coach = stops.map((s) => '${s['departureCoachPosition'] ?? ''}').firstWhere((c) => c.isNotEmpty, orElse: () => '');
    }
    final mine = Store.coach(no);
    final tracking = Store.tracking(no);
    final first = stops.isEmpty ? <String, dynamic>{} : stops.first, last = stops.isEmpty ? <String, dynamic>{} : stops.last;

    return [
      Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(color: C.c2, borderRadius: BorderRadius.circular(34)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(head, style: ts(38, w: FontWeight.w700, c: hc, ls: -0.7, h: 1.05)),
              ),
            ),
            const SizedBox(width: 10),
            if (_type.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: StatusChip(_type)),
          ]),
          const SizedBox(height: 14),
          Text(posText(r), style: ts(17)),
          if (arrived)
            Padding(padding: const EdgeInsets.only(top: 12), child: Text(d > 0 ? lateTxt(d) : 'On time', style: ts(16, c: C.salmon)))
          else if (!yet)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text('Next stop: ${titleCase(r['NPSTNN'] ?? nxs['SN'] ?? '')}${hhmm(nxs['ETA']).isNotEmpty ? ' · ETA ${hhmm(nxs['ETA'])}' : ''}', style: ts(17)),
            ),
          const SizedBox(height: 16),
          Text('Live status · updated ${r['LUPDT'] ?? ''}', style: ts(15, c: C.dim)),
          if (dep.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(dep, style: ts(15, c: C.dim))),
          const SizedBox(height: 16),
          Wave(p: p, color: waveC),
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('${r['SRC'] ?? ''} ${hhmm(first['STD'])}', style: ts(17, c: C.ink2)),
            Text('${r['DSTN'] ?? ''} ${hhmm(last['STA'])}', style: ts(17, c: C.ink2)),
          ]),
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            height: 58,
            child: FilledButton.icon(
              onPressed: () {
                final v = !tracking;
                Store.setTracking(no, v);
                Store.addRecent(no);
                setState(() {});
                toast(context, v ? 'Pinned to home. Live status refreshes every minute while open.' : 'Stopped tracking.');
              },
              style: FilledButton.styleFrom(
                backgroundColor: tracking ? C.pri : C.ton,
                foregroundColor: tracking ? C.onPri : C.ink,
                shape: const StadiumBorder(),
                textStyle: ts(17),
              ),
              icon: Icon(tracking ? Icons.notifications_active_rounded : Icons.notifications_rounded, size: 22),
              label: Text(tracking ? 'Tracking' : 'Track live'),
            ),
          ),
        ]),
      ),
      if (coach.isNotEmpty) ...[
        const SizedBox(height: 14),
        // The strip scrolls edge to edge inside the card and is clipped by it (it used to draw past the card).
        Container(
          padding: const EdgeInsets.fromLTRB(0, 22, 0, 20),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: C.c1, borderRadius: BorderRadius.circular(34)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.symmetric(horizontal: 22), child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              Expanded(child: Text('Coach position', style: ts(28, w: FontWeight.w600, ls: -0.3))),
              if (mine.isNotEmpty) Text('Your coach · $mine', style: ts(16, c: C.pri)),
            ])),
            const SizedBox(height: 16),
            SizedBox(
              height: 60,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 22),
                children: [
                  for (final c in coach.split('-').where((e) => e.isNotEmpty)) _coach(c, mine),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Text('The front of the train is on the left. Scroll for more coaches.${mine.isEmpty ? ' Tap your coach to mark it.' : ''}', style: ts(15, c: C.ink2)),
            ),
          ]),
        ),
      ],
      const SizedBox(height: 22),
      for (var i = 0; i < stops.length; i++) _stopRow(stops[i], i, cur, stops.length),
    ];
  }

  Widget _coach(String c, String mine) {
    final k = coachClass(c);
    final loco = const {'ENG', 'LPR', 'LOCO'}.contains(c);
    final isMine = c == mine;
    final bg = isMine ? C.pri : (loco ? C.c3 : C.c2);
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: k.isEmpty
              ? null
              : () {
                  Store.setCoach(no, isMine ? '' : c);
                  setState(() {});
                },
          child: Container(
            constraints: BoxConstraints(minWidth: loco ? 60 : 52),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            alignment: Alignment.center,
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(c, style: ts(15, c: isMine ? C.onPri : C.ink, h: 1.15)),
              if (k.isNotEmpty) Text(k, style: ts(12.5, c: isMine ? C.onPri2 : C.ink2, h: 1.15)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _stopRow(J s, int i, int cur, int n) {
    final first = i == 0, last = i == n - 1;
    final pf = '${s['PF'] ?? ''}';
    return KeyedSubtree(
      key: i == cur ? _curKey : null,
      child: TLRow(
        times: [
          if (!first) ('ARR', hhmm(s['STA']), hhmm(s['ETA']), (delayMin(s['DARR']) ?? 0) > 0),
          if (!last) ('DEP', hhmm(s['STD']), hhmm(s['ETD']), (delayMin(s['DDEP']) ?? 0) > 0),
        ],
        name: titleCase(s['SN']),
        meta: [
          Text('${s['SC'] ?? ''}', style: ts(15.5, c: C.ink2)),
          if (pf.isNotEmpty && pf != '0') Text('PF $pf', style: ts(15.5, c: C.pf)),
          Text('${s['DIST'] ?? ''} km', style: ts(15.5, c: C.ink2)),
        ],
        state: i < cur ? 1 : (i == cur ? 2 : 0),
        first: first,
        last: last,
      ),
    );
  }

  List<Widget> _timetable() {
    final s = _sched;
    if (s == null) return const [Loading()];
    final st = jlist(s['stations']);
    final lastKm = st.isEmpty ? '0' : '${st.last['Distance']}';
    return [
      Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(color: C.c2, borderRadius: BorderRadius.circular(34)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text('Timetable', style: ts(30, w: FontWeight.w700, ls: -0.5))),
            StatusChip(daysTxt(s['DaysOfRun'])),
          ]),
          const SizedBox(height: 14),
          Text('${titleCase(s['SourceName'])} → ${titleCase(s['DestinationName'])}', style: ts(17)),
          const SizedBox(height: 10),
          Text('${st.length} halts · $lastKm km · ${s['TravelTime'] ?? ''} h', style: ts(15, c: C.dim)),
          if ('${s['ClassOfTravel'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('${s['ClassOfTravel']}', style: ts(15, c: C.dim))),
        ]),
      ),
      const SizedBox(height: 22),
      for (var i = 0; i < st.length; i++)
        TLRow(
          times: [
            if (i > 0) ('ARR', hhmm(st[i]['STA']), '', false),
            if (i < st.length - 1) ('DEP', hhmm(st[i]['STD']), '', false),
          ],
          name: titleCase(st[i]['StationName']),
          meta: [
            Text('${st[i]['StationCode'] ?? ''}', style: ts(15.5, c: C.ink2)),
            Text('${st[i]['Distance'] ?? ''} km', style: ts(15.5, c: C.ink2)),
            if ('${st[i]['Day']}' != '1') Text('Day ${st[i]['Day']}', style: ts(15.5, c: C.pf)),
          ],
          state: 0,
          first: i == 0,
          last: i == st.length - 1,
        ),
    ];
  }
}
