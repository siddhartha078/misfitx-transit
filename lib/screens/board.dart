import 'package:material_ui/material_ui.dart';
import '../data/ntes.dart';
import '../data/store.dart';
import '../data/tt.dart';
import '../nav.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/shapes.dart';
import '../widgets/ui.dart';
import 'rows.dart';
import 'intrain.dart';

class BoardPage extends StatefulWidget {
  const BoardPage({super.key});
  @override
  State<BoardPage> createState() => _BoardPageState();
}

class _BoardPageState extends State<BoardPage> {
  final _q = TextEditingController();
  int _hours = 8;
  Future<J>? _f;

  String get code => AppNav.station.value;

  @override
  void initState() {
    super.initState();
    AppNav.station.addListener(_reload);
    _reload();
  }

  @override
  void dispose() {
    AppNav.station.removeListener(_reload);
    super.dispose();
  }

  void _reload({bool fresh = false}) {
    if (!mounted) return;
    setState(() => _f = Ntes.I.board(code, _hours, fresh: fresh));
  }

  @override
  Widget build(BuildContext context) {
    final picking = _q.text.trim().isNotEmpty;
    final chips = <String>{...Store.stationHistory, 'KZJ', 'WL', 'SC', 'HYB', 'KCG'}.toList();
    return RefreshIndicator(
      color: C.pri,
      backgroundColor: C.c2,
      onRefresh: () async => _reload(fresh: true),
      child: FutureBuilder<J>(
        future: _f,
        builder: (c, s) {
          final name = s.data != null ? titleCase(s.data!['StationName']) : Store.sname(code);
          final rows = s.data != null ? jlist(s.data!['TrainsAtStation']) : <J>[];
          return ListView(padding: EdgeInsets.only(top: topPad(context), bottom: botPad(context)), children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Hello(titleCase(name), s.hasData ? '${rows.length} trains · next $_hours hours' : 'Live station board', size: 40)),
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: PillBtn('In train', Icons.gps_fixed_rounded, () => inTrainAsk(c,
                        pre: [for (final t in rows.take(12)) ('${t['TrainNumber']}', titleCase(t['TrainName']), hhmm(t['STD']).isNotEmpty ? hhmm(t['STD']) : hhmm(t['STA']))],
                        at: titleCase(name))),
                  ),
                ]),
                PillSearch(icon: Icons.departure_board_rounded, hint: 'Change station — code or name', controller: _q, onChanged: (_) => setState(() {}), caps: true),
                if (!picking) ...[
                  ChipRow([for (final k in chips) Chip2(k, on: k == code, onTap: () => AppNav.setStation(k))]),
                  const SizedBox(height: 10),
                  ChipRow([
                    for (final h in const [2, 4, 8])
                      Chip2('Next ${h}h', on: _hours == h, onTap: () {
                        _hours = h;
                        _reload();
                      }),
                  ]),
                  const SizedBox(height: 16),
                ],
              ]),
            ),
            if (picking)
              Sheet(children: [
                for (final k in Store.searchStations(_q.text))
                  BRow(
                    leading: Cookie(k.length > 4 ? k.substring(0, 4) : k),
                    title: titleCase(Store.sname(k)),
                    sub: Text(k),
                    onTap: () {
                      _q.clear();
                      FocusScope.of(context).unfocus();
                      AppNav.setStation(k);
                    },
                  ),
              ])
            else
              Sheet(children: [
                if (s.connectionState == ConnectionState.waiting) const Loading(),
                // offline (or NTES down): the timetable on the phone still knows what's due here
                if (s.hasError) _TimetableBoard(code, _hours, onRetry: () => _reload(fresh: true)),
                if (s.hasData && rows.isEmpty) Empty('No trains in the next $_hours hours'),
                for (final t in rows) boardRow(c, t),
              ]),
          ]);
        },
      ),
    );
  }
}

/// Board from the timetable on the phone: scheduled times only, no live running status.
class _TimetableBoard extends StatelessWidget {
  final String code;
  final int hours;
  final VoidCallback onRetry;
  const _TimetableBoard(this.code, this.hours, {required this.onRetry});

  Future<List<(int, String, int, int, int, int, List)>> _rows() async {
    final idx = await TT.stidx(code);
    final t = await TT.trains();
    final now = nowIstMin(), dow = istWall().weekday % 7, out = <(int, String, int, int, int, int, List)>[];
    for (final r in idx) {
      final no = '${r[0]}', a = r[1] as int, d = r[2] as int, i = r[3] as int, last = r[4] as int;
      final at = i == last ? a : d;
      var diff = at % 1440 - now;
      if (diff < 0) diff += 1440;
      final m = t[no];
      if (m == null || diff > hours * 60) continue;
      final startDow = (dow - (at ~/ 1440) % 7 + 7) % 7;
      if (!'${m[4]}'.split('-').contains(dows[startDow])) continue;
      out.add((diff, no, a, d, i, last, m));
    }
    out.sort((x, y) => x.$1.compareTo(y.$1));
    return out;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _rows(),
        builder: (c, s) {
          if (!s.hasData) return const Loading();
          final rows = s.data!;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            NoteCard('Live board needs internet. Showing the timetable at this station.', icon: Icons.cloud_off_rounded, action: ('Retry', onRetry)),
            if (rows.isEmpty) Empty('No scheduled trains in the next $hours hours'),
            for (final (diff, no, a, d, i, last, m) in rows)
              BRow(
                leading: Cookie(ini(titleCase(Store.sname('${i == last ? m[2] : m[3]}')))),
                title: titleCase(m[1]),
                sub: Text(no),
                sub2: i == last ? 'from ${titleCase(Store.sname('${m[2]}'))}' : i == 0 ? 'to ${titleCase(Store.sname('${m[3]}'))}' : '${titleCase(Store.sname('${m[2]}'))} → ${titleCase(Store.sname('${m[3]}'))}',
                trailing: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  if (i > 0) TimeLine('ARR', m2t(a), ''),
                  if (i < last) TimeLine('DEP', m2t(d), ''),
                  Padding(padding: const EdgeInsets.only(top: 4), child: Text('+${dur(diff)}', style: ts(14, c: C.ink2))),
                ]),
                onTap: () => openTrain(c, no, name: titleCase(m[1])),
              ),
          ]);
        },
      );
}
