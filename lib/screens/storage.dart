import 'dart:io';
import 'package:material_ui/material_ui.dart';
import '../data/db.dart';
import '../data/packs.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'settings.dart';

/// Offline data on the phone: each district's map, routes and search with their sizes, each deletable;
/// the main-roads base goes by itself with the last district that needs it.
class StorageScreen extends StatefulWidget {
  const StorageScreen({super.key});
  @override
  State<StorageScreen> createState() => _StorageScreenState();
}

class _StorageScreenState extends State<StorageScreen> {
  int _size(String p) {
    final f = File(p);
    return f.existsSync() ? f.lengthSync() : 0;
  }

  Future<void> _confirm(String title, String body, Future<void> Function() go) async {
    final ok = await dlg<bool>(context, title, [pText(body)], [('Cancel', false), ('Delete', true)]);
    if (ok == true) {
      await go();
      if (mounted) setState(() {});
    }
  }

  Widget _line(IconData ic, String t, int bytes, {VoidCallback? onDelete, String? note}) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 6, 8),
        child: Row(children: [
          Icon(ic, size: 20, color: C.ink2),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: ts(15.5)), if (note != null) Text(note, style: ts(12.5, c: C.dim))])),
          Text(mb(bytes), style: ts(14.5, c: C.ink2)),
          if (onDelete != null) IconButton(onPressed: onDelete, icon: Icon(Icons.delete_outline_rounded, color: C.ink2), tooltip: 'Delete') else const SizedBox(width: 48),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Scaffold(
      body: ValueListenableBuilder(
        valueListenable: Packs.rev,
        builder: (_, _, _) {
          final ids = Packs.installedIds;
          final trains = _size(Dbs.trainsPath), bus = _size(Dbs.busPath);
          return ListView(padding: EdgeInsets.fromLTRB(16, mq.padding.top + 6, 16, mq.padding.bottom + 30), children: [
            Row(children: [
              IconButton(onPressed: () => Navigator.pop(context), icon: Icon(Icons.arrow_back_rounded, color: C.ink), iconSize: 26),
              const SizedBox(width: 6),
              Text('Storage', style: ts(21, w: FontWeight.w500)),
            ]),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: C.c2, borderRadius: BorderRadius.circular(30)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(mb(Packs.totalBytes + trains + bus), style: ts(34, w: FontWeight.w700, ls: -0.5)),
                Text('offline data on this phone', style: ts(15, c: C.ink2)),
              ]),
            ),
            const SHead('Timetables'),
            SGroup([
              _line(Icons.train_rounded, 'Train timetable', trains, note: 'Built into the app'),
              _line(Icons.directions_bus_rounded, 'TGSRTC bus timetable', bus, note: bus == 0 ? 'Downloads when you open Buses' : 'Refreshes weekly when online'),
            ]),
            const SHead('Offline maps'),
            if (ids.isEmpty && !Packs.overviewReady)
              SGroup(pad: const EdgeInsets.all(16), [Text('No districts downloaded yet. Download them in Bus settings → Offline maps.', style: ts(14, c: C.ink2))]),
            if (Packs.overviewReady) SGroup([_line(Icons.public_rounded, 'Telangana overview map', Packs.overviewBytes, onDelete: () => _confirm('Delete the overview map?', 'Main roads and towns for the whole state.', Packs.deleteOverview))]),
            for (final id in ids)
              SGroup([
                Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 2), child: Text(Packs.byId(id)?.name ?? id, style: ts(17, w: FontWeight.w600))),
                if (Packs.mapParts(id).isNotEmpty)
                  _line(Icons.map_rounded, 'Map${(Packs.byId(id)?.parts.length ?? 1) > 1 ? ' (${Packs.mapParts(id).length} of ${Packs.byId(id)!.parts.length} parts)' : ''}', Packs.mapBytes(id),
                      onDelete: () => _confirm('Delete this map?', 'Search and routes stay; the map needs internet again here.', () => Packs.deleteMap(id))),
                if (Packs.hasRouting(id))
                  _line(Icons.alt_route_rounded, 'Offline routes', Packs.routingBytes(id),
                      onDelete: () => _confirm('Delete offline routes?', 'Directions here will need internet again.', () => Packs.deleteRouting(id))),
                if (Packs.hasSearch(id))
                  _line(Icons.search_rounded, 'Place search', Packs.searchBytes(id),
                      onDelete: () => _confirm('Delete place search?', 'Searching here will need internet again.', () => Packs.deleteSearch(id))),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => _confirm('Delete ${Packs.byId(id)?.name ?? id}?', 'Map, routes and search for this district.', () => Packs.deleteDistrict(id)),
                    child: Text('Delete district', style: ts(14.5, w: FontWeight.w600, c: C.salmon)),
                  ),
                ),
              ]),
            if (Packs.baseBytes > 0) SGroup([_line(Icons.route_rounded, 'Main roads (shared)', Packs.baseBytes, note: 'Removed with the last district that uses it')]),
            if (ids.isNotEmpty || Packs.overviewReady) ...[
              const SizedBox(height: 12),
              BigBtn('Delete all offline maps', () => _confirm('Delete all offline maps?', 'Every district map, route and search pack. Timetables stay.', Packs.deleteAll), bg: C.c2, fg: C.salmon),
            ],
          ]);
        },
      ),
    );
  }
}
