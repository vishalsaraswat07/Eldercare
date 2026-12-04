import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// User profile and preferences. All values are persisted locally on the phone.
class SettingsProvider extends ChangeNotifier {
  SettingsProvider(this._prefs) {
    _load();
  }

  final SharedPreferences _prefs;

  static const String _kName = 'user_name';
  static const String _kAge = 'user_age';
  static const String _kConditions = 'user_conditions';
  static const String _kMedications = 'user_medications';
  static const String _kSymptoms = 'user_symptoms';
  static const String _kNotifications = 'notifications_enabled';
  static const String _kAutoReconnect = 'auto_reconnect';
  static const String _kAutoSms = 'auto_open_sms';
  static const String _kFallSensitivity = 'fall_sensitivity';
  static const String _kOnboarded = 'onboarded';

  String userName = '';
  int? age;
  List<String> conditions = <String>[];
  List<String> medications = <String>[];
  String currentSymptoms = '';
  bool notificationsEnabled = true;
  bool autoReconnect = true;
  bool autoOpenSms = true;
  double fallSensitivity = 0.5;
  bool onboarded = false;

  void _load() {
    userName = _prefs.getString(_kName) ?? '';
    final int? savedAge = _prefs.getInt(_kAge);
    age = savedAge != null && savedAge > 0 ? savedAge : null;
    conditions = _prefs.getStringList(_kConditions) ?? <String>[];
    medications = _prefs.getStringList(_kMedications) ?? <String>[];
    currentSymptoms = _prefs.getString(_kSymptoms) ?? '';
    notificationsEnabled = _prefs.getBool(_kNotifications) ?? true;
    autoReconnect = _prefs.getBool(_kAutoReconnect) ?? true;
    autoOpenSms = _prefs.getBool(_kAutoSms) ?? true;
    fallSensitivity = _prefs.getDouble(_kFallSensitivity) ?? 0.5;
    onboarded = _prefs.getBool(_kOnboarded) ?? false;
  }

  bool get hasProfile => userName.trim().isNotEmpty;

  String get displayName => userName.trim().isEmpty ? 'Eldercare user' : userName;

  Future<void> setName(String value) async {
    userName = value.trim();
    await _prefs.setString(_kName, userName);
    notifyListeners();
  }

  Future<void> setAge(int? value) async {
    age = value;
    if (value == null || value <= 0) {
      await _prefs.remove(_kAge);
    } else {
      await _prefs.setInt(_kAge, value);
    }
    notifyListeners();
  }

  Future<void> setConditions(List<String> values) async {
    conditions = values
        .map((String v) => v.trim())
        .where((String v) => v.isNotEmpty)
        .toList();
    await _prefs.setStringList(_kConditions, conditions);
    notifyListeners();
  }

  Future<void> setMedications(List<String> values) async {
    medications = values
        .map((String v) => v.trim())
        .where((String v) => v.isNotEmpty)
        .toList();
    await _prefs.setStringList(_kMedications, medications);
    notifyListeners();
  }

  Future<void> setCurrentSymptoms(String value) async {
    currentSymptoms = value.trim();
    await _prefs.setString(_kSymptoms, currentSymptoms);
    notifyListeners();
  }

  Future<void> setNotificationsEnabled(bool value) async {
    notificationsEnabled = value;
    await _prefs.setBool(_kNotifications, value);
    notifyListeners();
  }

  Future<void> setAutoReconnect(bool value) async {
    autoReconnect = value;
    await _prefs.setBool(_kAutoReconnect, value);
    notifyListeners();
  }

  Future<void> setAutoOpenSms(bool value) async {
    autoOpenSms = value;
    await _prefs.setBool(_kAutoSms, value);
    notifyListeners();
  }

  Future<void> setFallSensitivity(double value) async {
    fallSensitivity = value.clamp(0.0, 1.0);
    await _prefs.setDouble(_kFallSensitivity, fallSensitivity);
    notifyListeners();
  }

  Future<void> completeOnboarding() async {
    onboarded = true;
    await _prefs.setBool(_kOnboarded, true);
    notifyListeners();
  }

  Future<void> resetProfile() async {
    await _prefs.remove(_kName);
    await _prefs.remove(_kAge);
    await _prefs.remove(_kConditions);
    await _prefs.remove(_kMedications);
    await _prefs.remove(_kSymptoms);
    userName = '';
    age = null;
    conditions = <String>[];
    medications = <String>[];
    currentSymptoms = '';
    notifyListeners();
  }
}
