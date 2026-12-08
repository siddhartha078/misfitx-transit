/// Public stub of the live Indian Railways (NTES) adapter.
///
/// The real adapter is private and is not in this repository. The owner's GitHub-release builds
/// swap it in with a `pubspec_overrides.yaml` (git-ignored) that points `ntes_adapter` at the
/// private copy. Builds from this repository (and any F-Droid/IzzyOnDroid build) have no live
/// train status: timetables, Plan trip, station boards from the timetable and In-train GPS
/// tracking all still work.
library;

/// Whether this build can fetch live running status.
const bool ntesAvailable = false;

/// [op]: find, instances, live, schedule, board, between. Returns NTES's decoded JSON.
Future<Map<String, dynamic>> ntesRequest(String op, Map<String, String> args) async =>
    throw UnsupportedError('Live train status is not part of this build.');
