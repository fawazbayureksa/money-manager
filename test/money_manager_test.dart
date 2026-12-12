import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart' show Icons;
import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/core/constants/app_constants.dart';
import 'package:money_manager/core/utils/currency_formatter.dart';
import 'package:money_manager/core/utils/date_utils.dart';
import 'package:money_manager/data/database/app_database.dart';
import 'package:money_manager/data/services/backup_service.dart';
import 'package:money_manager/data/services/notification_service.dart';
import 'package:money_manager/data/services/settings_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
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
}
