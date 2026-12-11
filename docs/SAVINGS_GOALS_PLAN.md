# Savings Goals (Target Tabungan) — Implementation Plan

Based on `ROADMAP.md` (Section 1: *Savings Goals (Target Tabungan)*), this document outlines the implementation plan to extend `savings` wallets in **Rexxflow (`money_manager`)** with target amounts, optional deadlines, progress tracking, quick top-ups, backup compatibility, and tests.

---

## 1. Database Schema & Migration

### `lib/data/database/tables.dart`
Extend the `Wallets` table with two nullable columns so existing and non-goal `savings` wallets remain unaffected:
- `targetAmountMinor` (`IntColumn`, nullable): Target savings amount in minor currency units.
- `targetDate` (`DateTimeColumn`, nullable): Optional target deadline date.

### `lib/data/database/app_database.dart`
- Bump `schemaVersion` from `2` to `3`.
- Update `MigrationStrategy.onUpgrade`:
  ```dart
  if (from < 3) {
    await m.addColumn(wallets, wallets.targetAmountMinor);
    await m.addColumn(wallets, wallets.targetDate);
  }
  ```
- Regenerate Drift files after updating the schema:
  ```bash
  dart run build_runner build --delete-conflicting-outputs
  ```

---

## 2. DAO & Providers

### `lib/data/database/daos/wallet_dao.dart`
- `watchWalletsWithBalances()` already executes `SELECT w.*, ... FROM wallets w` and maps `wallets.map(row.data)`, so the new columns will be populated automatically after code generation.
- Add computed helpers on `WalletWithBalance`:
  - `bool get hasSavingsGoal` — true when `wallet.walletType == 'savings'` and `(wallet.targetAmountMinor ?? 0) > 0`.
  - `double get goalProgress` — `(balanceMinor / wallet.targetAmountMinor!).clamp(0.0, 1.0)` (returns `0.0` if no goal).
  - `int get remainingMinor` — `(wallet.targetAmountMinor! - balanceMinor).clamp(0, wallet.targetAmountMinor!)`.
  - `bool get isGoalReached` — `hasSavingsGoal && balanceMinor >= wallet.targetAmountMinor!`.
  - `int? get daysRemaining` — calendar-day difference between `wallet.targetDate` and today (nullable if no `targetDate`).

### `lib/core/providers/app_providers.dart`
- Add `savingsGoalsProvider`:
  ```dart
  final savingsGoalsProvider = Provider<List<WalletWithBalance>>((ref) {
    final wallets = ref.watch(walletsProvider).valueOrNull ?? [];
    return wallets.where((w) => w.hasSavingsGoal).toList();
  });
  ```

---

## 3. Wallet Form UI

### `lib/features/wallets/wallet_form_sheet.dart`
- When `_walletType == 'savings'`, display a **"Savings Goal (Optional)"** section:
  - **Target Amount** (`TextFormField`): parsed via `CurrencyFormatter.parseToMinor` / initialized via `CurrencyFormatter.minorToInputString`. If non-empty, validate that the parsed amount is `> 0`.
  - **Target Date** (optional date picker row using `showDatePicker` + clear button to reset to `null`).
- When `_walletType != 'savings'`, persist `targetAmountMinor: const Value(null)` and `targetDate: const Value(null)` on save so non-savings wallets stay clean.

---

## 4. Wallets Screen & Quick Top-Up

### `lib/features/wallets/wallets_screen.dart`
- Enhance `_WalletCard` when `item.hasSavingsGoal` is true:
  - Display a `LinearProgressIndicator` colored with `Color(w.colorValue)` (or success/achieved color when `isGoalReached`).
  - Show progress percentage and `current / target` amounts (respecting `_hideValues`).
  - Show deadline status badge when `targetDate` is set (e.g., `X days left`, `Due today`, `Overdue by X days`, or `Goal reached`).
- Add a quick **"Top Up"** action on savings goal cards:
  - Opens `TransactionFormSheet` pre-configured as a `transfer` with `destinationWalletId` set to the savings wallet (making it one-tap to move money from Cash/Bank/E-Wallet into the goal).
  - Requires adding optional `initialTxType` / `initialDestinationWalletId` parameters to `TransactionFormSheet` in `lib/features/transactions/transaction_form_sheet.dart`.

---

## 5. Home Screen Integration

### `lib/features/budgets/savings_goals_section.dart` (or `lib/features/wallets/savings_goals_section.dart`) & `lib/features/home/home_screen.dart`
- Create a `SavingsGoalsSection` widget following the same visual pattern as `BudgetProgressSection` (`lib/features/budgets/budget_progress_section.dart`).
- Render `SavingsGoalsSection` on `HomeScreen` when `savingsGoalsProvider` is non-empty, respecting `_hideValues` and supporting tap-to-edit or quick top-up.

---

## 6. Backup & Restore Compatibility

### `lib/data/services/backup_service.dart`
- In `buildBackupJson()`:
  - Include `'targetAmountMinor': w.targetAmountMinor` and `'targetDate': w.targetDate?.toIso8601String()` in each serialized wallet object.
- In `restoreFromJsonString()`:
  - Parse both fields null-safely:
    ```dart
    targetAmountMinor: Value(w['targetAmountMinor'] as int?),
    targetDate: Value(
      w['targetDate'] != null ? DateTime.parse(w['targetDate'] as String) : null,
    ),
    ```
  - This preserves backward compatibility with existing `version: 1` backup JSON files that do not contain these keys.

---

## 7. Testing

### `test/money_manager_test.dart`
- Add unit and database tests covering:
  1. Creating and updating a `savings` wallet with `targetAmountMinor` and `targetDate`.
  2. `WalletWithBalance` goal progress calculations (`goalProgress`, `remainingMinor`, `isGoalReached`, `daysRemaining`) after `transfer` and `income` transactions.
  3. `BackupService` export & restore round-trip preserving `targetAmountMinor` and `targetDate`, plus restoring legacy JSON without those fields.
  4. Schema migration from `v2` to `v3` preserving existing wallets.

---

## Checklist
- [ ] Update `Wallets` table (`tables.dart`) & bump `schemaVersion` to `3` (`app_database.dart`)
- [ ] Run `build_runner` to regenerate Drift code
- [ ] Add progress helpers (`wallet_dao.dart`) & `savingsGoalsProvider` (`app_providers.dart`)
- [ ] Add goal fields to `WalletFormSheet` (`wallet_form_sheet.dart`)
- [ ] Add goal progress UI & quick Top Up to `WalletsScreen` (`wallets_screen.dart`, `transaction_form_sheet.dart`)
- [ ] Add `SavingsGoalsSection` to `HomeScreen` (`home_screen.dart`)
- [ ] Update `BackupService` (`backup_service.dart`)
- [ ] Add tests (`test/money_manager_test.dart`) and run `flutter test`
