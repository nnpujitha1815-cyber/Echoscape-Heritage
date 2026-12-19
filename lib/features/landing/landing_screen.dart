import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/settings/app_settings.dart';
import '../../core/state/app_providers.dart';
import '../../core/theme/app_theme.dart';

class LandingScreen extends ConsumerWidget {
  const LandingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bundleAsync = ref.watch(placesProvider);
    final auth = ref.watch(authProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GlassPanel(
                glowColor: AppTheme.archivalGold,
                padding: const EdgeInsets.all(28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppTheme.archivalGold.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color:
                                  AppTheme.archivalGold.withValues(alpha: 0.45),
                            ),
                          ),
                          child: const Text(
                            'CHARMINAR OLD-CITY PILOT · HYDERABAD',
                            style: TextStyle(
                              fontFamily: 'JetBrainsMono',
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.archivalGold,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                        const Spacer(),
                        const DataOriginTag(isDemoScenario: false),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'ECHOSCAPE HERITAGE',
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.6,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Living oral histories meet municipal heritage risk intelligence. '
                      'Built offline-first in Dart & Flutter with transparent scoring, '
                      'consent-gated community memories, and verifiable open-data provenance.',
                      style: TextStyle(
                        fontFamily: 'Newsreader',
                        fontSize: 18,
                        color: AppTheme.textSecondary,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 22),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.zoneTeal,
                            foregroundColor: AppTheme.bgVoid,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 14),
                          ),
                          onPressed: () {
                            ref
                                .read(appSettingsProvider.notifier)
                                .setMode(AppMode.citizen);
                            context.go('/discover');
                          },
                          icon: const Icon(Icons.explore),
                          label: const Text(
                            'Citizen: Hidden in Plain Sight',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.zoneRed,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 14),
                          ),
                          onPressed: () {
                            ref
                                .read(appSettingsProvider.notifier)
                                .setMode(AppMode.organization);
                            context.go('/heatmap');
                          },
                          icon: const Icon(Icons.radar),
                          label: const Text(
                            'Organization: Risk Intelligence',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => context.go('/demo'),
                          icon: const Icon(Icons.play_circle_outline,
                              color: AppTheme.archivalGold),
                          label: const Text('3-Minute Guided Demo'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              bundleAsync.when(
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => Text('Snapshot error: $e'),
                data: (bundle) {
                  return Wrap(
                    spacing: 14,
                    runSpacing: 14,
                    children: [
                      _statCard(
                        'REAL LANDMARKS',
                        '${bundle.places.length}',
                        'Wikipedia + Wikidata + Commons',
                        AppTheme.zoneTeal,
                        isDemo: false,
                      ),
                      _statCard(
                        'ORAL MEMORIES',
                        '${bundle.places.fold<int>(0, (s, p) => s + p.memoriesCount)}',
                        'Telugu, Hindi & English',
                        AppTheme.zoneAmber,
                        isDemo: true,
                      ),
                      _statCard(
                        'ACTIVE ROLE',
                        auth.user?.role.wire.toUpperCase() ?? 'GUEST',
                        auth.user?.email ?? 'Switch roles in top bar',
                        AppTheme.archivalGold,
                        isDemo: false,
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 20),
              GlassPanel(
                child: Row(
                  children: [
                    const Icon(Icons.verified_outlined,
                        color: AppTheme.zoneTeal),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Every real open-data metric is tagged REAL. Pilot municipal estimates and preloaded oral recollections are tagged DEMO SCENARIO and can be toggled off anytime.',
                        style: TextStyle(
                            fontSize: 13, color: AppTheme.textSecondary),
                      ),
                    ),
                    TextButton(
                      onPressed: () => context.go('/provenance'),
                      child: const Text('Data Provenance →'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statCard(
    String title,
    String value,
    String subtitle,
    Color color, {
    required bool isDemo,
  }) {
    return SizedBox(
      width: 330,
      child: GlassPanel(
        glowColor: color,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'JetBrainsMono',
                    fontSize: 11,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const Spacer(),
                DataOriginTag(isDemoScenario: isDemo, compact: true),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: TextStyle(
                fontFamily: 'JetBrainsMono',
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}
