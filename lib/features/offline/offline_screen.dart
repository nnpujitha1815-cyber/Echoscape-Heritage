import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';

class OfflineScreen extends ConsumerStatefulWidget {
  const OfflineScreen({super.key});

  @override
  ConsumerState<OfflineScreen> createState() => _OfflineScreenState();
}

class _OfflineScreenState extends ConsumerState<OfflineScreen> {
  bool _downloading = false;
  bool _syncing = false;
  String? _status;

  Future<void> _downloadCharminarPack() async {
    setState(() {
      _downloading = true;
      _status = null;
    });
    try {
      final pack = await ref.read(apiClientProvider).downloadRegionPack('charminar');
      await ref.read(offlineStoreProvider).saveRegionPack(pack);
      ref.invalidate(packManifestProvider);
      ref.invalidate(placesProvider);
      ref.invalidate(heatmapProvider);
      setState(() => _status = 'Region pack downloaded for full offline browsing.');
    } catch (e) {
      setState(() => _status = 'Download failed (is server running?): $e');
    } finally {
      setState(() => _downloading = false);
    }
  }

  Future<void> _syncNow() async {
    setState(() => _syncing = true);
    final synced = await ref.read(syncQueueProvider.notifier).flushQueue();
    ref.invalidate(placesProvider);
    ref.invalidate(heatmapProvider);
    setState(() {
      _syncing = false;
      _status = 'Sync attempt complete. Uploaded $synced queued item(s).';
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final manifestAsync = ref.watch(packManifestProvider);
    final queue = ref.watch(syncQueueProvider);
    final onlineAsync = ref.watch(connectivityOnlineProvider);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Offline Packs & Sync Queue',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        onlineAsync.when(
          data: (online) => Row(
            children: [
              Icon(online ? Icons.wifi : Icons.wifi_off,
                  color: online ? AppTheme.verdigris : AppTheme.zoneRed, size: 18),
              const SizedBox(width: 6),
              Text(online ? 'Connected to network' : 'Offline — using local pack'),
            ],
          ),
          loading: () => const SizedBox.shrink(),
          error: (_, __) => const SizedBox.shrink(),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Region Pack: Charminar Heritage Precinct, Hyderabad',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 6),
                manifestAsync.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (e, _) => Text('Error: $e'),
                  data: (manifest) => manifest == null
                      ? const Text('Not downloaded yet.', style: TextStyle(color: AppTheme.slate))
                      : Text(
                          'Downloaded: ${manifest.placesCount} places · ${manifest.storiesCount} stories · '
                          '${manifest.memoriesCount} safe memories\n'
                          'Snapshot: ${manifest.updatedAt.toLocal().toString().substring(0, 16)}',
                          style: const TextStyle(fontSize: 12),
                        ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _downloading ? null : _downloadCharminarPack,
                  icon: _downloading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.download_for_offline),
                  label: Text(l10n.downloadRegionPack),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                'Pending Sync Queue (${queue.length})',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            OutlinedButton.icon(
              onPressed: _syncing || queue.isEmpty ? null : _syncNow,
              icon: const Icon(Icons.sync, size: 18),
              label: Text(_syncing ? 'Syncing…' : 'Sync now'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (queue.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('All contributions and votes are synced.'),
            ),
          ),
        for (final entry in queue)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: const Icon(Icons.schedule, color: AppTheme.ochre),
              title: Text('${entry.kind.toUpperCase()} · ${l10n.waitingToSync}'),
              subtitle: Text(
                'Idempotency: ${entry.idempotencyKey.substring(0, 8)}… · Retries: ${entry.retries}'
                '${entry.lastError != null ? "\nLast error: ${entry.lastError}" : ""}',
                style: const TextStyle(fontSize: 11),
              ),
            ),
          ),
        if (_status != null) ...[
          const SizedBox(height: 12),
          Text(_status!, style: const TextStyle(color: AppTheme.indigo, fontWeight: FontWeight.w600)),
        ],
      ],
    );
  }
}
