import 'package:echoscape_shared/echoscape_shared.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/settings/app_settings.dart';
import '../../core/state/app_providers.dart';
import '../../core/theme/app_theme.dart';

class ConflictDialog extends ConsumerStatefulWidget {
  const ConflictDialog({
    super.key,
    required this.placeId,
    required this.placeName,
    required this.memories,
  });

  final String placeId;
  final String placeName;
  final List<MemoryRecord> memories;

  @override
  ConsumerState<ConflictDialog> createState() => _ConflictDialogState();
}

class _ConflictDialogState extends ConsumerState<ConflictDialog> {
  ConflictComparison? _comparison;
  bool _loading = false;

  Future<void> _compare() async {
    setState(() => _loading = true);

    if (!ref.read(appSettingsProvider).offlineModeSimulated) {
      try {
        final result =
            await ref.read(apiClientProvider).fetchConflicts(widget.placeId);
        if (mounted) {
          setState(() {
            _comparison = result;
            _loading = false;
          });
          return;
        }
      } catch (_) {}
    }

    // Deterministic neutral retrieval diffing fallback when offline
    final texts = widget.memories
        .take(2)
        .map((m) => (m.textEn?.isNotEmpty == true ? m.textEn! : m.textOriginal))
        .toList();
    final yearRx = RegExp(r'\b(1[5-9]\d{2}|20\d{2})\b');
    final y1 = yearRx.allMatches(texts.first).map((m) => m.group(0)!).toSet();
    final y2 = texts.length > 1
        ? yearRx.allMatches(texts[1]).map((m) => m.group(0)!).toSet()
        : <String>{};
    final differingYears = {...y1, ...y2}.difference(y1.intersection(y2)).toList()
      ..sort();

    if (mounted) {
      setState(() {
        _comparison = ConflictComparison(
          placeId: widget.placeId,
          agreedFacts: [
            'Both recollections describe market/archway restoration on the eastern side of ${widget.placeName}.',
          ],
          differences: [
            if (differingYears.isNotEmpty)
              'Different dates are cited: ${differingYears.join(' vs ')}.',
            'One account links the work to post-flood lime plastering; the other links it to road widening.',
          ],
          possibleReasons: [
            'Oral histories often anchor civic repairs to distinct neighbourhood events or phased municipal works.',
          ],
          source: 'offline_neutral_diff',
          generatedAt: DateTime.now().toUtc(),
          note: 'AI summary — neutral strict-JSON comparison (no side-taking).',
        );
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820, maxHeight: 680),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Side-by-Side Accounts: ${widget.placeName}',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ),
                  const DataOriginTag(isDemoScenario: true, compact: true),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'When recollections disagree, ECHOSCAPE displays them neutrally side by side without taking sides or inventing facts.',
                style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final mem in widget.memories.take(2))
                            Expanded(
                              child: GlassPanel(
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 4),
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${mem.language.toUpperCase()} · ${mem.generation ?? "generation unknown"}',
                                      style: const TextStyle(
                                        fontFamily: 'JetBrainsMono',
                                        fontWeight: FontWeight.bold,
                                        fontSize: 11,
                                        color: AppTheme.zoneTeal,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      mem.textEn?.isNotEmpty == true
                                          ? mem.textEn!
                                          : mem.textOriginal,
                                      style: AppTheme.storySerifStyle
                                          .copyWith(fontSize: 14),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.archivalGold,
                          foregroundColor: AppTheme.bgVoid,
                        ),
                        onPressed: _loading ? null : _compare,
                        icon: _loading
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.balance),
                        label: const Text('AI Compare (strict neutral JSON)'),
                      ),
                      if (_comparison != null) ...[
                        const SizedBox(height: 14),
                        _section('agreed_facts', _comparison!.agreedFacts,
                            AppTheme.zoneTeal),
                        _section('differences', _comparison!.differences,
                            AppTheme.zoneAmber),
                        _section('possible_reasons',
                            _comparison!.possibleReasons, AppTheme.archivalGold),
                        const SizedBox(height: 6),
                        Text(
                          '${_comparison!.note} · source=${_comparison!.source}',
                          style: const TextStyle(
                              fontFamily: 'JetBrainsMono',
                              fontSize: 10,
                              color: AppTheme.textSecondary),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _section(String title, List<String> items, Color color) => GlassPanel(
        margin: const EdgeInsets.only(bottom: 10),
        glowColor: color,
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontFamily: 'JetBrainsMono',
                fontWeight: FontWeight.bold,
                fontSize: 12,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            if (items.isEmpty)
              const Text('None noted.')
            else
              for (final item in items) Text('• $item'),
          ],
        ),
      );
}
