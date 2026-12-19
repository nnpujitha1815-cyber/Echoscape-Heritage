import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:echoscape_shared/echoscape_shared.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class ApiClient {
  ApiClient({
    required String baseUrl,
    FlutterSecureStorage? storage,
  })  : _storage = storage ?? const FlutterSecureStorage(),
        _dio = Dio(BaseOptions(
          baseUrl: baseUrl,
          connectTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 15),
          headers: {'Accept': 'application/json'},
        ));

  final FlutterSecureStorage _storage;
  final Dio _dio;

  String? _accessToken;
  String? _refreshToken;

  String get baseUrl => _dio.options.baseUrl;

  void setBaseUrl(String url) {
    _dio.options.baseUrl = url.trim().replaceAll(RegExp(r'/$'), '');
  }

  Future<void> loadTokens() async {
    try {
      _accessToken = await _storage.read(key: 'echoscape_access_token');
      _refreshToken = await _storage.read(key: 'echoscape_refresh_token');
    } catch (_) {
      _accessToken = null;
      _refreshToken = null;
    }
  }

  Future<void> saveTokens(String access, String refresh) async {
    _accessToken = access;
    _refreshToken = refresh;
    try {
      await _storage.write(key: 'echoscape_access_token', value: access);
      await _storage.write(key: 'echoscape_refresh_token', value: refresh);
    } catch (_) {}
  }

  Future<void> clearTokens() async {
    _accessToken = null;
    _refreshToken = null;
    try {
      await _storage.delete(key: 'echoscape_access_token');
      await _storage.delete(key: 'echoscape_refresh_token');
    } catch (_) {}
  }

  Map<String, String> get _authHeaders => {
        if (_accessToken != null && _accessToken!.isNotEmpty)
          'Authorization': 'Bearer $_accessToken',
      };

  Future<AuthTokensResponse> login(String email, String password) async {
    final res = await _dio.post('/v1/auth/login', data: {
      'email': email,
      'password': password,
    });
    final tokens = AuthTokensResponse.fromJson(
      Map<String, dynamic>.from(res.data as Map),
    );
    await saveTokens(tokens.accessToken, tokens.refreshToken);
    return tokens;
  }

  Future<AppUser?> fetchMe() async {
    if (_accessToken == null || _accessToken!.isEmpty) return null;
    try {
      final res = await _dio.get(
        '/v1/auth/me',
        options: Options(headers: _authHeaders),
      );
      return AppUser.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      if (e.response?.statusCode == 401 && await tryRefresh()) {
        final retry = await _dio.get(
          '/v1/auth/me',
          options: Options(headers: _authHeaders),
        );
        return AppUser.fromJson(Map<String, dynamic>.from(retry.data as Map));
      }
      return null;
    }
  }

  Future<bool> tryRefresh() async {
    if (_refreshToken == null || _refreshToken!.isEmpty) return false;
    try {
      final res = await _dio.post('/v1/auth/refresh', data: {
        'refresh_token': _refreshToken,
      });
      final tokens = AuthTokensResponse.fromJson(
        Map<String, dynamic>.from(res.data as Map),
      );
      await saveTokens(tokens.accessToken, tokens.refreshToken);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<List<HeritagePlace>> fetchNearbyPlaces({
    required double lat,
    required double lon,
    double radius = 3000,
    bool live = false,
  }) async {
    final res = await _dio.get(
      '/v1/places/nearby',
      queryParameters: {
        'lat': lat,
        'lon': lon,
        'radius': radius,
        if (live) 'live': 'true',
      },
      options: Options(headers: _authHeaders),
    );
    final data = Map<String, dynamic>.from(res.data as Map);
    final list = (data['places'] as List?) ?? const [];
    return list
        .whereType<Map>()
        .map((m) => HeritagePlace.fromJson(Map<String, dynamic>.from(m)))
        .toList();
  }

  Future<PlaceStoriesResponse> fetchPlaceStories(
    String placeId, {
    double? viewerLat,
    double? viewerLon,
  }) async {
    final res = await _dio.get(
      '/v1/places/$placeId/stories',
      queryParameters: {
        if (viewerLat != null) 'viewer_lat': viewerLat,
        if (viewerLon != null) 'viewer_lon': viewerLon,
      },
      options: Options(headers: _authHeaders),
    );
    return PlaceStoriesResponse.fromJson(
      Map<String, dynamic>.from(res.data as Map),
    );
  }

  Future<ConflictComparison> fetchConflicts(String placeId) async {
    final res = await _dio.get(
      '/v1/places/$placeId/conflicts',
      options: Options(headers: _authHeaders),
    );
    return ConflictComparison.fromJson(
      Map<String, dynamic>.from(res.data as Map),
    );
  }

  Future<bool> toggleVote(String placeId) async {
    final res = await _dio.post(
      '/v1/places/$placeId/vote',
      options: Options(headers: _authHeaders),
    );
    final data = Map<String, dynamic>.from(res.data as Map);
    return data['voted'] as bool? ?? false;
  }

  Future<void> recordVisit(String placeId) async {
    await _dio.post(
      '/v1/places/$placeId/visit',
      options: Options(headers: _authHeaders),
    );
  }

  Future<Map<String, dynamic>> uploadMemory({
    required String placeId,
    required String locale,
    required String visibility,
    required String text,
    String? generation,
    String? audioBase64,
    required String idempotencyKey,
  }) async {
    final res = await _dio.post(
      '/v1/memories/voice',
      data: {
        'place_id': placeId,
        'locale': locale,
        'visibility': visibility,
        'text': text,
        if (generation != null && generation.isNotEmpty) 'generation': generation,
        if (audioBase64 != null && audioBase64.isNotEmpty)
          'audio_base64': audioBase64,
        'idempotency_key': idempotencyKey,
      },
      options: Options(headers: _authHeaders),
    );
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<List<MemoryRecord>> fetchMyMemories() async {
    final res = await _dio.get(
      '/v1/memories/mine',
      options: Options(headers: _authHeaders),
    );
    final data = Map<String, dynamic>.from(res.data as Map);
    return ((data['memories'] as List?) ?? const [])
        .whereType<Map>()
        .map((m) => MemoryRecord.fromJson(Map<String, dynamic>.from(m)))
        .toList();
  }

  Future<void> confirmConsent(String memoryId) async {
    await _dio.post(
      '/v1/memories/$memoryId/consent',
      data: const {},
      options: Options(headers: _authHeaders),
    );
  }

  Future<void> updateVisibility(String memoryId, String visibility) async {
    await _dio.post(
      '/v1/memories/$memoryId/visibility',
      data: {'visibility': visibility},
      options: Options(headers: _authHeaders),
    );
  }

  Future<void> deleteMemory(String memoryId) async {
    await _dio.delete(
      '/v1/memories/$memoryId',
      options: Options(headers: _authHeaders),
    );
  }

  Future<void> reportMemory(String memoryId, String reason) async {
    await _dio.post(
      '/v1/memories/$memoryId/report',
      data: {'reason': reason},
      options: Options(headers: _authHeaders),
    );
  }

  Future<({List<HeatmapAreaItem> items, ScoreWeights weights, DateTime? generatedAt})>
      fetchHeatmap({
    ScoreWeights? overrideWeights,
    String? ward,
    String? zone,
    String? language,
  }) async {
    final res = await _dio.get(
      '/v1/heatmap',
      queryParameters: {
        if (overrideWeights != null) 'weights': jsonEncode(overrideWeights.toJson()),
        if (ward != null && ward.isNotEmpty) 'ward': ward,
        if (zone != null && zone.isNotEmpty) 'zone': zone,
        if (language != null && language.isNotEmpty) 'language': language,
      },
      options: Options(headers: _authHeaders),
    );
    final data = Map<String, dynamic>.from(res.data as Map);
    final features = ((data['features'] as List?) ?? const [])
        .whereType<Map>()
        .map((f) => HeatmapAreaItem.fromGeoJsonFeature(Map<String, dynamic>.from(f)))
        .toList();
    final weights = ScoreWeights.fromJson(
      data['weights'] is Map
          ? Map<String, dynamic>.from(data['weights'] as Map)
          : null,
    );
    final genAt = data['generated_at'] == null
        ? null
        : DateTime.tryParse(data['generated_at'] as String);
    return (items: features, weights: weights, generatedAt: genAt);
  }

  Future<void> saveScoreConfig(ScoreWeights weights) async {
    await _dio.post(
      '/v1/config/scores',
      data: weights.toJson(),
      options: Options(headers: _authHeaders),
    );
  }

  Future<List<VanishingAlert>> fetchVanishingAlerts() async {
    final res = await _dio.get(
      '/v1/alerts/vanishing',
      options: Options(headers: _authHeaders),
    );
    final data = Map<String, dynamic>.from(res.data as Map);
    return ((data['alerts'] as List?) ?? const [])
        .whereType<Map>()
        .map((m) => VanishingAlert.fromJson(Map<String, dynamic>.from(m)))
        .toList();
  }

  Future<List<DocumentationDrive>> fetchDrives() async {
    final res = await _dio.get('/v1/drives');
    final data = Map<String, dynamic>.from(res.data as Map);
    return ((data['drives'] as List?) ?? const [])
        .whereType<Map>()
        .map((m) => DocumentationDrive.fromJson(Map<String, dynamic>.from(m)))
        .toList();
  }

  Future<DocumentationDrive> createDrive({
    required String title,
    required String area,
    required DateTime start,
    required DateTime end,
    required int volunteersNeeded,
    String? description,
  }) async {
    final res = await _dio.post(
      '/v1/drives',
      data: {
        'title': title,
        'area': area,
        'start': start.toUtc().toIso8601String(),
        'end': end.toUtc().toIso8601String(),
        'volunteers_needed': volunteersNeeded,
        'description': description,
      },
      options: Options(headers: _authHeaders),
    );
    return DocumentationDrive.fromJson(
      Map<String, dynamic>.from(res.data as Map),
    );
  }

  Future<Map<String, dynamic>> downloadRegionPack(String regionId) async {
    final res = await _dio.get(
      '/v1/packs/$regionId',
      options: Options(headers: _authHeaders),
    );
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<String> exportPriorityCsv() async {
    final res = await _dio.get<String>(
      '/v1/reports/priority.csv',
      options: Options(
        headers: _authHeaders,
        responseType: ResponseType.plain,
      ),
    );
    return res.data ?? '';
  }

  Future<Map<String, dynamic>> importPermitsCsv({
    required String csvText,
    required String datasetSource,
  }) async {
    final res = await _dio.post(
      '/v1/admin/import/permits',
      queryParameters: {'dataset_source': datasetSource},
      data: csvText,
      options: Options(
        headers: {..._authHeaders, 'Content-Type': 'text/csv'},
      ),
    );
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<List<ModerationItem>> fetchModerationQueue() async {
    final res = await _dio.get(
      '/v1/moderation/queue',
      options: Options(headers: _authHeaders),
    );
    final data = Map<String, dynamic>.from(res.data as Map);
    return ((data['items'] as List?) ?? const [])
        .whereType<Map>()
        .map((m) => ModerationItem.fromJson(Map<String, dynamic>.from(m)))
        .toList();
  }

  Future<void> moderateItem(String id, String decision) async {
    await _dio.post(
      '/v1/moderation/$id/decision',
      data: {'decision': decision},
      options: Options(headers: _authHeaders),
    );
  }

  Future<List<AuditLogEntry>> fetchAuditLogs() async {
    final res = await _dio.get(
      '/v1/audit',
      options: Options(headers: _authHeaders),
    );
    final data = Map<String, dynamic>.from(res.data as Map);
    return ((data['entries'] as List?) ?? const [])
        .whereType<Map>()
        .map((m) => AuditLogEntry.fromJson(Map<String, dynamic>.from(m)))
        .toList();
  }

  Future<Map<String, dynamic>> exportMyData() async {
    final res = await _dio.get(
      '/v1/privacy/export',
      options: Options(headers: _authHeaders),
    );
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<void> deleteMyData() async {
    await _dio.delete(
      '/v1/privacy/me',
      options: Options(headers: _authHeaders),
    );
    await clearTokens();
  }
}
