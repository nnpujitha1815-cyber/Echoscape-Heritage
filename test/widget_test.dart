import 'package:echoscape_app/core/offline/bundled_snapshot_loader.dart';
import 'package:echoscape_app/core/settings/app_settings.dart';
import 'package:echoscape_app/features/provenance/provenance_screen.dart';
import 'package:echoscape_app/main.dart';
import 'package:echoscape_shared/echoscape_shared.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('Bundled snapshots load offline and satisfy pilot zone & alert targets',
      () async {
    final snap = await BundledSnapshotData.load();
    expect(snap.realPlaces.length, greaterThanOrEqualTo(10));
    expect(snap.realStories.length, greaterThanOrEqualTo(15));
    expect(snap.demoMemories.length, inInclusiveRange(25, 40));

    final zones = <RiskZone, int>{
      for (final z in RiskZone.values) z: 0,
    };
    var alertsCount = 0;

    for (final place in snap.realPlaces) {
      final sc = snap.placeScenarios[place.name];
      expect(sc, isNotNull, reason: 'Missing scenario for ${place.name}');
      final mems = snap.demoMemories
          .where((m) => m.placeId == place.id || m.placeId == place.name)
          .toList();

      final result = computeHeritageScore(
        risk: RiskInput(
          buildingAgeYears: place.signals?.buildingAgeYears,
          demolitionPermits: (sc!['demolition_permits'] as num?)?.toInt(),
          redevelopmentPlan: (sc['redevelopment_plan'] as num?)?.toDouble(),
          structuralCondition: (sc['structural_condition'] as num?)?.toDouble(),
          floodExposure: (sc['flood_exposure'] as num?)?.toDouble(),
          urbanPressure: (sc['urban_pressure'] as num?)?.toDouble(),
        ),
        cultural: CulturalInput(
          memoriesCount: mems.length,
          generationsCount:
              mems.map((m) => m.generation).whereType<String>().toSet().length,
          languagesCount: mems.map((m) => m.language).toSet().length,
          visitsCount: (sc['visits_count'] as num?)?.toInt() ?? 0,
          votesCount: (sc['votes_count'] as num?)?.toInt() ?? 0,
        ),
      );
      zones[result.zone] = zones[result.zone]! + 1;
      if (result.riskScore >= 60 && mems.length <= 5) {
        alertsCount++;
      }
    }

    expect(zones[RiskZone.red], greaterThanOrEqualTo(3));
    expect(zones[RiskZone.orange], greaterThanOrEqualTo(3));
    expect(zones[RiskZone.green], greaterThanOrEqualTo(3));
    expect(zones[RiskZone.grey], greaterThanOrEqualTo(1));
    expect(alertsCount, greaterThanOrEqualTo(2));
  });

  testWidgets('App loads offline from bundled snapshot and renders Landing',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appSettingsProvider.overrideWith(
            (ref) => AppSettingsNotifier()..setOfflineModeSimulated(true),
          ),
        ],
        child: const EchoscapeApp(),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('ECHOSCAPE HERITAGE'), findsOneWidget);
    expect(find.text('Citizen: Hidden in Plain Sight'), findsOneWidget);
    expect(find.text('Organization: Risk Intelligence'), findsOneWidget);
    expect(find.text('REAL'), findsWidgets);
    expect(find.text('DEMO SCENARIO'), findsWidgets);
  });

  testWidgets('Data Provenance page tags every demo dataset with DEMO SCENARIO',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: Scaffold(body: ProvenanceScreen())),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Show demo scenario data'), findsOneWidget);
    expect(find.text('DEMO SCENARIO'), findsWidgets);
    expect(find.text('REAL'), findsWidgets);
  });
}
