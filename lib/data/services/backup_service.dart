import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import '../database/app_database.dart';

class BackupService {
  const BackupService(this.db);

  final AppDatabase db;

  /// Builds the formatted JSON backup payload for all local data.
  Future<String> buildBackupJson() async {
    final walletsList = await db.select(db.wallets).get();
    final categoriesList = await db.select(db.categories).get();
    final billsList = await db.select(db.recurringBills).get();
    final txList = await db.select(db.transactions).get();
    final budgetsList = await db.select(db.budgets).get();

    final payload = {
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'wallets': walletsList
          .map((w) => {
                'id': w.id,
                'name': w.name,
                'walletType': w.walletType,
                'initialBalanceMinor': w.initialBalanceMinor,
                'iconCodePoint': w.iconCodePoint,
                'colorValue': w.colorValue,
                'isArchived': w.isArchived,
                'sortOrder': w.sortOrder,
                'targetAmountMinor': w.targetAmountMinor,
                'targetDate': w.targetDate?.toIso8601String(),
                'createdAt': w.createdAt.toIso8601String(),
              })
          .toList(),
      'categories': categoriesList
          .map((c) => {
                'id': c.id,
                'name': c.name,
                'categoryType': c.categoryType,
                'iconCodePoint': c.iconCodePoint,
                'colorValue': c.colorValue,
                'isSystemDefault': c.isSystemDefault,
                'isArchived': c.isArchived,
                'sortOrder': c.sortOrder,
              })
          .toList(),
      'recurringBills': billsList
          .map((b) => {
                'id': b.id,
                'title': b.title,
                'amountMinor': b.amountMinor,
                'walletId': b.walletId,
                'categoryId': b.categoryId,
                'frequency': b.frequency,
                'nextDueDate': b.nextDueDate.toIso8601String(),
                'isActive': b.isActive,
                'note': b.note,
                'createdAt': b.createdAt.toIso8601String(),
              })
          .toList(),
      'transactions': txList
          .map((t) => {
                'id': t.id,
                'txType': t.txType,
                'amountMinor': t.amountMinor,
                'walletId': t.walletId,
                'destinationWalletId': t.destinationWalletId,
                'categoryId': t.categoryId,
                'recurringBillId': t.recurringBillId,
                'note': t.note,
                'transactionDate': t.transactionDate.toIso8601String(),
                'createdAt': t.createdAt.toIso8601String(),
              })
          .toList(),
      'budgets': budgetsList
          .map((b) => {
                'id': b.id,
                'categoryId': b.categoryId,
                'amountMinor': b.amountMinor,
                'createdAt': b.createdAt.toIso8601String(),
                'updatedAt': b.updatedAt.toIso8601String(),
              })
          .toList(),
    };

    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  Future<File> exportToJsonFile() async {
    final dir = await getTemporaryDirectory();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final file = File(p.join(dir.path, 'money_manager_backup_$timestamp.json'));
    await file.writeAsString(await buildBackupJson());
    return file;
  }

  /// Returns true when the app has permission to write to user-selected
  /// external storage folders.
  static Future<bool> hasStoragePermission() async {
    if (!Platform.isAndroid) return true;
    final manageStatus = await Permission.manageExternalStorage.status;
    if (manageStatus.isGranted) return true;
    // On Android 10 and below (API < 30), manageExternalStorage is restricted;
    // fall back to legacy storage permission.
    if (manageStatus.isRestricted) {
      return Permission.storage.isGranted;
    }
    return false;
  }

  /// Requests permission to write to user-selected external storage folders.
  static Future<bool> requestStoragePermission() async {
    if (!Platform.isAndroid) return true;
    final manageStatus = await Permission.manageExternalStorage.status;
    if (manageStatus.isGranted) return true;

    if (manageStatus.isRestricted) {
      final storageStatus = await Permission.storage.request();
      return storageStatus.isGranted;
    }

    final requested = await Permission.manageExternalStorage.request();
    return requested.isGranted;
  }

  /// Resolves the default directory for automatic daily backups.
  /// Prefers the platform Downloads directory when available, otherwise falls
  /// back to an app-local `backups` folder.
  Future<Directory> resolveDefaultBackupDirectory() async {
    final downloads = await getDownloadsDirectory();
    if (downloads != null) {
      return Directory(p.join(downloads.path, 'RexxflowBackups'));
    }
    final docs = await getApplicationDocumentsDirectory();
    return Directory(p.join(docs.path, 'backups'));
  }

  Future<File> _writeBackupToDirectory(
    Directory targetDir,
    String fileName,
    String jsonContent,
  ) async {
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }
    final file = File(p.join(targetDir.path, fileName));
    await file.writeAsString(jsonContent);
    return file;
  }

  /// Writes a daily backup file (`money_manager_backup_YYYY-MM-DD.json`) to
  /// [folderPath] (or the default backup directory when null/empty).
  Future<File> exportDailyBackup({
    String? folderPath,
    DateTime? now,
  }) async {
    final hasCustomFolder = folderPath != null && folderPath.isNotEmpty;
    if (hasCustomFolder && Platform.isAndroid) {
      final granted = await hasStoragePermission();
      if (!granted) {
        throw const FileSystemException(
          'Storage access permission is required to save backups to this folder.',
        );
      }
    }

    final date = now ?? DateTime.now();
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    final fileName = 'money_manager_backup_$y-$m-$d.json';
    final jsonContent = await buildBackupJson();

    if (hasCustomFolder) {
      return _writeBackupToDirectory(
        Directory(folderPath),
        fileName,
        jsonContent,
      );
    }

    final defaultDir = await resolveDefaultBackupDirectory();
    try {
      return await _writeBackupToDirectory(defaultDir, fileName, jsonContent);
    } on FileSystemException {
      final docs = await getApplicationDocumentsDirectory();
      final fallbackDir = Directory(p.join(docs.path, 'backups'));
      return _writeBackupToDirectory(fallbackDir, fileName, jsonContent);
    }
  }

  /// Returns true when no automatic backup has been recorded for today yet.
  static bool isDueForDailyBackup(
    DateTime? lastAutoBackupAt, {
    DateTime? now,
  }) {
    if (lastAutoBackupAt == null) return true;
    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    final lastDay = DateTime(
      lastAutoBackupAt.year,
      lastAutoBackupAt.month,
      lastAutoBackupAt.day,
    );
    return lastDay.isBefore(today);
  }

  Future<void> restoreFromJsonString(String jsonStr) async {
    final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
    if (decoded['version'] != 1) {
      throw const FormatException('Unsupported backup version');
    }

    final walletsJson = (decoded['wallets'] as List).cast<Map<String, dynamic>>();
    final categoriesJson =
        (decoded['categories'] as List).cast<Map<String, dynamic>>();
    final billsJson =
        (decoded['recurringBills'] as List).cast<Map<String, dynamic>>();
    final txJson =
        (decoded['transactions'] as List).cast<Map<String, dynamic>>();
    final budgetsJson =
        ((decoded['budgets'] as List?) ?? const []).cast<Map<String, dynamic>>();

    await db.transaction(() async {
      await db.delete(db.transactions).go();
      await db.delete(db.recurringBills).go();
      await db.delete(db.budgets).go();
      await db.delete(db.categories).go();
      await db.delete(db.wallets).go();

      for (final w in walletsJson) {
        await db.into(db.wallets).insert(
              WalletsCompanion.insert(
                id: Value(w['id'] as int),
                name: w['name'] as String,
                walletType: Value(w['walletType'] as String),
                initialBalanceMinor: Value(w['initialBalanceMinor'] as int),
                iconCodePoint: w['iconCodePoint'] as int,
                colorValue: w['colorValue'] as int,
                isArchived: Value(w['isArchived'] as bool),
                sortOrder: Value(w['sortOrder'] as int),
                targetAmountMinor: Value(w['targetAmountMinor'] as int?),
                targetDate: Value(
                  w['targetDate'] != null
                      ? DateTime.parse(w['targetDate'] as String)
                      : null,
                ),
                createdAt: Value(DateTime.parse(w['createdAt'] as String)),
              ),
            );
      }

      for (final c in categoriesJson) {
        await db.into(db.categories).insert(
              CategoriesCompanion.insert(
                id: Value(c['id'] as int),
                name: c['name'] as String,
                categoryType: c['categoryType'] as String,
                iconCodePoint: c['iconCodePoint'] as int,
                colorValue: c['colorValue'] as int,
                isSystemDefault: Value(c['isSystemDefault'] as bool),
                isArchived: Value(c['isArchived'] as bool),
                sortOrder: Value(c['sortOrder'] as int),
              ),
            );
      }

      for (final b in billsJson) {
        await db.into(db.recurringBills).insert(
              RecurringBillsCompanion.insert(
                id: Value(b['id'] as int),
                title: b['title'] as String,
                amountMinor: b['amountMinor'] as int,
                walletId: b['walletId'] as int,
                categoryId: b['categoryId'] as int,
                frequency: b['frequency'] as String,
                nextDueDate: DateTime.parse(b['nextDueDate'] as String),
                isActive: Value(b['isActive'] as bool),
                note: Value(b['note'] as String),
                createdAt: Value(DateTime.parse(b['createdAt'] as String)),
              ),
            );
      }

      for (final t in txJson) {
        await db.into(db.transactions).insert(
              TransactionsCompanion.insert(
                id: Value(t['id'] as int),
                txType: t['txType'] as String,
                amountMinor: t['amountMinor'] as int,
                walletId: t['walletId'] as int,
                destinationWalletId: Value(t['destinationWalletId'] as int?),
                categoryId: Value(t['categoryId'] as int?),
                recurringBillId: Value(t['recurringBillId'] as int?),
                note: Value(t['note'] as String),
                transactionDate: DateTime.parse(t['transactionDate'] as String),
                createdAt: Value(DateTime.parse(t['createdAt'] as String)),
              ),
            );
      }

      for (final b in budgetsJson) {
        await db.into(db.budgets).insert(
              BudgetsCompanion.insert(
                id: Value(b['id'] as int),
                categoryId: Value(b['categoryId'] as int?),
                amountMinor: b['amountMinor'] as int,
                createdAt: Value(DateTime.parse(b['createdAt'] as String)),
                updatedAt: Value(DateTime.parse(b['updatedAt'] as String)),
              ),
            );
      }
    });
  }
}
