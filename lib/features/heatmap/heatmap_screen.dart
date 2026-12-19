import 'package:echoscape_shared/echoscape_shared.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:latlong2/latlong.dart';

import '../../core/settings/app_settings.dart';
import '../../core/state/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';

class HeatmapScreen extends ConsumerStatefulWidget {
  const HeatmapScreen({super.key});

  @override
  ConsumerState<HeatmapScreen> createState() => _HeatmapScreenState();
}

class _HeatmapScreenState extends ConsumerState<HeatmapScreen>
    with SingleTickerProviderStateMixin {
  HeatmapAreaItem? _selected;
  bool _showWeights = false;
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _exportCsv(List<HeatmapAreaItem> items) async {
    final buf = StringBuffer(
      'Rank,Place,Ward,Zone,Risk,Cultural,Priority,Confidence,Memories,Votes\n',
    );
    for (var i = 0; i < items.length; i++) {
      final it = items[i];
      buf.writeln(
        '${i + 1},"${it.place.name}","${it.place.ward ?? ""}",'
        '${it.score.zone.wire.toUpperCase()},'
        '${it.score.riskScore.toStringAsFixed(1)},'
        '${it.score.culturalScore.toStringAsFixed(1)},'
        '${it.score.priority.toStringAsFixed(0)},'
        '"${it.score.confidenceLabel}",${it.place.memoriesCount},${it.place.votesCount}',
      );
    }

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Priority Report CSV'),
        content: SizedBox(
          width: 680,
          child: SingleChildScrollView(
            child: SelectableText(
              buf.toString(),
              style: const TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _exportPdfSummary(List<HeatmapAreaItem> items, ScoreWeights w) async {
    if (!ref.read(appSettingsProvider).offlineModeSimulated) {
      try {
        await ref.read(apiClientProvider).exportPriorityCsv();
      } catch (_) {}
    }
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Priority PDF Report Preview'),
        content: SizedBox(
          width: 640,
          height: 380,
          child: ListView(
            children: [
              Text(
                'ECHOSCAPE HERITAGE — PRIORITY RISK REPORT\n'
                'Threshold: ${w.zoneThreshold.round()} | '
                'Endpoint: GET /v1/reports/priority.pdf',
                style: const TextStyle(
                    fontFamily: 'JetBrainsMono',
                    fontSize: 11,
                    color: AppTheme.zoneTeal),
              ),
              const Divider(),
              for (var i = 0; i < items.length; i++)
                ListTile(
                  dense: true,
                  leading: Text('#${i + 1}',
                      style: const TextStyle(fontFamily: 'JetBrainsMono')),
                  title: Text(items[i].place.name),
                  trailing: Text(
                    '${items[i].score.zone.wire.toUpperCase()} · '
                    'R ${items[i].score.riskScore.toStringAsFixed(0)} × '
                    'C ${items[i].score.culturalScore.toStringAsFixed(0)}',
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: 11,
                      color: AppTheme.forZone(items[i].score.zone),
                    ),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _openCsvImportDialog() async {
    final sourceCtrl =
        TextEditingController(text: 'GHMC + ISRO Bhuvan Municipal Import');
    final csvCtrl = TextEditingController(
      text:
          'place_id,demolition_permits,redevelopment_plan,structural_condition,flood_exposure,urban_pressure\n'
          'Charminar,0,0.45,0.40,0.20,0.85\n',
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Import Municipal / Bhuvan CSV'),
        content: SizedBox(
          width: 560,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: sourceCtrl,
                decoration: const InputDecoration(labelText: 'Dataset source'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: csvCtrl,
                maxLines: 5,
                style: const TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11),
                decoration: const InputDecoration(
                  labelText: 'CSV rows (replaces DEMO SCENARIO with REAL)',
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Import')),
        ],
      ),
    );
    if (ok == true) {
      final lines = csvCtrl.text
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty)
          .toList();
      if (lines.length >= 2) {
        final nextOverrides =
            Map<String, PlaceSignals>.from(ref.read(municipalOverridesProvider));
        for (final line in lines.skip(1)) {
          final cols = line.split(',');
          if (cols.length < 6) continue;
          final key = cols[0].trim();
          nextOverrides[key] = PlaceSignals(
            placeId: key,
            demolitionPermits: int.tryParse(cols[1].trim()),
            redevelopmentPlan: double.tryParse(cols[2].trim()),
            structuralCondition: double.tryParse(cols[3].trim()),
            floodExposure: double.tryParse(cols[4].trim()),
            urbanPressure: double.tryParse(cols[5].trim()),
            datasetSource: '${sourceCtrl.text.trim()} (REAL)',
            updatedAt: DateTime.now().toUtc(),
          );
        }
        ref.read(municipalOverridesProvider.notifier).state = nextOverrides;
      }
      if (!ref.read(appSettingsProvider).offlineModeSimulated) {
        try {
          await ref.read(apiClientProvider).importPermitsCsv(
                csvText: csvCtrl.text,
                datasetSource: sourceCtrl.text.trim(),
              );
        } catch (_) {}
      }
      ref.invalidate(placesProvider);
      ref.invalidate(heatmapProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final heatmapAsync = ref.watch(heatmapProvider);
    final weights = ref.watch(heatmapWeightsProvider);
    final zoneFilter = ref.watch(heatmapFilterZoneProvider);
    final langFilter = ref.watch(heatmapFilterLanguageProvider);
    final auth = ref.watch(authProvider);

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: const BoxDecoration(
            color: AppTheme.bgSurface,
            border: Border(bottom: BorderSide(color: AppTheme.hairline)),
          ),
          child: Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                'HERITAGE RISK INTELLIGENCE',
                style: TextStyle(
                  fontFamily: 'JetBrainsMono',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.zoneTeal,
                ),
              ),
              DropdownButton<String?>(
                value: zoneFilter,
                hint: const Text('Zone: All'),
                items: const [
                  DropdownMenuItem(value: null, child: Text('All zones')),
                  DropdownMenuItem(value: 'red', child: Text('RED zone')),
                  DropdownMenuItem(value: 'orange', child: Text('AMBER / ORANGE')),
                  DropdownMenuItem(value: 'green', child: Text('TEAL / GREEN')),
                  DropdownMenuItem(value: 'grey', child: Text('SLATE / GREY')),
                ],
                onChanged: (v) =>
                    ref.read(heatmapFilterZoneProvider.notifier).state = v,
              ),
              DropdownButton<String?>(
                value: langFilter,
                hint: const Text('Language: All'),
                items: const [
                  DropdownMenuItem(value: null, child: Text('All languages')),
                  DropdownMenuItem(value: 'te-IN', child: Text('Telugu')),
                  DropdownMenuItem(value: 'hi-IN', child: Text('Hindi')),
                  DropdownMenuItem(value: 'en-IN', child: Text('English')),
                ],
                onChanged: (v) =>
                    ref.read(heatmapFilterLanguageProvider.notifier).state = v,
              ),
              OutlinedButton.icon(
                onPressed: () => setState(() => _showWeights = !_showWeights),
                icon: const Icon(Icons.tune, size: 16),
                label: Text('Weights (T=${weights.zoneThreshold.round()})'),
              ),
              heatmapAsync.maybeWhen(
                data: (b) => Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _exportCsv(b.items),
                      icon: const Icon(Icons.download, size: 16),
                      label: const Text('CSV'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _exportPdfSummary(b.items, weights),
                      icon: const Icon(Icons.picture_as_pdf, size: 16),
                      label: const Text('PDF'),
                    ),
                  ],
                ),
                orElse: () => const SizedBox.shrink(),
              ),
              if (auth.user?.role.canImportOrConfigure ?? true)
                FilledButton.tonalIcon(
                  onPressed: _openCsvImportDialog,
                  icon: const Icon(Icons.upload_file, size: 16),
                  label: const Text('Import CSV'),
                ),
            ],
          ),
        ),
        if (_showWeights) _buildWeightsPanel(weights),
        Expanded(
          child: heatmapAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Error loading heatmap: $e')),
            data: (bundle) {
              final items = bundle.items;
              final center = items.isNotEmpty
                  ? LatLng(items.first.place.lat, items.first.place.lon)
                  : const LatLng(17.3616, 78.4747);

              return LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 900;
                  final mapWidget =
                      _buildMap(center, items, bundle.demoSignalFlags);
                  final sideWidget =
                      _buildSidePanel(items, bundle.demoSignalFlags, l10n);

                  if (wide) {
                    return Row(
                      children: [
                        Expanded(flex: 3, child: mapWidget),
                        const VerticalDivider(width: 1),
                        SizedBox(width: 410, child: sideWidget),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      SizedBox(height: 270, child: mapWidget),
                      Expanded(child: sideWidget),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildWeightsPanel(ScoreWeights weights) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: const BoxDecoration(
        color: AppTheme.bgElevated,
        border: Border(bottom: BorderSide(color: AppTheme.hairline)),
      ),
      child: Wrap(
        spacing: 20,
        runSpacing: 6,
        children: [
          _slider(
            'Zone threshold',
            weights.zoneThreshold,
            20,
            85,
            (v) => ref.read(heatmapWeightsProvider.notifier).state =
                weights.copyWith(zoneThreshold: v),
            isPercent: false,
          ),
          _slider(
            'Demolition permits weight',
            weights.riskPermits,
            0.0,
            0.6,
            (v) => ref.read(heatmapWeightsProvider.notifier).state =
                weights.copyWith(riskPermits: v),
          ),
          _slider(
            'Redevelopment plan weight',
            weights.riskPlan,
            0.0,
            0.5,
            (v) => ref.read(heatmapWeightsProvider.notifier).state =
                weights.copyWith(riskPlan: v),
          ),
          _slider(
            'Memories weight (cultural)',
            weights.culturalMemories,
            0.0,
            0.6,
            (v) => ref.read(heatmapWeightsProvider.notifier).state =
                weights.copyWith(culturalMemories: v),
          ),
          TextButton(
            onPressed: () => ref.read(heatmapWeightsProvider.notifier).state =
                const ScoreWeights(),
            child: const Text('Reset defaults'),
          ),
        ],
      ),
    );
  }

  Widget _slider(
    String label,
    double value,
    double min,
    double max,
    ValueChanged<double> onChanged, {
    bool isPercent = true,
  }) {
    return SizedBox(
      width: 230,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$label: ${isPercent ? value.toStringAsFixed(2) : value.round()}',
            style: const TextStyle(
                fontFamily: 'JetBrainsMono',
                fontSize: 11,
                fontWeight: FontWeight.w600),
          ),
          Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Widget _buildMap(
    LatLng center,
    List<HeatmapAreaItem> items,
    Map<String, bool> demoFlags,
  ) {
    return Stack(
      children: [
        AnimatedBuilder(
          animation: _pulseController,
          builder: (context, _) {
            final pulse = 0.22 + (_pulseController.value * 0.24);
            return FlutterMap(
              options: MapOptions(initialCenter: center, initialZoom: 13.5),
              children: [
                TileLayer(
                  urlTemplate:
                      'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png',
                  subdomains: const ['a', 'b', 'c', 'd'],
                  userAgentPackageName: 'org.echoscape.heritage',
                ),
                CircleLayer(
                  circles: [
                    for (final item in items)
                      CircleMarker(
                        point: LatLng(item.place.lat, item.place.lon),
                        radius: item.score.zone == RiskZone.red
                            ? 150 + (_pulseController.value * 45)
                            : 130,
                        useRadiusInMeter: true,
                        color: AppTheme.forZone(item.score.zone).withValues(
                          alpha: item.score.zone == RiskZone.red ? pulse : 0.28,
                        ),
                        borderStrokeWidth:
                            item.score.zone == RiskZone.red ? 2.4 : 1.6,
                        borderColor: AppTheme.forZone(item.score.zone),
                      ),
                  ],
                ),
                MarkerLayer(
                  markers: [
                    for (final item in items)
                      Marker(
                        point: LatLng(item.place.lat, item.place.lon),
                        width: 34,
                        height: 34,
                        child: Tooltip(
                          message:
                              '${item.place.name}\n'
                              'Risk: ${item.score.riskScore.toStringAsFixed(1)} | '
                              'Cultural: ${item.score.culturalScore.toStringAsFixed(1)} | '
                              'Zone: ${item.score.zone.wire.toUpperCase()}',
                          child: GestureDetector(
                            onTap: () => setState(() => _selected = item),
                            child: Container(
                              decoration: BoxDecoration(
                                color: AppTheme.forZone(item.score.zone),
                                shape: BoxShape.circle,
                                border:
                                    Border.all(color: Colors.white, width: 1.5),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppTheme.forZone(item.score.zone)
                                        .withValues(alpha: 0.6),
                                    blurRadius: 10,
                                  ),
                                ],
                              ),
                              child: const Icon(Icons.location_on,
                                  size: 16, color: Colors.white),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
        // Map Legend
        Positioned(
          bottom: 12,
          left: 12,
          child: GlassPanel(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Wrap(
              spacing: 12,
              children: [
                _legendItem('RED (Urgent)', AppTheme.zoneRed),
                _legendItem('AMBER (Risk only)', AppTheme.zoneAmber),
                _legendItem('TEAL (Valued)', AppTheme.zoneTeal),
                _legendItem('SLATE (Low/No data)', AppTheme.zoneSlate),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _legendItem(String label, Color color) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10),
          ),
        ],
      );

  Widget _buildSidePanel(
    List<HeatmapAreaItem> items,
    Map<String, bool> demoFlags,
    AppLocalizations l10n,
  ) {
    final active = _selected ?? (items.isNotEmpty ? items.first : null);
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        if (active != null) ...[
          GlassPanel(
            glowColor: AppTheme.forZone(active.score.zone),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        active.place.name,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 16),
                      ),
                    ),
                    DataOriginTag(
                      isDemoScenario: demoFlags[active.place.id] ?? false,
                      compact: true,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _animatedScore(
                        'RISK', active.score.riskScore, AppTheme.zoneRed),
                    const SizedBox(width: 12),
                    _animatedScore('CULTURAL', active.score.culturalScore,
                        AppTheme.zoneTeal),
                    const SizedBox(width: 12),
                    _animatedScore('PRIORITY', active.score.priority,
                        AppTheme.archivalGold,
                        decimals: 0),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Confidence: ${active.score.confidenceLabel}'
                  '${active.score.dataIncomplete ? " · ${l10n.dataIncomplete}" : ""}',
                  style: const TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: 11,
                      color: AppTheme.zoneAmber),
                ),
                const Divider(height: 16),
                const Text(
                  'TRANSPARENT WEIGHTS',
                  style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textSecondary),
                ),
                const SizedBox(height: 4),
                for (final f in active.score.riskFactors)
                  Text(
                    '• ${f.label}: ${f.available ? "${(f.effectiveWeight * 100).toStringAsFixed(0)}% eff." : "excluded (unknown)"}',
                    style: const TextStyle(
                        fontSize: 11, color: AppTheme.textSecondary),
                  ),
                const SizedBox(height: 8),
                Text(
                  'Memories: ${active.place.memoriesCount} · Generations: ${active.place.generationsCount} · '
                  'Languages: ${active.place.languagesCount} · Visits: ${active.place.visitsCount} · Votes: ${active.place.votesCount}',
                  style: const TextStyle(
                      fontFamily: 'JetBrainsMono', fontSize: 10),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        const Text(
          'RANKED PRIORITY LIST (RISK × CULTURAL)',
          style: TextStyle(
              fontFamily: 'JetBrainsMono',
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppTheme.textSecondary),
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < items.length; i++)
          ListTile(
            dense: true,
            leading: CircleAvatar(
              radius: 13,
              backgroundColor: AppTheme.forZone(items[i].score.zone),
              child: Text(
                '${i + 1}',
                style: const TextStyle(
                    fontFamily: 'JetBrainsMono',
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold),
              ),
            ),
            title: Row(
              children: [
                Expanded(
                  child: Text(items[i].place.name,
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 13)),
                ),
                DataOriginTag(
                  isDemoScenario: demoFlags[items[i].place.id] ?? false,
                  compact: true,
                ),
              ],
            ),
            subtitle: Text(
              'R ${items[i].score.riskScore.toStringAsFixed(1)} × '
              'C ${items[i].score.culturalScore.toStringAsFixed(1)} = '
              '${items[i].score.priority.toStringAsFixed(0)}',
              style: const TextStyle(
                  fontFamily: 'JetBrainsMono',
                  fontSize: 10,
                  color: AppTheme.textSecondary),
            ),
            onTap: () => setState(() => _selected = items[i]),
          ),
      ],
    );
  }

  Widget _animatedScore(String label, double value, Color color,
      {int decimals = 1}) {
    return Expanded(
      child: GlassPanel(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                  fontFamily: 'JetBrainsMono',
                  fontSize: 9,
                  color: AppTheme.textSecondary),
            ),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: value),
              duration: const Duration(milliseconds: 500),
              builder: (_, v, __) => Text(
                v.toStringAsFixed(decimals),
                style: TextStyle(
                  fontFamily: 'JetBrainsMono',
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
