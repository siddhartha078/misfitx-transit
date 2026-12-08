import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:misfitx_transit/data/db.dart';
import 'package:misfitx_transit/data/phon.dart';
import 'package:misfitx_transit/data/route.dart';
import 'package:misfitx_transit/data/tt.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  final tmp = Directory.systemTemp.createTempSync('tt');
  setUpAll(() {
    final t = '${tmp.path}/trains.db', b = '${tmp.path}/bus.db';
    buildTrainsDb((File('assets/tt/trains.tsv.gz').readAsBytesSync(), t));
    Dbs.trains = sqlite3.open(t);
    buildBusDb((File('test/bus_sample.tsv.gz').readAsBytesSync(), b, 'test'));
    Dbs.bus = sqlite3.open(b);
  });

  test('phonetic folding', () {
    expect(phon('secundrabad'), phon('Secunderabad'));
    expect(phon('vijaywada'), phon('Vijayawada'));
    expect(phon('qazipet'), phon('Kazipet'));
  });

  test('train timetable', () async {
    final t = await TT.trains();
    expect(t.length, greaterThan(10000));
    final s = await TT.sched('12723');
    expect(s.first[0], 'HYB');
    expect(s.last[0], 'NDLS');
    expect(s.firstWhere((x) => x[0] == 'KZJ')[3], 142);
    expect(TT.dataDate, isNotEmpty);
  });

  test('plan trip KZJ -> SC', () {
    final r = TT.between('KZJ', 'SC');
    expect(r.length, greaterThan(20));
    expect(r.any((x) => x[0] == '12724'), isTrue);
  });

  test('station search ranking', () {
    expect(TT.searchStations('SC').first, 'SC');
    expect(TT.searchStations('secundrabad').first, 'SC');
    expect(TT.searchStations('secunderabad').first, 'SC');
    expect(TT.searchStations('hyd').first, 'HYB');
    expect(TT.searchStations('vizag').first, 'VSKP');
    expect(TT.searchStations('allahabad').first, 'PRYJ');
    expect(TT.searchStations('kazipet').first, 'KZJ');
  });

  test('bus pairs', () async {
    final p = await TT.busPairs('HANAMKONDA', 'KARIMNAGAR');
    expect(p, isNotEmpty);
    expect(await TT.placeCoord('JBS'), isNotNull);
  });

  test('google maps links', () {
    final p = GLink.parse('https://www.google.com/maps/place/NIT+Warangal/@17.9837,79.5306,15z');
    expect(p!.name, 'NIT Warangal');
    expect(p.lat, closeTo(17.9837, 1e-6));
  });
}
