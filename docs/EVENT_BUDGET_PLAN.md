# Event Budget (Anggaran Kegiatan) — Implementation Plan

Lets users plan a budget (modal) for a time-boxed activity such as a holiday, wedding, or business trip, tag expenses from **any wallet** to that event, and track spending against the budget while it runs and after it ends.

An event is **not** a wallet. Wallets answer "where is the money", events answer "what is the money for". During a trip a user may pay with Cash, a bank card, and an e-wallet; all of those expenses must count toward the same event.

---

## 0. Decisions

| # | Question | Default in this plan | Status |
|---|---|---|---|
| D1 | Do expenses tagged to an event count toward the **Monthly Budget**? | Per-event toggle `excludeFromMonthlyBudget`, default **true** (excluded), so a trip does not blow up the "Food" monthly budget. | Needs confirmation |
| D2 | Link an event to a **Savings Goal**? | Optional `fundingWalletId` pointing to a `savings` wallet. When picked, the budget field is prefilled with that wallet's balance; user can still edit it. No money is moved automatically. | Needs confirmation |
| D3 | Do event expenses still appear in **Reports** and the Home income/expense summary? | **Yes.** Reports show real spending; only Monthly Budget honours D1. | Proposed |
| D4 | Can transfers be tagged to an event? | **No.** Only `expense` and `income` (income = refunds, e.g. a cancelled booking). Transfers always save `eventId = null`. | Proposed |
| D5 | Per-category sub-budgets (hotel, food, transport)? | **Out of scope** for v1. | Deferred |

---

## 1. Database Schema & Migration

### `lib/data/database/tables.dart`
Add an `Events` table:
```dart
class Events extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 60)();
  IntColumn get budgetMinor => integer()();                // modal, > 0
  DateTimeColumn get startDate => dateTime()();             // date-only
  DateTimeColumn get endDate => dateTime().nullable()();    // date-only, inclusive
  IntColumn get iconCodePoint => integer()();
  IntColumn get colorValue => integer()();
  BoolColumn get excludeFromMonthlyBudget =>
      boolean().withDefault(const Constant(true))();        // D1
  IntColumn get fundingWalletId =>
      integer().nullable().references(Wallets, #id)();      // D2
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}
```
Extend `Transactions`:
```dart
IntColumn get eventId => integer().nullable().references(Events, #id)();
```

### `lib/data/database/app_database.dart`
- Register `Events` in `@DriftDatabase(tables: [...])` and add `EventDao` to `daos`.
- Bump `schemaVersion` from `3` to `4`.
- `onUpgrade`:
  ```dart
  if (from < 4) {
    await m.createTable(events);
    await m.addColumn(transactions, transactions.eventId);
  }
  ```
- Regenerate: `dart run build_runner build`.

> [!NOTE]
> `Events` must be declared before `Transactions` in `tables.dart` because `Transactions.eventId` references it.

---

## 2. DAO, Models & Providers

### `lib/data/database/daos/event_dao.dart` (new)
`EventSummary` model:
- `event`, `spentMinor` (sum of tagged `expense`), `refundMinor` (sum of tagged `income`), `transactionCount`
- `netSpentMinor = spentMinor - refundMinor`
- `remainingMinor = budgetMinor - netSpentMinor` (can go negative)
- `ratio`, `isWarning` (≥ 0.8), `isOverBudget` (≥ 1.0), same thresholds as `BudgetProgress`
- `statusOn(DateTime now)` → `upcoming | active | ended`
- `totalDays`, `daysRemainingFrom(now)` (inclusive of today; `null` when `endDate` is null)
- `dailyAllowanceMinorFrom(now)` = `remainingMinor ~/ daysRemaining` while active, `null` otherwise

Queries:
- `watchEventSummaries({bool includeArchived = false})`: single `customSelect` with correlated subqueries (same pattern as `watchWalletsWithBalances`), `readsFrom: {events, transactions}`.
- `watchEventSummary(int eventId)`
- `watchEventCategoryBreakdown(int eventId)`: expenses grouped by category.
- `watchEventWalletBreakdown(int eventId)`: expenses grouped by wallet (shows how much went on cash vs card).
- `createEvent`, `updateEvent`, `setArchived`
- `deleteEvent(int id)`: inside a transaction, set `transactions.event_id = NULL` for that event, then delete the event. **Transactions are kept**, only untagged.

### `lib/data/database/daos/transaction_dao.dart`
- Add an `int? eventId` filter to `watchTransactions`.
- Left-join `events` and expose `Event? event` on `TransactionDetail` so tiles can show an event badge.

### `lib/data/database/daos/budget_dao.dart`
In `watchMonthlyBudgetProgress`, add to the `spent_minor` subquery (D1):
```sql
AND NOT EXISTS (
  SELECT 1 FROM events e
  WHERE e.id = t.event_id AND e.exclude_from_monthly_budget = 1
)
```
Add `events` to `readsFrom` so budgets update when the toggle changes.

### `lib/core/providers/app_providers.dart`
- `eventSummariesProvider` (`StreamProvider`, non-archived)
- `activeEventsProvider` (`Provider`): events where `statusOn(today) == active`, sorted by `startDate` desc
- `eventSummaryProvider` / `eventCategoryBreakdownProvider` / `eventWalletBreakdownProvider` (`StreamProvider.family<int>`)

---

## 3. Event Form

### `lib/features/events/event_form_sheet.dart` (new)
Same card-based layout as `WalletFormSheet`, reusing `form_sheet_widgets.dart`:
- Name (`FormTextFieldCard`), required
- Budget (`FormAmountCard` + collapsible `FormNumericKeypad`), must be `> 0`
- Start date (required, defaults to today) and end date (optional, must be `>= startDate`; clear button)
- Color and icon pickers (reuse `kSwatchColors` / `kAppIcons`; add `Icons.luggage_rounded` and `Icons.celebration_rounded` to `kAppIcons`)
- Switch: "Count in monthly budget" (inverse of `excludeFromMonthlyBudget`), with one line explaining the effect
- Optional "Funded from savings goal" row (D2): opens `showWalletPickerSheet` filtered to `hasSavingsGoal` wallets; picking one prefills the budget if it is still empty
- Edit mode: delete action in the header with a confirm dialog that states the tagged transactions will be kept

---

## 4. Events List & Detail

### `lib/features/events/events_screen.dart` (new)
Three groups: **Active**, **Upcoming**, **Ended** (archived events behind a toggle, same as Wallets). Each row shows name, date range, progress bar, and `spent / budget`. Empty state: "No events yet. Create one before a trip to track its spending." with a "Create Event" button.

### `lib/features/events/event_detail_screen.dart` (new)
- Header: budget, net spent, remaining (red when negative), status badge (`Starts in X days`, `Day 3 of 6`, `Ended`, `Over budget`)
- **Daily allowance** while active: "Rp 450.000 per day for the next 3 days"
- Category breakdown and wallet breakdown (simple bar rows, same style as `BudgetProgressSection`)
- Transaction list via `TransactionTile`, filtered by `eventId`
- Actions: **Add Expense** (opens `TransactionFormSheet(initialEventId: ...)`), Edit, Archive

### Entry points
- **Home**: new `ActiveEventsSection` placed right after the income/expense summary cards (time-sensitive, so above Monthly Budgets). Shown only when `activeEventsProvider` is non-empty; respects `_hideValues`; header button "All events" opens `EventsScreen`.
- **Settings**: an "Events" `ListTile` that opens `EventsScreen`, so events are reachable when none are active. The 4-tab dock stays unchanged.

---

## 5. Transaction Form Integration

### `lib/features/transactions/transaction_form_sheet.dart`
- New optional param `initialEventId`.
- New `FormSelectorRowCard` labelled **Event (Optional)**, shown when `_txType != 'transfer'` and at least one non-archived event exists. Opens a picker listing active and upcoming events plus a "None" option.
- **Auto-select** for new transactions: if the chosen date falls inside exactly one active event, preselect it. If the user changes the date and has not touched the event field manually, re-evaluate. If several events overlap, preselect none and let the user pick.
- Switching to `transfer` clears `_eventId` (D4). Save writes `eventId: Value(_txType == 'transfer' ? null : _eventId)`.

### `lib/core/widgets/transaction_tile.dart`
Show a small event label (event icon + name in the event color) under the note when `detail.event != null`.

---

## 6. Backup & Restore

### `lib/data/services/backup_service.dart`
- Export a top-level `events` list with every column, and add `eventId` to each transaction.
- Restore order: delete `transactions` → `recurringBills` → `budgets` → **`events`** → `categories` → `wallets`; insert `wallets` → `categories` → **`events`** → bills → transactions → budgets.
- Parse null-safely: `(decoded['events'] as List?) ?? const []` and `Value(t['eventId'] as int?)`. Backup `version` stays `1`, so older backups restore with no events.

---

## 7. Testing (`test/money_manager_test.dart`)
1. `EventSummary` math: spent, refund, net, remaining, ratio, over budget, `statusOn`, `daysRemainingFrom`, `dailyAllowanceMinorFrom` (including the last day and a null `endDate`).
2. Expenses from **two different wallets** tagged to one event are both counted; untagged and transfer transactions are not.
3. Monthly budget honours `excludeFromMonthlyBudget` (true excludes, false includes) and Reports still include event expenses (D3).
4. `deleteEvent` untags transactions without deleting them.
5. Migration v3 → v4 keeps existing wallets, transactions, and savings goal fields.
6. Backup round-trip preserves events and `eventId`; a legacy backup without `events` restores cleanly.
7. Widget test: create an event, add an expense from the transaction form with the event auto-selected, verify the Home section and the detail screen, in light and dark themes, plus a 200% text-scale overflow check on a 390 px wide viewport.

---

## Out of Scope (v1)
- Per-category sub-budgets (D5)
- Multi-currency expenses for trips abroad
- Splitting costs with other people
- Notifications when an event nears its budget

---

## Checklist
- [ ] Confirm decisions D1 and D2
- [ ] Add `Events` table and `Transactions.eventId`, bump `schemaVersion` to `4`, regenerate Drift code
- [ ] Add `EventDao` + `EventSummary`, update `TransactionDao` and `BudgetDao`, add providers
- [ ] Build `EventFormSheet`
- [ ] Build `EventsScreen` and `EventDetailScreen`
- [ ] Add `ActiveEventsSection` to Home and an Events entry in Settings
- [ ] Add event selector + auto-select to `TransactionFormSheet`, event label on `TransactionTile`
- [ ] Update `BackupService`
- [ ] Add tests and run `flutter analyze` + `flutter test`
