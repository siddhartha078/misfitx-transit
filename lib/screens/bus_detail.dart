import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../data/reclaim.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/shapes.dart';
import '../widgets/ui.dart';
import 'buses.dart';

class BusDetail extends StatefulWidget {
  final Bus bus;
  const BusDetail({super.key, required this.bus});
  @override
  State<BusDetail> createState() => _BusDetailState();
}

class _BusDetailState extends State<BusDetail> {
  late Bus _b = widget.bus;
  Etas? _e;
  Object? _err;
  Timer? _tick;
  final _curKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _load();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) => _load(fresh: true));
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _load({bool fresh = false}) async {
    try {
      final r = await Future.wait([Reclaim.I.etas(fresh: fresh), Reclaim.I.buses(fresh: fresh)]);
      final e = r[0] as Etas;
      final list = (r[1] as (List<Bus>, int)).$1;
      final nb = list.where((x) => x.id == _b.id).firstOrNull;
      if (!mounted) return;
      setState(() {
        _e = e;
        if (nb != null) _b = nb;
        _err = null;
      });
    } catch (e) {
      if (mounted) setState(() => _err = e);
    }
  }

  String hm(int epoch) => istHm(DateTime.fromMillisecondsSinceEpoch(epoch * 1000, isUtc: true));

  @override
  Widget build(BuildContext context) {
    final b = _b;
    final list = _e?.b[b.id] ?? const <(String, int, int)>[];
    final t = _e?.t ?? 0;
    var nx = list.indexWhere((x) => x.$2 >= t);
    if (nx < 0) nx = list.length;
    final late = nx < list.length && list[nx].$3 > 0 ? ((list[nx].$2 - list[nx].$3) / 60).round() : 0;
    final p = list.length > 1 ? (nx / (list.length - 1)).clamp(0, 1).toDouble() : 0.0;
    final moving = b.spd > 2;
    return Scaffold(
      body: Stack(children: [
        RefreshIndicator(
          color: C.pri,
          backgroundColor: C.c2,
          onRefresh: () => _load(fresh: true),
          child: ListView(padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 6, 16, MediaQuery.of(context).padding.bottom + 110), children: [
            Row(children: [
              IconButton(onPressed: () => Navigator.pop(context), icon: Icon(Icons.arrow_back_rounded, color: C.ink), iconSize: 26),
              const SizedBox(width: 6),
              Expanded(child: Text('${b.rno.isNotEmpty ? '${b.rno} · ' : ''}${b.dst.isNotEmpty ? titleCase(b.dst) : b.plate}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(21, w: FontWeight.w500))),
            ]),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(color: C.c2, borderRadius: BorderRadius.circular(34)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Text(moving ? '${b.spd} km/h' : 'Stopped', style: ts(38, w: FontWeight.w700, c: moving ? C.amber : C.ink2, ls: -0.7, h: 1.05))),
                  Padding(padding: const EdgeInsets.only(top: 6), child: StatusChip(b.type.isEmpty ? 'Bus' : titleCase(b.type), fg: svcColor(b.type))),
                ]),
                const SizedBox(height: 14),
                Text('${titleCase(b.org)} → ${titleCase(b.dst)}', style: ts(17)),
                if (nx < list.length) Padding(padding: const EdgeInsets.only(top: 14), child: Text('Next stop: ${titleCase(list[nx].$1)} · ETA ${hm(list[nx].$2)}', style: ts(17))),
                const SizedBox(height: 16),
                Text('Live position · GPS fix ${b.fix > 0 ? hm(b.fix) : '—'}', style: ts(15, c: C.dim)),
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('${b.plate} · ${b.depot.isEmpty ? 'depot unknown' : titleCase(b.depot)}${late > 1 && late < 240 ? ' · ${dur(late)} behind plan' : ''}', style: ts(15, c: C.dim)),
                ),
                if (list.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Wave(p: p, color: moving ? C.amber : C.ink2),
                  const SizedBox(height: 10),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Flexible(child: Text('${titleCase(list.first.$1).split(' ').first} ${hm(list.first.$2)}', overflow: TextOverflow.ellipsis, style: ts(17, c: C.ink2))),
                    Flexible(child: Text('${titleCase(list.last.$1).split(' ').first} ${hm(list.last.$2)}', overflow: TextOverflow.ellipsis, style: ts(17, c: C.ink2))),
                  ]),
                ],
              ]),
            ),
            const SizedBox(height: 22),
            if (_e == null && _err == null) const Loading(),
            if (_err != null && _e == null) Empty("Couldn't load arrivals", sub: '$_err', onRetry: () => _load(fresh: true)),
            if (_e != null && list.isEmpty) const Empty('No stop predictions for this bus', sub: "It's reporting GPS but isn't matched to a trip."),
            for (var i = 0; i < list.length; i++)
              KeyedSubtree(
                key: i == nx ? _curKey : null,
                child: () {
                  final (s, eta, plan) = list[i];
                  final dl = plan > 0 ? ((eta - plan) / 60).round() : 0;
                  final show = dl > 1 && dl < 240;
                  return TLRow(
                    times: [('ETA', show ? hm(plan) : hm(eta), show ? hm(eta) : '', true)],
                    name: titleCase(s),
                    state: i < nx ? 1 : (i == nx ? 2 : 0),
                    first: i == 0,
                    last: i == list.length - 1,
                  );
                }(),
              ),
          ]),
        ),
        if (list.isNotEmpty && nx < list.length)
          Positioned(
            right: 16,
            bottom: MediaQuery.of(context).padding.bottom + 24,
            child: SizedBox(
              width: 64,
              height: 64,
              child: FloatingActionButton(
                heroTag: 'buscur',
                backgroundColor: C.pri,
                foregroundColor: C.onPri,
                shape: const CircleBorder(),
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
}
