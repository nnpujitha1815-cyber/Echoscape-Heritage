import 'package:echoscape_shared/echoscape_shared.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/settings/app_settings.dart';
import '../../core/state/app_providers.dart';
import '../../core/theme/app_theme.dart';

class ConsentScreen extends ConsumerStatefulWidget {
  const ConsentScreen({super.key});

  @override
  ConsumerState<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends ConsumerState<ConsentScreen> {
  List<MemoryRecord> _myMemories = const [];
  List<ModerationItem> _modQueue = const [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final auth = ref.read(authProvider);
    final settings = ref.read(appSettingsProvider);
    setState(() => _loading = true);

    if (auth.isLoggedIn && !settings.offlineModeSimulated) {
      try {
        final api = ref.read(apiClientProvider);
        final mine = await api.fetchMyMemories();
        List<ModerationItem> mod = const [];
        if (auth.user?.role.canModerate ?? false) {
          mod = await api.fetchModerationQueue();
        }
        if (mounted && (mine.isNotEmpty || mod.isNotEmpty)) {
          setState(() {
            _myMemories = mine;
            _modQueue = mod;
            _loading = false;
          });
          return;
        }
      } catch (_) {}
    }

    // Load from bundled demo scenario so consent + moderation can be demoed offline
    final snapshot = await ref.read(bundledSnapshotProvider.future);
    final confirmedSet = ref.read(localConsentConfirmedProvider);
    final demoMems = settings.showDemoScenario
        ? snapshot.demoMemories
            .where((m) =>
                m.ownerId == (auth.user?.id ?? 'u-contributor') ||
                m.consentRequired ||
                m.sensitive)
            .map((m) => confirmedSet.contains(m.id)
                ? MemoryRecord(
                    id: m.id,
                    placeId: m.placeId,
                    ownerId: m.ownerId,
                    ownerDisplayName: m.ownerDisplayName,
                    textOriginal: m.textOriginal,
                    textEn: m.textEn,
                    language: m.language,
                    generation: m.generation,
                    visibility: m.visibility,
                    sensitive: m.sensitive,
                    sensitiveCategories: m.sensitiveCategories,
                    consentRequired: m.consentRequired,
                    consentConfirmed: true,
                    namedPeople: m.namedPeople,
                    status: MemoryStatus.approved,
                    idempotencyKey: m.idempotencyKey,
                    createdAt: m.createdAt,
                  )
                : m)
            .toList()
        : const <MemoryRecord>[];

    final modQueue = [
      for (final m in demoMems)
        if (m.consentRequired || m.sensitive)
          ModerationItem(
            id: m.id,
            kind: 'memory',
            memoryId: m.id,
            placeId: m.placeId,
            reason: m.consentRequired
                ? 'Named person detected (${m.namedPeople.join(', ')})'
                : 'Sensitive topic (${m.sensitiveCategories.join(', ')})',
            status: m.status.wire,
            excerpt: m.textEn ?? m.textOriginal,
            sensitiveCategories: m.sensitiveCategories,
            consentRequired: m.consentRequired,
            createdAt: m.createdAt,
          ),
    ];

    if (mounted) {
      setState(() {
        _myMemories = demoMems;
        _modQueue = modQueue;
        _loading = false;
      });
    }
  }

  void _showConsentQr(MemoryRecord memory) {
    final baseUrl = ref.read(apiClientProvider).baseUrl;
    final link = '$baseUrl/v1/memories/${memory.id}/consent';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Consent QR Code'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
              ),
              child: QrImageView(data: link, size: 180),
            ),
            const SizedBox(height: 10),
            Text(
              'Named person(s): ${memory.namedPeople.join(', ')}. '
              'Share this QR code to confirm consent, or confirm below as contributor.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          FilledButton(
            onPressed: () async {
              Navigator.pop(ctx);
              ref.read(localConsentConfirmedProvider.notifier).state = {
                ...ref.read(localConsentConfirmedProvider),
                memory.id,
              };
              try {
                await ref.read(apiClientProvider).confirmConsent(memory.id);
              } catch (_) {}
              await _load();
            },
            child: const Text('Confirm consent'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final canMod = auth.user?.role.canModerate ?? false;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const Text(
            'Consent, Visibility & Moderation',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          const Text(
            'Memories naming a person are blocked behind consent_required until confirmed. Sensitive recollections carry a neutral disclaimer.',
            style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
          ),
          if (_loading) const LinearProgressIndicator(),
          const SizedBox(height: 14),
          Text(
            'Submitted & Consent-Gated Memories (${_myMemories.length})',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          for (final m in _myMemories)
            GlassPanel(
              margin: const EdgeInsets.only(bottom: 10),
              glowColor: (m.consentRequired && !m.consentConfirmed)
                  ? AppTheme.zoneRed
                  : null,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          m.textEn ?? m.textOriginal,
                          style: AppTheme.storySerifStyle.copyWith(fontSize: 15),
                        ),
                      ),
                      DataOriginTag(
                          isDemoScenario: m.id.startsWith('demo-'),
                          compact: true),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Chip(label: Text(m.visibility.label)),
                      Chip(label: Text('Status: ${m.status.wire}')),
                      if (m.consentRequired && !m.consentConfirmed)
                        Chip(
                          backgroundColor:
                              AppTheme.zoneRed.withValues(alpha: 0.16),
                          label: const Text(
                            'consent_required',
                            style: TextStyle(color: AppTheme.zoneRed),
                          ),
                        ),
                      if (m.consentRequired && m.consentConfirmed)
                        Chip(
                          backgroundColor:
                              AppTheme.zoneTeal.withValues(alpha: 0.16),
                          label: const Text(
                            'consent_confirmed',
                            style: TextStyle(color: AppTheme.zoneTeal),
                          ),
                        ),
                      if (m.sensitive)
                        Chip(
                          backgroundColor:
                              AppTheme.zoneAmber.withValues(alpha: 0.16),
                          label: const Text(
                            'sensitive flagged',
                            style: TextStyle(color: AppTheme.zoneAmber),
                          ),
                        ),
                    ],
                  ),
                  if (m.consentRequired && !m.consentConfirmed) ...[
                    const SizedBox(height: 8),
                    FilledButton.tonalIcon(
                      onPressed: () => _showConsentQr(m),
                      icon: const Icon(Icons.qr_code_2),
                      label: const Text('Open Consent QR / Confirm'),
                    ),
                  ],
                ],
              ),
            ),
          if (canMod || _modQueue.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(
              'Moderator Queue (${_modQueue.length})',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            for (final item in _modQueue)
              GlassPanel(
                margin: const EdgeInsets.only(bottom: 10),
                glowColor: AppTheme.zoneAmber,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${item.kind.toUpperCase()} · ${item.reason ?? item.status}',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppTheme.zoneAmber),
                          ),
                        ),
                        const DataOriginTag(
                            isDemoScenario: true, compact: true),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(item.excerpt ?? 'No excerpt'),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
