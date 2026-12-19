import 'package:echoscape_shared/echoscape_shared.dart';

/// Privacy-preserving proximity visit counter.
///
/// Tracks dwell start per place inside 100 m; after 2 minutes records ONLY
/// an incremented visit count — no raw location trail is ever stored or uploaded.
class VisitTracker {
  final Map<String, DateTime> _enteredAt = {};
  final Set<String> _countedThisSession = {};

  /// Returns place IDs that have satisfied >= 2 min within 100 m.
  List<String> evaluateProximity({
    required double currentLat,
    required double currentLon,
    required List<HeritagePlace> places,
    DateTime? now,
  }) {
    final ts = now ?? DateTime.now().toUtc();
    final newlyCounted = <String>[];

    for (final place in places) {
      if (_countedThisSession.contains(place.id)) continue;
      final dist = haversineDistanceMeters(
        currentLat,
        currentLon,
        place.lat,
        place.lon,
      );
      if (dist <= visitRadiusMeters) {
        final entered = _enteredAt.putIfAbsent(place.id, () => ts);
        if (ts.difference(entered) >= visitMinDuration) {
          _countedThisSession.add(place.id);
          newlyCounted.add(place.id);
        }
      } else {
        _enteredAt.remove(place.id);
      }
    }
    return newlyCounted;
  }
}
