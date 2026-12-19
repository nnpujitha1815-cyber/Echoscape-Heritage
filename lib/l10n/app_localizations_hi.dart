// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hindi (`hi`).
class AppLocalizationsHi extends AppLocalizations {
  AppLocalizationsHi([String locale = 'hi']) : super(locale);

  @override
  String get appTitle => 'इकोस्केप विरासत';

  @override
  String get discoverTab => 'खोजें';

  @override
  String get contributeTab => 'रिकॉर्ड';

  @override
  String get heatmapTab => 'हीटमैप';

  @override
  String get alertsTab => 'अलर्ट';

  @override
  String get offlineTab => 'ऑफ़लाइन';

  @override
  String get settingsTab => 'सेटिंग्स';

  @override
  String get citizenMode => 'नागरिक';

  @override
  String get orgMode => 'संगठन';

  @override
  String get noDocumentedStory =>
      'अभी कोई दर्ज कहानी नहीं है — यहाँ अपनी पहली स्मृति रिकॉर्ड करें।';

  @override
  String get waitingToSync => 'सिंक की प्रतीक्षा में';

  @override
  String get saveThisPlace => 'इस स्थान को सहेजें';

  @override
  String get savedPlace => 'सहेजा गया';

  @override
  String get listenNarration => 'सुनें';

  @override
  String get stopNarration => 'रोकें';

  @override
  String get recordMemory => 'वॉइस स्मृति रिकॉर्ड करें';

  @override
  String get compareMemories => 'खातों की तुलना करें';

  @override
  String get consentRequiredBanner =>
      'व्यक्ति का नाम पहचाना गया। सहमति की पुष्टि होने तक दूसरों से छिपा रहेगा।';

  @override
  String get sensitiveNote => 'व्यक्तिगत स्मरण, सत्यापित तथ्य नहीं।';

  @override
  String get dataIncomplete => 'डेटा अधूरा';

  @override
  String get urgentDocDrive => 'अत्यावश्यक प्रलेखन अभियान';

  @override
  String get downloadRegionPack => 'क्षेत्र पैक डाउनलोड करें';

  @override
  String get whatHappenedHere => 'यहाँ क्या हुआ था?';
}
