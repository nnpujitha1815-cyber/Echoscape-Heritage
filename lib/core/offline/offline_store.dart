import 'dart:convert';

import 'package:echoscape_shared/echoscape_shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Represents a queued offline upload with idempotency key and exponential backoff.
class SyncQueueEntry {
  const SyncQueueEntry({
    required this.id,
    required this.kind, // 'memory' | 'vote' | 'visit'
    required this.idempotencyKey,
    required this.payload,
    required this.createdAt,
    this.retries = 0,
    this.nextRetryAt,
    this.lastError,
  });

  final String id;
  final String kind;
  final String idempotencyKey;
  final Map<String, dynamic> payload;
  final DateTime createdAt;
  final int retries;
  final DateTime? nextRetryAt;
  final String? lastError;

  bool get isReadyToRetry =>
      nextRetryAt == null || !nextRetryAt!.isAfter(DateTime.now().toUtc());

  SyncQueueEntry withRetryError(String error) {
    final nextRetries = retries + 1;
    final delaySeconds = (5 * (1 << nextRetries.clamp(0, 6))).clamp(5, 300);
    return SyncQueueEntry(
      id: id,
      kind: kind,
      idempotencyKey: idempotencyKey,
      payload: payload,
      createdAt: createdAt,
      retries: nextRetries,
      nextRetryAt: DateTime.now().toUtc().add(Duration(seconds: delaySeconds)),
      lastError: error,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind,
        'idempotency_key': idempotencyKey,
        'payload': payload,
        'created_at': createdAt.toUtc().toIso8601String(),
        'retries': retries,
        'next_retry_at': nextRetryAt?.toUtc().toIso8601String(),
        'last_error': lastError,
      };

  factory SyncQueueEntry.fromJson(Map<String, dynamic> json) => SyncQueueEntry(
        id: json['id'] as String,
        kind: json['kind'] as String,
        idempotencyKey: json['idempotency_key'] as String,
        payload: Map<String, dynamic>.from(json['payload'] as Map),
        createdAt: DateTime.parse(json['created_at'] as String),
        retries: (json['retries'] as num?)?.toInt() ?? 0,
        nextRetryAt: json['next_retry_at'] == null
            ? null
            : DateTime.tryParse(json['next_retry_at'] as String),
        lastError: json['last_error'] as String?,
      );
}

/// Cross-platform offline store persisting region packs, stories, consent-filtered
/// memories, heatmap snapshots, votes, visit counts, and the retry sync queue.
///
/// Matches the SQLite/Drift table schema documented in `drift_schema_reference.dart`.
class OfflineStore {
  static const _kPlaces = 'echoscape_pack_places';
  static const _kStories = 'echoscape_pack_stories';
  static const _kMemories = 'echoscape_pack_memories';
  static const _kHeatmap = 'echoscape_heatmap_snapshot';
  static const _kManifest = 'echoscape_pack_manifest';
  static const _kQueue = 'echoscape_sync_queue';
  static const _kVotes = 'echoscape_local_votes';
  static const _kVisits = 'echoscape_local_visits';

  Future<void> saveRegionPack(Map<String, dynamic> packJson) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kManifest, jsonEncode(packJson['manifest']));
    await prefs.setString(_kPlaces, jsonEncode(packJson['places'] ?? const []));
    await prefs.setString(_kStories, jsonEncode(packJson['stories'] ?? const []));
    await prefs.setString(_kMemories, jsonEncode(packJson['memories'] ?? const []));
    await prefs.setString(_kHeatmap, jsonEncode(packJson['scores_snapshot'] ?? const []));
  }

  Future<RegionPackManifest?> loadManifest() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kManifest);
    if (raw == null || raw.isEmpty) return null;
    return RegionPackManifest.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<List<HeritagePlace>> loadPlaces() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kPlaces);
    if (raw == null || raw.isEmpty) return const [];
    final list = jsonDecode(raw) as List;
    return list
        .whereType<Map<String, dynamic>>()
        .map(HeritagePlace.fromJson)
        .toList();
  }

  Future<void> savePlaces(List<HeritagePlace> places) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kPlaces,
      jsonEncode(places.map((p) => p.toJson()).toList()),
    );
  }

  Future<List<StoryItem>> loadStories({String? placeId}) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kStories);
    if (raw == null || raw.isEmpty) return const [];
    final list = (jsonDecode(raw) as List)
        .whereType<Map<String, dynamic>>()
        .map(StoryItem.fromJson)
        .toList();
    if (placeId == null) return list;
    return list.where((s) => s.placeId == placeId).toList();
  }

  Future<List<MemoryRecord>> loadMemories({String? placeId}) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kMemories);
    if (raw == null || raw.isEmpty) return const [];
    final list = (jsonDecode(raw) as List)
        .whereType<Map<String, dynamic>>()
        .map(MemoryRecord.fromJson)
        .toList();
    if (placeId == null) return list;
    return list.where((m) => m.placeId == placeId).toList();
  }

  Future<void> saveHeatmapSnapshot(List<HeatmapAreaItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kHeatmap,
      jsonEncode(items.map((i) => i.toGeoJsonFeature()).toList()),
    );
  }

  Future<List<HeatmapAreaItem>> loadHeatmapSnapshot() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kHeatmap);
    if (raw == null || raw.isEmpty) return const [];
    final list = jsonDecode(raw) as List;
    return list
        .whereType<Map<String, dynamic>>()
        .map(HeatmapAreaItem.fromGeoJsonFeature)
        .toList();
  }

  Future<List<SyncQueueEntry>> loadSyncQueue() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kQueue);
    if (raw == null || raw.isEmpty) return const [];
    final list = jsonDecode(raw) as List;
    return list
        .whereType<Map<String, dynamic>>()
        .map(SyncQueueEntry.fromJson)
        .toList();
  }

  Future<void> saveSyncQueue(List<SyncQueueEntry> entries) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kQueue,
      jsonEncode(entries.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> enqueue(SyncQueueEntry entry) async {
    final current = await loadSyncQueue();
    current.removeWhere((e) => e.idempotencyKey == entry.idempotencyKey);
    current.add(entry);
    await saveSyncQueue(current);
  }

  Future<void> dequeueById(String id) async {
    final current = await loadSyncQueue();
    current.removeWhere((e) => e.id == id);
    await saveSyncQueue(current);
  }

  Future<Set<String>> loadLocalVotes() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_kVotes) ?? const []).toSet();
  }

  Future<void> setLocalVote(String placeId, bool voted) async {
    final prefs = await SharedPreferences.getInstance();
    final votes = (prefs.getStringList(_kVotes) ?? const []).toSet();
    if (voted) {
      votes.add(placeId);
    } else {
      votes.remove(placeId);
    }
    await prefs.setStringList(_kVotes, votes.toList());
  }

  Future<void> incrementLocalVisit(String placeId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kVisits);
    final map = raw == null || raw.isEmpty
        ? <String, int>{}
        : Map<String, int>.from(jsonDecode(raw) as Map);
    map[placeId] = (map[placeId] ?? 0) + 1;
    await prefs.setString(_kVisits, jsonEncode(map));
  }

  Future<Map<String, int>> loadLocalVisits() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kVisits);
    if (raw == null || raw.isEmpty) return {};
    return Map<String, int>.from(jsonDecode(raw) as Map);
  }
}
