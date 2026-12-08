# misfitx's transit

Live Indian Railways trains and TGSRTC buses for Android, built for offline use. Flutter, GPL-3.0.

Two apps in one (long-press the mode button to switch), each with its own settings and look:

- **Trains** — the whole Indian Railways timetable is on the phone: train and station search (aliases and
  misspellings work), Plan trip by date, station boards, trains saved for a date, and *On my train*: GPS
  tracking along the route with no internet, a wake-up alarm before your stop, and live NTES running status
  when online (owner's builds only, see below).
- **Buses** — TGSRTC: live buses between two stops, full-day schedules, stop arrivals, GPS trip tracking, and
  Maps with offline districts (map + place search + car/walk directions with no signal).

Offline data (bus timetable, district routing and search packs) comes from
[misfitx-transit-data](https://github.com/siddhartha078/misfitx-transit-data).

## Build

Flutter 3.50.2 (Dart 3.14.2), Java 21, Android SDK 36/37, NDK from Flutter.

```sh
flutter pub get
flutter build apk --release --target-platform android-arm64
```

A build from this repository alone has no live train status (public stub in `packages/ntes_adapter`) and needs a
train timetable file: put one at `assets/tt/trains.tsv.gz` with `tool/build_train_db.py`.

### Owner's GitHub-release builds

1. Train timetable from Neo2308/indianrailways-gtfs (no licence stated, so never committed here):
   ```sh
   git clone --depth 1 https://github.com/Neo2308/indianrailways-gtfs ../indianrailways-gtfs
   python3 tool/build_train_db.py ../indianrailways-gtfs/gtfs/gtfs assets/tt/trains.tsv.gz --data-date 2025-11-09
   ```
2. Private NTES adapter next to this folder (`../ntes-adapter-private`), wired in by a git-ignored
   `pubspec_overrides.yaml`:
   ```yaml
   dependency_overrides:
     ntes_adapter:
       path: ../ntes-adapter-private
   ```
3. Signing: `android/key.properties` (git-ignored) with `storeFile`, `storePassword`, `keyAlias`, `keyPassword`.
   Without it the release build is signed with the debug key.

An F-Droid/IzzyOnDroid build would skip steps 1–2 and bundle the licence-clean 2017 timetable
(data.gov.in, GODL-India + DataMeet, CC0) instead, labelled "timetable as of 2017".

## Credits

© OpenStreetMap contributors · OpenFreeMap · OpenMapTiles · Valhalla · TGSRTC Open Data and
reclaim.city (github.com/reclaimchennai/tgsrtc, ODbL) · Neo2308/indianrailways-gtfs (owner's builds) ·
live status: NTES (CRIS).

misfitx's transit is an independent app. It is not affiliated with Indian Railways, IRCTC, CRIS/NTES,
TGSRTC or any government body.
