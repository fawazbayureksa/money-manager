# Rexxflow (`money_manager`)

A personal finance and money management Flutter application backed by a local SQLite database, Riverpod state management, and interactive financial reports.

## Features

- **Transactions**: Record **income**, **expenses**, and **wallet-to-wallet transfers** from the quick-add button, with notes, categories, and dates.
- **Multi-Wallet Management**: Create and manage multiple wallets (`cash`, `bank`, `ewallet`, `savings`) with initial balances, custom icons and colors, archiving, and live balance tracking.
- **Recurring Bills**: Schedule recurring bills (`daily`, `weekly`, `monthly`, `yearly`) with due-date tracking and a live due-bill badge on the navigation dock.
- **Reports & Analytics**: View income and expense summaries, category breakdowns, and interactive charts powered by `fl_chart` (transfers are excluded from income/expense totals).
- **Categories**: Manage system default and custom income/expense categories with icons, color swatches, and archiving.
- **Settings & Backup**:
  - **Multi-Currency Support**: Presets for `USD`, `IDR`, `EUR`, `GBP`, `JPY`, `SGD`, `MYR`, and `AUD`.
  - **Appearance**: Light, Dark, and System theme modes.
  - **JSON Backup & Restore**: Export and import all wallets, categories, recurring bills, and transactions as a JSON file.

## Tech Stack

- **Framework**: Flutter (Material 3, Dart SDK `^3.14.0`)
- **State Management**: `flutter_riverpod`
- **Local Database**: `drift`, `drift_flutter`, `sqlite3_flutter_libs`
- **Charts**: `fl_chart`
- **Persistence & Utilities**: `shared_preferences`, `intl`, `path`, `path_provider`, `share_plus`, `file_picker`
- **Code Generation & Linting**: `build_runner`, `drift_dev`, `flutter_lints`

## Project Structure

```text
lib/
├── main.dart                     # App entry point & SharedPreferences initialization
├── app.dart                      # MaterialApp, theme wiring, and AppShell navigation dock
├── core/
│   ├── constants/                # Currency presets, color swatches, and app icons
│   ├── providers/                # Riverpod providers (database, settings, due bills)
│   ├── theme/                    # Light & dark theme definitions
│   ├── utils/                    # Currency formatting/parsing and date helpers
│   └── widgets/                  # Shared UI components (segmented tabs, transaction tiles)
├── data/
│   ├── database/                 # Drift tables, AppDatabase, and DAOs (wallets, categories, bills, transactions, reports)
│   └── services/                 # BackupService (JSON export/import) and SettingsService
└── features/
    ├── home/                     # Home dashboard & transaction feed
    ├── transactions/             # Transaction create/edit bottom sheet
    ├── wallets/                  # Wallets list & wallet form sheet
    ├── recurring_bills/          # Recurring bills list & bill form sheet
    ├── reports/                  # Financial reports & category breakdown charts
    ├── categories/               # Category management screen & form sheet
    └── settings/                 # Currency, theme, category links, and backup/restore
test/
└── money_manager_test.dart       # Unit & in-memory Drift database tests
```

## Getting Started

### Prerequisites

- Flutter SDK installed and configured (Dart SDK `^3.14.0`)
- Xcode (for iOS/macOS) or Android Studio / Android SDK (for Android)

### Installation

1. Install dependencies:
   ```sh
   flutter pub get
   ```

2. Generate Drift database code (if you modify tables or DAOs):
   ```sh
   dart run build_runner build --delete-conflicting-outputs
   ```

3. Run the app:
   ```sh
   flutter run
   ```

## Testing & Analysis

Run the unit tests:
```sh
flutter test
```

Run static analysis:
```sh
flutter analyze
```
