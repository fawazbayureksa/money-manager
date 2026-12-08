# Rexxflow (`money_manager`) — Next Development Roadmap

Daftar rencana pengembangan lanjutan berdasarkan kondisi codebase saat ini (transaksi, multi-wallet, recurring bills, laporan `fl_chart`, kategori, multi-currency, theme, dan JSON backup/restore).

---

## 1. Fitur Inti Baru (High Impact)

- [x] **Category & Monthly Budgeting**
  - Tambahkan tabel `Budgets` di `lib/data/database/tables.dart` serta DAO & provider terkait.
  - Atur batas pengeluaran bulanan per kategori (atau total bulanan).
  - Tampilkan progress bar dan indikator peringatan (misal 80% dan 100%) di Home & Reports.

- [x] **Local Notifications untuk Recurring Bills**
  - Integrasikan `flutter_local_notifications` agar tagihan yang akan jatuh tempo (`dueBillsProvider`) mengirim pengingat H-1 atau pada hari-H meski aplikasi tidak dibuka.
  - Tambahkan pengaturan toggle & waktu pengingat di `lib/features/settings/settings_screen.dart`.

- [ ] **Savings Goals (Target Tabungan)**
  - Kembangkan tipe wallet `savings` agar mendukung target tabungan (misal *Dana Darurat*, *Liburan*) dengan target nominal, tenggat waktu, dan progress bar.

---

## 2. Analitik, Keamanan & Utilitas

- [ ] **Cashflow Trend Chart & Custom Date Range di Reports**
  - Tambahkan bar/line chart perbandingan **Income vs Expense** (misal 6 bulan terakhir) di `lib/features/reports/reports_screen.dart`.
  - Tambahkan filter **Custom Date Range** di Home dan Reports.

- [x] **App Lock (Biometric / PIN)**
  - Lengkapi fitur sembunyikan saldo (`_hideValues` di `lib/features/home/home_screen.dart`) dengan kunci aplikasi saat dibuka menggunakan `local_auth` (Face ID / Fingerprint) atau PIN.

- [ ] **Export Transaksi ke CSV / PDF**
  - Tambahkan opsi export transaksi terfilter ke **CSV** (untuk dibuka di Excel / Google Sheets) atau **PDF** di luar backup JSON penuh (`BackupService`).

---

## 3. Tech Debt & Kualitas Kode

- [ ] **Modularisasi Form Sheet**
  - Pecah sub-widget di `lib/features/transactions/transaction_form_sheet.dart` dan `lib/features/recurring_bills/bill_form_sheet.dart` menjadi komponen yang lebih kecil agar lebih mudah dirawat.

- [ ] **Penambahan Widget & Integration Test**
  - Perluas cakupan test di `test/` (saat ini baru `test/money_manager_test.dart` untuk unit/database) untuk menguji alur tambah/edit transaksi, transfer antar-wallet, dan pembayaran recurring bill.
