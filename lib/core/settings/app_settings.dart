import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppMode { citizen, organization }

class AppSettingsState {
  const AppSettingsState({
    this.localeCode = 'en',
    this.mode = AppMode.citizen,
    this.audioFirstMode = false,
    this.largeText = false,
    this.highContrast = false,
    this.calmMode = false,
    this.notificationsEnabled = false, // OFF by default per spec
    this.quietHoursStart = 22,
    this.quietHoursEnd = 7,
    this.apiBaseUrl = 'http://localhost:8080',
    this.showDemoScenario = true, // ON by default, every item tagged DEMO SCENARIO
    this.offlineModeSimulated = false,
    this.selectedCity = 'Hyderabad · Charminar Pilot',
  });

  final String localeCode;
  final AppMode mode;
  final bool audioFirstMode;
  final bool largeText;
  final bool highContrast;
  final bool calmMode;
  final bool notificationsEnabled;
  final int quietHoursStart;
  final int quietHoursEnd;
  final String apiBaseUrl;
  final bool showDemoScenario;
  final bool offlineModeSimulated;
  final String selectedCity;

  bool isQuietHour(DateTime now) {
    final hour = now.hour;
    if (quietHoursStart > quietHoursEnd) {
      return hour >= quietHoursStart || hour < quietHoursEnd;
    }
    return hour >= quietHoursStart && hour < quietHoursEnd;
  }

  AppSettingsState copyWith({
    String? localeCode,
    AppMode? mode,
    bool? audioFirstMode,
    bool? largeText,
    bool? highContrast,
    bool? calmMode,
    bool? notificationsEnabled,
    int? quietHoursStart,
    int? quietHoursEnd,
    String? apiBaseUrl,
    bool? showDemoScenario,
    bool? offlineModeSimulated,
    String? selectedCity,
  }) {
    return AppSettingsState(
      localeCode: localeCode ?? this.localeCode,
      mode: mode ?? this.mode,
      audioFirstMode: audioFirstMode ?? this.audioFirstMode,
      largeText: largeText ?? this.largeText,
      highContrast: highContrast ?? this.highContrast,
      calmMode: calmMode ?? this.calmMode,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      quietHoursStart: quietHoursStart ?? this.quietHoursStart,
      quietHoursEnd: quietHoursEnd ?? this.quietHoursEnd,
      apiBaseUrl: apiBaseUrl ?? this.apiBaseUrl,
      showDemoScenario: showDemoScenario ?? this.showDemoScenario,
      offlineModeSimulated: offlineModeSimulated ?? this.offlineModeSimulated,
      selectedCity: selectedCity ?? this.selectedCity,
    );
  }
}

class AppSettingsNotifier extends StateNotifier<AppSettingsState> {
  AppSettingsNotifier() : super(const AppSettingsState()) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = AppSettingsState(
      localeCode: prefs.getString('locale') ?? 'en',
      mode: prefs.getString('mode') == 'org'
          ? AppMode.organization
          : AppMode.citizen,
      audioFirstMode: prefs.getBool('audio_first') ?? false,
      largeText: prefs.getBool('large_text') ?? false,
      highContrast: prefs.getBool('high_contrast') ?? false,
      calmMode: prefs.getBool('calm_mode') ?? false,
      notificationsEnabled: prefs.getBool('notifications') ?? false,
      quietHoursStart: prefs.getInt('quiet_start') ?? 22,
      quietHoursEnd: prefs.getInt('quiet_end') ?? 7,
      apiBaseUrl: prefs.getString('api_base_url') ?? 'http://localhost:8080',
      showDemoScenario: prefs.getBool('show_demo_scenario') ?? true,
      offlineModeSimulated: prefs.getBool('offline_mode_sim') ?? false,
      selectedCity:
          prefs.getString('selected_city') ?? 'Hyderabad · Charminar Pilot',
    );
  }

  Future<void> setLocale(String code) async {
    state = state.copyWith(localeCode: code);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('locale', code);
  }

  Future<void> setMode(AppMode mode) async {
    state = state.copyWith(mode: mode);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        'mode', mode == AppMode.organization ? 'org' : 'citizen');
  }

  Future<void> setShowDemoScenario(bool value) async {
    state = state.copyWith(showDemoScenario: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('show_demo_scenario', value);
  }

  Future<void> setOfflineModeSimulated(bool value) async {
    state = state.copyWith(offlineModeSimulated: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('offline_mode_sim', value);
  }

  Future<void> setSelectedCity(String city) async {
    state = state.copyWith(selectedCity: city);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('selected_city', city);
  }

  Future<void> setAudioFirst(bool value) async {
    state = state.copyWith(audioFirstMode: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('audio_first', value);
  }

  Future<void> setLargeText(bool value) async {
    state = state.copyWith(largeText: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('large_text', value);
  }

  Future<void> setHighContrast(bool value) async {
    state = state.copyWith(highContrast: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('high_contrast', value);
  }

  Future<void> setCalmMode(bool value) async {
    state = state.copyWith(calmMode: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('calm_mode', value);
  }

  Future<void> setNotificationsEnabled(bool value) async {
    state = state.copyWith(notificationsEnabled: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notifications', value);
  }

  Future<void> setQuietHours(int start, int end) async {
    state = state.copyWith(quietHoursStart: start, quietHoursEnd: end);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('quiet_start', start);
    await prefs.setInt('quiet_end', end);
  }

  Future<void> setApiBaseUrl(String url) async {
    final clean = url.trim().replaceAll(RegExp(r'/$'), '');
    state = state.copyWith(apiBaseUrl: clean);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('api_base_url', clean);
  }
}

final appSettingsProvider =
    StateNotifierProvider<AppSettingsNotifier, AppSettingsState>(
  (ref) => AppSettingsNotifier(),
);
