import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'nav.dart';
import 'theme.dart';
import 'widgets/shapes.dart';
import 'screens/home.dart';
import 'screens/plan.dart';
import 'screens/board.dart';
import 'screens/buses.dart';
import 'screens/maps.dart';
import 'data/prefs.dart';
import 'data/tt.dart';
import 'screens/intrain.dart';
import 'screens/more.dart';
import 'screens/more_content.dart';
import 'screens/saved.dart';
import 'screens/trip.dart';
import 'services/net.dart';
import 'services/tracker.dart';

class _Tab {
  final IconData icon;
  final String label;
  const _Tab(this.icon, this.label);
}

const _tabs = [
  [_Tab(Icons.train_rounded, 'Trains'), _Tab(Icons.route_rounded, 'Plan'), _Tab(Icons.departure_board_rounded, 'Board'), _Tab(Icons.bookmark_rounded, 'Saved')],
  [_Tab(Icons.route_rounded, 'Trip'), _Tab(Icons.location_on_rounded, 'Stops'), _Tab(Icons.map_rounded, 'Maps')],
];

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  /// Each app is only built the first time it's opened (so Buses doesn't fetch anything until then).
  final _visited = <int>{AppNav.module.value};

  @override
  void initState() {
    super.initState();
    AppNav.module.addListener(_onModule);
    Net.start();
    WidgetsBinding.instance.addPostFrameCallback((_) => _ack());
  }

  @override
  void dispose() {
    AppNav.module.removeListener(_onModule);
    super.dispose();
  }

  void _onModule() {
    setState(() => _visited.add(AppNav.module.value));
    WidgetsBinding.instance.addPostFrameCallback((_) => _ack());
  }

  /// Each app shows its own one-time "Before you start".
  Future<void> _ack() async {
    final m = AppNav.module.value;
    if (Prefs.acked(m) || !mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        backgroundColor: C.c1,
        title: Text('Before you start', style: ts(22, w: FontWeight.w600)),
        content: Text(m == 0 ? trainNotice(TT.dataDate) : busNotice, style: ts(15, c: C.ink2, h: 1.5)),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: Text('I understand', style: ts(15, w: FontWeight.w600, c: C.pri)))],
      ),
    );
    Prefs.ack(m);
  }

  @override
  Widget build(BuildContext context) {
    final kb = MediaQuery.of(context).viewInsets.bottom > 0;
    final mq = MediaQuery.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([AppNav.module, ...AppNav.tabs]),
      builder: (_, _) => Scaffold(
      // On Maps the keyboard must not resize the page: resizing the native map view makes it flash black and jump.
      resizeToAvoidBottomInset: !(AppNav.module.value == 1 && AppNav.tabs[1].value == 2),
      body: Stack(children: [
        ValueListenableBuilder<int>(
          valueListenable: AppNav.module,
          builder: (_, m, _) => IndexedStack(index: m, children: [
            _visited.contains(0)
                ? ValueListenableBuilder<int>(
                    valueListenable: AppNav.tabs[0],
                    builder: (_, t, _) => IndexedStack(index: t, children: const [TrainsHome(), PlanPage(), BoardPage(), SavedPage()]),
                  )
                : const SizedBox(),
            _visited.contains(1)
                ? ValueListenableBuilder<int>(
                    valueListenable: AppNav.tabs[1],
                    builder: (_, t, _) => IndexedStack(index: t, children: [const TripPage(), const StopsPage(), t == 2 ? const MapsPage() : const SizedBox()]),
                  )
                : const SizedBox(),
          ]),
        ),
        // "You're offline" card pinned at the top (not on Maps, where it would cover the search; not while tracking a train)
        Positioned(left: 16, right: 16, top: mq.padding.top + 10, child: const _OfflineCard()),
        if (!kb) ...[
          Positioned(left: 16, right: 16, bottom: mq.padding.bottom + 94, child: const _TrackBar()),
          Positioned(left: 16, right: 16, bottom: mq.padding.bottom + 18, child: const _NavBar()),
        ],
      ]),
    ),
    );
  }
}

class _OfflineCard extends StatelessWidget {
  const _OfflineCard();
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: Net.online,
        builder: (_, on, _) => ValueListenableBuilder<int>(
          valueListenable: AppNav.module,
          builder: (_, m, _) => ValueListenableBuilder<int>(
            valueListenable: AppNav.tabs[m],
            builder: (_, t, _) => ListenableBuilder(
              listenable: Tracker.I,
              builder: (_, _) {
                if (on || Tracker.I.active || (m == 1 && t == 2)) return const SizedBox();
                return Container(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  decoration: BoxDecoration(
                    color: Color.lerp(C.c1, C.salmon, 0.16),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: const [BoxShadow(color: Color(0x59000000), blurRadius: 18, offset: Offset(0, 6))],
                  ),
                  child: Row(children: [
                    Container(width: 40, height: 40, decoration: BoxDecoration(color: C.salmon.withValues(alpha: 0.24), shape: BoxShape.circle), child: Icon(Icons.cloud_off_rounded, size: 22, color: C.salmon)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text("You're offline", style: ts(16, w: FontWeight.w600, c: C.salmon)),
                        Text(m == 0 ? 'Showing saved timetables. Live running status needs internet.' : 'Showing saved bus timetables. Live bus positions need internet.', style: ts(13.5, c: C.ink2, h: 1.35)),
                      ]),
                    ),
                  ]),
                );
              },
            ),
          ),
        ),
      );
}

/// While a train is being tracked: train + next station above the tabs; tap reopens the screen.
class _TrackBar extends StatelessWidget {
  const _TrackBar();
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Tracker.I,
        builder: (_, _) => ValueListenableBuilder<bool>(
          valueListenable: InTrainScreen.showing,
          builder: (_, showing, _) => ValueListenableBuilder<int>(
            valueListenable: AppNav.module,
            builder: (_, m, _) {
              final T = Tracker.I;
              if (!T.active || showing || m != 0) return const SizedBox();
              return Material(
                color: C.pri,
                borderRadius: BorderRadius.circular(24),
                elevation: 8,
                shadowColor: Colors.black,
                child: InkWell(
                  borderRadius: BorderRadius.circular(24),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => InTrainScreen(no: T.no!))),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
                    child: Row(children: [
                      Icon(Icons.train_rounded, color: C.onPri),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Tracking ${T.no} · ${T.name}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(15, w: FontWeight.w600, c: C.onPri)),
                          Text(T.sub(), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(13, c: C.onPri)),
                        ]),
                      ),
                      Container(
                        height: 36,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: C.onPri, borderRadius: BorderRadius.circular(999)),
                        child: Text('Open', style: ts(14, w: FontWeight.w600, c: C.pri)),
                      ),
                    ]),
                  ),
                ),
              );
            },
          ),
        ),
      );
}

class _NavBar extends StatelessWidget {
  const _NavBar();
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: AppNav.module,
      builder: (_, m, _) => ValueListenableBuilder<int>(
        valueListenable: AppNav.tabs[m],
        builder: (_, t, _) => Row(children: [
          Expanded(
            child: Container(
              height: 64,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: C.pri,
                borderRadius: BorderRadius.circular(999),
                boxShadow: const [BoxShadow(color: Color(0x8C000000), blurRadius: 30, offset: Offset(0, 10))],
              ),
              child: Row(children: [
                for (var i = 0; i < _tabs[m].length; i++)
                  Expanded(
                    flex: i == t ? 19 : 10,
                    child: Material(
                      color: i == t ? C.bg : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          AppNav.go(m, i);
                        },
                        child: SizedBox(
                          height: 48,
                          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Icon(_tabs[m][i].icon, size: 24, color: i == t ? C.ink : C.onPri),
                            if (i == t) ...[
                              const SizedBox(width: 10),
                              Flexible(child: Text(_tabs[m][i].label, maxLines: 1, overflow: TextOverflow.clip, style: ts(17, w: FontWeight.w500))),
                            ],
                          ]),
                        ),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
          const SizedBox(width: 12),
          // Shows the current mode. Tap opens More (guides, links, helplines, Settings); long-press switches Trains ⇄ Buses.
          Semantics(
            label: 'More (tap) · switch Trains/Buses (long-press)',
            button: true,
            child: Material(
              color: C.ton,
              borderRadius: BorderRadius.circular(24),
              elevation: 6,
              shadowColor: Colors.black,
              child: InkWell(
                borderRadius: BorderRadius.circular(24),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MorePage(module: m))),
                onLongPress: () {
                  HapticFeedback.mediumImpact();
                  showModuleSheet(context);
                },
                child: SizedBox(
                  width: 64,
                  height: 64,
                  child: Icon(m == 0 ? Icons.train_rounded : Icons.directions_bus_rounded, size: 28, color: C.onTon),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

void showModuleSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    backgroundColor: C.c1,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (c) {
      Widget row(int m, IconData icon, String title, String desc) {
        final on = AppNav.module.value == m;
        return Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Material(
            color: on ? C.pri : C.c2,
            borderRadius: BorderRadius.circular(24),
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: () {
                AppNav.go(m, AppNav.tabs[m].value);
                Navigator.pop(c);
              },
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(children: [
                  Icon(icon, size: 28, color: on ? C.onPri : C.ink),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(title, style: ts(18, w: FontWeight.w600, c: on ? C.onPri : C.ink)),
                      const SizedBox(height: 2),
                      Text(desc, style: ts(14, c: on ? C.onPri2 : C.ink2)),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        );
      }

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Cookie('', size: 50, color: C.pri, child: XLogo(size: 26)),
              const SizedBox(width: 14),
              Text("misfitx's transit", style: ts(22, w: FontWeight.w600)),
            ]),
            row(0, Icons.train_rounded, 'Trains', 'Live status, coach position, station boards, trip planner'),
            row(1, Icons.directions_bus_rounded, 'Buses', 'Live TGSRTC buses, routes and stop arrivals'),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 18, 4, 0),
              child: Text(
                'Two separate apps in one: each keeps its own settings, look and offline data. '
                'Not affiliated with Indian Railways, CRIS, IRCTC or TGSRTC.',
                style: ts(12.5, c: C.dim, h: 1.5),
              ),
            ),
          ]),
        ),
      );
    },
  );
}
