#!/usr/bin/env python3
"""Build the bundled train timetable (assets/tt/trains.tsv.gz) from Neo2308/indianrailways-gtfs.

The source feed has no licence, so this file is NOT committed anywhere: the owner's
GitHub-release builds fetch the feed and run this at build time (see README).
F-Droid / IzzyOnDroid builds would run it on the 2017 data.gov.in + DataMeet timetable instead.

usage: build_train_db.py <gtfs dir or .zip> <out trains.tsv.gz> [--data-date 2025-11-09] [--source "..."]
"""
import argparse, csv, datetime, gzip, io, os, re, sqlite3, sys, tempfile, zipfile

DOW = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']

# Same folding as lib/data/phon.dart: keep the two in step.
_PAIRS = [('ph', 'f'), ('bh', 'b'), ('dh', 'd'), ('th', 't'), ('kh', 'k'), ('gh', 'g'), ('jh', 'j'),
          ('sh', 's'), ('ch', 'C'), ('ck', 'k'), ('c', 'k'), ('C', 'c'), ('q', 'k'), ('x', 'ks'),
          ('w', 'v'), ('z', 'j'), ('y', 'i')]


def phon(s: str) -> str:
    s = re.sub(r'[^a-z]', '', s.lower())
    for a, b in _PAIRS:
        s = s.replace(a, b)
    if not s:
        return ''
    out = s[0]
    for ch in s[1:]:
        if ch in 'aeiouh':
            continue
        if out[-1] != ch:
            out += ch
    return out


def norm(s: str) -> str:
    return re.sub(r'[^A-Z0-9]', '', s.upper())


# Old names, short names and common spellings -> station code.
ALIASES = {
    'ALLAHABAD': 'PRYJ', 'PRAYAGRAJ': 'PRYJ', 'MUGHALSARAI': 'DDU', 'VIZAG': 'VSKP', 'VISAKHAPATNAM': 'VSKP',
    'WALTAIR': 'VSKP', 'BOMBAY': 'CSMT', 'VT': 'CSMT', 'VICTORIATERMINUS': 'CSMT', 'BOMBAYCENTRAL': 'MMCT',
    'MADRAS': 'MAS', 'CHENNAI': 'MAS', 'CALCUTTA': 'HWH', 'KOLKATA': 'HWH', 'HOWRAH': 'HWH', 'SEALDAH': 'SDAH',
    'BANGALORE': 'SBC', 'BENGALURU': 'SBC', 'MYSORE': 'MYS', 'TRIVANDRUM': 'TVC', 'COCHIN': 'ERS', 'KOCHI': 'ERS',
    'ERNAKULAM': 'ERS', 'GURGAON': 'GGN', 'GURUGRAM': 'GGN', 'DELHI': 'NDLS', 'NEWDELHI': 'NDLS',
    'HYDERABAD': 'HYB', 'HYD': 'HYB', 'NAMPALLY': 'HYB', 'SECUNDERABAD': 'SC', 'SECBAD': 'SC', 'KACHEGUDA': 'KCG',
    'WARANGAL': 'WL', 'KAZIPET': 'KZJ', 'KAZIPETJN': 'KZJ', 'HANAMKONDA': 'KZJ', 'HANUMAKONDA': 'KZJ',
    'CHERLAPALLY': 'CHZ', 'LINGAMPALLY': 'LPI', 'BEGUMPET': 'BMT', 'VIJAYAWADA': 'BZA', 'BEZAWADA': 'BZA',
    'TIRUPATI': 'TPTY', 'RENIGUNTA': 'RU', 'POONA': 'PUNE', 'BARODA': 'BRC', 'VADODARA': 'BRC',
    'BENARES': 'BSB', 'BANARAS': 'BSB', 'VARANASI': 'BSB', 'KASHI': 'BSBS', 'CAWNPORE': 'CNB', 'KANPUR': 'CNB',
    'LUCKNOW': 'LKO', 'PATNA': 'PNBE', 'BHUBANESWAR': 'BBS', 'PURI': 'PURI', 'GOA': 'MAO', 'MADGAON': 'MAO',
    'MARGAO': 'MAO', 'MANGALORE': 'MAQ', 'MANGALURU': 'MAQ', 'CALICUT': 'CLT', 'KOZHIKODE': 'CLT',
    'TRICHY': 'TPJ', 'TIRUCHIRAPPALLI': 'TPJ', 'TUTICORIN': 'TN', 'THOOTHUKUDI': 'TN', 'BELGAUM': 'BGM',
    'BELAGAVI': 'BGM', 'HUBLI': 'UBL', 'GULBARGA': 'KLBG', 'KALABURAGI': 'KLBG', 'NAGPUR': 'NGP',
    'BHOPAL': 'BPL', 'JAIPUR': 'JP', 'AHMEDABAD': 'ADI', 'AMDAVAD': 'ADI', 'GUWAHATI': 'GHY', 'GAUHATI': 'GHY',
    'RANCHI': 'RNC', 'RAIPUR': 'R', 'CHANDIGARH': 'CDG', 'AMRITSAR': 'ASR', 'JAMMU': 'JAT', 'JAMMUTAWI': 'JAT',
    'KATRA': 'SVDK', 'VAISHNODEVI': 'SVDK', 'HARIDWAR': 'HW', 'DEHRADUN': 'DDN', 'AGRA': 'AGC',
    'MATHURA': 'MTJ', 'GWALIOR': 'GWL', 'JHANSI': 'VGLJ', 'VIRANGANALAKSHMIBAI': 'VGLJ', 'NIZAMUDDIN': 'NZM',
    'ANANDVIHAR': 'ANVT', 'OLDDELHI': 'DLI', 'KHAMMAM': 'KMT', 'KARIMNAGAR': 'KRMR', 'NIZAMABAD': 'NZB',
    'RAMAGUNDAM': 'RDM', 'MANCHERIAL': 'MCI', 'NALGONDA': 'NLDA', 'MAHABUBNAGAR': 'MBNR', 'BHADRACHALAM': 'BDCR',
    'BHADRACHALAMROAD': 'BDCR', 'KOTHAGUDEM': 'BDCR', 'ADILABAD': 'ADB', 'GUNTUR': 'GNT', 'NELLORE': 'NLR',
    'RAJAHMUNDRY': 'RJY', 'RAJAMAHENDRAVARAM': 'RJY', 'KAKINADA': 'COA', 'KURNOOL': 'KRNT',
}


def read_gtfs(src):
    if os.path.isdir(src):
        op = lambda n: open(os.path.join(src, n), encoding='utf-8-sig', newline='')
    else:
        z = zipfile.ZipFile(src)
        names = {os.path.basename(n): n for n in z.namelist()}
        op = lambda n: io.TextIOWrapper(z.open(names[n]), encoding='utf-8-sig', newline='')
    return op


def hms(t):
    h, m, *_ = t.split(':')
    return int(h) * 60 + int(m)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('src')
    ap.add_argument('out')
    ap.add_argument('--data-date', default='2025-11-09', help='when the source data was collected (shown in the disclaimer)')
    ap.add_argument('--source', default='Neo2308/indianrailways-gtfs')
    ap.add_argument('--max-age-days', type=int, default=400)
    a = ap.parse_args()
    op = read_gtfs(a.src)

    stops = {r['stop_id']: r for r in csv.DictReader(op('stops.txt'))}
    routes = {r['route_id']: r for r in csv.DictReader(op('routes.txt'))}
    trips = {}
    for r in csv.DictReader(op('trips.txt')):
        days, dates = r['service_id'].split('_')
        s, e = dates.split('-')
        mask = 0
        for d in days.split('-'):
            if d in DOW:
                mask |= 1 << DOW.index(d)
        trips[r['trip_id']] = (r, mask, int(s), int(e))
    st = {}
    for r in csv.DictReader(op('stop_times.txt')):
        st.setdefault(r['trip_id'], []).append(r)

    # collect trains and their halts
    tlist = []
    ntr = {}
    for tid, (r, mask, vf, vt) in trips.items():
        rows = sorted(st.get(tid, []), key=lambda x: int(x['stop_sequence']))
        no = routes.get(r['route_id'], {}).get('route_short_name') or tid
        name = routes.get(r['route_id'], {}).get('route_long_name') or no
        seen = set()
        out = []
        for x in rows:
            c = x['stop_id']
            if c in seen or c not in stops:  # loop trains: keep the first visit only
                continue
            seen.add(c)
            out.append((c, hms(x['arrival_time']), hms(x['departure_time']), int(float(x['shape_dist_traveled'] or 0))))
        if len(out) < 2:
            continue
        tlist.append((no, name, mask, vf, vt, out))
        for o in out:
            ntr[o[0]] = ntr.get(o[0], 0) + 1
    tlist.sort(key=lambda t: t[0])

    # Compact text, gzip'd into the APK. The app turns it into SQLite once (lib/data/tt.dart):
    #   M <k> <v>                                   meta
    #   S <code> <name> <lat> <lon> <ntrains>       station; its id = line order (1-based)
    #   A <alias> <code>                            alias (normalised A-Z0-9)
    #   T <no> <name> <src id> <dst id> <days> <valid_from> <valid_to> <halts>
    #       halts = sid,arrΔ,halt,kmΔ;…   arrΔ = arrival − previous departure, halt = dep − arr (minutes)
    #       days bit 0 = Sunday … bit 6 = Saturday; minutes count from 00:00 of the day the train leaves its origin
    sid = {}
    lines = []
    built = datetime.date.today().isoformat()
    meta = {'data_date': a.data_date, 'source': a.source, 'built': built, 'schema': '2'}
    order = sorted(ntr, key=lambda c: -ntr[c])
    seen_no = set()
    nst = 0
    tl = []
    for no, name, mask, vf, vt, out in tlist:
        if no in seen_no:
            continue
        seen_no.add(no)
        tl.append((no, name, mask, vf, vt, out))
        nst += len(out)
    meta.update(trains=str(len(tl)), stations=str(len(order)), stops=str(nst))
    for k, v in meta.items():
        lines.append(f'M\t{k}\t{v}')
    for c in order:
        s_ = stops[c]
        sid[c] = len(sid) + 1
        la = f"{float(s_['stop_lat']):.5f}" if s_['stop_lat'] else ''
        lo = f"{float(s_['stop_lon']):.5f}" if s_['stop_lon'] else ''
        lines.append(f"S\t{c}\t{s_['stop_name'].strip()}\t{la}\t{lo}\t{ntr[c]}")
    na = 0
    for al, c in ALIASES.items():
        if c in sid:
            lines.append(f'A\t{norm(al)}\t{c}')
            na += 1
    for no, name, mask, vf, vt, out in tl:
        pa = pk = 0
        parts = []
        for c, ar, dp, km in out:
            parts.append(f'{sid[c]},{ar - pa},{dp - ar},{km - pk}')
            pa, pk = dp, km
        lines.append(f"T\t{no}\t{name}\t{sid[out[0][0]]}\t{sid[out[-1][0]]}\t{mask}\t{vf}\t{vt}\t{';'.join(parts)}")
    raw = ('\n'.join(lines) + '\n').encode()
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    with open(a.out, 'wb') as f:
        f.write(gzip.compress(raw, 9, mtime=0))
    age = (datetime.date.today() - datetime.date.fromisoformat(a.data_date)).days
    print(f"trains={len(tl)} stations={len(order)} stops={nst} aliases={na} raw={len(raw)/1e6:.1f} MB gz={os.path.getsize(a.out)/1e6:.2f} MB")
    if age > a.max_age_days:
        print(f'WARNING: timetable data is {age} days old ({a.data_date}). Check for a newer feed.', file=sys.stderr)


if __name__ == '__main__':
    main()
