import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_hi.dart';
import 'app_localizations_te.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    ...GlobalMaterialLocalizations.delegates,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('hi'),
    Locale('te')
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'ECHOSCAPE Heritage'**
  String get appTitle;

  /// No description provided for @discoverTab.
  ///
  /// In en, this message translates to:
  /// **'Discover'**
  String get discoverTab;

  /// No description provided for @contributeTab.
  ///
  /// In en, this message translates to:
  /// **'Record'**
  String get contributeTab;

  /// No description provided for @heatmapTab.
  ///
  /// In en, this message translates to:
  /// **'Heatmap'**
  String get heatmapTab;

  /// No description provided for @alertsTab.
  ///
  /// In en, this message translates to:
  /// **'Alerts'**
  String get alertsTab;

  /// No description provided for @offlineTab.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get offlineTab;

  /// No description provided for @settingsTab.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTab;

  /// No description provided for @citizenMode.
  ///
  /// In en, this message translates to:
  /// **'Citizen'**
  String get citizenMode;

  /// No description provided for @orgMode.
  ///
  /// In en, this message translates to:
  /// **'Organization'**
  String get orgMode;

  /// No description provided for @noDocumentedStory.
  ///
  /// In en, this message translates to:
  /// **'No documented story yet — be the first to record a memory here.'**
  String get noDocumentedStory;

  /// No description provided for @waitingToSync.
  ///
  /// In en, this message translates to:
  /// **'Waiting to sync'**
  String get waitingToSync;

  /// No description provided for @saveThisPlace.
  ///
  /// In en, this message translates to:
  /// **'Save this place'**
  String get saveThisPlace;

  /// No description provided for @savedPlace.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get savedPlace;

  /// No description provided for @listenNarration.
  ///
  /// In en, this message translates to:
  /// **'Listen'**
  String get listenNarration;

  /// No description provided for @stopNarration.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stopNarration;

  /// No description provided for @recordMemory.
  ///
  /// In en, this message translates to:
  /// **'Record voice memory'**
  String get recordMemory;

  /// No description provided for @compareMemories.
  ///
  /// In en, this message translates to:
  /// **'Compare accounts'**
  String get compareMemories;

  /// No description provided for @consentRequiredBanner.
  ///
  /// In en, this message translates to:
  /// **'Named person detected. Hidden from others until consent is confirmed.'**
  String get consentRequiredBanner;

  /// No description provided for @sensitiveNote.
  ///
  /// In en, this message translates to:
  /// **'Personal recollection, not verified fact.'**
  String get sensitiveNote;

  /// No description provided for @dataIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Data incomplete'**
  String get dataIncomplete;

  /// No description provided for @urgentDocDrive.
  ///
  /// In en, this message translates to:
  /// **'Urgent documentation drive'**
  String get urgentDocDrive;

  /// No description provided for @downloadRegionPack.
  ///
  /// In en, this message translates to:
  /// **'Download region pack'**
  String get downloadRegionPack;

  /// No description provided for @whatHappenedHere.
  ///
  /// In en, this message translates to:
  /// **'What happened here?'**
  String get whatHappenedHere;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'hi', 'te'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'hi':
      return AppLocalizationsHi();
    case 'te':
      return AppLocalizationsTe();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
