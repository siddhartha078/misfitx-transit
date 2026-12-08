import 'dart:convert';
import 'dart:math' show Point;
import 'package:material_ui/material_ui.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;
import '../services/geo.dart';
import '../theme.dart';

/// Native MapLibre map (no WebView, no JS) on OpenFreeMap vector tiles, styled to match the app.
class MapStyle {
  static String? _cache, _key;
  /// Built once per theme; the same string every rebuild so MapLibre never reloads the style while you use it.
  static String json() {
    final k = '${C.light}|${C.mode}|${C.hue}|${C.hex(C.pri)}';
    if (k == _key && _cache != null) return _cache!;
    _key = k;
    return _cache = _build();
  }

  static String _build() {
    final L = C.light, amo = C.mode == 'amoled';
    // the map takes the accent's hue too, like the rest of the app
    String h(double sat, double l) => C.hsl(sat, l);
    final c = L
        ? {'bg': h(25, 96), 'res': h(25, 93), 'park': '#D5EAD2', 'water': '#AFCDE8', 'bld': h(20, 88), 'minor': '#FFFFFF', 'minorC': h(20, 85), 'major': '#FFFFFF', 'majorC': h(18, 79), 'trunk': '#FCE2AE', 'trunkC': '#E0BE80', 'rail': h(8, 62), 'path': h(15, 82), 'text': h(12, 26), 'text2': h(6, 44), 'halo': '#FFFFFF', 'bound': h(20, 67), 'poi': C.hex(C.pri)}
        : {
            'bg': amo ? '#000000' : h(27, 9), 'res': amo ? h(25, 3) : h(22, 11), 'park': '#152219', 'water': '#0D1A2C', 'bld': h(22, 14), 'minor': h(19, 18), 'minorC': amo ? '#000000' : h(27, 9),
            'major': h(16, 25), 'majorC': h(25, 7), 'trunk': h(22, 43), 'trunkC': h(25, 11), 'rail': h(12, 38), 'path': h(16, 17), 'text': h(18, 82), 'text2': h(8, 58),
            'halo': amo ? '#000000' : h(25, 8), 'bound': h(20, 32), 'poi': C.hex(C.pri),
          };
    List cls(List<String> v) => ['in', ['get', 'class'], ['literal', v]];
    List w(num a, num b, num d) => ['interpolate', ['exponential', 1.5], ['zoom'], 6, a, 12, b, 17, d];
    const name = ['coalesce', ['get', 'name:latin'], ['get', 'name_en'], ['get', 'name:en'], ['get', 'name']];
    Map road(String id, List f, String col, List wd, [int minz = 5, Map extra = const {}]) => {
          'id': id, 'type': 'line', 'source': 'omt', 'source-layer': 'transportation', 'minzoom': minz, 'filter': f,
          'layout': {'line-cap': 'round', 'line-join': 'round'}, 'paint': {'line-color': col, 'line-width': wd, ...extra},
        };
    final s = {
      'version': 8,
      'glyphs': 'https://tiles.openfreemap.org/fonts/{fontstack}/{range}.pbf',
      'sources': {
        'omt': {'type': 'vector', 'url': 'https://tiles.openfreemap.org/planet', 'attribution': '© OpenFreeMap © OpenMapTiles © OpenStreetMap contributors'},
      },
      'layers': [
        {'id': 'bg', 'type': 'background', 'paint': {'background-color': c['bg']}},
        {'id': 'res', 'type': 'fill', 'source': 'omt', 'source-layer': 'landuse', 'filter': cls(['residential', 'suburb', 'neighbourhood', 'commercial', 'retail']), 'paint': {'fill-color': c['res']}},
        {'id': 'park', 'type': 'fill', 'source': 'omt', 'source-layer': 'park', 'paint': {'fill-color': c['park'], 'fill-opacity': 0.8}},
        {'id': 'wood', 'type': 'fill', 'source': 'omt', 'source-layer': 'landcover', 'filter': cls(['wood', 'grass']), 'paint': {'fill-color': c['park'], 'fill-opacity': 0.55}},
        {'id': 'water', 'type': 'fill', 'source': 'omt', 'source-layer': 'water', 'paint': {'fill-color': c['water']}},
        {'id': 'waterway', 'type': 'line', 'source': 'omt', 'source-layer': 'waterway', 'paint': {'line-color': c['water'], 'line-width': w(0.5, 1.2, 4)}},
        {'id': 'bld', 'type': 'fill', 'source': 'omt', 'source-layer': 'building', 'minzoom': 14, 'paint': {'fill-color': c['bld'], 'fill-opacity': ['interpolate', ['linear'], ['zoom'], 14, 0, 15, 1]}},
        road('path', cls(['path', 'track']), c['path']!, w(0.3, 0.6, 2.5), 13, {'line-dasharray': [2, 1.5]}),
        road('minor-c', cls(['minor', 'service']), c['minorC']!, w(0.5, 2.2, 13), 12),
        road('minor', cls(['minor', 'service']), c['minor']!, w(0.3, 1.4, 11), 12),
        road('major-c', cls(['primary', 'secondary', 'tertiary']), c['majorC']!, w(0.8, 4, 20), 7),
        road('major', cls(['primary', 'secondary', 'tertiary']), c['major']!, w(0.5, 2.8, 17), 7),
        road('trunk-c', cls(['trunk', 'motorway']), c['trunkC']!, w(1.4, 5.5, 23)),
        road('trunk', cls(['trunk', 'motorway']), c['trunk']!, w(1, 4, 19)),
        road('rail', cls(['rail', 'transit']), c['rail']!, w(0.6, 1.4, 3), 8),
        road('rail-x', cls(['rail', 'transit']), c['bg']!, w(0.3, 0.8, 2), 13, {'line-dasharray': [0.2, 3]}),
        {'id': 'bound', 'type': 'line', 'source': 'omt', 'source-layer': 'boundary', 'filter': ['<=', ['get', 'admin_level'], 4], 'paint': {'line-color': c['bound'], 'line-width': 1.2, 'line-dasharray': [3, 2]}},
        {'id': 'rname', 'type': 'symbol', 'source': 'omt', 'source-layer': 'transportation_name', 'minzoom': 13, 'layout': {'symbol-placement': 'line', 'text-field': name, 'text-font': ['Noto Sans Regular'], 'text-size': ['interpolate', ['linear'], ['zoom'], 13, 10.5, 17, 13.5], 'text-max-angle': 30}, 'paint': {'text-color': c['text2'], 'text-halo-color': c['halo'], 'text-halo-width': 1.6}},
        {'id': 'poi', 'type': 'symbol', 'source': 'omt', 'source-layer': 'poi', 'minzoom': 14, 'filter': ['any', cls(['railway', 'bus', 'college', 'hospital', 'temple', 'place_of_worship']), ['==', ['get', 'subclass'], 'university']], 'layout': {'text-field': name, 'text-font': ['Noto Sans Regular'], 'text-size': 12, 'text-max-width': 8, 'text-optional': true}, 'paint': {'text-color': c['poi'], 'text-halo-color': c['halo'], 'text-halo-width': 1.4}},
        {'id': 'village', 'type': 'symbol', 'source': 'omt', 'source-layer': 'place', 'minzoom': 11, 'filter': cls(['village', 'suburb', 'neighbourhood', 'hamlet', 'quarter']), 'layout': {'text-field': name, 'text-font': ['Noto Sans Regular'], 'text-size': ['interpolate', ['linear'], ['zoom'], 11, 10.5, 15, 13], 'text-max-width': 8}, 'paint': {'text-color': c['text2'], 'text-halo-color': c['halo'], 'text-halo-width': 1.4}},
        {'id': 'town', 'type': 'symbol', 'source': 'omt', 'source-layer': 'place', 'minzoom': 7, 'filter': cls(['town']), 'layout': {'text-field': name, 'text-font': ['Noto Sans Regular'], 'text-size': ['interpolate', ['linear'], ['zoom'], 7, 11, 12, 15]}, 'paint': {'text-color': c['text'], 'text-halo-color': c['halo'], 'text-halo-width': 1.6}},
        {'id': 'city', 'type': 'symbol', 'source': 'omt', 'source-layer': 'place', 'filter': cls(['city']), 'layout': {'text-field': name, 'text-font': ['Noto Sans Bold'], 'text-size': ['interpolate', ['linear'], ['zoom'], 5, 11, 12, 18]}, 'paint': {'text-color': c['text'], 'text-halo-color': c['halo'], 'text-halo-width': 1.8}},
      ],
    };
    return jsonEncode(s);
  }
}

ml.LatLng ll(LL p) => ml.LatLng(p.$1, p.$2);

class TMap extends StatelessWidget {
  final LL center;
  final double zoom;
  final double tilt, bearing;
  final void Function(ml.MapLibreMapController) onCreated;
  final VoidCallback? onStyle;
  final VoidCallback? onMoveStarted;
  final bool rotate;
  const TMap({super.key, required this.center, this.zoom = 13, this.tilt = 0, this.bearing = 0, required this.onCreated, this.onStyle, this.onMoveStarted, this.rotate = true});

  @override
  Widget build(BuildContext context) => ml.MapLibreMap(
        styleString: MapStyle.json(),
        initialCameraPosition: ml.CameraPosition(target: ll(center), zoom: zoom, tilt: tilt, bearing: bearing),
        onMapCreated: onCreated,
        onStyleLoadedCallback: onStyle,
        compassEnabled: false,
        logoEnabled: false,
        attributionButtonPosition: ml.AttributionButtonPosition.bottomLeft,
        attributionButtonMargins: const Point(8, 8),
        rotateGesturesEnabled: rotate,
        tiltGesturesEnabled: rotate,
        minMaxZoomPreference: const ml.MinMaxZoomPreference(4, 19),
        trackCameraPosition: true,
      );
}

/// Me-dot + helpers over a controller.
class MapKit {
  final ml.MapLibreMapController c;
  ml.Circle? _halo, _dot;
  ml.Line? _route;
  MapKit(this.c);

  Future<void> clear() async {
    _route = null;
    _halo = null;
    _dot = null;
    try {
      await c.clearLines();
      await c.clearCircles();
    } catch (_) {}
  }

  Future<void> me(LL p, {double accM = 0}) async {
    try {
      if (_dot == null) {
        _halo = await c.addCircle(ml.CircleOptions(geometry: ll(p), circleRadius: 22, circleColor: '#4285F4', circleOpacity: 0.18));
        _dot = await c.addCircle(ml.CircleOptions(geometry: ll(p), circleRadius: 8, circleColor: '#4285F4', circleStrokeColor: '#FFFFFF', circleStrokeWidth: 3));
      } else {
        await c.updateCircle(_halo!, ml.CircleOptions(geometry: ll(p)));
        await c.updateCircle(_dot!, ml.CircleOptions(geometry: ll(p)));
      }
    } catch (_) {}
  }

  Future<void> route(List<LL> pts, Color col, {double width = 6, bool casing = true}) async {
    try {
      if (_route != null) {
        await c.updateLine(_route!, ml.LineOptions(geometry: pts.map(ll).toList(), lineColor: C.hex(col)));
        return;
      }
      if (casing) await c.addLine(ml.LineOptions(geometry: pts.map(ll).toList(), lineColor: '#000000', lineOpacity: 0.3, lineWidth: width + 4, lineJoin: 'round'));
      _route = await c.addLine(ml.LineOptions(geometry: pts.map(ll).toList(), lineColor: C.hex(col), lineWidth: width, lineJoin: 'round'));
    } catch (_) {}
  }

  Future<void> pin(LL p, {Color? color, double r = 9}) async {
    try {
      await c.addCircle(ml.CircleOptions(geometry: ll(p), circleRadius: r, circleColor: C.hex(color ?? C.salmon), circleStrokeColor: '#FFFFFF', circleStrokeWidth: 3));
    } catch (_) {}
  }

  Future<void> fit(List<LL> pts, {double top = 120, double bottom = 340, double side = 60}) async {
    if (pts.isEmpty) return;
    var a = 90.0, b = -90.0, cc = 180.0, d = -180.0;
    for (final p in pts) {
      if (p.$1 < a) a = p.$1;
      if (p.$1 > b) b = p.$1;
      if (p.$2 < cc) cc = p.$2;
      if (p.$2 > d) d = p.$2;
    }
    if ((b - a).abs() < 0.002 && (d - cc).abs() < 0.002) {
      await c.animateCamera(ml.CameraUpdate.newLatLngZoom(ml.LatLng(a, cc), 15));
      return;
    }
    try {
      await c.animateCamera(ml.CameraUpdate.newLatLngBounds(ml.LatLngBounds(southwest: ml.LatLng(a, cc), northeast: ml.LatLng(b, d)), left: side, right: side, top: top, bottom: bottom));
    } catch (_) {}
  }

  Future<void> follow(LL p, {double? bearing, double zoom = 16.3, double tilt = 55}) async {
    try {
      await c.animateCamera(ml.CameraUpdate.newCameraPosition(ml.CameraPosition(target: ll(p), zoom: zoom, bearing: bearing ?? 0, tilt: tilt)), duration: const Duration(milliseconds: 900));
    } catch (_) {}
  }

  Future<void> center(LL p, {double? zoom}) async {
    try {
      await c.animateCamera(zoom == null ? ml.CameraUpdate.newLatLng(ll(p)) : ml.CameraUpdate.newLatLngZoom(ll(p), zoom));
    } catch (_) {}
  }
}

/// Round floating map button.
class MapBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String tip;
  const MapBtn(this.icon, this.onTap, {super.key, this.tip = ''});
  @override
  Widget build(BuildContext context) => Material(
        color: C.c2,
        shape: const CircleBorder(),
        elevation: 4,
        shadowColor: Colors.black54,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(width: 52, height: 52, child: Icon(icon, color: C.ink, size: 24, semanticLabel: tip)),
        ),
      );
}

/// Big speed bubble used on tracking / navigation screens.
class SpeedBubble extends StatelessWidget {
  final double kmh;
  const SpeedBubble(this.kmh, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        width: 66,
        height: 66,
        decoration: BoxDecoration(color: C.c1, shape: BoxShape.circle, border: Border.all(color: C.ton, width: 2), boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 12)]),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('${kmh.round()}', style: ts(22, w: FontWeight.w700, h: 1)),
          Text('km/h', style: ts(11, c: C.ink2)),
        ]),
      );
}
