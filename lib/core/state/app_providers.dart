import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:echoscape_shared/echoscape_shared.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../offline/bundled_snapshot_loader.dart';
import '../offline/offline_store.dart';
import '../services/api_client.dart';
import '../services/slm_service.dart';
import '../services/tts_service.dart';
import '../settings/app_settings.dart';

final offlineStoreProvider = Provider<OfflineStore>((ref) => OfflineStore());
final ttsServiceProvider = Provider<TtsService>((ref) => TtsService());
final slmServiceProvider = Provider<SlmService>((ref) => SlmService());

final apiClientProvider = Provider<ApiClient>((ref) {
  final baseUrl = ref.watch(appSettingsProvider.select((s) => s.apiBaseUrl));
  return ApiClient(baseUrl: baseUrl);
});

final bundledSnapshotProvider = FutureProvider<BundledSnapshotData>((ref) async {
  return BundledSnapshotData.load();
});

final connectivityOnlineProvider = StreamProvider<bool>((ref) async* {
  final simulatedOffline =
      ref.watch(appSettingsProvider.select((s) => s.offlineModeSimulated));
  if (simulatedOffline) {
    yield false;
    return;
  }
  final connectivity = Connectivity();
  final initial = await connectivity.checkConnectivity();
  yield !initial.contains(ConnectivityResult.none);
  await for (final results in connectivity.onConnectivityChanged) {
    yield !results.contains(ConnectivityResult.none);
  }
});

class AuthState {
  const AuthState({
    this.user,
    this.loading = false,
    this.error,
  });

  final AppUser? user;
  final bool loading;
  final String? error;

  bool get isLoggedIn => user != null;
}

class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier(this._api) : super(const AuthState()) {
    restore();
  }

  final ApiClient _api;

  Future<void> restore() async {
    state = const AuthState(loading: true);
    await _api.loadTokens();
    final user = await _api.fetchMe();
    state = AuthState(user: user);
  }

  Future<bool> login(String email, String password) async {
    state = const AuthState(loading: true);
    try {
      final res = await _api.login(email, password);
      state = AuthState(user: res.user);
      return true;
    } catch (_) {
      // Offline demo role login fallback
      final offlineUser = _offlineDemoUserForEmail(email);
      if (offlineUser != null) {
        state = AuthState(user: offlineUser);
        return true;
      }
      state = const AuthState(error: 'Sign-in failed.');
      return false;
    }
  }

  void switchDemoRole(UserRole role) {
    final email = switch (role) {
      UserRole.citizen => 'citizen@echoscape.local',
      UserRole.contributor => 'contributor@echoscape.local',
      UserRole.moderator => 'moderator@echoscape.local',
      UserRole.orgAdmin => 'admin@echoscape.local',
      UserRole.orgViewer => 'viewer@echoscape.local',
    };
    state = AuthState(user: _offlineDemoUserForEmail(email));
  }

  AppUser? _offlineDemoUserForEmail(String email) {
    final now = DateTime.utc(2026, 12, 19);
    return switch (email.trim().toLowerCase()) {
      'citizen@echoscape.local' => AppUser(
          id: 'u-citizen',
          email: email,
          displayName: 'Citizen Explorer',
          role: UserRole.citizen,
          createdAt: now,
        ),
      'contributor@echoscape.local' => AppUser(
          id: 'u-contributor',
          email: email,
          displayName: 'Community Storyteller',
          role: UserRole.contributor,
          createdAt: now,
        ),
      'moderator@echoscape.local' => AppUser(
          id: 'u-moderator',
          email: email,
          displayName: 'Archive Moderator',
          role: UserRole.moderator,
          orgId: 'org-intach-hyd',
          createdAt: now,
        ),
      'admin@echoscape.local' => AppUser(
          id: 'u-admin',
          email: email,
          displayName: 'INTACH Org Admin',
          role: UserRole.orgAdmin,
          orgId: 'org-intach-hyd',
          createdAt: now,
        ),
      'viewer@echoscape.local' => AppUser(
          id: 'u-viewer',
          email: email,
          displayName: 'GHMC Municipal Viewer',
          role: UserRole.orgViewer,
          orgId: 'org-ghmc',
          createdAt: now,
        ),
      _ => null,
    };
  }

  Future<void> logout() async {
    await _api.clearTokens();
    state = const AuthState();
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>(
  (ref) => AuthNotifier(ref.watch(apiClientProvider)),
);

final syncQueueProvider =
    StateNotifierProvider<SyncQueueNotifier, List<SyncQueueEntry>>(
  (ref) => SyncQueueNotifier(
    ref.watch(offlineStoreProvider),
    ref.watch(apiClientProvider),
  ),
);

class SyncQueueNotifier extends StateNotifier<List<SyncQueueEntry>> {
  SyncQueueNotifier(this._store, this._api) : super(const []) {
    refresh();
  }

  final OfflineStore _store;
  final ApiClient _api;
  static const _uuid = Uuid();

  Future<void> refresh() async {
    state = await _store.loadSyncQueue();
  }

  Future<void> enqueueMemory({
    required String placeId,
    required String locale,
    required String visibility,
    required String text,
    String? generation,
    String? audioBase64,
  }) async {
    final key = _uuid.v4();
    await _store.enqueue(SyncQueueEntry(
      id: 'q-${_uuid.v4()}',
      kind: 'memory',
      idempotencyKey: key,
      payload: {
        'place_id': placeId,
        'locale': locale,
        'visibility': visibility,
        'text': text,
        if (generation != null && generation.isNotEmpty)
          'generation': generation,
        if (audioBase64 != null && audioBase64.isNotEmpty)
          'audio_base64': audioBase64,
      },
      createdAt: DateTime.now().toUtc(),
    ));
    await refresh();
  }

  Future<void> enqueueVote(String placeId) async {
    await _store.enqueue(SyncQueueEntry(
      id: 'q-${_uuid.v4()}',
      kind: 'vote',
      idempotencyKey: 'vote-$placeId-${DateTime.now().millisecondsSinceEpoch}',
      payload: {'place_id': placeId},
      createdAt: DateTime.now().toUtc(),
    ));
    await refresh();
  }

  Future<int> flushQueue() async {
    final queue = await _store.loadSyncQueue();
    final remaining = <SyncQueueEntry>[];
    var synced = 0;

    for (final entry in queue) {
      if (!entry.isReadyToRetry) {
        remaining.add(entry);
        continue;
      }
      try {
        if (entry.kind == 'memory') {
          await _api.uploadMemory(
            placeId: entry.payload['place_id'] as String,
            locale: entry.payload['locale'] as String? ?? 'en',
            visibility: entry.payload['visibility'] as String? ?? 'public',
            text: entry.payload['text'] as String? ?? '',
            generation: entry.payload['generation'] as String?,
            audioBase64: entry.payload['audio_base64'] as String?,
            idempotencyKey: entry.idempotencyKey,
          );
          synced++;
        } else if (entry.kind == 'vote') {
          await _api.toggleVote(entry.payload['place_id'] as String);
          synced++;
        } else if (entry.kind == 'visit') {
          await _api.recordVisit(entry.payload['place_id'] as String);
          synced++;
        }
      } catch (e) {
        remaining.add(entry.withRetryError(e.toString()));
      }
    }

    await _store.saveSyncQueue(remaining);
    state = remaining;
    return synced;
  }
}

/// Stand-here simulator coordinates (defaults to Charminar).
final selectedLatLonProvider = StateProvider<({double lat, double lon, String label})>(
  (ref) => (lat: 17.3616, lon: 78.4747, label: 'Charminar'),
);

/// Local municipal CSV overrides imported in-app (replaces DEMO SCENARIO with REAL).
final municipalOverridesProvider =
    StateProvider<Map<String, PlaceSignals>>((ref) => const {});

/// Locally confirmed consent IDs in offline/demo mode.
final localConsentConfirmedProvider =
    StateProvider<Set<String>>((ref) => const {});

/// Locally voted place IDs in offline/demo mode.
final localVotedPlacesProvider =
    StateProvider<Set<String>>((ref) => const {});

/// Whether current data is live from API or from the bundled snapshot.
final dataSourceStatusProvider = StateProvider<({bool isLive, DateTime? snapshotDate})>(
  (ref) => (isLive: false, snapshotDate: DateTime.utc(2026, 12, 19)),
);

/// Places bundle combining real snapshot/live places with optional DEMO SCENARIO signals.
final placesProvider = FutureProvider<
    ({
      List<HeritagePlace> places,
      bool isLive,
      DateTime snapshotDate,
      Map<String, bool> placeHasDemoSignals,
    })>((ref) async {
  final settings = ref.watch(appSettingsProvider);
  final api = ref.watch(apiClientProvider);
  final coords = ref.watch(selectedLatLonProvider);
  final snapshot = await ref.watch(bundledSnapshotProvider.future);
  final overrides = ref.watch(municipalOverridesProvider);
  final localVotes = ref.watch(localVotedPlacesProvider);

  List<HeritagePlace> basePlaces = snapshot.realPlaces;
  var isLive = false;

  if (!settings.offlineModeSimulated) {
    try {
      final remote = await api.fetchNearbyPlaces(
        lat: coords.lat,
        lon: coords.lon,
        radius: 6000,
      );
      if (remote.isNotEmpty) {
        basePlaces = remote;
        isLive = true;
      }
    } catch (_) {
      // Fall back cleanly to bundled snapshot.
    }
  }

  final demoFlags = <String, bool>{};
  final merged = <HeritagePlace>[];

  for (final place in basePlaces) {
    final dist = haversineDistanceMeters(coords.lat, coords.lon, place.lat, place.lon);
    final scenario = snapshot.placeScenarios[place.name];
    final municipalOverride = overrides[place.id] ?? overrides[place.name];
    final placeDemoMems = settings.showDemoScenario
        ? snapshot.demoMemories
            .where((m) => m.placeId == place.id || m.placeId == place.name)
            .toList()
        : const <MemoryRecord>[];

    PlaceSignals? signals = place.signals;
    var hasDemo = false;

    if (municipalOverride != null) {
      signals = PlaceSignals(
        placeId: place.id,
        buildingAgeYears:
            municipalOverride.buildingAgeYears ?? place.signals?.buildingAgeYears,
        demolitionPermits: municipalOverride.demolitionPermits,
        redevelopmentPlan: municipalOverride.redevelopmentPlan,
        structuralCondition: municipalOverride.structuralCondition,
        floodExposure: municipalOverride.floodExposure,
        urbanPressure: municipalOverride.urbanPressure,
        datasetSource: municipalOverride.datasetSource,
        updatedAt: municipalOverride.updatedAt,
      );
      hasDemo = false;
    } else if (settings.showDemoScenario && scenario != null) {
      hasDemo = true;
      signals = PlaceSignals(
        placeId: place.id,
        buildingAgeYears: place.signals?.buildingAgeYears,
        demolitionPermits: (scenario['demolition_permits'] as num?)?.toInt(),
        redevelopmentPlan: (scenario['redevelopment_plan'] as num?)?.toDouble(),
        structuralCondition:
            (scenario['structural_condition'] as num?)?.toDouble(),
        floodExposure: (scenario['flood_exposure'] as num?)?.toDouble(),
        urbanPressure: (scenario['urban_pressure'] as num?)?.toDouble(),
        datasetSource: 'DEMO SCENARIO (pilot municipal estimate)',
        updatedAt: snapshot.snapshotDate,
      );
    }

    final memCount = settings.showDemoScenario && placeDemoMems.isNotEmpty
        ? placeDemoMems.length
        : place.memoriesCount;
    final genCount = settings.showDemoScenario && placeDemoMems.isNotEmpty
        ? placeDemoMems
            .map((m) => m.generation)
            .whereType<String>()
            .toSet()
            .length
        : place.generationsCount;
    final langCount = settings.showDemoScenario && placeDemoMems.isNotEmpty
        ? placeDemoMems.map((m) => m.language).toSet().length
        : place.languagesCount;
    final extraVote = localVotes.contains(place.id) ? 1 : 0;
    final visits = settings.showDemoScenario && scenario != null
        ? ((scenario['visits_count'] as num?)?.toInt() ?? place.visitsCount)
        : place.visitsCount;
    final votes = (settings.showDemoScenario && scenario != null
            ? ((scenario['votes_count'] as num?)?.toInt() ?? place.votesCount)
            : place.votesCount) +
        extraVote;

    demoFlags[place.id] = hasDemo;
    merged.add(HeritagePlace(
      id: place.id,
      name: place.name,
      lat: place.lat,
      lon: place.lon,
      geohash: place.geohash,
      osmId: place.osmId,
      wikidataId: place.wikidataId,
      ward: place.ward,
      source: place.source,
      license: place.license,
      inceptionYear: place.inceptionYear,
      demolitionYear: place.demolitionYear,
      summary: place.summary,
      imageUrl: place.imageUrl,
      historicImageUrl: place.historicImageUrl,
      distanceMeters: double.parse(dist.toStringAsFixed(0)),
      signals: signals,
      memoriesCount: memCount,
      generationsCount: genCount,
      languagesCount: langCount,
      visitsCount: visits,
      votesCount: votes,
      userVoted: place.userVoted || localVotes.contains(place.id),
    ));
  }

  merged.sort(
      (a, b) => (a.distanceMeters ?? 0).compareTo(b.distanceMeters ?? 0));

  return (
    places: merged,
    isLive: isLive,
    snapshotDate: snapshot.snapshotDate,
    placeHasDemoSignals: demoFlags,
  );
});

final heatmapWeightsProvider =
    StateProvider<ScoreWeights>((ref) => const ScoreWeights());

final heatmapFilterZoneProvider = StateProvider<String?>((ref) => null);
final heatmapFilterWardProvider = StateProvider<String?>((ref) => null);
final heatmapFilterLanguageProvider = StateProvider<String?>((ref) => null);

/// Computes heatmap locally from active places + weights + filters so it works
/// identically online and in simulated Offline Mode, with instant slider recomputation.
final heatmapProvider = FutureProvider<
    ({
      List<HeatmapAreaItem> items,
      DateTime lastUpdated,
      bool isLive,
      Map<String, bool> demoSignalFlags,
    })>((ref) async {
  final bundle = await ref.watch(placesProvider.future);
  final snapshot = await ref.watch(bundledSnapshotProvider.future);
  final settings = ref.watch(appSettingsProvider);
  final weights = ref.watch(heatmapWeightsProvider);
  final zoneFilter = ref.watch(heatmapFilterZoneProvider);
  final wardFilter = ref.watch(heatmapFilterWardProvider);
  final langFilter = ref.watch(heatmapFilterLanguageProvider);

  final items = <HeatmapAreaItem>[];
  for (final place in bundle.places) {
    if (wardFilter != null &&
        wardFilter.isNotEmpty &&
        (place.ward ?? '').toLowerCase() != wardFilter.toLowerCase()) {
      continue;
    }

    final placeMems = settings.showDemoScenario
        ? snapshot.demoMemories
            .where((m) => m.placeId == place.id || m.placeId == place.name)
            .toList()
        : const <MemoryRecord>[];

    final langs = placeMems.map((m) => m.language).toSet().toList()..sort();
    final gens = placeMems
        .map((m) => m.generation)
        .whereType<String>()
        .toSet()
        .toList()
      ..sort();

    if (langFilter != null &&
        langFilter.isNotEmpty &&
        !langs.contains(langFilter)) {
      continue;
    }

    final score = computeHeritageScore(
      risk: place.signals?.toRiskInput() ?? const RiskInput(),
      cultural: CulturalInput(
        memoriesCount: place.memoriesCount,
        generationsCount: place.generationsCount,
        languagesCount: place.languagesCount,
        visitsCount: place.visitsCount,
        votesCount: place.votesCount,
      ),
      weights: weights,
    );

    if (zoneFilter != null &&
        zoneFilter.isNotEmpty &&
        score.zone.wire != zoneFilter.toLowerCase()) {
      continue;
    }

    items.add(HeatmapAreaItem(
      place: place,
      score: score,
      lastUpdated: place.signals?.updatedAt ?? bundle.snapshotDate,
      dataSources: [
        place.source,
        if (place.signals?.datasetSource != null) place.signals!.datasetSource!,
      ],
      languages: langs,
      generations: gens,
    ));
  }

  items.sort((a, b) => b.score.priority.compareTo(a.score.priority));
  return (
    items: items,
    lastUpdated: bundle.snapshotDate,
    isLive: bundle.isLive,
    demoSignalFlags: bundle.placeHasDemoSignals,
  );
});

final alertsProvider = FutureProvider<List<VanishingAlert>>((ref) async {
  final heatmap = await ref.watch(heatmapProvider.future);
  return heatmap.items
      .where((i) => i.score.riskScore >= 60.0 && i.place.memoriesCount <= 5)
      .map((i) => VanishingAlert(
            placeId: i.place.id,
            placeName: i.place.name,
            ward: i.place.ward,
            riskScore: i.score.riskScore,
            memoriesCount: i.place.memoriesCount,
            lat: i.place.lat,
            lon: i.place.lon,
            dataIncomplete: i.score.dataIncomplete,
            message: 'Urgent documentation drive',
          ))
      .toList();
});

final drivesProvider = FutureProvider<List<DocumentationDrive>>((ref) async {
  final offline =
      ref.watch(appSettingsProvider.select((s) => s.offlineModeSimulated));
  if (!offline) {
    try {
      return await ref.watch(apiClientProvider).fetchDrives();
    } catch (_) {}
  }
  return [
    DocumentationDrive(
      id: 'drv-pilot-musi',
      orgId: 'org-intach-hyd',
      area: 'Musi Riverfront & Moazzam Jahi',
      title: 'Musi Flood-Zone Oral History Blitz (DEMO SCENARIO)',
      start: DateTime.utc(2026, 12, 20),
      end: DateTime.utc(2026, 12, 27),
      volunteersNeeded: 15,
      description:
          'Urgent Telugu/Hindi/Urdu oral history drive for high-risk riverfront structures.',
    ),
  ];
});

final packManifestProvider = FutureProvider<RegionPackManifest?>((ref) async {
  return ref.watch(offlineStoreProvider).loadManifest();
});
