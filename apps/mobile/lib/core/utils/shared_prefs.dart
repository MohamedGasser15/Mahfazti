import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:my_wallet/core/constants/app_constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SharedPrefs {
  static late SharedPreferences _prefs;
  static final ValueNotifier<String> currencyNotifier = ValueNotifier<String>(
    'EGP',
  );
  static const FlutterSecureStorage _secure = FlutterSecureStorage();

  static String? _authToken;
  static String? _refreshToken;
  static String? _userData;

  static Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    currencyNotifier.value =
        _prefs.getString(AppConstants.selectedCurrencyKey) ?? 'EGP';
    _authToken = await _secure.read(key: AppConstants.authTokenKey);
    _refreshToken = await _secure.read(key: AppConstants.refreshTokenKey);
    _userData = await _secure.read(key: AppConstants.userDataKey);
  }

  // First Time Check
  static bool get isFirstTime {
    return _prefs.getBool(AppConstants.isFirstTimeKey) ?? true;
  }

  static Future<void> setFirstTime(bool value) async {
    await _prefs.setBool(AppConstants.isFirstTimeKey, value);
  }

  // Auth Token (stored securely)
  static String? get authToken => _authToken;

  static Future<void> setAuthToken(String token) async {
    _authToken = token;
    await _secure.write(key: AppConstants.authTokenKey, value: token);
  }

  static Future<void> removeAuthToken() async {
    _authToken = null;
    await _secure.delete(key: AppConstants.authTokenKey);
  }

  // Refresh Token (stored securely)
  static String? get refreshToken => _refreshToken;

  static Future<void> setRefreshToken(String token) async {
    _refreshToken = token;
    await _secure.write(key: AppConstants.refreshTokenKey, value: token);
  }

  static Future<void> removeRefreshToken() async {
    _refreshToken = null;
    await _secure.delete(key: AppConstants.refreshTokenKey);
  }

  // Selected Currency
  static String? get currency {
    try {
      return _prefs.getString(AppConstants.selectedCurrencyKey);
    } catch (_) {
      return null;
    }
  }

  static Future<String?> getCurrency() async {
    final saved = _prefs.getString(AppConstants.selectedCurrencyKey);
    return saved ?? 'EGP';
  }

  static Future<void> setCurrency(String currency) async {
    await _prefs.setString(AppConstants.selectedCurrencyKey, currency);
    if (currencyNotifier.value != currency) {
      currencyNotifier.value = currency;
    }
  }

  // User Data (stored securely)
  // Ask assistant (custom name)
  static const String _defaultAssistantName = 'Mahfazti AI';

  static String get assistantName {
    final saved = _prefs.getString('ask_assistant_name')?.trim();
    return (saved == null || saved.isEmpty) ? _defaultAssistantName : saved;
  }

  static Future<void> setAssistantName(String? value) async {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      await _prefs.remove('ask_assistant_name');
      return;
    }
    await _prefs.setString('ask_assistant_name', trimmed);
  }

  static String? get userData => _userData;

  static Future<String?> getUserData() async => _userData;

  static Future<void> setUserData(String data) async {
    _userData = data;
    await _secure.write(key: AppConstants.userDataKey, value: data);
  }

  static Future<void> removeUserData() async {
    _userData = null;
    await _secure.delete(key: AppConstants.userDataKey);
  }

  // App Language
  static String get appLanguage {
    return _prefs.getString(AppConstants.appLanguageKey) ?? AppConstants.arabic;
  }

  static Future<void> setAppLanguage(String language) async {
    await _prefs.setString(AppConstants.appLanguageKey, language);
  }

  // Generic Secure Storage
  static Future<void> setSecureString(String key, String value) async {
    await _secure.write(key: key, value: value);
  }

  static Future<String?> getSecureString(String key) async {
    return await _secure.read(key: key);
  }

  static Future<void> removeSecureKey(String key) async {
    await _secure.delete(key: key);
  }

  // Generic SharedPreferences
  static Future<void> setBool(String key, bool value) async {
    await _prefs.setBool(key, value);
  }

  static Future<void> setString(String key, String value) async {
    await _prefs.setString(key, value);
  }

  static Future<void> setValue(String key, dynamic value) async {
    if (value is String) {
      await _prefs.setString(key, value);
    } else if (value is bool) {
      await _prefs.setBool(key, value);
    } else if (value is int) {
      await _prefs.setInt(key, value);
    } else if (value is double) {
      await _prefs.setDouble(key, value);
    }
  }

  static String? getStringValue(String key) {
    try {
      return _prefs.getString(key);
    } catch (_) {
      return null;
    }
  }

  static bool? getBoolValue(String key) {
    try {
      return _prefs.getBool(key);
    } catch (_) {
      return null;
    }
  }

  static Future<void> removeKey(String key) async {
    await _prefs.remove(key);
  }

  // Get Started Onboarding Cards
  static const String _getStartedDismissedCardsKey =
      'get_started_dismissed_cards';
  static const String _getStartedInsightsExploredKey =
      'get_started_insights_explored';

  static Set<String> getDismissedGetStartedCards() {
    try {
      final list = _prefs.getStringList(_getStartedDismissedCardsKey);
      return list == null ? <String>{} : list.toSet();
    } catch (_) {
      return <String>{};
    }
  }

  static Future<void> setDismissedGetStartedCards(Set<String> ids) async {
    try {
      await _prefs.setStringList(
        _getStartedDismissedCardsKey,
        ids.toList(growable: false),
      );
    } catch (_) {}
  }

  static bool get getStartedInsightsExplored {
    try {
      return _prefs.getBool(_getStartedInsightsExploredKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> setGetStartedInsightsExplored(bool value) async {
    try {
      await _prefs.setBool(_getStartedInsightsExploredKey, value);
    } catch (_) {}
  }

  static Future<void> clearAll() async {
    await _prefs.clear();
    await _secure.deleteAll();
    _authToken = null;
    _refreshToken = null;
    _userData = null;
  }
}
