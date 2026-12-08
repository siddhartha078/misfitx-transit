import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../data/ntes.dart';
import '../data/store.dart';
import '../data/tt.dart';
import '../nav.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/shapes.dart';
import '../widgets/ui.dart';
import 'intrain.dart';
import 'more.dart';
import 'more_content.dart';
import 'recent.dart';
import 'rows.dart';

class TrainsHome extends StatefulWidget {
  const TrainsHome({super.key});
  @override
  State<TrainsHome> createState() => _TrainsHomeState();
}

class _TrainsHomeState extends State<TrainsHome> {
  final _q = TextEditingController();
  Timer? _deb;
  Future<J>? _board;
  String _code = AppNav.station.value;
  (String no, String date, String label, J live)? _trip;
  Future<List<J>>? _results;

  @override
  void initState() {
    super.initState();
    AppNav.station.addListener(_onStation);
    _load();
  }

  @override
  void dispose() {
    AppNav.station.removeListener(_onStation);
    _deb?.cancel();
    super.dispose();
  }

  void _onStation() {
    _code = AppNav.station.value;
    _load();
  }

  Future<void> _load({bool fresh = false}) async {
    setState(() => _board = Ntes.I.board(_code, 4, fresh: fresh));
    try {
      String? no, date;
      var label = 'Last tracked';
      final rec = Store.recent;
      if (rec.isNotEmpty) {
        no = rec.first;
        final ins = await Ntes.I.instances(no, fresh: fresh);
        date = Ntes.pickInstance(jlist(ins['vInstanceList']))?['startDate']?.toString();
      } else {
        final b = await _board!;
        final t = jlist(b['TrainsAtStation']).where((t) => '${t['StartDate'] ?? ''}'.isNotEmpty && '${t['Cancel']}' != '1').firstOrNull;
        no = t?['TrainNumber']?.toString();
        date = t?['StartDate']?.toString();
        label = 'Live via $_code';
      }
      if (no == null || date == null) return;
      final l = await Ntes.I.live(no, date, fresh: fresh);
      if (mounted) setState(() => _trip = (no!, date!, label, l));
    } catch (_) {}
  }

  void _search(String q) {
    _deb?.cancel();
    setState(() {});
    if (q.trim().length < 2) {
      setState(() => _results = null);
      return;
    }
    _deb = Timer(const Duration(milliseconds: 250), () => setState(() => _results = _find(q.trim())));
  }

  /// The built-in timetable first (works offline), then NTES for trains it doesn't have (specials) when online.
  static Future<List<J>> _find(String q) async {
    final t = await TT.trains();
    final out = <J>[
      for (final no in TT.searchTrains(q, 40))
        {'TrainNumber': no, 'TrainName': t[no]![1], 'SourceName': Store.sname('${t[no]![2]}'), 'DestinationName': Store.sname('${t[no]![3]}'), 'Type': daysTxt(t[no]![4])},
    ];
    try {
      final have = out.map((e) => '${e['TrainNumber']}').toSet();
      for (final x in await Ntes.I.find(q).timeout(const Duration(seconds: 6))) {
        if (have.add('${x['TrainNumber']}')) out.add(x);
      }
    } catch (_) {}
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final searching = _q.text.trim().length >= 2;
    return RefreshIndicator(
      color: C.pri,
      backgroundColor: C.c2,
      onRefresh: () => _load(fresh: true),
      child: ListView(padding: EdgeInsets.only(top: topPad(context), bottom: botPad(context)), children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Hello(greet(), 'Where to today?'),
            if (_trip != null && !searching) _tripCard(),
            PillSearch(icon: Icons.train_rounded, hint: 'Train number or name', controller: _q, onChanged: _search),
          ]),
        ),
        if (searching) _searchResults() else ...[
          Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), child: _explore()),
          _boardPanel(),
        ],
      ]),
    );
  }

  Widget _tripCard() {
    final (no, date, label, r) = _trip!;
    final d = delayMin(r['LDEL']) ?? 0;
    final arrived = '${r['isArrDSTN']}' == 'true';
    final (chip, fg, bg) = arrived
        ? ('Arrived', C.ink, const Color(0xFF3F374C))
        : d > 0
            ? ('Late · ${d >= 60 ? dur(d) : '${d}m'}', C.amber, C.amberBg)
            : ('On time', C.green, C.greenBg);
    final next = '${r['NPSTNN'] ?? ''}';
    final sd = startDate(date);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: C.c2,
        borderRadius: BorderRadius.circular(34),
        child: InkWell(
          borderRadius: BorderRadius.circular(34),
          onTap: () => openTrain(context, no, name: titleCase(r['TNM']), date: date),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Cookie('${r['DSTN'] ?? ''}', size: 60),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('$label · ${sd != null ? dayLabel(sd) : date}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(14, c: C.ink2)),
                    Text('To ${titleCase(r['DSTNN'])}', maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(25, w: FontWeight.w700, h: 1.15, ls: -0.25)),
                  ]),
                ),
              ]),
              const SizedBox(height: 16),
              Text('${posText(r)}${next.isNotEmpty && !arrived ? ' · next ${titleCase(next)}' : ''}', style: ts(16, c: C.ink2)),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: Text('$no · ${titleCase(r['TNM'])}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(14.5, c: C.ink2))),
                StatusChip(chip, fg: fg, bg: bg),
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  /// Explore: 2-column tiles, icon in a circle, ↗ on tiles that leave the app.
  Widget _explore() {
    Color mix(Color c, double p) => Color.lerp(C.c1, c, p)!;
    Widget tile(IconData ic, String t, String sub, Color bg, VoidCallback onTap, {bool ext = false}) => Material(
          color: bg,
          borderRadius: BorderRadius.circular(28),
          child: InkWell(
            borderRadius: BorderRadius.circular(28),
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 136),
              padding: const EdgeInsets.all(16),
              child: Stack(children: [
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(width: 48, height: 48, decoration: BoxDecoration(color: C.ink.withValues(alpha: 0.10), shape: BoxShape.circle), child: Icon(ic, size: 24, color: C.ink)),
                  const SizedBox(height: 22),
                  Text(t, style: ts(17, w: FontWeight.w600, h: 1.2)),
                  const SizedBox(height: 4),
                  Text(sub, style: ts(13.5, c: C.ink2, h: 1.3)),
                ]),
                if (ext) Positioned(top: 2, right: 2, child: Icon(Icons.north_east_rounded, size: 20, color: C.ink2)),
              ]),
            ),
          ),
        );
    final tiles = [
      tile(Icons.route_rounded, 'Plan trip', 'Every train between two stations', mix(C.pri, 0.32), () => AppNav.go(0, 1)),
      tile(Icons.departure_board_rounded, 'Station board', 'Every train at a station', mix(const Color(0xFF8FCDFF), 0.22), () => AppNav.go(0, 2)),
      tile(Icons.gps_fixed_rounded, 'On my train', 'Next station & ETA by GPS', mix(C.salmon, 0.24), () => inTrainAsk(context)),
      tile(Icons.history_rounded, 'Recent trains', 'Trains you opened lately', mix(C.green, 0.20), () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RecentScreen()))),
      tile(Icons.confirmation_number_rounded, 'PNR status', 'On the Indian Railways site', C.c1, () => openUrl(context, 'https://www.indianrail.gov.in/enquiry/PNR/PnrEnquiry.html'), ext: true),
      tile(Icons.event_seat_rounded, 'Seats & booking', 'Check availability and book on IRCTC', C.c1, () => openUrl(context, 'https://www.irctc.co.in/nget/train-search'), ext: true),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.fromLTRB(2, 0, 2, 12), child: Text('Explore', style: ts(24, w: FontWeight.w700))),
      for (var i = 0; i < tiles.length; i += 2)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(child: tiles[i]), const SizedBox(width: 10), Expanded(child: tiles[i + 1])])),
        ),
    ]);
  }

  Widget _boardPanel() => FutureBuilder<J>(
        future: _board,
        builder: (c, s) {
          final name = s.data != null ? titleCase(s.data!['StationName']) : Store.sname(_code);
          final rows = s.data != null ? jlist(s.data!['TrainsAtStation']).take(6).map((t) => homeRow(c, t)).toList() : <Widget>[];
          return Sheet(topOnly: true, header: SheetHeader(name, onTap: () => AppNav.go(0, 2)), children: [
            if (s.connectionState == ConnectionState.waiting) const Loading(),
            if (s.hasError) Empty("Live board needs internet", sub: 'Open Board for the timetable at this station.', onRetry: () => _load(fresh: true)),
            if (s.hasData && rows.isEmpty) const Empty('No trains in the next 4 hours'),
            ...rows,
            OffNote(trainCard(TT.dataDate)),
          ]);
        },
      );

  Widget _searchResults() => FutureBuilder<List<J>>(
        future: _results,
        builder: (c, s) {
          if (_results == null || s.connectionState == ConnectionState.waiting) return const Loading();
          if (s.hasError) return Empty('No trains match', sub: '${s.error}');
          final list = s.data ?? const [];
          if (list.isEmpty) return const Empty('No trains match', sub: 'Try a 5-digit number or part of the name.');
          return Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Sheet(children: [
              for (final t in list)
                BRow(
                  leading: Cookie(ini(titleCase(t['DestinationName']))),
                  title: titleCase(t['TrainName']),
                  sub: Text('${t['TrainNumber']}  ·  ${t['Type'] ?? ''}'),
                  sub2: '${titleCase(t['SourceName'])} → ${titleCase(t['DestinationName'])}',
                  onTap: () => openTrain(c, '${t['TrainNumber']}', name: titleCase(t['TrainName'])),
                ),
            ]),
          );
        },
      );
}
