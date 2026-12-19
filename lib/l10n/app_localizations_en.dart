// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'ECHOSCAPE Heritage';

  @override
  String get discoverTab => 'Discover';

  @override
  String get contributeTab => 'Record';

  @override
  String get heatmapTab => 'Heatmap';

  @override
  String get alertsTab => 'Alerts';

  @override
  String get offlineTab => 'Offline';

  @override
  String get settingsTab => 'Settings';

  @override
  String get citizenMode => 'Citizen';

  @override
  String get orgMode => 'Organization';

  @override
  String get noDocumentedStory =>
      'No documented story yet — be the first to record a memory here.';

  @override
  String get waitingToSync => 'Waiting to sync';

  @override
  String get saveThisPlace => 'Save this place';

  @override
  String get savedPlace => 'Saved';

  @override
  String get listenNarration => 'Listen';

  @override
  String get stopNarration => 'Stop';

  @override
  String get recordMemory => 'Record voice memory';

  @override
  String get compareMemories => 'Compare accounts';

  @override
  String get consentRequiredBanner =>
      'Named person detected. Hidden from others until consent is confirmed.';

  @override
  String get sensitiveNote => 'Personal recollection, not verified fact.';

  @override
  String get dataIncomplete => 'Data incomplete';

  @override
  String get urgentDocDrive => 'Urgent documentation drive';

  @override
  String get downloadRegionPack => 'Download region pack';

  @override
  String get whatHappenedHere => 'What happened here?';
}
