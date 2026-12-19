import 'package:echoscape_shared/echoscape_shared.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/settings/app_settings.dart';
import '../../core/state/app_providers.dart';
import '../../core/theme/app_theme.dart';

class DemoScriptScreen extends ConsumerWidget {
  const DemoScriptScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          '3-Minute Guided Demo Script',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        const Text(
          'Walk through Citizen Discovery, Voice + Consent + Conflict, and Organization Risk Intelligence — works 100% offline with bundled snapshots.',
          style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
        ),
        const SizedBox(height: 16),
        _stepCard(
          context,
          step: 'MINUTE 1 · CITIZEN DISCOVERY',
          title: 'Stand at Charminar & inspect Then vs Now + Telugu memory',
          description:
              'Teleports GPS to Charminar (17.3616, 78.4747), opens real Wikipedia/Wikidata/Commons story cards with serif typography, Then-vs-Now slider, and Telugu/Hindi/English recollections.',
          actionLabel: 'Go to Charminar (Discover)',
          color: AppTheme.zoneTeal,
          onRun: () {
            ref.read(appSettingsProvider.notifier).setMode(AppMode.citizen);
            ref.read(selectedLatLonProvider.notifier).state =
                (lat: 17.3616, lon: 78.4747, label: 'Charminar');
            context.go('/discover');
          },
        ),
        _stepCard(
          context,
          step: 'MINUTE 1.5 · VOICE & CONSENT',
          title: 'Record Telugu memory & verify PII consent gate',
          description:
              'Switch role to Contributor, open Record, or inspect Consent where a named-person memory ("uncle Ramesh") is blocked behind consent_required with a QR confirmation flow.',
          actionLabel: 'Open Consent & Moderation',
          color: AppTheme.zoneAmber,
          onRun: () {
            ref.read(authProvider.notifier).switchDemoRole(UserRole.contributor);
            context.go('/consent');
          },
        ),
        _stepCard(
          context,
          step: 'MINUTE 2 · CONFLICT COMPARISON',
          title: 'Compare conflicting 1968 vs 1974 Charminar accounts',
          description:
              'On Charminar in Discover, click "Compare accounts" to view the neutral side-by-side comparison and strict JSON (agreed_facts, differences, possible_reasons).',
          actionLabel: 'Open Discover Compare',
          color: AppTheme.archivalGold,
          onRun: () {
            ref.read(appSettingsProvider.notifier).setMode(AppMode.citizen);
            context.go('/discover');
          },
        ),
        _stepCard(
          context,
          step: 'MINUTE 2.5–3 · ENTERPRISE RISK HEATMAP',
          title: 'Red-Zone Heatmap, Weight Sliders & CSV/PDF Export',
          description:
              'Switches to Org Admin, opens the pulsing RED-zone heatmap, lets you adjust zone threshold/weights live, import municipal CSV, and export priority reports.',
          actionLabel: 'Launch Risk Intelligence',
          color: AppTheme.zoneRed,
          onRun: () {
            ref.read(authProvider.notifier).switchDemoRole(UserRole.orgAdmin);
            ref
                .read(appSettingsProvider.notifier)
                .setMode(AppMode.organization);
            context.go('/heatmap');
          },
        ),
      ],
    );
  }

  Widget _stepCard(
    BuildContext context, {
    required String step,
    required String title,
    required String description,
    required String actionLabel,
    required Color color,
    required VoidCallback onRun,
  }) {
    return GlassPanel(
      margin: const EdgeInsets.only(bottom: 14),
      glowColor: color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            step,
            style: TextStyle(
              fontFamily: 'JetBrainsMono',
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: 6),
          Text(title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(description,
              style:
                  const TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: color,
              foregroundColor:
                  color == AppTheme.zoneRed ? Colors.white : AppTheme.bgVoid,
            ),
            onPressed: onRun,
            icon: const Icon(Icons.arrow_forward, size: 16),
            label: Text(actionLabel),
          ),
        ],
      ),
    );
  }
}
