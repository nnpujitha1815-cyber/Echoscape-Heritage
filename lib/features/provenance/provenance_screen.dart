import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/settings/app_settings.dart';
import '../../core/state/app_providers.dart';
import '../../core/theme/app_theme.dart';

class ProvenanceScreen extends ConsumerWidget {
  const ProvenanceScreen({super.key});

  Future<void> _showCsvTemplate(BuildContext context) async {
    final csv =
        await rootBundle.loadString('assets/data/municipal_import_template.csv');
    if (!context.mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Municipal / Bhuvan / INTACH CSV Template'),
        content: SizedBox(
          width: 600,
          child: SelectableText(
            csv,
            style: const TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11),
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshotAsync = ref.watch(bundledSnapshotProvider);
    final settings = ref.watch(appSettingsProvider);
    final overrides = ref.watch(municipalOverridesProvider);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Data Provenance & Transparency',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Every dataset used by ECHOSCAPE Heritage, its license, fetch timestamp, record count, and score mapping.',
                    style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
                  ),
                ],
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => _showCsvTemplate(context),
              icon: const Icon(Icons.table_chart_outlined, size: 16),
              label: const Text('CSV Import Template'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        GlassPanel(
          glowColor: AppTheme.zoneAmber,
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Row(
              children: [
                Text(
                  'Show demo scenario data',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                SizedBox(width: 8),
                DataOriginTag(isDemoScenario: true, compact: true),
              ],
            ),
            subtitle: const Text(
              'Preloads simulated municipal permits, urban pressure, flood risk, and 30 Telugu/Hindi/English oral memories where no open government API exists. Turn OFF to inspect strictly REAL Wikipedia/Wikidata/Commons data.',
              style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
            ),
            value: settings.showDemoScenario,
            onChanged: (v) {
              ref.read(appSettingsProvider.notifier).setShowDemoScenario(v);
              ref.invalidate(placesProvider);
              ref.invalidate(heatmapProvider);
            },
          ),
        ),
        const SizedBox(height: 16),
        if (overrides.isNotEmpty)
          GlassPanel(
            margin: const EdgeInsets.only(bottom: 14),
            glowColor: AppTheme.zoneTeal,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const DataOriginTag(isDemoScenario: false),
                    const SizedBox(width: 8),
                    Text(
                      'Imported Municipal CSV Override (${overrides.length} places)',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Source: ${overrides.values.first.datasetSource ?? "Municipal CSV"} · '
                  'Updated: ${overrides.values.first.updatedAt?.toUtc().toIso8601String() ?? ""}',
                  style: const TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: 11,
                      color: AppTheme.textSecondary),
                ),
              ],
            ),
          ),
        snapshotAsync.when(
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => Text('Error loading provenance: $e'),
          data: (snap) => Column(
            children: [
              for (final ds in snap.datasets)
                GlassPanel(
                  margin: const EdgeInsets.only(bottom: 12),
                  glowColor: ds.dataType == 'DEMO SCENARIO'
                      ? AppTheme.zoneAmber
                      : (ds.dataType == 'REAL' ? AppTheme.zoneTeal : null),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              ds.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          DataOriginTag(
                            isDemoScenario: ds.dataType == 'DEMO SCENARIO',
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Source: ${ds.source}',
                        style: const TextStyle(
                            fontSize: 12, color: AppTheme.textSecondary),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 14,
                        runSpacing: 4,
                        children: [
                          Text(
                            'License: ${ds.license}',
                            style: const TextStyle(
                                fontFamily: 'JetBrainsMono',
                                fontSize: 11,
                                color: AppTheme.archivalGold),
                          ),
                          Text(
                            'Records: ${ds.recordCount}',
                            style: const TextStyle(
                                fontFamily: 'JetBrainsMono',
                                fontSize: 11,
                                color: AppTheme.zoneTeal),
                          ),
                          Text(
                            'Fetched: ${ds.fetchedAt.substring(0, 10)}',
                            style: const TextStyle(
                                fontFamily: 'JetBrainsMono',
                                fontSize: 11,
                                color: AppTheme.textMuted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Feeds: ${ds.feedsScores.join(' · ')}',
                        style: const TextStyle(
                            fontSize: 12, color: AppTheme.textSecondary),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
