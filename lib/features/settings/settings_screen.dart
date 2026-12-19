import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/settings/app_settings.dart';
import '../../core/state/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _emailCtrl = TextEditingController(text: 'admin@echoscape.local');
  final _pwdCtrl = TextEditingController(text: 'admin123');
  final _urlCtrl = TextEditingController();
  String? _status;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _pwdCtrl.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _showAuditLogs() async {
    try {
      final logs = await ref.read(apiClientProvider).fetchAuditLogs();
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Enterprise Audit Log'),
          content: SizedBox(
            width: 560,
            height: 360,
            child: ListView.builder(
              itemCount: logs.length,
              itemBuilder: (_, i) => ListTile(
                dense: true,
                title: Text('${logs[i].action} → ${logs[i].target}'),
                subtitle: Text('${logs[i].actorId} · ${logs[i].timestamp.toLocal()}'),
              ),
            ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
        ),
      );
    } catch (e) {
      setState(() => _status = 'Audit log requires org role: $e');
    }
  }

  Future<void> _exportPrivacyData() async {
    try {
      final data = await ref.read(apiClientProvider).exportMyData();
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('My Data Export (JSON)'),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: SelectableText(
                const JsonEncoder.withIndent('  ').convert(data),
                style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
              ),
            ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
        ),
      );
    } catch (e) {
      setState(() => _status = 'Export failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settings = ref.watch(appSettingsProvider);
    final notifier = ref.read(appSettingsProvider.notifier);
    final auth = ref.watch(authProvider);

    if (_urlCtrl.text.isEmpty) {
      _urlCtrl.text = settings.apiBaseUrl;
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          l10n.settingsTab,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        // Account & Role Login
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Account & Role', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                if (auth.isLoggedIn) ...[
                  Text('${auth.user!.displayName} (${auth.user!.email})'),
                  Text(
                    'Role: ${auth.user!.role.wire} · Org: ${auth.user!.orgId ?? "none"}',
                    style: const TextStyle(fontSize: 12, color: AppTheme.slate),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _exportPrivacyData,
                        icon: const Icon(Icons.download, size: 16),
                        label: const Text('Export my data'),
                      ),
                      if (auth.user!.role.isOrgRole)
                        OutlinedButton.icon(
                          onPressed: _showAuditLogs,
                          icon: const Icon(Icons.history, size: 16),
                          label: const Text('Audit log'),
                        ),
                      TextButton(
                        onPressed: () => ref.read(authProvider.notifier).logout(),
                        child: const Text('Sign out'),
                      ),
                    ],
                  ),
                ] else ...[
                  TextField(controller: _emailCtrl, decoration: const InputDecoration(labelText: 'Email')),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _pwdCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Password'),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    children: [
                      ActionChip(
                        label: const Text('Citizen'),
                        onPressed: () {
                          _emailCtrl.text = 'citizen@echoscape.local';
                          _pwdCtrl.text = 'citizen123';
                        },
                      ),
                      ActionChip(
                        label: const Text('Contributor'),
                        onPressed: () {
                          _emailCtrl.text = 'contributor@echoscape.local';
                          _pwdCtrl.text = 'contrib123';
                        },
                      ),
                      ActionChip(
                        label: const Text('Moderator'),
                        onPressed: () {
                          _emailCtrl.text = 'moderator@echoscape.local';
                          _pwdCtrl.text = 'mod12345';
                        },
                      ),
                      ActionChip(
                        label: const Text('Org Admin'),
                        onPressed: () {
                          _emailCtrl.text = 'admin@echoscape.local';
                          _pwdCtrl.text = 'admin123';
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  FilledButton(
                    onPressed: auth.loading
                        ? null
                        : () => ref
                            .read(authProvider.notifier)
                            .login(_emailCtrl.text.trim(), _pwdCtrl.text),
                    child: const Text('Sign in'),
                  ),
                  if (auth.error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(auth.error!, style: const TextStyle(color: AppTheme.zoneRed, fontSize: 12)),
                    ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        // Mode & Language
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Mode & Language', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                SegmentedButton<AppMode>(
                  segments: [
                    ButtonSegment(value: AppMode.citizen, label: Text(l10n.citizenMode), icon: const Icon(Icons.explore)),
                    ButtonSegment(value: AppMode.organization, label: Text(l10n.orgMode), icon: const Icon(Icons.analytics)),
                  ],
                  selected: {settings.mode},
                  onSelectionChanged: (s) => notifier.setMode(s.first),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: settings.localeCode,
                  decoration: const InputDecoration(labelText: 'App & Narration Language'),
                  items: const [
                    DropdownMenuItem(value: 'en', child: Text('English')),
                    DropdownMenuItem(value: 'te', child: Text('Telugu (తెలుగు)')),
                    DropdownMenuItem(value: 'hi', child: Text('Hindi (हिन्दी)')),
                  ],
                  onChanged: (v) => notifier.setLocale(v ?? 'en'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        // Accessibility & Comfort
        Card(
          child: Column(
            children: [
              SwitchListTile(
                title: const Text('Audio-first mode'),
                subtitle: const Text('Prioritize spoken narration controls'),
                value: settings.audioFirstMode,
                onChanged: notifier.setAudioFirst,
              ),
              SwitchListTile(
                title: const Text('Large text'),
                subtitle: const Text('Increases reading scale across the app'),
                value: settings.largeText,
                onChanged: notifier.setLargeText,
              ),
              SwitchListTile(
                title: const Text('High contrast'),
                subtitle: const Text('Stronger borders and darker primary ink'),
                value: settings.highContrast,
                onChanged: notifier.setHighContrast,
              ),
              SwitchListTile(
                title: const Text('Calm mode'),
                subtitle: const Text('Suppresses non-essential pop-ups and snackbars'),
                value: settings.calmMode,
                onChanged: notifier.setCalmMode,
              ),
              SwitchListTile(
                title: const Text('Notifications (OFF by default)'),
                subtitle: Text('Quiet hours: ${settings.quietHoursStart}:00 – ${settings.quietHoursEnd}:00'),
                value: settings.notificationsEnabled,
                onChanged: notifier.setNotificationsEnabled,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Backend Server URL', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                TextField(
                  controller: _urlCtrl,
                  decoration: const InputDecoration(hintText: 'http://localhost:8080'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () {
                    notifier.setApiBaseUrl(_urlCtrl.text);
                    ref.invalidate(placesProvider);
                    ref.invalidate(heatmapProvider);
                    setState(() => _status = 'Server URL updated.');
                  },
                  child: const Text('Save server URL'),
                ),
              ],
            ),
          ),
        ),
        if (_status != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(_status!, style: const TextStyle(color: AppTheme.indigo)),
          ),
      ],
    );
  }
}
