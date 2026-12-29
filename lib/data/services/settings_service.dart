import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_constants.dart';

class AppSettings {
  const AppSettings({
    required this.currencyCode,
    required this.themeMode,
    required this.autoBackupEnabled,
    this.autoBackupFolderPath,
    this.lastAutoBackupAt,
    this.appLockEnabled = false,
    this.billRemindersEnabled = false,
    this.billReminderHour = 9,
    this.billReminderMinute = 0,
    this.billReminderDaysBefore = 1,
    this.fullModeEnabled = false,
    this.hasSeenModeOnboarding = false,
  });

  final String currencyCode;
  final ThemeMode themeMode;
  final bool autoBackupEnabled;
  final String? autoBackupFolderPath;
  final DateTime? lastAutoBackupAt;
  final bool appLockEnabled;
  final bool billRemindersEnabled;
  final int billReminderHour;
  final int billReminderMinute;
  final int billReminderDaysBefore;
  final bool fullModeEnabled;
  final bool hasSeenModeOnboarding;

  CurrencyPreset get currency => currencyPresetByCode(currencyCode);

  AppSettings copyWith({
    String? currencyCode,
    ThemeMode? themeMode,
    bool? autoBackupEnabled,
    String? autoBackupFolderPath,
    bool clearAutoBackupFolderPath = false,
    DateTime? lastAutoBackupAt,
    bool? appLockEnabled,
    bool? billRemindersEnabled,
    int? billReminderHour,
    int? billReminderMinute,
    int? billReminderDaysBefore,
    bool? fullModeEnabled,
    bool? hasSeenModeOnboarding,
  }) {
    return AppSettings(
      currencyCode: currencyCode ?? this.currencyCode,
      themeMode: themeMode ?? this.themeMode,
      autoBackupEnabled: autoBackupEnabled ?? this.autoBackupEnabled,
      autoBackupFolderPath: clearAutoBackupFolderPath
          ? null
          : (autoBackupFolderPath ?? this.autoBackupFolderPath),
      lastAutoBackupAt: lastAutoBackupAt ?? this.lastAutoBackupAt,
      appLockEnabled: appLockEnabled ?? this.appLockEnabled,
      billRemindersEnabled: billRemindersEnabled ?? this.billRemindersEnabled,
      billReminderHour: billReminderHour ?? this.billReminderHour,
      billReminderMinute: billReminderMinute ?? this.billReminderMinute,
      billReminderDaysBefore:
          billReminderDaysBefore ?? this.billReminderDaysBefore,
      fullModeEnabled: fullModeEnabled ?? this.fullModeEnabled,
      hasSeenModeOnboarding:
          hasSeenModeOnboarding ?? this.hasSeenModeOnboarding,
    );
  }
}

class SettingsNotifier extends StateNotifier<AppSettings> {
  SettingsNotifier(this._prefs)
      : super(
          AppSettings(
            currencyCode: _prefs.getString(_keyCurrency) ?? 'USD',
            themeMode: ThemeMode.values.firstWhere(
              (m) => m.name == (_prefs.getString(_keyTheme) ?? 'system'),
              orElse: () => ThemeMode.system,
            ),
            autoBackupEnabled: _prefs.getBool(_keyAutoBackupEnabled) ?? false,
            autoBackupFolderPath: _prefs.getString(_keyAutoBackupFolder),
            lastAutoBackupAt: _parseDateTime(
              _prefs.getString(_keyLastAutoBackupAt),
            ),
            appLockEnabled: _prefs.getBool(_keyAppLockEnabled) ?? false,
            billRemindersEnabled:
                _prefs.getBool(_keyBillRemindersEnabled) ?? false,
            billReminderHour: _prefs.getInt(_keyBillReminderHour) ?? 9,
            billReminderMinute: _prefs.getInt(_keyBillReminderMinute) ?? 0,
            billReminderDaysBefore:
                _prefs.getInt(_keyBillReminderDaysBefore) ?? 1,
            fullModeEnabled: _prefs.getBool(_keyFullModeEnabled) ?? false,
            hasSeenModeOnboarding:
                _prefs.getBool(_keyHasSeenModeOnboarding) ?? false,
          ),
        );

  static const _keyCurrency = 'currency_code';
  static const _keyTheme = 'theme_mode';
  static const _keyAutoBackupEnabled = 'auto_backup_enabled';
  static const _keyAutoBackupFolder = 'auto_backup_folder';
  static const _keyLastAutoBackupAt = 'last_auto_backup_at';
  static const _keyAppLockEnabled = 'app_lock_enabled';
  static const _keyBillRemindersEnabled = 'bill_reminders_enabled';
  static const _keyBillReminderHour = 'bill_reminder_hour';
  static const _keyBillReminderMinute = 'bill_reminder_minute';
  static const _keyBillReminderDaysBefore = 'bill_reminder_days_before';
  static const _keyFullModeEnabled = 'full_mode_enabled';
  static const _keyHasSeenModeOnboarding = 'has_seen_mode_onboarding';

  final SharedPreferences _prefs;

  static DateTime? _parseDateTime(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  Future<void> setCurrencyCode(String code) async {
    await _prefs.setString(_keyCurrency, code);
    state = state.copyWith(currencyCode: code);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    await _prefs.setString(_keyTheme, mode.name);
    state = state.copyWith(themeMode: mode);
  }

  Future<void> setAutoBackupEnabled(bool enabled) async {
    await _prefs.setBool(_keyAutoBackupEnabled, enabled);
    state = state.copyWith(autoBackupEnabled: enabled);
  }

  Future<void> setAutoBackupFolderPath(String? path) async {
    if (path == null || path.isEmpty) {
      await _prefs.remove(_keyAutoBackupFolder);
      state = state.copyWith(clearAutoBackupFolderPath: true);
    } else {
      await _prefs.setString(_keyAutoBackupFolder, path);
      state = state.copyWith(autoBackupFolderPath: path);
    }
  }

  Future<void> setLastAutoBackupAt(DateTime timestamp) async {
    await _prefs.setString(
      _keyLastAutoBackupAt,
      timestamp.toIso8601String(),
    );
    state = state.copyWith(lastAutoBackupAt: timestamp);
  }

  Future<void> setAppLockEnabled(bool enabled) async {
    await _prefs.setBool(_keyAppLockEnabled, enabled);
    state = state.copyWith(appLockEnabled: enabled);
  }

  Future<void> setBillRemindersEnabled(bool enabled) async {
    await _prefs.setBool(_keyBillRemindersEnabled, enabled);
    state = state.copyWith(billRemindersEnabled: enabled);
  }

  Future<void> setBillReminderTime(int hour, int minute) async {
    await _prefs.setInt(_keyBillReminderHour, hour);
    await _prefs.setInt(_keyBillReminderMinute, minute);
    state = state.copyWith(
      billReminderHour: hour,
      billReminderMinute: minute,
    );
  }

  Future<void> setBillReminderDaysBefore(int days) async {
    await _prefs.setInt(_keyBillReminderDaysBefore, days);
    state = state.copyWith(billReminderDaysBefore: days);
  }

  Future<void> setFullModeEnabled(bool enabled) async {
    await _prefs.setBool(_keyFullModeEnabled, enabled);
    await _prefs.setBool(_keyHasSeenModeOnboarding, true);
    state = state.copyWith(
      fullModeEnabled: enabled,
      hasSeenModeOnboarding: true,
    );
  }

  Future<void> completeModeOnboarding({required bool fullModeEnabled}) async {
    await _prefs.setBool(_keyFullModeEnabled, fullModeEnabled);
    await _prefs.setBool(_keyHasSeenModeOnboarding, true);
    state = state.copyWith(
      fullModeEnabled: fullModeEnabled,
      hasSeenModeOnboarding: true,
    );
  }
}
