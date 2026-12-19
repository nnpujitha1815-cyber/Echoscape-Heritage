import 'package:echoscape_shared/echoscape_shared.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/settings/app_settings.dart';
import '../../core/state/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import 'conflict_dialog.dart';

class DiscoverScreen extends ConsumerStatefulWidget {
  const DiscoverScreen({super.key});

  @override
  ConsumerState<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends ConsumerState<DiscoverScreen> {
  HeritagePlace? _selectedPlace;
  PlaceStoriesResponse? _details;
  bool _loadingDetails = false;
  double _historyYear = 2026;
  double _thenNowSlider = 0.5;
  ({String answer, List<String> citations, String engine})? _slmAnswer;
  bool _usingSnapshotDetails = false;

  Future<void> _useCurrentGps() async {
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        _toast('Location permission denied. Use the Teleport picker.');
        return;
      }
      final pos = await Geolocator.getCurrentPosition();
      ref.read(selectedLatLonProvider.notifier).state =
          (lat: pos.latitude, lon: pos.longitude, label: 'Live GPS');
      ref.invalidate(placesProvider);
    } catch (_) {
      _toast('GPS unavailable. Use the Teleport picker.');
    }
  }

  Future<void> _openPlace(HeritagePlace place) async {
    setState(() {
      _selectedPlace = place;
      _loadingDetails = true;
      _slmAnswer = null;
      _usingSnapshotDetails = false;
    });

    final settings = ref.read(appSettingsProvider);
    final api = ref.read(apiClientProvider);
    final coords = ref.read(selectedLatLonProvider);
    final snapshot = await ref.read(bundledSnapshotProvider.future);
    final localConsents = ref.read(localConsentConfirmedProvider);

    if (!settings.offlineModeSimulated) {
      try {
        final res = await api.fetchPlaceStories(
          place.id,
          viewerLat: coords.lat,
          viewerLon: coords.lon,
        );
        if (mounted && (res.stories.isNotEmpty || res.memories.isNotEmpty)) {
          setState(() {
            _details = res;
            _loadingDetails = false;
          });
          return;
        }
      } catch (_) {}
    }

    final stories =
        snapshot.realStories.where((s) => s.placeId == place.id).toList();
    final rawMemories = settings.showDemoScenario
        ? snapshot.demoMemories
            .where((m) => m.placeId == place.id || m.placeId == place.name)
            .toList()
        : const <MemoryRecord>[];

    final auth = ref.read(authProvider);
    final visibleMemories = <MemoryRecord>[];
    var hiddenCount = 0;
    for (final m in rawMemories) {
      final confirmed = m.consentConfirmed || localConsents.contains(m.id);
      final access = evaluateMemoryAccess(
        ownerId: m.ownerId,
        viewerId: auth.user?.id,
        viewerRole: auth.user?.role,
        visibility: m.visibility,
        status: confirmed && m.consentRequired ? MemoryStatus.approved : m.status,
        consentRequired: m.consentRequired,
        consentConfirmed: confirmed,
        placeLat: place.lat,
        placeLon: place.lon,
        viewerLat: coords.lat,
        viewerLon: coords.lon,
        approvedViewerIds: const {},
      );
      if (access.allowed) {
        visibleMemories.add(m);
      } else {
        hiddenCount++;
      }
    }

    final citations =
        stories.map((s) => '${s.sourceName} (${s.license})').toSet().toList();
    final summary = stories.isNotEmpty
        ? 'AI summary (retrieval-only from bundled snapshot): ${stories.first.summary}'
        : (visibleMemories.isNotEmpty
            ? 'AI summary (retrieval-only): ${visibleMemories.first.textEn ?? visibleMemories.first.textOriginal}'
            : null);

    if (mounted) {
      setState(() {
        _details = PlaceStoriesResponse(
          place: place,
          stories: stories,
          memories: visibleMemories,
          hiddenConsentCount: hiddenCount,
          aiSummary: summary,
          aiSummaryCitations: citations,
          noDocumentedStory: stories.isEmpty && visibleMemories.isEmpty,
        );
        _usingSnapshotDetails = true;
        _loadingDetails = false;
      });
    }
  }

  Future<void> _toggleVote(HeritagePlace place) async {
    final current = ref.read(localVotedPlacesProvider);
    final next = {...current};
    if (next.contains(place.id)) {
      next.remove(place.id);
    } else {
      next.add(place.id);
    }
    ref.read(localVotedPlacesProvider.notifier).state = next;

    if (!ref.read(appSettingsProvider).offlineModeSimulated &&
        ref.read(authProvider).isLoggedIn) {
      try {
        await ref.read(apiClientProvider).toggleVote(place.id);
      } catch (_) {
        await ref.read(syncQueueProvider.notifier).enqueueVote(place.id);
      }
    } else {
      await ref.read(syncQueueProvider.notifier).enqueueVote(place.id);
    }
    ref.invalidate(placesProvider);
  }

  Future<void> _askOfflineSlm() async {
    if (_details == null) return;
    final answer = await ref.read(slmServiceProvider).answerWhatHappenedHere(
          place: _details!.place,
          stories: _details!.stories,
          memories: _details!.memories,
        );
    setState(() => _slmAnswer = answer);
  }

  Future<void> _openReportDialog(MemoryRecord memory) async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Report memory'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: 'Reason (hate, misinformation, privacy concern)',
          ),
          maxLines: 2,
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Submit report'),
          ),
        ],
      ),
    );
    if (reason != null && reason.isNotEmpty) {
      try {
        await ref.read(apiClientProvider).reportMemory(memory.id, reason);
        _toast('Report sent to moderator queue.');
      } catch (_) {
        _toast('Report recorded locally for moderation sync.');
      }
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    if (ref.read(appSettingsProvider).calmMode) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final placesAsync = ref.watch(placesProvider);
    final settings = ref.watch(appSettingsProvider);
    final tts = ref.read(ttsServiceProvider);

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        final listPane = _buildPlacesList(placesAsync);
        final detailPane = _selectedPlace == null
            ? _buildEmptySelection()
            : _buildDetailView(l10n, settings, tts);

        if (wide) {
          return Row(
            children: [
              SizedBox(width: 400, child: listPane),
              const VerticalDivider(width: 1),
              Expanded(child: detailPane),
            ],
          );
        }
        return _selectedPlace == null
            ? listPane
            : Column(
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => setState(() => _selectedPlace = null),
                      icon: const Icon(Icons.arrow_back),
                      label: const Text('Back to places'),
                    ),
                  ),
                  Expanded(child: detailPane),
                ],
              );
      },
    );
  }

  Widget _buildPlacesList(
    AsyncValue<
            ({
              List<HeritagePlace> places,
              bool isLive,
              DateTime snapshotDate,
              Map<String, bool> placeHasDemoSignals,
            })>
        placesAsync,
  ) {
    final standHere = ref.watch(selectedLatLonProvider);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: GlassPanel(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.my_location,
                        size: 16, color: AppTheme.zoneTeal),
                    const SizedBox(width: 6),
                    const Text(
                      'STAND HERE SIMULATOR',
                      style: TextStyle(
                        fontFamily: 'JetBrainsMono',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.zoneTeal,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Use device GPS',
                      onPressed: _useCurrentGps,
                      icon: const Icon(Icons.gps_fixed, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                placesAsync.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (_, __) => const SizedBox.shrink(),
                  data: (bundle) => DropdownButtonFormField<String>(
                    initialValue: bundle.places.any((p) => p.name == standHere.label)
                        ? standHere.label
                        : null,
                    decoration: const InputDecoration(
                      labelText: 'Teleport to a pilot landmark',
                      isDense: true,
                    ),
                    items: [
                      for (final pl in bundle.places)
                        DropdownMenuItem(value: pl.name, child: Text(pl.name)),
                    ],
                    onChanged: (name) {
                      if (name == null) return;
                      final target = bundle.places.firstWhere((p) => p.name == name);
                      ref.read(selectedLatLonProvider.notifier).state = (
                        lat: target.lat,
                        lon: target.lon,
                        label: target.name,
                      );
                      _openPlace(target);
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: placesAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Error loading places: $e')),
            data: (bundle) {
              return ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (final place in bundle.places)
                    GlassPanel(
                      margin: const EdgeInsets.only(bottom: 10),
                      glowColor: _selectedPlace?.id == place.id
                          ? AppTheme.archivalGold
                          : null,
                      padding: const EdgeInsets.all(12),
                      child: InkWell(
                        onTap: () => _openPlace(place),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: SizedBox(
                                width: 54,
                                height: 54,
                                child: _buildImage(
                                  place.imageUrl ?? place.historicImageUrl,
                                  fallback: Icons.account_balance,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          place.name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ),
                                      const DataOriginTag(
                                        isDemoScenario: false,
                                        compact: true,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${place.ward ?? "Old City"} · '
                                    '${place.inceptionYear != null ? "Built ${place.inceptionYear}" : "Age unknown"}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: [
                                      _monoChip('${place.distanceMeters?.round() ?? 0} m'),
                                      _monoChip('${place.memoriesCount} mem'),
                                      _monoChip('${place.votesCount} votes'),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildEmptySelection() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.menu_book_outlined, size: 52, color: AppTheme.archivalGold),
            SizedBox(height: 12),
            Text(
              'Select a heritage site to inspect verified Wikipedia/Wikidata records, Then-vs-Now archival photos, and Telugu/Hindi/English oral memories.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailView(
    AppLocalizations l10n,
    AppSettingsState settings,
    dynamic tts,
  ) {
    if (_loadingDetails || _details == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final data = _details!;
    final place = data.place;
    final filteredStories = data.stories
        .where((s) => s.year == null || s.year! <= _historyYear.round())
        .toList();

    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const DataOriginTag(isDemoScenario: false),
                      if (_usingSnapshotDetails)
                        _monoChip('Bundled snapshot'),
                      _monoChip(place.geohash),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    place.name,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Source: ${place.source} · License: ${place.license} · '
                    'Coords: ${place.lat.toStringAsFixed(4)}, ${place.lon.toStringAsFixed(4)}',
                    style: const TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: 11,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor:
                    place.userVoted ? AppTheme.zoneTeal : AppTheme.archivalGold,
                foregroundColor: AppTheme.bgVoid,
              ),
              onPressed: () => _toggleVote(place),
              icon: Icon(
                  place.userVoted ? Icons.bookmark : Icons.bookmark_border),
              label: Text(
                '${place.userVoted ? l10n.savedPlace : l10n.saveThisPlace} (${place.votesCount})',
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        // RAG-only summary
        GlassPanel(
          glowColor: AppTheme.archivalGold,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _sourceBadge(StorySourceBadge.aiSummary),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'RAG-only summary (citations required)',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => tts.speak(
                      data.aiSummary ?? l10n.noDocumentedStory,
                      localeCode: settings.localeCode,
                    ),
                    icon: const Icon(Icons.volume_up, size: 18),
                    label: Text(l10n.listenNarration),
                  ),
                  IconButton(
                    tooltip: l10n.stopNarration,
                    onPressed: () => tts.stop(),
                    icon: const Icon(Icons.stop_circle_outlined, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                data.noDocumentedStory
                    ? l10n.noDocumentedStory
                    : (data.aiSummary ?? l10n.noDocumentedStory),
                style: AppTheme.storySerifStyle.copyWith(fontSize: 15),
              ),
              if (data.aiSummaryCitations.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  'Citations: ${data.aiSummaryCitations.join(' • ')}',
                  style: const TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: 10,
                      color: AppTheme.textSecondary),
                ),
              ],
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _askOfflineSlm,
                icon: const Icon(Icons.memory, size: 16),
                label: Text('${l10n.whatHappenedHere} (Offline SLM / RAG)'),
              ),
              if (_slmAnswer != null) ...[
                const SizedBox(height: 8),
                GlassPanel(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_slmAnswer!.answer,
                          style: AppTheme.storySerifStyle.copyWith(fontSize: 14)),
                      const SizedBox(height: 4),
                      Text(
                        'Engine: ${_slmAnswer!.engine} · Sources: ${_slmAnswer!.citations.join(', ')}',
                        style: const TextStyle(
                            fontFamily: 'JetBrainsMono',
                            fontSize: 10,
                            color: AppTheme.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        // Then vs Now
        if ((place.imageUrl != null && place.imageUrl!.isNotEmpty) ||
            (place.historicImageUrl != null &&
                place.historicImageUrl!.isNotEmpty)) ...[
          const SizedBox(height: 14),
          GlassPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Text('Then vs Now Photo Comparison',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    Spacer(),
                    DataOriginTag(isDemoScenario: false, compact: true),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    height: 220,
                    width: double.infinity,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        _buildImage(place.imageUrl, fallback: Icons.photo),
                        if (place.historicImageUrl != null)
                          FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: _thenNowSlider.clamp(0.0, 1.0),
                            child: ClipRect(
                              child: _buildImage(place.historicImageUrl,
                                  fallback: Icons.history),
                            ),
                          ),
                        Positioned(top: 8, left: 8, child: _monoChip('THEN (Archival)')),
                        Positioned(top: 8, right: 8, child: _monoChip('NOW')),
                      ],
                    ),
                  ),
                ),
                Slider(
                  value: _thenNowSlider,
                  onChanged: (v) => setState(() => _thenNowSlider = v),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        GlassPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Historical Timeline Filter: up to ${_historyYear.round()}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Slider(
                min: 1500,
                max: 2026,
                divisions: 52,
                value: _historyYear,
                label: '${_historyYear.round()}',
                onChanged: (v) => setState(() => _historyYear = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Documented Sources (${filteredStories.length})',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        for (final story in filteredStories)
          GlassPanel(
            margin: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _sourceBadge(story.badge),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${story.sourceName} · ${story.license} · ${story.dateLabel ?? "Date unknown"}',
                        style: const TextStyle(
                            fontFamily: 'JetBrainsMono',
                            fontSize: 10,
                            color: AppTheme.textSecondary),
                      ),
                    ),
                    const DataOriginTag(isDemoScenario: false, compact: true),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  story.title,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                const SizedBox(height: 6),
                Text(
                  story.summary,
                  style: AppTheme.storySerifStyle.copyWith(fontSize: 15),
                ),
              ],
            ),
          ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Text(
                'Community Memories (${data.memories.length})',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            if (data.memories.length >= 2)
              OutlinedButton.icon(
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (_) => ConflictDialog(
                      placeId: place.id,
                      placeName: place.name,
                      memories: data.memories,
                    ),
                  );
                },
                icon: const Icon(Icons.compare_arrows, size: 18),
                label: Text(l10n.compareMemories),
              ),
          ],
        ),
        if (data.hiddenConsentCount > 0)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              '${data.hiddenConsentCount} memory/memories hidden by privacy, nearby-radius (300 m), or pending consent rules.',
              style: const TextStyle(fontSize: 12, color: AppTheme.zoneAmber),
            ),
          ),
        const SizedBox(height: 8),
        for (final mem in data.memories)
          GlassPanel(
            margin: const EdgeInsets.only(bottom: 10),
            glowColor: mem.sensitive ? AppTheme.zoneAmber : null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _sourceBadge(StorySourceBadge.community),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${mem.ownerDisplayName ?? "Community member"} · '
                        '${mem.language.toUpperCase()} · '
                        '${mem.generation ?? "generation unknown"}',
                        style: const TextStyle(
                            fontFamily: 'JetBrainsMono',
                            fontSize: 10,
                            color: AppTheme.textSecondary),
                      ),
                    ),
                    DataOriginTag(
                      isDemoScenario: mem.id.startsWith('demo-'),
                      compact: true,
                    ),
                    IconButton(
                      tooltip: 'Report memory',
                      onPressed: () => _openReportDialog(mem),
                      icon: const Icon(Icons.flag_outlined, size: 17),
                    ),
                  ],
                ),
                if (mem.sensitive)
                  Container(
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppTheme.zoneAmber.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      l10n.sensitiveNote,
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.zoneAmber),
                    ),
                  ),
                Text(
                  mem.textEn?.isNotEmpty == true ? mem.textEn! : mem.textOriginal,
                  style: AppTheme.storySerifStyle.copyWith(fontSize: 15),
                ),
                if (mem.textEn != null && mem.textEn != mem.textOriginal) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Original (${mem.language}): ${mem.textOriginal}',
                    style: const TextStyle(
                        fontSize: 12, color: AppTheme.textSecondary),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildImage(String? pathOrUrl, {required IconData fallback}) {
    if (pathOrUrl == null || pathOrUrl.isEmpty) {
      return Container(
        color: AppTheme.bgVoid,
        alignment: Alignment.center,
        child: Icon(fallback, color: AppTheme.textMuted),
      );
    }
    if (pathOrUrl.startsWith('assets/')) {
      return Image.asset(
        pathOrUrl,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Container(
          color: AppTheme.bgVoid,
          alignment: Alignment.center,
          child: Icon(fallback, color: AppTheme.textMuted),
        ),
      );
    }
    return Image.network(
      pathOrUrl,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Container(
        color: AppTheme.bgVoid,
        alignment: Alignment.center,
        child: Icon(fallback, color: AppTheme.textMuted),
      ),
    );
  }

  Widget _monoChip(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: AppTheme.bgVoid.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppTheme.hairline),
        ),
        child: Text(
          text,
          style: const TextStyle(
            fontFamily: 'JetBrainsMono',
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: AppTheme.textPrimary,
          ),
        ),
      );

  Widget _sourceBadge(StorySourceBadge badge) {
    final color = switch (badge) {
      StorySourceBadge.archival => AppTheme.archivalGold,
      StorySourceBadge.scholarly => AppTheme.zoneTeal,
      StorySourceBadge.community => AppTheme.zoneTeal,
      StorySourceBadge.aiSummary => AppTheme.zoneAmber,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        badge.label,
        style: TextStyle(
            color: color, fontSize: 10, fontWeight: FontWeight.w700),
      ),
    );
  }
}
