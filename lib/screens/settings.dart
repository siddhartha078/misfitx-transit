import 'package:material_ui/material_ui.dart';
import '../data/bus_data.dart';
import '../data/packs.dart';
import '../data/prefs.dart';
import '../data/tt.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'more_content.dart';
import 'storage.dart';

String mb(int bytes) => bytes <= 0 ? '0 MB' : bytes < 1048576 ? '${(bytes / 1048576).toStringAsFixed(1)} MB' : '${(bytes / 1048576).toStringAsFixed(bytes > 104857600 ? 0 : 1)} MB';

/// Settings live at the bottom of each app's More page. Trains and Buses are separate apps:
/// separate alerts, offline data and appearance. No Trains/Buses switch in here.
class SettingsScreen extends StatefulWidget {
  final int module; // 0 trains, 1 buses
  const SettingsScreen({super.key, required this.module});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool get isT => widget.module == 0;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Scaffold(
      body: ListView(padding: EdgeInsets.fromLTRB(16, mq.padding.top + 6, 16, mq.padding.bottom + 30), children: [
        Row(children: [
          IconButton(onPressed: () => Navigator.pop(context), icon: Icon(Icons.arrow_back_rounded, color: C.ink), iconSize: 26),
          const SizedBox(width: 6),
          Text(isT ? 'Train settings' : 'Bus settings', style: ts(21, w: FontWeight.w500)),
        ]),
        if (isT) ..._trains() else ..._buses(),
        ..._appearance(),
      ]),
    );
  }

  Widget _info(String t) => SGroup(pad: const EdgeInsets.all(16), [Text(t, style: ts(13.5, c: C.ink2, h: 1.55))]);

  // ------------------------------------------------------------------ trains
  List<Widget> _trains() {
    final t = Prefs.t;
    void set(String k, dynamic v) => setState(() => Prefs.setT(k, v));
    final n = TT.tarr?.length;
    return [
      const SHead('In-train tracking'),
      SGroup([
        SwRow('Keep tracking with screen off', 'Shows a notification while you track your train', t['bgTrack'] == true, (v) => set('bgTrack', v)),
      ]),
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 0),
        child: Text("Position comes from your phone's GPS, matched to the train's route. No internet needed. If GPS is off or has no fix, you'll see a timetable estimate and when the last fix was.",
            style: ts(12.5, c: C.dim, h: 1.45)),
      ),
      const SHead('Alerts'),
      SGroup([
        SwRow('Wake-up alarm before my station', 'Rings like an alarm until you dismiss it', t['wake'] == true, (v) => set('wake', v)),
        if (t['wake'] == true)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            child: Wrap(children: [for (final d in const [2, 3, 5, 10]) CheckChip('$d km before', (t['wakeDist'] as num) == d, () => set('wakeDist', d))]),
          ),
        SwRow('Station announcements', 'Speak each station as the train reaches it', t['stationAnn'] == true, (v) => set('stationAnn', v)),
        SwRow('Vibrate on arrival', 'A short buzz when you reach your stop', t['vibrate'] == true, (v) => set('vibrate', v)),
      ]),
      const SHead('Offline timetable'),
      _info("Every Indian Railways train's timetable${n != null ? ' ($n trains)' : ''} is built into the app, so train search, Plan trip, station boards and In-train tracking work without internet. "
          "There's nothing to download per route. It refreshes by itself when you're online. Live running status needs internet.\n\n"
          'Timetable data from ${prettyMonth(TT.dataDate)}.'),
      const SHead('About'),
      _info('Live running status: NTES (CRIS). misfitx\'s transit is not affiliated with Indian Railways, IRCTC, CRIS/NTES or any government body.\n'
          'Timetable: community-made data by Neo2308 (github.com/Neo2308/indianrailways-gtfs), from ${prettyMonth(TT.dataDate)}.\n'
          'Station positions and maps: © OpenStreetMap contributors · OpenFreeMap.'),
    ];
  }

  // ------------------------------------------------------------------ buses
  List<Widget> _buses() {
    final b = Prefs.b;
    void set(String k, dynamic v) => setState(() => Prefs.setB(k, v));
    return [
      const SHead('Alerts'),
      SGroup([
        SwRow('Voice turn-by-turn', 'Spoken directions in Maps navigation', b['voice'] == true, (v) => set('voice', v)),
        SwRow('Next-stop announcements', 'Announce when you reach your stop', b['nextStop'] == true, (v) => set('nextStop', v)),
        SwRow('Wake-up alarm before my stop', 'Alarm + vibration before your destination', b['wake'] == true, (v) => set('wake', v)),
        if (b['wake'] == true)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            child: Wrap(children: [for (final d in const [0.5, 1.0, 2.0, 5.0]) CheckChip(d < 1 ? '500 m before' : '${d.round()} km before', (b['wakeDist'] as num).toDouble() == d, () => set('wakeDist', d))]),
          ),
        SwRow('Vibrate on arrival', 'A short buzz when you reach the destination', b['vibrate'] == true, (v) => set('vibrate', v)),
      ]),
      const SHead('Tracking'),
      SGroup([SwRow('Keep tracking with screen off', 'Shows a notification while GPS tracking runs', b['bgTrack'] == true, (v) => set('bgTrack', v))]),
      const SHead('Offline timetable'),
      ValueListenableBuilder(
        valueListenable: BusData.progress,
        builder: (_, p, _) => _info(BusData.ready
            ? "The whole TGSRTC timetable is on your phone (updated ${TT.busBuilt}). It refreshes by itself about once a week when you're online. There's nothing to download per route. Live bus positions need internet."
            : p != null
                ? 'Downloading the TGSRTC timetable… ${(p * 100).round()}%'
                : "The whole TGSRTC timetable (about 1 MB) downloads the first time you open Buses with internet, then stays on your phone."),
      ),
      const SHead('Offline maps · Telangana'),
      _info('Download a district to use its map, place search and directions with no signal. Each district is one download; '
          'the two biggest come in two parts. Maps are online by default.'),
      ValueListenableBuilder(
        valueListenable: Packs.rev,
        builder: (_, _, _) => ValueListenableBuilder(
          valueListenable: Packs.jobs,
          builder: (_, _, _) => Column(children: [
            SGroup([
              _row(const Icon(Icons.storage_rounded), 'Storage', '${mb(Packs.totalBytes)} of offline maps on this phone', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StorageScreen()))),
              if (Packs.overview != null) _overview(),
            ]),
            SGroup([for (final d in Packs.districts) DistrictRow(d)]),
          ]),
        ),
      ),
      const SHead('About'),
      _info("Buses: TGSRTC Open Data and reclaim.city (github.com/reclaimchennai/tgsrtc), ODbL 1.0. misfitx's transit is not affiliated with TGSRTC or any government body.\n"
          'Map: © OpenStreetMap contributors · OpenFreeMap · OpenMapTiles.\n'
          'Directions: offline with Valhalla on OpenStreetMap data inside downloaded districts; online with OSRM (FOSSGIS servers).\n'
          'Place search: offline packs from OpenStreetMap; online with Photon (komoot).'),
    ];
  }

  Widget _row(Widget icon, String title, String sub, VoidCallback onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          child: Row(children: [
            IconTheme(data: IconThemeData(color: C.pri, size: 22), child: icon),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: ts(16, w: FontWeight.w600)), Text(sub, style: ts(13.5, c: C.ink2))])),
            Icon(Icons.chevron_right_rounded, color: C.ink2),
          ]),
        ),
      );

  Widget _overview() {
    final j = Packs.jobs.value['overview'];
    final ok = Packs.overviewReady;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 6, 10),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Telangana overview', style: ts(16, w: FontWeight.w600)),
            Text(ok ? 'Downloaded · ${mb(Packs.overviewBytes)} · main roads and towns' : j != null ? 'Downloading… ${(j.p * 100).round()}%' : '≈ ${mb(Packs.overview!.estBytes)} · whole state, main roads and towns only',
                style: ts(13.5, c: C.ink2)),
            if (j != null) Padding(padding: const EdgeInsets.only(top: 6, right: 12), child: ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: j.p, minHeight: 5, color: C.pri, backgroundColor: C.ton))),
          ]),
        ),
        if (ok)
          Icon(Icons.offline_pin_rounded, color: C.green)
        else if (j == null)
          IconButton(
            onPressed: () async {
              final err = await Packs.downloadOverview();
              if (mounted) toast(context, err ?? 'Telangana overview is ready offline.');
            },
            icon: Icon(Icons.download_rounded, color: C.pri),
          ),
      ]),
    );
  }

  // ------------------------------------------------------------------ appearance (this app only)
  List<Widget> _appearance() {
    void set(String k, dynamic v) {
      Prefs.setTheme(k, v);
      setState(() {});
    }

    return [
      const SHead('Appearance'),
      SGroup(pad: const EdgeInsets.fromLTRB(8, 12, 8, 8), [
        Seg<String>(const [('dark', 'Dark', null), ('amoled', 'AMOLED', null), ('light', 'Light', null)], Prefs.mode, (v) => set('mode', v)),
        Padding(padding: const EdgeInsets.fromLTRB(8, 10, 8, 8), child: Text('Accent', style: ts(14, c: C.ink2))),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Wrap(spacing: 12, runSpacing: 10, children: [
            for (final e in C.accents.entries)
              GestureDetector(
                onTap: () {
                  set('accent', e.key);
                  if (Prefs.you) set('you', false);
                },
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Color(e.value.$3),
                    shape: BoxShape.circle,
                    border: Border.all(color: !Prefs.you && Prefs.accent == e.key ? C.ink : Colors.transparent, width: 3),
                  ),
                  child: !Prefs.you && Prefs.accent == e.key ? Icon(Icons.check_rounded, color: Color(C.accents[e.key]!.$1[1])) : null,
                ),
              ),
          ]),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(8, 8, 8, 0), child: Text('The accent tints the whole app: backgrounds, cards, chips, timelines and the map.', style: ts(12.5, c: C.dim))),
        const SizedBox(height: 6),
        SwRow('Material You', youAvailable ? 'Take the accent from your wallpaper' : 'Needs Android 12 or newer', Prefs.you && youAvailable, (v) {
          if (!youAvailable) {
            toast(context, "Your phone doesn't share wallpaper colours with apps.");
            return;
          }
          set('you', v);
        }),
        Padding(padding: const EdgeInsets.fromLTRB(8, 4, 8, 0), child: Text('Text size', style: ts(14, c: C.ink2))),
        Seg<String>(const [('small', 'Small', null), ('default', 'Default', null), ('large', 'Large', null)], Prefs.size, (v) => set('size', v)),
        Padding(padding: const EdgeInsets.fromLTRB(8, 2, 8, 4), child: Text('Only for ${isT ? 'Trains' : 'Buses'}', style: ts(12.5, c: C.dim))),
      ]),
    ];
  }
}

/// One district: "Download district" = map + place search + routes, size shown first.
class DistrictRow extends StatelessWidget {
  final District d;
  const DistrictRow(this.d, {super.key});

  @override
  Widget build(BuildContext context) {
    final j = Packs.jobs.value[d.id];
    final parts = Packs.mapParts(d.id);
    final done = Packs.complete(d.id);
    final split = d.parts.length > 1;
    final have = Packs.routingBytes(d.id) + Packs.searchBytes(d.id) + Packs.mapBytes(d.id);
    final next = [for (var i = 0; i < d.parts.length; i++) i].where((i) => !parts.contains(i)).firstOrNull ?? 0;
    final sub = done
        ? 'Downloaded · ${mb(have)}'
        : j != null
            ? '${j.step} · ${(j.p * 100).round()}%'
            : Packs.hasAny(d.id)
                ? split && parts.isNotEmpty
                    ? 'Map part ${parts.map((p) => p + 1).join(', ')} of ${d.parts.length} · tap for part ${next + 1} (≈ ${mb(Packs.sizeFor(d, next))})'
                    : 'Partly downloaded · ${mb(have)} · tap to finish'
                : '≈ ${mb(Packs.sizeFor(d, 0))} · map, search and routes${split ? ' · 2 parts' : ''}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 6, 10),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d.name, style: ts(16, w: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(sub, style: ts(13.5, c: C.ink2)),
            if (j != null)
              Padding(
                padding: const EdgeInsets.only(top: 6, right: 12),
                child: ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: j.p, minHeight: 5, color: C.pri, backgroundColor: C.ton)),
              ),
          ]),
        ),
        if (done)
          Icon(Icons.offline_pin_rounded, color: C.green)
        else if (j != null)
          IconButton(onPressed: () => j.cancel = true, icon: Icon(Icons.close_rounded, color: C.ink2), tooltip: 'Cancel')
        else
          IconButton(onPressed: () => askDistrict(context, d, next), icon: Icon(Icons.download_rounded, color: C.pri), tooltip: 'Download ${d.name}'),
      ]),
    );
  }
}

Future<void> askDistrict(BuildContext context, District d, int part) async {
  final needR = !Packs.hasRouting(d.id), needS = !Packs.hasSearch(d.id);
  final r = needR ? (d.routing?.bytes ?? 0) + (Packs.routingIds.isEmpty ? (Packs.base?.bytes ?? 0) : 0) : 0;
  final s = needS ? (d.search?.bytes ?? 0) : 0;
  final m = d.parts.isEmpty ? 0 : d.parts[part].estBytes;
  final split = d.parts.length > 1;
  final ok = await dlg<bool>(context, 'Download ${d.name}${split ? ' (part ${part + 1} of ${d.parts.length})' : ''}?', [
    pText('Map, place search and directions for this district, all working with no signal.'),
    KV('Map${split ? ', part ${part + 1}' : ''}', '≈ ${mb(m)}'),
    if (needR) KV('Offline routes', mb(r)),
    if (needS) KV('Place search', mb(s)),
    KV('Total', '≈ ${mb(m + r + s)}', last: true),
    const SizedBox(height: 10),
    if (split) pText("${d.name} is too big for one map download from OpenFreeMap, so its map comes in ${d.parts.length} parts. Tap again for the next part.", size: 13),
    pText('The map size is an estimate; routes and search are exact. Each part can be deleted on its own in Storage. Use Wi-Fi for big districts.', size: 13),
  ], [('Cancel', false), ('Download', true)]);
  if (ok != true) return;
  final err = await Packs.download(d, part: part);
  if (context.mounted) toast(context, err ?? '${d.name}${split ? ' part ${part + 1}' : ''} is ready offline.');
}

/// Set from main.dart once the wallpaper palette has been read.
bool youAvailable = false;
