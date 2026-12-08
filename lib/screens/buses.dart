import 'package:material_ui/material_ui.dart';
import '../data/reclaim.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/shapes.dart';
import '../widgets/ui.dart';
import 'bus_detail.dart';



Color svcColor(String t) {
  final u = t.toUpperCase();
  for (final (k, c) in [
    ('METRO', Color(0xFF8FCDFF)), ('PUSHPAK', Color(0xFFFFB0D0)), ('RAJADHANI', C.amber), ('GARUDA', C.amber), ('LAHARI', C.amber),
    ('SUPER', C.pri), ('DELUXE', C.pri), ('EXPRESS', C.green), ('PALLE', C.ink2), ('CITY', C.ink2), ('ORDINARY', C.ink2),
  ]) {
    if (u.contains(k)) return c;
  }
  return C.ink2;
}

void openBus(BuildContext c, Bus b) => Navigator.of(c).push(MaterialPageRoute(builder: (_) => BusDetail(bus: b)));

Widget busRow(BuildContext c, Bus b, Widget? trailing) {
  final lab = b.rno.isNotEmpty ? (b.rno.length > 4 ? b.rno.substring(0, 4) : b.rno) : ini(b.dst.isNotEmpty ? b.dst : b.type);
  return BRow(
    leading: Cookie(lab),
    title: b.org.isNotEmpty || b.dst.isNotEmpty ? '${titleCase(b.org)} → ${titleCase(b.dst)}' : 'Not on a trip',
    sub: Text.rich(TextSpan(children: [
      TextSpan(text: b.type.isEmpty ? 'Bus' : titleCase(b.type), style: TextStyle(color: svcColor(b.type))),
      TextSpan(text: '  ·  ${b.spd > 2 ? '${b.spd} km/h' : 'Stopped'}'),
    ])),
    sub2: b.plate,
    trailing: trailing,
    onTap: () => openBus(c, b),
  );
}

/* ----------------------------- Stops ----------------------------- */
class StopsPage extends StatefulWidget {
  const StopsPage({super.key});
  @override
  State<StopsPage> createState() => _StopsPageState();
}

class _StopsPageState extends State<StopsPage> {
  final _q = TextEditingController();
  Future<Etas>? _f;

  @override
  void initState() {
    super.initState();
    _f = Reclaim.I.etas();
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: C.pri,
      backgroundColor: C.c2,
      onRefresh: () async => setState(() => _f = Reclaim.I.etas(fresh: true)),
      child: FutureBuilder<Etas>(
        future: _f,
        builder: (c, s) {
          List<Widget> body;
          if (!s.hasData) {
            body = [if (s.hasError) Empty("Couldn't load arrivals", sub: '${s.error}', onRetry: () => setState(() => _f = Reclaim.I.etas(fresh: true))) else const Loading()];
          } else {
            final e = s.data!;
            final idx = <String, int>{};
            e.b.forEach((_, list) {
              for (final x in list) {
                if (x.$2 >= e.t) idx[x.$1] = (idx[x.$1] ?? 0) + 1;
              }
            });
            final q = _q.text.trim().toUpperCase();
            final hits = idx.entries.where((x) => q.isEmpty || x.key.toUpperCase().contains(q)).toList()..sort((a, b) => b.value.compareTo(a.value));
            body = hits.isEmpty
                ? [const Empty('No stop matches', sub: 'Stops come from buses that publish arrival times.')]
                : [
                    Padding(padding: const EdgeInsets.fromLTRB(18, 4, 18, 12), child: Text(q.isEmpty ? 'Busiest stops' : 'Matching stops', style: ts(24, w: FontWeight.w700))),
                    Sheet(children: [
                      for (final h in hits.take(25))
                        BRow(
                          leading: Cookie(ini(h.key)),
                          title: titleCase(h.key),
                          trailing: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text('${h.value}', style: ts(19, w: FontWeight.w600)), Text('coming', style: ts(14, c: C.ink2))]),
                          onTap: () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => StopArrivals(stop: h.key))),
                        ),
                    ]),
                  ];
          }
          return ListView(padding: EdgeInsets.only(top: topPad(context), bottom: botPad(context)), children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Hello('Stop arrivals', 'Which buses are coming to a stop', size: 40),
                PillSearch(icon: Icons.location_on_rounded, hint: 'Bus stop name', controller: _q, onChanged: (_) => setState(() {})),
              ]),
            ),
            ...body,
          ]);
        },
      ),
    );
  }
}

class StopArrivals extends StatefulWidget {
  final String stop;
  const StopArrivals({super.key, required this.stop});
  @override
  State<StopArrivals> createState() => _StopArrivalsState();
}

class _StopArrivalsState extends State<StopArrivals> {
  late Future<(Etas, List<Bus>)> _f = _load();

  Future<(Etas, List<Bus>)> _load({bool fresh = false}) async {
    final r = await Future.wait([Reclaim.I.etas(fresh: fresh), Reclaim.I.buses(fresh: fresh)]);
    return (r[0] as Etas, (r[1] as (List<Bus>, int)).$1);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RefreshIndicator(
        color: C.pri,
        backgroundColor: C.c2,
        onRefresh: () async => setState(() => _f = _load(fresh: true)),
        child: FutureBuilder<(Etas, List<Bus>)>(
          future: _f,
          builder: (c, s) {
            final rows = <Widget>[];
            var n = 0;
            if (s.hasData) {
              final (e, buses) = s.data!;
              final byId = {for (final b in buses) b.id: b};
              final arr = <(int, String)>[];
              e.b.forEach((id, list) {
                for (final x in list) {
                  if (x.$1 == widget.stop && x.$2 >= e.t - 60) arr.add((x.$2, id));
                }
              });
              arr.sort((a, b) => a.$1.compareTo(b.$1));
              n = arr.length;
              for (final (eta, id) in arr.take(30)) {
                final b = byId[id];
                if (b == null) continue;
                final mins = ((eta - e.t) / 60).round();
                rows.add(busRow(c, b, Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(istHm(DateTime.fromMillisecondsSinceEpoch(eta * 1000, isUtc: true)), style: ts(19, w: FontWeight.w600)),
                  Text(mins <= 0 ? 'Now' : '+${dur(mins)}', style: ts(14, c: C.ink2)),
                ])));
              }
            }
            return ListView(padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 6, bottom: MediaQuery.of(context).padding.bottom + 40), children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(children: [
                  IconButton(onPressed: () => Navigator.pop(context), icon: Icon(Icons.arrow_back_rounded, color: C.ink), iconSize: 26),
                  const SizedBox(width: 6),
                  Text('Bus stop', style: ts(21, w: FontWeight.w500)),
                ]),
              ),
              Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: Hello(titleCase(widget.stop), s.hasData ? '$n buses coming' : 'Live arrivals', size: 36)),
              Sheet(children: [
                if (s.connectionState == ConnectionState.waiting) const Loading(),
                if (s.hasError) Empty("Couldn't load arrivals", sub: '${s.error}'),
                if (s.hasData && rows.isEmpty) const Empty('No predicted arrivals'),
                ...rows,
              ]),
            ]);
          },
        ),
      ),
    );
  }
}
