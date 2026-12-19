import 'package:echoscape_shared/echoscape_shared.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/settings/app_settings.dart';
import 'core/state/app_providers.dart';
import 'core/theme/app_theme.dart';
import 'features/alerts/alerts_screen.dart';
import 'features/consent/consent_screen.dart';
import 'features/contribute/contribute_screen.dart';
import 'features/demo/demo_script_screen.dart';
import 'features/discover/discover_screen.dart';
import 'features/heatmap/heatmap_screen.dart';
import 'features/landing/landing_screen.dart';
import 'features/offline/offline_screen.dart';
import 'features/provenance/provenance_screen.dart';
import 'features/settings/settings_screen.dart';
import 'l10n/app_localizations.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: EchoscapeApp()));
}

final _routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      ShellRoute(
        builder: (context, state, child) => _AppShell(
          location: state.uri.path,
          child: child,
        ),
        routes: [
          GoRoute(path: '/', builder: (_, __) => const LandingScreen()),
          GoRoute(path: '/discover', builder: (_, __) => const DiscoverScreen()),
          GoRoute(path: '/contribute', builder: (_, __) => const ContributeScreen()),
          GoRoute(path: '/consent', builder: (_, __) => const ConsentScreen()),
          GoRoute(path: '/heatmap', builder: (_, __) => const HeatmapScreen()),
          GoRoute(path: '/alerts', builder: (_, __) => const AlertsScreen()),
          GoRoute(path: '/offline', builder: (_, __) => const OfflineScreen()),
          GoRoute(path: '/provenance', builder: (_, __) => const ProvenanceScreen()),
          GoRoute(path: '/demo', builder: (_, __) => const DemoScriptScreen()),
          GoRoute(path: '/settings', builder: (_, __) => const SettingsScreen()),
        ],
      ),
    ],
  );
});

class EchoscapeApp extends ConsumerWidget {
  const EchoscapeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    final router = ref.watch(_routerProvider);

    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: 'ECHOSCAPE Heritage',
      theme: AppTheme.dark(highContrast: settings.highContrast),
      locale: Locale(settings.localeCode),
      supportedLocales: const [
        Locale('en'),
        Locale('te'),
        Locale('hi'),
      ],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: settings.largeText
                ? const TextScaler.linear(1.22)
                : media.textScaler,
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      routerConfig: router,
    );
  }
}

class _NavItem {
  const _NavItem(this.path, this.label, this.icon);
  final String path;
  final String label;
  final IconData icon;
}

class _AppShell extends ConsumerWidget {
  const _AppShell({required this.location, required this.child});

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final settings = ref.watch(appSettingsProvider);
    final queueCount = ref.watch(syncQueueProvider).length;
    final placesAsync = ref.watch(placesProvider);
    final auth = ref.watch(authProvider);

    final items = <_NavItem>[
      const _NavItem('/', 'Home', Icons.home_outlined),
      _NavItem('/discover', l10n.discoverTab, Icons.explore_outlined),
      _NavItem('/contribute', l10n.contributeTab, Icons.mic_none),
      const _NavItem('/consent', 'Consent', Icons.verified_user_outlined),
      _NavItem('/heatmap', l10n.heatmapTab, Icons.radar),
      _NavItem('/alerts', l10n.alertsTab, Icons.warning_amber_outlined),
      _NavItem('/offline', l10n.offlineTab, Icons.offline_pin_outlined),
      const _NavItem('/provenance', 'Data', Icons.fact_check_outlined),
      const _NavItem('/demo', 'Demo', Icons.play_circle_outline),
      _NavItem('/settings', l10n.settingsTab, Icons.settings_outlined),
    ];

    var currentIndex = items.indexWhere((i) =>
        i.path == '/' ? location == '/' : location.startsWith(i.path));
    if (currentIndex < 0) currentIndex = 0;

    final dataChipText = placesAsync.maybeWhen(
      data: (b) => b.isLive
          ? 'Data: live'
          : 'Data: bundled snapshot (${b.snapshotDate.toIso8601String().substring(0, 10)})',
      orElse: () => 'Data: bundled snapshot',
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 880;

        return Scaffold(
          appBar: AppBar(
            titleSpacing: 12,
            title: Row(
              children: [
                const Icon(Icons.temple_hindu_outlined,
                    size: 20, color: AppTheme.archivalGold),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    l10n.appTitle,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                ),
                if (wide) ...[
                  const SizedBox(width: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: AppTheme.bgVoid,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTheme.hairline),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: settings.selectedCity,
                        isDense: true,
                        style: const TextStyle(
                            fontFamily: 'JetBrainsMono',
                            fontSize: 11,
                            color: AppTheme.textPrimary),
                        items: const [
                          DropdownMenuItem(
                            value: 'Hyderabad · Charminar Pilot',
                            child: Text('Hyderabad · Charminar Pilot'),
                          ),
                          DropdownMenuItem(
                            value: 'Hyderabad · Musi Corridor',
                            child: Text('Hyderabad · Musi Corridor'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            ref
                                .read(appSettingsProvider.notifier)
                                .setSelectedCity(v);
                          }
                        },
                      ),
                    ),
                  ),
                ],
              ],
            ),
            actions: [
              if (wide)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Chip(
                    label: Text(
                      dataChipText,
                      style: const TextStyle(
                          fontFamily: 'JetBrainsMono', fontSize: 10),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: FilterChip(
                  selected: settings.offlineModeSimulated,
                  selectedColor: AppTheme.zoneAmber.withValues(alpha: 0.25),
                  label: Text(
                    settings.offlineModeSimulated ? 'OFFLINE SIM' : 'ONLINE',
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: 10,
                      color: settings.offlineModeSimulated
                          ? AppTheme.zoneAmber
                          : AppTheme.zoneTeal,
                    ),
                  ),
                  onSelected: (v) {
                    ref
                        .read(appSettingsProvider.notifier)
                        .setOfflineModeSimulated(v);
                    ref.invalidate(placesProvider);
                    ref.invalidate(heatmapProvider);
                  },
                ),
              ),
              if (queueCount > 0)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ActionChip(
                    backgroundColor: AppTheme.zoneAmber.withValues(alpha: 0.2),
                    label: Text(
                      '$queueCount pending',
                      style: const TextStyle(
                          fontFamily: 'JetBrainsMono',
                          fontSize: 10,
                          color: AppTheme.zoneAmber),
                    ),
                    onPressed: () => context.go('/offline'),
                  ),
                ),
              PopupMenuButton<UserRole>(
                tooltip: 'Switch demo role',
                onSelected: (role) =>
                    ref.read(authProvider.notifier).switchDemoRole(role),
                itemBuilder: (_) => [
                  for (final role in UserRole.values)
                    PopupMenuItem(
                      value: role,
                      child: Text('Role: ${role.wire}'),
                    ),
                ],
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Chip(
                    avatar: const Icon(Icons.person_outline, size: 15),
                    label: Text(
                      auth.user?.role.wire ?? 'guest',
                      style: const TextStyle(
                          fontFamily: 'JetBrainsMono', fontSize: 10),
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: wide
              ? Row(
                  children: [
                    SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints:
                            BoxConstraints(minHeight: constraints.maxHeight),
                        child: IntrinsicHeight(
                          child: NavigationRail(
                            selectedIndex: currentIndex,
                            labelType: NavigationRailLabelType.all,
                            onDestinationSelected: (i) =>
                                context.go(items[i].path),
                            destinations: [
                              for (final item in items)
                                NavigationRailDestination(
                                  icon: Icon(item.icon, size: 20),
                                  label: Text(item.label),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(child: child),
                  ],
                )
              : child,
          bottomNavigationBar: wide
              ? null
              : NavigationBar(
                  selectedIndex: currentIndex.clamp(0, 4),
                  onDestinationSelected: (i) => context.go(items[i].path),
                  destinations: [
                    for (final item in items.take(5))
                      NavigationDestination(
                          icon: Icon(item.icon), label: item.label),
                  ],
                ),
        );
      },
    );
  }
}
