# Rexxflow (`money_manager`) - Next Development Roadmap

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

- [x] **Savings Goals (Target Tabungan)** *(lihat `docs/SAVINGS_GOALS_PLAN.md`)*
  - Kembangkan tipe wallet `savings` agar mendukung target tabungan (misal *Dana Darurat*, *Liburan*) dengan target nominal, tenggat waktu, progress bar, dan aksi cepat *Top Up*.

- [x] **Simple Mode (Lite) vs Full Mode & First-Install Onboarding**
  - Secara default mengaktifkan *Simple Mode (Lite)* saat pertama install beserta panduan bertahap (*2-step onboarding hint*) untuk memilih mode, serta toggle **Full Mode** di Settings tanpa menghapus data yang tersimpan.

- [ ] **Event Budget (Anggaran Kegiatan / Liburan)** *(lihat `docs/EVENT_BUDGET_PLAN.md`)*
  - Tambahkan tabel `Events` dan relasi opsional `eventId` pada `Transactions` untuk memantau modal vs pengeluaran kegiatan lintas-wallet (misal liburan, pernikahan, perjalanan dinas).
  - Mendukung perhitungan sisa anggaran, jatah harian (*daily allowance*), opsi pengecualian dari *Monthly Budget*, serta tautan opsional ke *Savings Goal*.

- [ ] **Catatan Utang & Piutang (Debt & Receivable Tracker)**
  - Catat piutang (menalangi teman / meminjamkan uang) dan utang/cicilan beserta nama kontak, tenggat waktu, dan riwayat pembayaran sebagian (*partial payment*).
  - Sinkronkan mutasi kas langsung ke saldo Wallet tanpa mengacaukan angka *Income/Expense* murni di halaman Reports, serta integrasikan pengingat jatuh tempo via `NotificationService`.

---

## 2. Akurasi Saldo, Analitik, Keamanan & Utilitas

- [ ] **Biaya Admin pada Transfer / Top Up (Transfer Fee)**
  - Tambahkan input opsional *Admin Fee* pada tab `Transfer` di `lib/features/transactions/transaction_form_sheet.dart` (misal biaya BI-Fast atau biaya top-up e-wallet).
  - Potong saldo wallet asal sebesar nominal transfer + biaya admin, tambahkan nominal bersih ke wallet tujuan, dan catat selisihnya sebagai pengeluaran biaya admin agar saldo selalu akurat dengan mutasi asli.

- [ ] **Cashflow Trend Chart, Custom Date Range & Siklus Gajian di Reports**
  - Tambahkan bar/line chart perbandingan **Income vs Expense** (misal 6 bulan terakhir) di `lib/features/reports/reports_screen.dart`.
  - Tambahkan filter **Custom Date Range** serta opsi tanggal awal bulan/siklus gajian (misal tanggal 25 ke 24) di Home dan Reports.

- [x] **App Lock (Biometric / PIN)**
  - Lengkapi fitur sembunyikan saldo (`_hideValues` di `lib/features/home/home_screen.dart`) dengan kunci aplikasi saat dibuka menggunakan `local_auth` (Face ID / Fingerprint) atau PIN.

- [ ] **Export Transaksi ke CSV / PDF**
  - Tambahkan opsi export transaksi terfilter (periode, wallet, kategori, atau event) ke **CSV** (untuk Excel / Google Sheets) atau **PDF** ringkasan menggunakan `share_plus` di luar backup JSON penuh (`BackupService`).

---

## 3. Kenyamanan Input (Quality of Life)

- [ ] **Quick Templates / Transaksi Favorit**
  - Simpan template transaksi harian yang sering berulang namun tidak terjadwal tetap (misal *Parkir*, *Kopi*, *Tol*) untuk input 1-tap dari Home atau form transaksi.

- [ ] **Lampiran Foto Struk (Receipt Attachment)**
  - Simpan lampiran foto struk atau bukti transfer secara lokal pada transaksi penting (berguna untuk klaim garansi, reimburse kantor, atau dokumentasi pengeluaran saat Event/Liburan).

---

## 4. Tech Debt & Kualitas Kode

- [ ] **Modularisasi Form Sheet**
  - Pecah sub-widget di `lib/features/transactions/transaction_form_sheet.dart` dan `lib/features/recurring_bills/bill_form_sheet.dart` menjadi komponen yang lebih kecil agar lebih mudah dirawat.

- [ ] **Perluasan Widget & Integration Test**
  - Perluas cakupan test di `test/` (melengkapi test unit, migrasi, backup, dan alur *Savings Goals* di `test/money_manager_test.dart`) untuk menguji alur *Event Budget*, pembayaran recurring bill, dan laporan analitik.
