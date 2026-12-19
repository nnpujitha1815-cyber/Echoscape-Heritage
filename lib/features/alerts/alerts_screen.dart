import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';

class AlertsScreen extends ConsumerStatefulWidget {
  const AlertsScreen({super.key});

  @override
  ConsumerState<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends ConsumerState<AlertsScreen> {
  final _titleCtrl = TextEditingController();
  final _areaCtrl = TextEditingController(text: 'Old City / Charminar');
  final _volunteersCtrl = TextEditingController(text: '12');

  @override
  void dispose() {
    _titleCtrl.dispose();
    _areaCtrl.dispose();
    _volunteersCtrl.dispose();
    super.dispose();
  }

  Future<void> _createDrive() async {
    final title = _titleCtrl.text.trim();
    final area = _areaCtrl.text.trim();
    if (title.isEmpty || area.isEmpty) return;
    try {
      await ref.read(apiClientProvider).createDrive(
            title: title,
            area: area,
            start: DateTime.now().toUtc(),
            end: DateTime.now().toUtc().add(const Duration(days: 7)),
            volunteersNeeded: int.tryParse(_volunteersCtrl.text) ?? 10,
          );
      _titleCtrl.clear();
      ref.invalidate(drivesProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Documentation drive created.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('org_admin role required to create drives: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final alertsAsync = ref.watch(alertsProvider);
    final drivesAsync = ref.watch(drivesProvider);
    final auth = ref.watch(authProvider);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Vanishing Places Alerts',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        const Text(
          'Triggered automatically when risk ≥ 60 and recorded memories ≤ 5.',
          style: TextStyle(fontSize: 12, color: AppTheme.slate),
        ),
        const SizedBox(height: 12),
        alertsAsync.when(
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => Text('Error: $e'),
          data: (alerts) {
            if (alerts.isEmpty) {
              return const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('No places currently trigger Risk ≥ 60 with ≤ 5 memories.'),
                ),
              );
            }
            return Column(
              children: [
                for (final a in alerts)
                  Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      leading: const Icon(Icons.warning_amber_rounded, color: AppTheme.zoneRed),
                      title: Text(a.placeName, style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(
                        '${l10n.urgentDocDrive} · Risk ${a.riskScore.toStringAsFixed(1)} · '
                        '${a.memoriesCount} memories'
                        '${a.dataIncomplete ? " · ${l10n.dataIncomplete}" : ""}',
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        Text(
          'Documentation Drives',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        if (auth.user?.role.canCreateDrive ?? false)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Create NGO Documentation Drive', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  TextField(controller: _titleCtrl, decoration: const InputDecoration(labelText: 'Drive title')),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: _areaCtrl, decoration: const InputDecoration(labelText: 'Area / ward'))),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 110,
                        child: TextField(
                          controller: _volunteersCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Volunteers'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: _createDrive,
                    icon: const Icon(Icons.add),
                    label: const Text('Launch Drive'),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 10),
        drivesAsync.when(
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => Text('Error: $e'),
          data: (drives) {
            if (drives.isEmpty) {
              return const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('No documentation drives scheduled yet.'),
                ),
              );
            }
            return Column(
              children: [
                for (final d in drives)
                  Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      leading: const Icon(Icons.groups, color: AppTheme.verdigris),
                      title: Text(d.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('${d.area} · ${d.volunteersNeeded} volunteers needed'),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
