import 'package:material_ui/material_ui.dart';
import '../data/store.dart';
import '../data/tt.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/shapes.dart';
import '../widgets/ui.dart';
import 'rows.dart';

/// One train between From and To.
class _Hit {
  final String no, name, days, dst, src;
  final int dep, arr; // minutes from the train's start-day midnight
  _Hit(this.no, this.name, this.days, this.dep, this.arr, this.dst, this.src);
}

/// Other screens can open a From → To here.
final planOpen = ValueNotifier<(String, String)?>(null);

class PlanPage extends StatefulWidget {
  const PlanPage({super.key});
  @override
  State<PlanPage> createState() => _PlanPageState();
}

class _PlanPageState extends State<PlanPage> {
  String _from = Store.bwFrom, _to = Store.bwTo;
  String? _picking;
  final _q = TextEditingController();
  DateTime? _date = istToday();
  Future<List<_Hit>>? _f;

  @override
  void initState() {
    super.initState();
    _run();
    planOpen.addListener(_ext);
  }

  @override
  void dispose() {
    planOpen.removeListener(_ext);
    super.dispose();
  }

  void _ext() {
    final v = planOpen.value;
    if (v == null) return;
    _from = v.$1;
    _to = v.$2;
    Store.bwFrom = _from;
    Store.bwTo = _to;
    _date = null;
    planOpen.value = null;
    _run();
  }

  void _run() {
    if (_from.isEmpty || _to.isEmpty) {
      setState(() => _f = null);
      return;
    }
    setState(() => _f = _load(_from, _to));
  }

  /// Every train calling at From and then To, straight from the timetable on the phone (no internet needed).
  static Future<List<_Hit>> _load(String f, String t) async =>
      [for (final r in TT.between(f, t)) _Hit('${r[0]}', '${r[1]}', '${r[2]}', r[3] as int, r[4] as int, '${r[5]}', '${r[6]}')];

  Widget _field(String k, IconData icon, String val) {
    final editing = _picking == k;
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
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(border: InputBorder.none, isCollapsed: true, hintText: k == 'from' ? 'From station' : 'To station', hintStyle: ts(17, c: C.ink2)),
                )
              : GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() {
                    _picking = k;
                    _q.clear();
                  }),
                  child: Text(val.isEmpty ? (k == 'from' ? 'From' : 'To') : '${titleCase(Store.sname(val))} · $val',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(17, c: val.isEmpty ? C.ink2 : C.ink)),
                ),
        ),
        if (editing || val.isNotEmpty)
          IconButton(
            onPressed: () => setState(() {
              if (editing) {
                _picking = null;
              } else {
                if (k == 'from') {
                  _from = '';
                } else {
                  _to = '';
                }
                _f = null;
              }
            }),
            icon: Icon(Icons.close_rounded, color: C.ink2),
          ),
      ]),
    );
  }

  /// Today · Tomorrow · <day after, as its date> · Pick date ("Any day" lives in the calendar).
  Widget _dateChips() {
    final t = istToday();
    final q = [for (var o = 0; o < 3; o++) t.add(Duration(days: o))];
    final sel = _date;
    final isQ = sel != null && q.contains(sel);
    final labels = ['Today', 'Tomorrow', dayLabel(q[2])];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(children: [
        for (var o = 0; o < 3; o++)
          CheckChip(labels[o], sel == q[o], () {
            setState(() => _date = q[o]);
          }),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: ActionChip(
            avatar: Icon(Icons.calendar_month_rounded, size: 18, color: !isQ ? C.onTon : C.ink),
            label: Text(sel == null ? 'Any day' : !isQ ? dayLabel(sel) : 'Pick date', style: ts(14.5, w: FontWeight.w500, c: !isQ ? C.onTon : C.ink)),
            backgroundColor: !isQ ? C.ton : Colors.transparent,
            side: BorderSide(color: !isQ ? C.ton : C.outline),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            onPressed: () async {
              final (ok, d) = await pickDate(context, _date);
              if (ok) setState(() => _date = d);
            },
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(padding: EdgeInsets.only(top: topPad(context), bottom: botPad(context)), children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Hello('Plan a trip', 'Every train between two stations', note: 'From the full Indian Railways timetable on your phone', size: 40),
          Row(children: [
            Expanded(child: Column(children: [_field('from', Icons.trip_origin_rounded, _from), const SizedBox(height: 6), _field('to', Icons.location_on_rounded, _to)])),
            const SizedBox(width: 12),
            SizedBox(
              width: 56,
              height: 56,
              child: IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: C.ton, foregroundColor: C.ink),
                onPressed: () {
                  final f = _from;
                  _from = _to;
                  _to = f;
                  Store.bwFrom = _from;
                  Store.bwTo = _to;
                  _run();
                },
                icon: const Icon(Icons.swap_vert_rounded),
              ),
            ),
          ]),
          if (_picking == null && _from.isNotEmpty && _to.isNotEmpty) ...[const SizedBox(height: 12), _dateChips()],
          const SizedBox(height: 18),
        ]),
      ),
      if (_picking != null)
        Sheet(children: [
          for (final k in Store.searchStations(_q.text))
            BRow(
              leading: Cookie(k.length > 4 ? k.substring(0, 4) : k),
              title: titleCase(Store.sname(k)),
              sub: Text(k),
              onTap: () {
                if (_picking == 'from') {
                  _from = k;
                  Store.bwFrom = k;
                } else {
                  _to = k;
                  Store.bwTo = k;
                }
                _picking = null;
                FocusScope.of(context).unfocus();
                _run();
              },
            ),
        ])
      else if (_f == null)
        const Empty('Pick two stations')
      else
        FutureBuilder<List<_Hit>>(
          future: _f,
          builder: (c, s) {
            if (s.connectionState == ConnectionState.waiting) return const Loading();
            if (s.hasError) return Empty("Couldn't read the timetable", sub: '${s.error}', onRetry: _run);
            final all = s.data!;
            final date = _date;
            final off = date == null ? -1 : date.difference(istToday()).inDays;
            final rows = all.where((h) {
              if (date == null || h.days.isEmpty) return true;
              // the train must have started on (date − days it has already run when it reaches From)
              final startDow = ((date.weekday % 7) - (h.dep ~/ 1440) % 7 + 7) % 7;
              return h.days.split('-').contains(dows[startDow]);
            }).toList()
              ..sort((x, y) => (x.dep % 1440).compareTo(y.dep % 1440));
            final nowM = nowIstMin();
            final left = off == 0 ? rows.where((h) => h.dep % 1440 >= nowM).length : rows.length;
            final firstUp = off == 0 ? rows.indexWhere((h) => h.dep % 1440 >= nowM) : -1;
            final sub = off == 0 ? (left > 0 ? '$left still to go' : 'none left today') : '';
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 16, 12),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${rows.length} trains${date != null ? ' · ${off == 0 ? 'Today' : off == 1 ? 'Tomorrow' : dayLabel(date)}' : ''}', style: ts(24, w: FontWeight.w700)),
                      if (sub.isNotEmpty) Text(sub, style: ts(14, c: C.dim)),
                    ]),
                  ),
                ]),
              ),
              if (rows.isEmpty)
                Empty('No direct trains${date != null ? (off == 0 ? ' today' : off == 1 ? ' tomorrow' : ' on ${dayLabel(date)}') : ''}',
                    sub: 'No train stops at $_from and then $_to${date != null ? ' that day. Try another date or “Any day”.' : '.'}')
              else
                Sheet(children: [
                  for (var i = 0; i < rows.length; i++) _row(c, rows[i], off, nowM, i == firstUp),
                ]),
            ]);
          },
        ),
    ]);
  }

  Widget _row(BuildContext c, _Hit h, int off, int nowM, bool next) {
    final plus = h.arr ~/ 1440 - h.dep ~/ 1440;
    final gone = off == 0 && h.dep % 1440 < nowM;
    final dayN = h.dep ~/ 1440;
    final notDaily = h.days.split('-').length < 7;
    final status = off == 0 ? (gone ? 'Departed' : '+${dur(h.dep % 1440 - nowM)}') : '';
    return Opacity(
      opacity: gone ? 0.5 : 1,
      child: BRow(
        leading: Cookie(ini(titleCase(Store.sname(h.dst)))),
        title: h.name,
        sub: Text('${h.no}  ·  ${daysTxt(shiftDays(h.days, dayN))}${dayN > 0 && notDaily ? ' from $_from' : ''}'),
        sub2: '${dur(h.arr - h.dep)}${dayN > 0 && notDaily ? ' · left ${titleCase(Store.sname(h.src))} ${daysTxt(h.days)}' : ''}${next ? ' · next' : ''}',
        trailing: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          TimeLine('DEP', m2t(h.dep), ''),
          Row(mainAxisSize: MainAxisSize.min, children: [TimeLine('ARR', m2t(h.arr), ''), if (plus > 0) Text(' +$plus', style: ts(11, c: C.ink2))]),
          if (status.isNotEmpty) Text(status, style: ts(13.5, c: C.ink2)),
        ]),
        onTap: () => openTrain(c, h.no, name: h.name, runDate: _date, from: _from, to: _to),
      ),
    );
  }
}
