import 'dart:convert';

import 'package:echoscape_shared/echoscape_shared.dart';
import 'package:flutter/services.dart' show rootBundle;

class ProvenanceDataset {
  const ProvenanceDataset({
    required this.id,
    required this.name,
    required this.source,
    required this.license,
    required this.fetchedAt,
    required this.recordCount,
    required this.feedsScores,
    required this.dataType,
  });

  final String id;
  final String name;
  final String source;
  final String license;
  final String fetchedAt;
  final int recordCount;
  final List<String> feedsScores;
  final String dataType; // 'REAL' | 'DEMO SCENARIO' | 'TEMPLATE'

  factory ProvenanceDataset.fromJson(Map<String, dynamic> json) =>
      ProvenanceDataset(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        source: json['source'] as String? ?? '',
        license: json['license'] as String? ?? '',
        fetchedAt: json['fetched_at'] as String? ?? '',
        recordCount: (json['record_count'] as num?)?.toInt() ?? 0,
        feedsScores:
            (json['feeds_scores'] as List?)?.whereType<String>().toList() ??
                const [],
        dataType: json['data_type'] as String? ?? 'REAL',
      );
}

class BundledSnapshotData {
  const BundledSnapshotData({
    required this.snapshotDate,
    required this.pilotRegion,
    required this.realPlaces,
    required this.realStories,
    required this.demoMemories,
    required this.placeScenarios,
    required this.datasets,
  });

  final DateTime snapshotDate;
  final String pilotRegion;
  final List<HeritagePlace> realPlaces;
  final List<StoryItem> realStories;
  final List<MemoryRecord> demoMemories;
  final Map<String, Map<String, dynamic>> placeScenarios;
  final List<ProvenanceDataset> datasets;

  static Future<BundledSnapshotData> load() async {
    final placesRaw =
        await rootBundle.loadString('assets/data/real_places_snapshot.json');
    final storiesRaw =
        await rootBundle.loadString('assets/data/real_stories_snapshot.json');
    final demoRaw =
        await rootBundle.loadString('assets/data/demo_scenario.json');
    final provRaw =
        await rootBundle.loadString('assets/data/provenance_manifest.json');

    final realPlaces = (jsonDecode(placesRaw) as List)
        .whereType<Map<String, dynamic>>()
        .map(HeritagePlace.fromJson)
        .toList();

    final realStories = (jsonDecode(storiesRaw) as List)
        .whereType<Map<String, dynamic>>()
        .map(StoryItem.fromJson)
        .toList();

    final demoJson = jsonDecode(demoRaw) as Map<String, dynamic>;
    final scenariosRaw =
        demoJson['place_scenarios'] as Map<String, dynamic>? ?? {};
    final placeScenarios = <String, Map<String, dynamic>>{
      for (final entry in scenariosRaw.entries)
        entry.key: Map<String, dynamic>.from(entry.value as Map),
    };

    final placeIdByName = <String, String>{
      for (final p in realPlaces) p.name: p.id,
    };

    final demoMemories = <MemoryRecord>[];
    for (final rawMem in (demoJson['memories'] as List? ?? const [])) {
      final m = Map<String, dynamic>.from(rawMem as Map);
      final placeName = m['place_name'] as String? ?? '';
      final placeId = placeIdByName[placeName] ?? placeName;
      demoMemories.add(MemoryRecord(
        id: m['id'] as String,
        placeId: placeId,
        ownerId: m['owner_id'] as String? ?? 'u-citizen',
        ownerDisplayName: m['owner_display_name'] as String?,
        textOriginal: m['text_original'] as String? ?? '',
        textEn: m['text_en'] as String?,
        language: m['language'] as String? ?? 'en-IN',
        generation: m['generation'] as String?,
        visibility: MemoryVisibility.fromWire(m['visibility'] as String?),
        sensitive: m['sensitive'] as bool? ?? false,
        sensitiveCategories: (m['sensitive_categories'] as List?)
                ?.whereType<String>()
                .toList() ??
            const [],
        consentRequired: m['consent_required'] as bool? ?? false,
        consentConfirmed: m['consent_confirmed'] as bool? ?? true,
        namedPeople:
            (m['named_people'] as List?)?.whereType<String>().toList() ??
                const [],
        status: MemoryStatus.fromWire(m['status'] as String?),
        idempotencyKey: 'demo-${m['id']}',
        createdAt: DateTime.utc(2026, 12, 1),
      ));
    }

    final provJson = jsonDecode(provRaw) as Map<String, dynamic>;
    final snapshotDate =
        DateTime.tryParse(provJson['snapshot_date'] as String? ?? '') ??
            DateTime.utc(2026, 12, 19);
    final datasets = (provJson['datasets'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(ProvenanceDataset.fromJson)
        .toList();

    return BundledSnapshotData(
      snapshotDate: snapshotDate,
      pilotRegion: provJson['pilot_region'] as String? ??
          'Charminar Old City, Hyderabad',
      realPlaces: realPlaces,
      realStories: realStories,
      demoMemories: demoMemories,
      placeScenarios: placeScenarios,
      datasets: datasets,
    );
  }
}
