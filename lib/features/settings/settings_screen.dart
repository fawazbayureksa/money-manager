import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/constants/app_constants.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../data/services/backup_service.dart';
import '../categories/categories_screen.dart';
import 'app_mode_onboarding_sheet.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final flags = ref.watch(featureFlagsProvider);
    final colors = context.appColors;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _SectionLabel(title: 'App Mode'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: Icon(
                    settings.fullModeEnabled
                        ? Icons.dashboard_customize_outlined
                        : Icons.account_balance_wallet_outlined,
                  ),
                  title: const Text('Full Mode'),
                  subtitle: Text(
                    settings.fullModeEnabled
                        ? 'Active • Budgets, Recurring Bills & Savings Goals enabled'
                        : 'Off (Simple Mode / Lite) • Essential tracking only',
                  ),
                  value: settings.fullModeEnabled,
                  onChanged: (enabled) {
                    ref
                        .read(settingsProvider.notifier)
                        .setFullModeEnabled(enabled);
                  },
                ),
                Divider(height: 1, color: colors.cardBorder),
                ListTile(
                  leading: const Icon(Icons.info_outline_rounded),
                  title: const Text('Compare Simple & Full Mode'),
                  subtitle: const Text(
                    'Review what each mode includes or switch step-by-step',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      showDragHandle: true,
                      builder: (_) =>
                          const AppModeOnboardingSheet(isFirstInstall: false),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _SectionLabel(title: 'Preferences'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.currency_exchange_rounded),
                  title: const Text('Currency'),
                  subtitle: Text(
                    '${settings.currency.name} (${settings.currency.symbol})',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _pickCurrency(context, ref, settings.currencyCode),
                ),
                Divider(height: 1, color: colors.cardBorder),
                ListTile(
                  leading: const Icon(Icons.palette_outlined),
                  title: const Text('Appearance'),
                  subtitle: Text(_themeLabel(settings.themeMode)),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _pickTheme(context, ref, settings.themeMode),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _SectionLabel(title: 'Security'),
          Card(
            child: SwitchListTile(
              secondary: const Icon(Icons.fingerprint_rounded),
              title: const Text('App Lock'),
              subtitle: const Text(
                'Require Face ID, Touch ID, or passcode on launch',
              ),
              value: settings.appLockEnabled,
              onChanged: (enabled) => _toggleAppLock(context, ref, enabled),
            ),
          ),
          if (flags.enableRecurringBills) ...[
            const SizedBox(height: 20),
            _SectionLabel(title: 'Bill Reminders'),
            Card(
              child: Column(
                children: [
                  SwitchListTile(
                    secondary: const Icon(Icons.notifications_active_outlined),
                    title: const Text('Interactive Bill Reminders'),
                    subtitle: const Text(
                      'Pay or snooze due bills right from notifications',
                    ),
                    value: settings.billRemindersEnabled,
                    onChanged: (enabled) =>
                        _toggleBillReminders(context, ref, enabled),
                  ),
                  Divider(height: 1, color: colors.cardBorder),
                  ListTile(
                    leading: const Icon(Icons.access_time_rounded),
                    title: const Text('Reminder Time'),
                    subtitle: Text(
                      _formatReminderTime(
                        settings.billReminderHour,
                        settings.billReminderMinute,
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _pickReminderTime(
                      context,
                      ref,
                      settings.billReminderHour,
                      settings.billReminderMinute,
                    ),
                  ),
                  Divider(height: 1, color: colors.cardBorder),
                  ListTile(
                    leading: const Icon(Icons.event_available_outlined),
                    title: const Text('Notify Before'),
                    subtitle: Text(
                      _daysBeforeLabel(settings.billReminderDaysBefore),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _pickDaysBefore(
                      context,
                      ref,
                      settings.billReminderDaysBefore,
                    ),
                  ),
                  Divider(height: 1, color: colors.cardBorder),
                  ListTile(
                    leading: const Icon(Icons.send_rounded),
                    title: const Text('Send Test Notification'),
                    subtitle: const Text(
                      'Preview Pay Now & Snooze 1 Day actions',
                    ),
                    onTap: () => _sendTestNotification(context, ref),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          _SectionLabel(title: 'Data & Categories'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.category_outlined),
                  title: const Text('Manage Categories'),
                  subtitle: const Text('Add, edit, or archive categories'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const CategoriesScreen(),
                      ),
                    );
                  },
                ),
                Divider(height: 1, color: colors.cardBorder),
                Builder(
                  builder: (tileContext) => ListTile(
                    leading: const Icon(Icons.upload_file_outlined),
                    title: const Text('Export Backup (JSON)'),
                    subtitle: const Text('Save all wallets, bills & transactions'),
                    onTap: () => _exportBackup(tileContext, ref),
                  ),
                ),
                Divider(height: 1, color: colors.cardBorder),
                ListTile(
                  leading: const Icon(Icons.download_outlined),
                  title: const Text('Restore Backup (JSON)'),
                  subtitle: const Text('Replace local data from a backup file'),
                  onTap: () => _restoreBackup(context, ref),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _SectionLabel(title: 'Routine Auto-Backup'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.schedule_rounded),
                  title: const Text('Daily Auto-Backup'),
                  subtitle: Text(
                    settings.autoBackupEnabled
                        ? _lastBackupLabel(settings.lastAutoBackupAt)
                        : 'Automatically save a daily JSON backup',
                  ),
                  value: settings.autoBackupEnabled,
                  onChanged: (enabled) =>
                      _toggleAutoBackup(context, ref, enabled),
                ),
                Divider(height: 1, color: colors.cardBorder),
                ListTile(
                  leading: const Icon(Icons.folder_open_rounded),
                  title: const Text('Backup Folder'),
                  subtitle: Text(
                    settings.autoBackupFolderPath ??
                        'Default (Downloads / App Backups)',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: settings.autoBackupFolderPath != null
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded),
                          tooltip: 'Use default folder',
                          onPressed: () {
                            ref
                                .read(settingsProvider.notifier)
                                .setAutoBackupFolderPath(null);
                          },
                        )
                      : const Icon(Icons.chevron_right_rounded),
                  onTap: () => _pickBackupFolder(context, ref),
                ),
                Divider(height: 1, color: colors.cardBorder),
                ListTile(
                  leading: const Icon(Icons.save_alt_rounded),
                  title: const Text('Back Up to Folder Now'),
                  subtitle: const Text('Save today’s backup file immediately'),
                  onTap: () => _runAutoBackupNow(context, ref),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Center(
            child: Text(
              '100% Offline • Data stays on your device',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.mutedText,
                  ),
            ),
          ),
        ],
      ),
    );
  }

  String _lastBackupLabel(DateTime? lastBackup) {
    if (lastBackup == null) return 'Enabled • Pending first backup';
    return 'Last backup: ${DateFormat('MMM d, yyyy • HH:mm').format(lastBackup)}';
  }

  String _formatReminderTime(int hour, int minute) {
    final h = hour.toString().padLeft(2, '0');
    final m = minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  String _daysBeforeLabel(int days) {
    if (days <= 0) return 'On due date';
    if (days == 1) return '1 day before due date';
    return '$days days before due date';
  }

  Future<void> _toggleBillReminders(
    BuildContext context,
    WidgetRef ref,
    bool enabled,
  ) async {
    if (enabled) {
      final granted =
          await ref.read(notificationServiceProvider).requestPermissions();
      if (!granted) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Notification permission denied. Enable it in system settings.',
              ),
            ),
          );
        }
        return;
      }
    }
    await ref.read(settingsProvider.notifier).setBillRemindersEnabled(enabled);
  }

  Future<void> _pickReminderTime(
    BuildContext context,
    WidgetRef ref,
    int currentHour,
    int currentMinute,
  ) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: currentHour, minute: currentMinute),
    );
    if (picked == null) return;
    await ref
        .read(settingsProvider.notifier)
        .setBillReminderTime(picked.hour, picked.minute);
  }

  Future<void> _pickDaysBefore(
    BuildContext context,
    WidgetRef ref,
    int currentDays,
  ) async {
    final options = [
      (0, 'On due date'),
      (1, '1 day before due date'),
      (3, '3 days before due date'),
    ];
    final picked = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final opt in options)
              ListTile(
                title: Text(opt.$2),
                trailing: currentDays == opt.$1
                    ? Icon(
                        Icons.check_rounded,
                        color: Theme.of(sheetCtx).colorScheme.primary,
                      )
                    : null,
                onTap: () => Navigator.of(sheetCtx).pop(opt.$1),
              ),
          ],
        ),
      ),
    );
    if (picked != null) {
      await ref
          .read(settingsProvider.notifier)
          .setBillReminderDaysBefore(picked);
    }
  }

  Future<void> _sendTestNotification(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final service = ref.read(notificationServiceProvider);
    final granted = await service.requestPermissions();
    if (!granted) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Notification permission denied. Enable it in system settings.',
            ),
          ),
        );
      }
      return;
    }
    final activeBills = ref.read(activeBillsProvider).valueOrNull ?? [];
    final currency = ref.read(settingsProvider).currency;
    await service.sendTestNotification(
      sampleBill: activeBills.isNotEmpty ? activeBills.first : null,
      currency: currency,
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Test notification sent. Expand it to try Pay Now or Snooze.',
          ),
        ),
      );
    }
  }

  Future<void> _toggleAppLock(
    BuildContext context,
    WidgetRef ref,
    bool enabled,
  ) async {
    final auth = ref.read(biometricAuthServiceProvider);
    if (enabled) {
      final supported = await auth.isDeviceSupported();
      if (!supported) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Biometric or device passcode is not set up on this device.',
              ),
            ),
          );
        }
        return;
      }
      final verified = await auth.authenticate(
        reason: 'Verify your identity to enable App Lock',
      );
      if (!verified) return;
    } else {
      final verified = await auth.authenticate(
        reason: 'Verify your identity to disable App Lock',
      );
      if (!verified) return;
    }
    await ref.read(settingsProvider.notifier).setAppLockEnabled(enabled);
  }

  Future<bool> _ensureBackupStoragePermission(
    BuildContext context, {
    String? folderPath,
    bool requireAlways = false,
  }) async {
    final needsPermission =
        requireAlways || (folderPath != null && folderPath.isNotEmpty);
    if (!needsPermission) return true;
    if (await BackupService.hasStoragePermission()) return true;
    if (!context.mounted) return false;

    final shouldRequest = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Storage Access Required'),
        content: const Text(
          'To save backup files to your selected folder, please allow file storage access.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Allow Access'),
          ),
        ],
      ),
    );
    if (shouldRequest != true) return false;

    final granted = await BackupService.requestStoragePermission();
    if (!granted && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Storage permission is required to save to that folder.'),
        ),
      );
    }
    return granted;
  }

  Future<void> _toggleAutoBackup(
    BuildContext context,
    WidgetRef ref,
    bool enabled,
  ) async {
    await ref.read(settingsProvider.notifier).setAutoBackupEnabled(enabled);
    if (!enabled) return;

    final folderPath = ref.read(settingsProvider).autoBackupFolderPath;
    if (context.mounted) {
      final hasAccess = await _ensureBackupStoragePermission(
        context,
        folderPath: folderPath,
      );
      if (!hasAccess) return;
    }

    final file = await ref.read(autoBackupRunnerProvider).runIfDue();
    if (file != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Daily backup saved to ${file.path}')),
      );
    }
  }

  Future<void> _pickBackupFolder(BuildContext context, WidgetRef ref) async {
    try {
      final hasAccess = await _ensureBackupStoragePermission(
        context,
        requireAlways: true,
      );
      if (!hasAccess) return;

      final selectedDir = await FilePicker.platform.getDirectoryPath(
        dialogTitle: 'Select Auto-Backup Folder',
      );
      if (selectedDir == null) return;
      await ref
          .read(settingsProvider.notifier)
          .setAutoBackupFolderPath(selectedDir);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backup folder set to $selectedDir')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not select folder: $e')),
        );
      }
    }
  }

  Future<void> _runAutoBackupNow(BuildContext context, WidgetRef ref) async {
    final folderPath = ref.read(settingsProvider).autoBackupFolderPath;
    try {
      final hasAccess = await _ensureBackupStoragePermission(
        context,
        folderPath: folderPath,
      );
      if (!hasAccess) return;

      final file = await ref.read(autoBackupRunnerProvider).runNow();
      if (file != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backup saved to ${file.path}')),
        );
      }
    } on FileSystemException catch (e) {
      if (!context.mounted) return;
      final action = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Cannot Write to Folder'),
          content: Text(
            'Unable to write to the selected folder (${e.osError?.message ?? e.message}).\n\n'
            'You can save the backup using the system file picker or switch to the app\'s built-in backup folder.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'cancel'),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'default'),
              child: const Text('Use Default Folder'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, 'save_as'),
              child: const Text('Save Manually'),
            ),
          ],
        ),
      );

      if (!context.mounted) return;
      if (action == 'default') {
        await ref
            .read(settingsProvider.notifier)
            .setAutoBackupFolderPath(null);
        final file = await ref.read(autoBackupRunnerProvider).runNow();
        if (file != null && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Backup saved to ${file.path}')),
          );
        }
      } else if (action == 'save_as') {
        final now = DateTime.now();
        final y = now.year.toString().padLeft(4, '0');
        final m = now.month.toString().padLeft(2, '0');
        final d = now.day.toString().padLeft(2, '0');
        final jsonStr = await ref.read(backupServiceProvider).buildBackupJson();
        final savedPath = await FilePicker.platform.saveFile(
          dialogTitle: 'Save Backup (JSON)',
          fileName: 'money_manager_backup_$y-$m-$d.json',
          type: FileType.custom,
          allowedExtensions: ['json'],
          bytes: Uint8List.fromList(utf8.encode(jsonStr)),
        );
        if (savedPath != null && context.mounted) {
          await ref
              .read(settingsProvider.notifier)
              .setLastAutoBackupAt(DateTime.now());
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Backup saved successfully')),
            );
          }
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Auto-backup failed: $e')),
        );
      }
    }
  }

  String _themeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.system:
        return 'System default';
      case ThemeMode.light:
        return 'Light';
      case ThemeMode.dark:
        return 'Dark';
    }
  }

  Future<void> _pickCurrency(
    BuildContext context,
    WidgetRef ref,
    String currentCode,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return ListView.builder(
          shrinkWrap: true,
          itemCount: kCurrencyPresets.length,
          itemBuilder: (_, index) {
            final preset = kCurrencyPresets[index];
            final selected = preset.code == currentCode;
            return ListTile(
              leading: CircleAvatar(
                child: Text(
                  preset.symbol,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              title: Text('${preset.name} (${preset.code})'),
              subtitle: Text(
                preset.decimalDigits == 0 ? 'No decimals' : '2 decimals',
              ),
              trailing: selected
                  ? const Icon(Icons.check_circle_rounded)
                  : null,
              onTap: () {
                ref.read(settingsProvider.notifier).setCurrencyCode(preset.code);
                Navigator.pop(ctx);
              },
            );
          },
        );
      },
    );
  }

  Future<void> _pickTheme(
    BuildContext context,
    WidgetRef ref,
    ThemeMode current,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: ThemeMode.values.map((mode) {
              return ListTile(
                title: Text(_themeLabel(mode)),
                trailing: mode == current
                    ? const Icon(Icons.check_circle_rounded)
                    : null,
                onTap: () {
                  ref.read(settingsProvider.notifier).setThemeMode(mode);
                  Navigator.pop(ctx);
                },
              );
            }).toList(),
          ),
        );
      },
    );
  }

  Future<void> _exportBackup(BuildContext context, WidgetRef ref) async {
    final box = context.findRenderObject() as RenderBox?;
    final Rect shareOrigin;
    if (box != null && box.hasSize && !box.size.isEmpty) {
      shareOrigin = box.localToGlobal(Offset.zero) & box.size;
    } else {
      final screenSize = MediaQuery.sizeOf(context);
      shareOrigin = Rect.fromLTWH(
        0,
        0,
        screenSize.width > 0 ? screenSize.width : 1,
        screenSize.height > 0 ? screenSize.height / 2 : 1,
      );
    }

    try {
      final file = await ref.read(backupServiceProvider).exportToJsonFile();
      final xFile = XFile(file.path, mimeType: 'application/json');
      try {
        await Share.shareXFiles(
          [xFile],
          text: 'Money Manager Offline Backup',
          sharePositionOrigin: shareOrigin,
        );
      } on PlatformException {
        final bytes = await file.readAsBytes();
        final savedPath = await FilePicker.platform.saveFile(
          dialogTitle: 'Save Backup (JSON)',
          fileName: file.uri.pathSegments.last,
          type: FileType.custom,
          allowedExtensions: ['json'],
          bytes: bytes,
        );
        if (savedPath != null && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Backup saved successfully')),
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export failed: $e')),
        );
      }
    }
  }

  Future<void> _restoreBackup(BuildContext context, WidgetRef ref) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (result == null || result.files.single.path == null) return;

    if (!context.mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore Backup?'),
        content: const Text(
          'This will replace your current wallets, categories, recurring bills, and transactions with the backup file.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final jsonStr = await File(result.files.single.path!).readAsString();
      await ref.read(backupServiceProvider).restoreFromJsonString(jsonStr);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Backup restored successfully')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Restore failed: $e')),
        );
      }
    }
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: context.appColors.mutedText,
              letterSpacing: 0.8,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}
