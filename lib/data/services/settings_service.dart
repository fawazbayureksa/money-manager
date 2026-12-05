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
  });

  final String currencyCode;
  final ThemeMode themeMode;
  final bool autoBackupEnabled;
  final String? autoBackupFolderPath;
  final DateTime? lastAutoBackupAt;
  final bool appLockEnabled;

  CurrencyPreset get currency => currencyPresetByCode(currencyCode);

  AppSettings copyWith({
    String? currencyCode,
    ThemeMode? themeMode,
    bool? autoBackupEnabled,
    String? autoBackupFolderPath,
    bool clearAutoBackupFolderPath = false,
    DateTime? lastAutoBackupAt,
    bool? appLockEnabled,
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
          ),
        );

  static const _keyCurrency = 'currency_code';
  static const _keyTheme = 'theme_mode';
  static const _keyAutoBackupEnabled = 'auto_backup_enabled';
  static const _keyAutoBackupFolder = 'auto_backup_folder';
  static const _keyLastAutoBackupAt = 'last_auto_backup_at';
  static const _keyAppLockEnabled = 'app_lock_enabled';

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
}
