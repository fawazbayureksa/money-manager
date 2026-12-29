import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/database/app_database.dart';
import '../../data/database/daos/bill_dao.dart';
import '../../data/database/daos/budget_dao.dart';
import '../../data/database/daos/wallet_dao.dart';
import '../../data/services/backup_service.dart';
import '../../data/services/biometric_auth_service.dart';
import '../../data/services/notification_service.dart';
import '../../data/services/settings_service.dart';
import '../utils/date_utils.dart';

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPreferencesProvider must be overridden');
});

final settingsProvider =
    StateNotifierProvider<SettingsNotifier, AppSettings>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return SettingsNotifier(prefs);
});

class FeatureFlags {
  const FeatureFlags({required this.isFullMode});

  final bool isFullMode;

  bool get enableBudgets => isFullMode;
  bool get enableRecurringBills => isFullMode;
  bool get enableSavingsGoals => isFullMode;
}

final featureFlagsProvider = Provider<FeatureFlags>((ref) {
  final fullMode = ref.watch(
    settingsProvider.select((s) => s.fullModeEnabled),
  );
  return FeatureFlags(isFullMode: fullMode);
});

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService(ref.watch(databaseProvider));
});

final biometricAuthServiceProvider = Provider<BiometricAuthService>((ref) {
  return BiometricAuthService();
});

final notificationServiceProvider = Provider<NotificationService>((ref) {
  final service = NotificationService(ref.watch(databaseProvider));
  ref.onDispose(service.dispose);
  return service;
});

final autoBackupRunnerProvider = Provider<AutoBackupRunner>((ref) {
  return AutoBackupRunner(ref);
});

/// Coordinates daily automatic backups and manual backup-to-folder runs
/// while preventing concurrent writes.
class AutoBackupRunner {
  AutoBackupRunner(this._ref);

  final Ref _ref;
  bool _isRunning = false;

  Future<File?> runIfDue() async {
    final settings = _ref.read(settingsProvider);
    if (!settings.autoBackupEnabled) return null;
    if (!BackupService.isDueForDailyBackup(settings.lastAutoBackupAt)) {
      return null;
    }
    try {
      return await runNow();
    } catch (_) {
      // Background auto-backup should never interrupt app startup/resume.
      return null;
    }
  }

  Future<File?> runNow() async {
    if (_isRunning) return null;
    _isRunning = true;
    try {
      final settings = _ref.read(settingsProvider);
      final file = await _ref.read(backupServiceProvider).exportDailyBackup(
            folderPath: settings.autoBackupFolderPath,
          );
      await _ref.read(settingsProvider.notifier).setLastAutoBackupAt(
            DateTime.now(),
          );
      return file;
    } finally {
      _isRunning = false;
    }
  }
}

final walletsProvider = StreamProvider<List<WalletWithBalance>>((ref) {
  return ref.watch(databaseProvider).walletDao.watchWalletsWithBalances();
});

final allWalletsProvider = StreamProvider<List<WalletWithBalance>>((ref) {
  return ref
      .watch(databaseProvider)
      .walletDao
      .watchWalletsWithBalances(includeArchived: true);
});

final totalNetWorthProvider = Provider<int>((ref) {
  final wallets = ref.watch(walletsProvider).valueOrNull ?? [];
  return wallets.fold<int>(0, (sum, w) => sum + w.balanceMinor);
});

final savingsGoalsProvider = Provider<List<WalletWithBalance>>((ref) {
  final wallets = ref.watch(walletsProvider).valueOrNull ?? [];
  return wallets.where((w) => w.hasSavingsGoal).toList();
});

final expenseCategoriesProvider = StreamProvider<List<Category>>((ref) {
  return ref
      .watch(databaseProvider)
      .categoryDao
      .watchCategories(categoryType: 'expense');
});

final incomeCategoriesProvider = StreamProvider<List<Category>>((ref) {
  return ref
      .watch(databaseProvider)
      .categoryDao
      .watchCategories(categoryType: 'income');
});

final activeBillsProvider = StreamProvider<List<RecurringBillDetail>>((ref) {
  return ref.watch(databaseProvider).billDao.watchBills(isActive: true);
});

final pausedBillsProvider = StreamProvider<List<RecurringBillDetail>>((ref) {
  return ref.watch(databaseProvider).billDao.watchBills(isActive: false);
});

final dueBillsProvider = Provider<List<RecurringBillDetail>>((ref) {
  final active = ref.watch(activeBillsProvider).valueOrNull ?? [];
  final todayEnd = AppDateUtils.dateOnly(DateTime.now()).add(
    const Duration(days: 3),
  );
  return active
      .where((b) => !b.bill.nextDueDate.isAfter(todayEnd))
      .toList();
});

final currentMonthBudgetsProvider = StreamProvider<List<BudgetProgress>>((ref) {
  final now = DateTime.now();
  return ref.watch(databaseProvider).budgetDao.watchMonthlyBudgetProgress(now);
});
