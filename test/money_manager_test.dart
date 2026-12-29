import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/app.dart';
import 'package:money_manager/core/constants/app_constants.dart';
import 'package:money_manager/core/providers/app_providers.dart';
import 'package:money_manager/core/theme/app_theme.dart';
import 'package:money_manager/core/utils/currency_formatter.dart';
import 'package:money_manager/core/utils/date_utils.dart';
import 'package:money_manager/data/database/app_database.dart';
import 'package:money_manager/data/database/daos/bill_dao.dart';
import 'package:money_manager/data/services/backup_service.dart';
import 'package:money_manager/data/services/notification_service.dart';
import 'package:money_manager/data/services/settings_service.dart';
import 'package:money_manager/features/home/home_screen.dart';
import 'package:money_manager/features/transactions/transaction_form_sheet.dart';
import 'package:money_manager/features/wallets/wallets_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoOpNotificationService extends NotificationService {
  _NoOpNotificationService(super.db);

  @override
  Future<void> initialize() async {}

  @override
  Future<void> syncBillReminders({
    required List<RecurringBillDetail> bills,
    required AppSettings settings,
  }) async {}
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('CurrencyFormatter formats and parses 2-decimal and 0-decimal currencies', () {
    final usd = currencyPresetByCode('USD');
    final idr = currencyPresetByCode('IDR');

    expect(CurrencyFormatter.format(125050, usd), '\$1,250.50');
    expect(CurrencyFormatter.parseToMinor('12.34', usd), 1234);

    expect(CurrencyFormatter.format(150000, idr), 'Rp 150.000');
    expect(CurrencyFormatter.parseToMinor('150000', idr), 150000);
  });

  test('AppDateUtils.advanceDueDate clamps end-of-month safely', () {
    final jan31 = DateTime(2025, 1, 31);
    expect(
      AppDateUtils.advanceDueDate(jan31, BillFrequency.monthly),
      DateTime(2025, 2, 28),
    );

    final jan31Leap = DateTime(2024, 1, 31);
    expect(
      AppDateUtils.advanceDueDate(jan31Leap, BillFrequency.monthly),
      DateTime(2024, 2, 29),
    );
  });

  test('Multi-wallet balances and reports exclude transfers from income/expense', () async {
    // Default Cash wallet is seeded with id 1. Add Bank wallet (id 2).
    final bankId = await db.walletDao.createWallet(
      WalletsCompanion.insert(
        name: 'Bank',
        walletType: const Value('bank'),
        initialBalanceMinor: const Value(100000), // $1,000.00
        iconCodePoint: Icons.account_balance_rounded.codePoint,
        colorValue: 0xFF4F46E5,
      ),
    );

    final now = DateTime(2026, 5, 10, 12, 0);

    // Income +$500.00 to Bank
    await db.transactionDao.createTransaction(
      TransactionsCompanion.insert(
        txType: 'income',
        amountMinor: 50000,
        walletId: bankId,
        transactionDate: now,
      ),
    );

    // Expense -$120.00 from Bank
    await db.transactionDao.createTransaction(
      TransactionsCompanion.insert(
        txType: 'expense',
        amountMinor: 12000,
        walletId: bankId,
        transactionDate: now,
      ),
    );

    // Transfer $200.00 from Bank -> Cash (id 1)
    await db.transactionDao.createTransaction(
      TransactionsCompanion.insert(
        txType: 'transfer',
        amountMinor: 20000,
        walletId: bankId,
        destinationWalletId: const Value(1),
        transactionDate: now,
      ),
    );

    final wallets = await db.walletDao.watchWalletsWithBalances().first;
    final cash = wallets.firstWhere((w) => w.wallet.id == 1);
    final bank = wallets.firstWhere((w) => w.wallet.id == bankId);

    expect(cash.balanceMinor, 20000); // 0 + 200.00
    expect(bank.balanceMinor, 118000); // 1000 + 500 - 120 - 200 = 1180.00

    final summary = await db.reportDao
        .watchPeriodSummary(
          DateTime(2026, 5, 1),
          DateTime(2026, 6, 1),
        )
        .first;
    expect(summary.incomeMinor, 50000);
    expect(summary.expenseMinor, 12000);
  });

  test('Recurring bill markAsPaid logs expense and advances nextDueDate', () async {
    final cats = await db.categoryDao.getAllCategories();
    final expenseCat = cats.firstWhere((c) => c.categoryType == 'expense');

    final billId = await db.billDao.createBill(
      RecurringBillsCompanion.insert(
        title: 'Internet',
        amountMinor: 4500,
        walletId: 1,
        categoryId: expenseCat.id,
        frequency: 'monthly',
        nextDueDate: DateTime(2026, 1, 31),
      ),
    );

    final bills = await db.billDao.watchBills(isActive: true).first;
    final detail = bills.firstWhere((b) => b.bill.id == billId);

    await db.billDao.markAsPaid(
      detail.bill,
      paidAt: DateTime(2026, 1, 31, 9, 0),
    );

    final updatedBills = await db.billDao.watchBills(isActive: true).first;
    final updated = updatedBills.firstWhere((b) => b.bill.id == billId);
    expect(updated.bill.nextDueDate, DateTime(2026, 2, 28));

    final txs = await db.transactionDao.watchTransactions().first;
    expect(txs.length, 1);
    expect(txs.first.transaction.recurringBillId, billId);
    expect(txs.first.transaction.amountMinor, 4500);
    expect(txs.first.transaction.txType, 'expense');
  });

  test('BackupService.isDueForDailyBackup checks calendar date', () {
    final now = DateTime(2026, 11, 29, 10, 0);
    expect(BackupService.isDueForDailyBackup(null, now: now), isTrue);
    expect(
      BackupService.isDueForDailyBackup(DateTime(2026, 11, 28, 23, 59), now: now),
      isTrue,
    );
    expect(
      BackupService.isDueForDailyBackup(DateTime(2026, 11, 29, 0, 1), now: now),
      isFalse,
    );
  });

  test('BackupService.exportDailyBackup writes valid JSON to specific folder', () async {
    final tempDir = await Directory.systemTemp.createTemp('rexxflow_backup_test_');
    addTearDown(() => tempDir.delete(recursive: true));

    final backupService = BackupService(db);
    final file = await backupService.exportDailyBackup(
      folderPath: tempDir.path,
      now: DateTime(2026, 11, 29, 11, 30),
    );

    expect(file.existsSync(), isTrue);
    expect(file.path, endsWith('money_manager_backup_2026-11-29.json'));

    final content = await file.readAsString();
    expect(content, contains('"version": 1'));
    expect(content, contains('"wallets"'));
  });

  test('SettingsNotifier persists appLockEnabled', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final notifier = SettingsNotifier(prefs);
    expect(notifier.state.appLockEnabled, isFalse);

    await notifier.setAppLockEnabled(true);
    expect(notifier.state.appLockEnabled, isTrue);

    final reloaded = SettingsNotifier(prefs);
    expect(reloaded.state.appLockEnabled, isTrue);
  });

  test('BudgetDao tracks overall and category monthly limits and warnings', () async {
    final wallets = await db.walletDao.watchWalletsWithBalances().first;
    final walletId = wallets.first.wallet.id;
    final expenseCats =
        await db.categoryDao.watchCategories(categoryType: 'expense').first;
    final foodCat = expenseCats.first;
    final transportCat = expenseCats[1];

    // Overall monthly limit: $100.00; Food limit: $50.00
    await db.budgetDao.upsertBudget(amountMinor: 10000);
    await db.budgetDao.upsertBudget(
      categoryId: foodCat.id,
      amountMinor: 5000,
    );

    // Log expenses in Dec 2026: $42.00 Food (84% -> warning), $65.00 Transport
    // Total = $107.00 (107% -> exceeded)
    await db.transactionDao.createTransaction(
      TransactionsCompanion.insert(
        txType: 'expense',
        amountMinor: 4200,
        walletId: walletId,
        categoryId: Value(foodCat.id),
        transactionDate: DateTime(2026, 12, 5),
      ),
    );
    await db.transactionDao.createTransaction(
      TransactionsCompanion.insert(
        txType: 'expense',
        amountMinor: 6500,
        walletId: walletId,
        categoryId: Value(transportCat.id),
        transactionDate: DateTime(2026, 12, 6),
      ),
    );
    // Transfer & previous month expense must not affect Dec 2026 budgets
    await db.transactionDao.createTransaction(
      TransactionsCompanion.insert(
        txType: 'expense',
        amountMinor: 9000,
        walletId: walletId,
        categoryId: Value(foodCat.id),
        transactionDate: DateTime(2026, 11, 20),
      ),
    );

    final decProgress = await db.budgetDao
        .watchMonthlyBudgetProgress(DateTime(2026, 12, 1))
        .first;
    expect(decProgress.length, 2);

    final overall = decProgress.firstWhere((b) => b.isOverall);
    expect(overall.spentMinor, 10700);
    expect(overall.isExceeded, isTrue);
    expect(overall.isWarning, isFalse);

    final food = decProgress.firstWhere((b) => b.category?.id == foodCat.id);
    expect(food.spentMinor, 4200);
    expect(food.isWarning, isTrue);
    expect(food.isExceeded, isFalse);

    // Upserting same category updates existing limit instead of duplicating
    await db.budgetDao.upsertBudget(
      categoryId: foodCat.id,
      amountMinor: 10000,
    );
    final updated = await db.budgetDao
        .watchMonthlyBudgetProgress(DateTime(2026, 12, 1))
        .first;
    expect(updated.length, 2);
    final updatedFood = updated.firstWhere((b) => b.category?.id == foodCat.id);
    expect(updatedFood.limitMinor, 10000);
    expect(updatedFood.isWarning, isFalse);
  });

  test('NotificationService computes reminder schedule and parses payload', () {
    final dueDate = DateTime(2026, 12, 15);
    final scheduled = NotificationService.computeReminderDateTime(
      nextDueDate: dueDate,
      daysBefore: 1,
      hour: 9,
      minute: 30,
      now: DateTime(2026, 12, 10, 8, 0),
    );
    expect(scheduled, DateTime(2026, 12, 14, 9, 30));

    // Past due-date reminder still schedules today if today's time is in future
    final fallbackToday = NotificationService.computeReminderDateTime(
      nextDueDate: DateTime(2026, 12, 10),
      daysBefore: 1,
      hour: 18,
      minute: 0,
      now: DateTime(2026, 12, 10, 10, 0),
    );
    expect(fallbackToday, DateTime(2026, 12, 10, 18, 0));

    const payload = BillNotificationPayload(
      billId: 42,
      title: 'Internet',
      amountText: '\$49.99',
    );
    final parsed = BillNotificationPayload.tryParse(payload.toJson());
    expect(parsed?.billId, 42);
    expect(parsed?.title, 'Internet');
    expect(parsed?.amountText, '\$49.99');
    expect(parsed?.isTest, isFalse);
  });

  test('SettingsNotifier persists bill reminder preferences', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final notifier = SettingsNotifier(prefs);
    expect(notifier.state.billRemindersEnabled, isFalse);
    expect(notifier.state.billReminderHour, 9);
    expect(notifier.state.billReminderMinute, 0);
    expect(notifier.state.billReminderDaysBefore, 1);

    await notifier.setBillRemindersEnabled(true);
    await notifier.setBillReminderTime(19, 45);
    await notifier.setBillReminderDaysBefore(3);

    final reloaded = SettingsNotifier(prefs);
    expect(reloaded.state.billRemindersEnabled, isTrue);
    expect(reloaded.state.billReminderHour, 19);
    expect(reloaded.state.billReminderMinute, 45);
    expect(reloaded.state.billReminderDaysBefore, 3);
  });

  test('Savings wallet CRUD and WalletWithBalance goal progress calculations', () async {
    final targetDate = DateTime(2027, 1, 10);
    final savingsId = await db.walletDao.createWallet(
      WalletsCompanion.insert(
        name: 'Emergency Fund',
        walletType: const Value('savings'),
        initialBalanceMinor: const Value(20000), // $200.00
        iconCodePoint: Icons.savings_rounded.codePoint,
        colorValue: 0xFF0D9488,
        targetAmountMinor: const Value(100000), // $1,000.00
        targetDate: Value(targetDate),
      ),
    );

    // Non-savings wallet even if targetAmountMinor were passed should not count as goal
    final cashLikeId = await db.walletDao.createWallet(
      WalletsCompanion.insert(
        name: 'Checking',
        walletType: const Value('bank'),
        initialBalanceMinor: const Value(300000),
        iconCodePoint: Icons.account_balance_rounded.codePoint,
        colorValue: 0xFF4F46E5,
      ),
    );

    var wallets = await db.walletDao.watchWalletsWithBalances().first;
    var goal = wallets.firstWhere((w) => w.wallet.id == savingsId);
    final bank = wallets.firstWhere((w) => w.wallet.id == cashLikeId);

    expect(bank.hasSavingsGoal, isFalse);
    expect(goal.hasSavingsGoal, isTrue);
    expect(goal.goalProgress, closeTo(0.20, 0.0001));
    expect(goal.remainingMinor, 80000);
    expect(goal.isGoalReached, isFalse);
    expect(goal.daysRemainingFrom(DateTime(2026, 12, 31, 22, 30)), 10);
    expect(goal.daysRemainingFrom(DateTime(2027, 1, 10, 8, 0)), 0);
    expect(goal.daysRemainingFrom(DateTime(2027, 1, 13, 9, 0)), -3);

    // Transfer +$500.00 from Checking -> Emergency Fund
    await db.transactionDao.createTransaction(
      TransactionsCompanion.insert(
        txType: 'transfer',
        amountMinor: 50000,
        walletId: cashLikeId,
        destinationWalletId: Value(savingsId),
        transactionDate: DateTime(2026, 12, 28),
      ),
    );

    wallets = await db.walletDao.watchWalletsWithBalances().first;
    goal = wallets.firstWhere((w) => w.wallet.id == savingsId);
    expect(goal.balanceMinor, 70000);
    expect(goal.goalProgress, closeTo(0.70, 0.0001));
    expect(goal.remainingMinor, 30000);
    expect(goal.isGoalReached, isFalse);

    // Income +$400.00 directly into Emergency Fund -> $1,100 / $1,000 (reached, clamped)
    await db.transactionDao.createTransaction(
      TransactionsCompanion.insert(
        txType: 'income',
        amountMinor: 40000,
        walletId: savingsId,
        transactionDate: DateTime(2026, 12, 29),
      ),
    );

    wallets = await db.walletDao.watchWalletsWithBalances().first;
    goal = wallets.firstWhere((w) => w.wallet.id == savingsId);
    expect(goal.balanceMinor, 110000);
    expect(goal.goalProgress, 1.0);
    expect(goal.remainingMinor, 0);
    expect(goal.isGoalReached, isTrue);

    // Update target to $2,000 and clear targetDate
    await db.walletDao.updateWallet(
      WalletsCompanion(
        id: Value(goal.wallet.id),
        name: Value(goal.wallet.name),
        walletType: Value(goal.wallet.walletType),
        initialBalanceMinor: Value(goal.wallet.initialBalanceMinor),
        iconCodePoint: Value(goal.wallet.iconCodePoint),
        colorValue: Value(goal.wallet.colorValue),
        isArchived: Value(goal.wallet.isArchived),
        sortOrder: Value(goal.wallet.sortOrder),
        targetAmountMinor: const Value(200000),
        targetDate: const Value(null),
        createdAt: Value(goal.wallet.createdAt),
      ),
    );

    wallets = await db.walletDao.watchWalletsWithBalances().first;
    goal = wallets.firstWhere((w) => w.wallet.id == savingsId);
    expect(goal.wallet.targetAmountMinor, 200000);
    expect(goal.wallet.targetDate, isNull);
    expect(goal.daysRemaining, isNull);
    expect(goal.goalProgress, closeTo(0.55, 0.0001));
    expect(goal.isGoalReached, isFalse);
  });

  test('BackupService preserves savings goal fields and restores legacy JSON', () async {
    final deadline = DateTime(2027, 6, 15);
    final goalId = await db.walletDao.createWallet(
      WalletsCompanion.insert(
        name: 'Vacation Goal',
        walletType: const Value('savings'),
        initialBalanceMinor: const Value(25000),
        iconCodePoint: Icons.flight_rounded.codePoint,
        colorValue: 0xFF2563EB,
        targetAmountMinor: const Value(150000),
        targetDate: Value(deadline),
      ),
    );

    final backupService = BackupService(db);
    final exportedJson = await backupService.buildBackupJson();
    expect(exportedJson, contains('"targetAmountMinor": 150000'));
    expect(exportedJson, contains('"targetDate": "${deadline.toIso8601String()}"'));

    // Restore into a fresh database and verify round-trip
    final secondDb = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(secondDb.close);
    await BackupService(secondDb).restoreFromJsonString(exportedJson);

    final restoredWallets = await secondDb.walletDao.getAllWallets();
    final restoredGoal = restoredWallets.firstWhere((w) => w.id == goalId);
    expect(restoredGoal.name, 'Vacation Goal');
    expect(restoredGoal.targetAmountMinor, 150000);
    expect(restoredGoal.targetDate, deadline);

    // Strip targetAmountMinor and targetDate to simulate legacy v1 backup
    final legacyDecoded = jsonDecode(exportedJson) as Map<String, dynamic>;
    for (final w in (legacyDecoded['wallets'] as List).cast<Map<String, dynamic>>()) {
      w.remove('targetAmountMinor');
      w.remove('targetDate');
    }
    await BackupService(secondDb).restoreFromJsonString(jsonEncode(legacyDecoded));

    final legacyWallets = await secondDb.walletDao.getAllWallets();
    final legacyGoal = legacyWallets.firstWhere((w) => w.id == goalId);
    expect(legacyGoal.targetAmountMinor, isNull);
    expect(legacyGoal.targetDate, isNull);
  });

  test('Schema migration from v2 to v3 preserves existing wallets', () async {
    final tempDir = await Directory.systemTemp.createTemp('rexxflow_mig_v2_v3_');
    addTearDown(() => tempDir.delete(recursive: true));
    final dbFile = File('${tempDir.path}/legacy_v2.sqlite');

    // Build a genuine schema v2 SQLite database without target_amount_minor / target_date
    final migratedDb = AppDatabase.forTesting(
      NativeDatabase(
        dbFile,
        setup: (raw) {
          raw.execute('''
            CREATE TABLE wallets (
              id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
              name TEXT NOT NULL,
              wallet_type TEXT NOT NULL DEFAULT 'cash',
              initial_balance_minor INTEGER NOT NULL DEFAULT 0,
              icon_code_point INTEGER NOT NULL,
              color_value INTEGER NOT NULL,
              is_archived INTEGER NOT NULL DEFAULT 0,
              sort_order INTEGER NOT NULL DEFAULT 0,
              created_at INTEGER NOT NULL DEFAULT (strftime('%s', CURRENT_TIMESTAMP))
            );
            CREATE TABLE categories (
              id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
              name TEXT NOT NULL,
              category_type TEXT NOT NULL,
              icon_code_point INTEGER NOT NULL,
              color_value INTEGER NOT NULL,
              is_system_default INTEGER NOT NULL DEFAULT 0,
              is_archived INTEGER NOT NULL DEFAULT 0,
              sort_order INTEGER NOT NULL DEFAULT 0
            );
            CREATE TABLE recurring_bills (
              id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
              title TEXT NOT NULL,
              amount_minor INTEGER NOT NULL,
              wallet_id INTEGER NOT NULL REFERENCES wallets (id),
              category_id INTEGER NOT NULL REFERENCES categories (id),
              frequency TEXT NOT NULL,
              next_due_date INTEGER NOT NULL,
              is_active INTEGER NOT NULL DEFAULT 1,
              note TEXT NOT NULL DEFAULT '',
              created_at INTEGER NOT NULL DEFAULT (strftime('%s', CURRENT_TIMESTAMP))
            );
            CREATE TABLE transactions (
              id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
              tx_type TEXT NOT NULL,
              amount_minor INTEGER NOT NULL,
              wallet_id INTEGER NOT NULL REFERENCES wallets (id),
              destination_wallet_id INTEGER NULL REFERENCES wallets (id),
              category_id INTEGER NULL REFERENCES categories (id),
              recurring_bill_id INTEGER NULL REFERENCES recurring_bills (id),
              note TEXT NOT NULL DEFAULT '',
              transaction_date INTEGER NOT NULL,
              created_at INTEGER NOT NULL DEFAULT (strftime('%s', CURRENT_TIMESTAMP))
            );
            CREATE TABLE budgets (
              id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
              category_id INTEGER NULL REFERENCES categories (id),
              amount_minor INTEGER NOT NULL,
              created_at INTEGER NOT NULL DEFAULT (strftime('%s', CURRENT_TIMESTAMP)),
              updated_at INTEGER NOT NULL DEFAULT (strftime('%s', CURRENT_TIMESTAMP))
            );
            INSERT INTO wallets (id, name, wallet_type, initial_balance_minor, icon_code_point, color_value, is_archived, sort_order, created_at)
            VALUES (1, 'Legacy Savings', 'savings', 50000, 58751, 4279079048, 0, 0, 1735000000);
            PRAGMA user_version = 2;
          ''');
        },
      ),
    );
    addTearDown(migratedDb.close);

    final existing = await migratedDb.walletDao.watchWalletsWithBalances().first;
    expect(existing.length, 1);
    expect(existing.first.wallet.name, 'Legacy Savings');
    expect(existing.first.balanceMinor, 50000);
    expect(existing.first.wallet.targetAmountMinor, isNull);
    expect(existing.first.wallet.targetDate, isNull);
    expect(existing.first.hasSavingsGoal, isFalse);

    // Confirm newly added v3 columns are writable post-migration
    await migratedDb.walletDao.updateWallet(
      WalletsCompanion(
        id: const Value(1),
        name: const Value('Legacy Savings'),
        walletType: const Value('savings'),
        initialBalanceMinor: const Value(50000),
        iconCodePoint: Value(existing.first.wallet.iconCodePoint),
        colorValue: Value(existing.first.wallet.colorValue),
        isArchived: const Value(false),
        sortOrder: const Value(0),
        targetAmountMinor: const Value(100000),
        targetDate: Value(DateTime(2027, 3, 1)),
        createdAt: Value(existing.first.wallet.createdAt),
      ),
    );
    final afterGoalSet = await migratedDb.walletDao.watchWalletsWithBalances().first;
    expect(afterGoalSet.first.hasSavingsGoal, isTrue);
    expect(afterGoalSet.first.goalProgress, 0.5);
  });

  testWidgets('Savings goal form, Wallets top-up flow, and Home section work across light and dark themes', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({
      'currency_code': 'IDR',
      'full_mode_enabled': true,
      'has_seen_mode_onboarding': true,
    });
    final prefs = await SharedPreferences.getInstance();

    final testDb = AppDatabase.forTesting(NativeDatabase.memory());

    // Give Cash wallet (id 1) Rp 2.000.000 so we can top up a goal
    await testDb.transactionDao.createTransaction(
      TransactionsCompanion.insert(
        txType: 'income',
        amountMinor: 2000000,
        walletId: 1,
        transactionDate: DateTime.now(),
      ),
    );

    // 1. Test WalletFormSheet creating a savings goal in light theme
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          databaseProvider.overrideWithValue(testDb),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const WalletsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Open Add Wallet sheet
    await tester.tap(find.byTooltip('Add Wallet'));
    await tester.pumpAndSettle();

    // Select 'Savings' wallet type -> reveals Savings Goal (Optional)
    expect(find.text('Savings Goal (Optional)'), findsNothing);
    await tester.tap(find.text('Savings'));
    await tester.pumpAndSettle();
    expect(find.text('Savings Goal (Optional)'), findsOneWidget);
    expect(find.text('Not set'), findsOneWidget);

    // Enter name
    await tester.enterText(find.byType(TextFormField).first, 'Laptop Fund');
    await tester.pumpAndSettle();

    // Open Target Amount keypad and enter 1000000 (1 + 000 + 000)
    await tester.tap(find.text('Target Amount'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1').last);
    await tester.pump();
    await tester.tap(find.text('000').last);
    await tester.pump();
    await tester.tap(find.text('000').last);
    await tester.pumpAndSettle();
    expect(find.text('Rp 1.000.000'), findsOneWidget);

    // Scroll to Save Wallet and tap
    await tester.ensureVisible(find.text('Save Wallet'));
    await tester.tap(find.text('Save Wallet'));
    await tester.pumpAndSettle();

    // Verify savings goal card renders on WalletsScreen and unhide values
    expect(find.text('Laptop Fund'), findsOneWidget);
    expect(find.text('Top Up'), findsOneWidget);
    await tester.tap(find.byTooltip('Show values'));
    await tester.pumpAndSettle();
    expect(find.text('0% • Rp 0 / Rp 1.000.000'), findsOneWidget);

    // 2. Tap Top Up -> opens TransactionFormSheet pre-configured as Transfer to Laptop Fund
    await tester.tap(find.text('Top Up'));
    await tester.pumpAndSettle();
    final txSheet = find.byType(TransactionFormSheet);
    expect(txSheet, findsOneWidget);
    expect(find.descendant(of: txSheet, matching: find.text('From Wallet')), findsOneWidget);
    expect(find.descendant(of: txSheet, matching: find.text('To Wallet')), findsOneWidget);
    expect(find.descendant(of: txSheet, matching: find.text('Cash')), findsOneWidget);
    expect(find.descendant(of: txSheet, matching: find.text('Laptop Fund')), findsOneWidget);

    // Enter Rp 400.000 transfer amount and save
    await tester.tap(find.text('Amount'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('4'));
    await tester.pump();
    await tester.tap(find.text('000'));
    await tester.pump();
    await tester.tap(find.text('0'));
    await tester.pump();
    await tester.tap(find.text('0'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Save Transaction'));
    await tester.tap(find.text('Save Transaction'));
    await tester.pumpAndSettle();

    // Progress updates to 40% (Rp 400.000 / Rp 1.000.000)
    expect(find.text('40% • Rp 400.000 / Rp 1.000.000'), findsOneWidget);

    // 3. Render HomeScreen in dark theme and verify SavingsGoalsSection & tap-to-edit
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          databaseProvider.overrideWithValue(testDb),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: const HomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Savings Goals'), findsOneWidget);
    expect(find.text('0/1 reached'), findsOneWidget);
    await tester.tap(find.byTooltip('Show values'));
    await tester.pumpAndSettle();
    expect(find.text('40% • Rp 600.000 remaining'), findsOneWidget);

    // Tap goal tile on HomeScreen -> opens Edit Wallet sheet
    await tester.ensureVisible(find.text('40% • Rp 600.000 remaining'));
    await tester.tap(find.text('40% • Rp 600.000 remaining'));
    await tester.pumpAndSettle();
    expect(find.text('Edit Wallet'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();

    // 4. Verify 200% text scaling on narrow 390px mobile viewport causes no overflow on WalletsScreen and HomeScreen
    for (final screen in <Widget>[const WalletsScreen(), const HomeScreen()]) {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            databaseProvider.overrideWithValue(testDb),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(2.0),
              ),
              child: child!,
            ),
            home: screen,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 100));
    await tester.runAsync(() => testDb.close());
  });

  test('SettingsNotifier defaults to Simple Mode (Lite) and persists mode onboarding', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final notifier = SettingsNotifier(prefs);
    expect(notifier.state.fullModeEnabled, isFalse);
    expect(notifier.state.hasSeenModeOnboarding, isFalse);

    await notifier.completeModeOnboarding(fullModeEnabled: true);
    expect(notifier.state.fullModeEnabled, isTrue);
    expect(notifier.state.hasSeenModeOnboarding, isTrue);

    final reloaded = SettingsNotifier(prefs);
    expect(reloaded.state.fullModeEnabled, isTrue);
    expect(reloaded.state.hasSeenModeOnboarding, isTrue);

    await reloaded.setFullModeEnabled(false);
    expect(reloaded.state.fullModeEnabled, isFalse);
    expect(reloaded.state.hasSeenModeOnboarding, isTrue);
  });

  testWidgets('First install shows 2-step Simple/Full Mode hint and Settings toggle switches modes safely', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    // Fresh install: no preferences saved yet -> Simple (Lite) Mode active & onboarding shown
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final testDb = AppDatabase.forTesting(NativeDatabase.memory());
    final noOpNotif = _NoOpNotificationService(testDb);
    addTearDown(noOpNotif.dispose);

    // Seed a savings goal so we can verify it is hidden in Simple Mode and preserved when Full Mode is enabled
    await testDb.walletDao.createWallet(
      WalletsCompanion.insert(
        name: 'Holiday Fund',
        walletType: const Value('savings'),
        initialBalanceMinor: const Value(50000),
        iconCodePoint: Icons.savings_rounded.codePoint,
        colorValue: 0xFF0D9488,
        targetAmountMinor: const Value(100000),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          databaseProvider.overrideWithValue(testDb),
          notificationServiceProvider.overrideWithValue(noOpNotif),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          home: const AppShell(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Step 1 of 2 onboarding sheet appears automatically on first install
    expect(find.text('Step 1 of 2'), findsOneWidget);
    expect(find.text('Simple Mode (Lite) active by default'), findsOneWidget);
    expect(find.text('Next: Choose Mode'), findsOneWidget);

    // Advance to Step 2 of 2
    await tester.tap(find.text('Next: Choose Mode'));
    await tester.pumpAndSettle();
    expect(find.text('Step 2 of 2'), findsOneWidget);
    expect(find.text('Use Simple Mode'), findsOneWidget);

    // Confirm Simple Mode first
    await tester.tap(find.text('Use Simple Mode'));
    await tester.pumpAndSettle();

    // Verify Simple Mode UI: no Bills tab in dock, no Monthly Budgets, no Savings Goals on Home
    expect(find.byTooltip('Bills'), findsNothing);
    expect(find.text('Monthly Budgets'), findsNothing);
    expect(find.text('Savings Goals'), findsNothing);

    // Open Settings and verify Bill Reminders section is hidden in Simple Mode
    await tester.tap(find.byIcon(Icons.settings_outlined).first);
    await tester.pumpAndSettle();
    expect(find.text('APP MODE'), findsOneWidget);
    expect(find.text('Full Mode'), findsOneWidget);
    expect(find.text('Interactive Bill Reminders'), findsNothing);

    // Toggle Full Mode ON in Settings
    await tester.tap(find.widgetWithText(SwitchListTile, 'Full Mode'));
    await tester.pumpAndSettle();
    expect(find.text('Interactive Bill Reminders'), findsOneWidget);

    // Open Compare Simple & Full Mode guide from Settings and confirm Full Mode
    await tester.tap(find.text('Compare Simple & Full Mode'));
    await tester.pumpAndSettle();
    expect(find.text('Two ways to use Rexxflow'), findsOneWidget);
    await tester.tap(find.text('Next: Choose Mode'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Activate Full Mode'));
    await tester.pumpAndSettle();

    // Return to AppShell -> Bills tab, Monthly Budgets, and preserved Savings Goals now appear
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byTooltip('Bills'), findsOneWidget);
    expect(find.text('Monthly Budgets'), findsOneWidget);
    expect(find.text('Savings Goals'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 100));
    await tester.runAsync(() => testDb.close());
  });
}
