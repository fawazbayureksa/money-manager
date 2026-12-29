import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/providers/app_providers.dart';
import 'core/theme/app_theme.dart';
import 'data/services/notification_service.dart';
import 'features/home/home_screen.dart';
import 'features/recurring_bills/recurring_bills_screen.dart';
import 'features/reports/reports_screen.dart';
import 'features/settings/app_mode_onboarding_sheet.dart';
import 'features/transactions/transaction_form_sheet.dart';
import 'features/wallets/wallets_screen.dart';

class MoneyManagerApp extends ConsumerWidget {
  const MoneyManagerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    return MaterialApp(
      title: 'Rexxflow',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: settings.themeMode,
      home: const AppShell(),
    );
  }
}

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell>
    with WidgetsBindingObserver {
  int _index = 0;
  bool _isLocked = false;
  bool _isAuthenticating = false;
  bool _isShowingModeOnboarding = false;
  StreamSubscription<void>? _openBillsSub;
  StreamSubscription<NotificationActionFeedback>? _feedbackSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _isLocked = ref.read(settingsProvider).appLockEnabled;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(autoBackupRunnerProvider).runIfDue();
      _initNotifications();
      if (_isLocked) {
        _unlock();
      } else {
        _maybeShowModeOnboarding();
      }
    });
  }

  Future<void> _maybeShowModeOnboarding() async {
    if (!mounted || _isLocked || _isShowingModeOnboarding) return;
    if (ref.read(settingsProvider).hasSeenModeOnboarding) return;
    _isShowingModeOnboarding = true;
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        isDismissible: false,
        enableDrag: false,
        builder: (_) => const AppModeOnboardingSheet(isFirstInstall: true),
      );
    } finally {
      _isShowingModeOnboarding = false;
    }
  }

  Future<void> _initNotifications() async {
    final notifier = ref.read(notificationServiceProvider);
    await notifier.initialize();
    if (!mounted) return;
    if (notifier.consumePendingOpenBills() &&
        ref.read(featureFlagsProvider).enableRecurringBills) {
      setState(() => _index = 2);
    }
    _openBillsSub = notifier.onOpenBills.listen((_) {
      if (mounted && ref.read(featureFlagsProvider).enableRecurringBills) {
        setState(() => _index = 2);
      }
    });
    _feedbackSub = notifier.onFeedback.listen((event) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(event.message)),
      );
    });
    _syncReminders();
  }

  void _syncReminders() {
    final bills = ref.read(activeBillsProvider).valueOrNull;
    if (bills == null) return;
    final settings = ref.read(settingsProvider);
    ref.read(notificationServiceProvider).syncBillReminders(
          bills: bills,
          settings: settings,
        );
  }

  @override
  void dispose() {
    _openBillsSub?.cancel();
    _feedbackSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final appLockEnabled = ref.read(settingsProvider).appLockEnabled;
    if (state == AppLifecycleState.paused &&
        appLockEnabled &&
        !_isAuthenticating) {
      setState(() => _isLocked = true);
    } else if (state == AppLifecycleState.resumed) {
      ref.read(autoBackupRunnerProvider).runIfDue();
      if (appLockEnabled && _isLocked && !_isAuthenticating) {
        _unlock();
      }
    }
  }

  Future<void> _unlock() async {
    if (_isAuthenticating) return;
    setState(() => _isAuthenticating = true);
    try {
      final ok = await ref.read(biometricAuthServiceProvider).authenticate();
      if (mounted && ok) {
        setState(() => _isLocked = false);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _maybeShowModeOnboarding();
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isAuthenticating = false);
      }
    }
  }

  static const _screens = [
    HomeScreen(),
    WalletsScreen(),
    RecurringBillsScreen(),
    ReportsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final flags = ref.watch(featureFlagsProvider);
    final dueCount = ref.watch(dueBillsProvider).length;
    final appLockEnabled = ref.watch(
      settingsProvider.select((s) => s.appLockEnabled),
    );
    final showLockOverlay = _isLocked && appLockEnabled;
    final effectiveIndex =
        (!flags.enableRecurringBills && _index == 2) ? 0 : _index;

    ref.listen(
      featureFlagsProvider.select((f) => f.enableRecurringBills),
      (_, enabled) {
        if (!enabled && _index == 2) {
          setState(() => _index = 0);
        }
      },
    );
    ref.listen(activeBillsProvider, (_, _) => _syncReminders());
    ref.listen(
      settingsProvider.select(
        (s) => (
          s.fullModeEnabled,
          s.billRemindersEnabled,
          s.billReminderHour,
          s.billReminderMinute,
          s.billReminderDaysBefore,
          s.currencyCode,
        ),
      ),
      (_, _) => _syncReminders(),
    );

    return Stack(
      children: [
        Scaffold(
      extendBody: true,
      body: IndexedStack(
        index: effectiveIndex,
        children: _screens,
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  color: colors.dockBackground,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: colors.cardBorder),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _DockItem(
                      icon: Icons.receipt_long_rounded,
                      label: 'Home',
                      selected: effectiveIndex == 0,
                      onTap: () => setState(() => _index = 0),
                    ),
                    const SizedBox(width: 4),
                    _DockItem(
                      icon: Icons.account_balance_wallet_rounded,
                      label: 'Wallets',
                      selected: effectiveIndex == 1,
                      onTap: () => setState(() => _index = 1),
                    ),
                    if (flags.enableRecurringBills) ...[
                      const SizedBox(width: 4),
                      _DockItem(
                        icon: Icons.event_repeat_rounded,
                        label: 'Bills',
                        badgeCount: dueCount,
                        selected: effectiveIndex == 2,
                        onTap: () => setState(() => _index = 2),
                      ),
                    ],
                    const SizedBox(width: 4),
                    _DockItem(
                      icon: Icons.bar_chart_rounded,
                      label: 'Reports',
                      selected: effectiveIndex == 3,
                      onTap: () => setState(() => _index = 3),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Tooltip(
                message: 'Add Transaction',
                child: Material(
                  color: colors.dockBackground,
                  shape: CircleBorder(
                    side: BorderSide(color: colors.cardBorder),
                  ),
                  elevation: 4,
                  shadowColor: Colors.black.withValues(alpha: 0.14),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () {
                      showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        showDragHandle: true,
                        builder: (_) => const TransactionFormSheet(),
                      );
                    },
                    child: SizedBox(
                      width: 54,
                      height: 54,
                      child: Icon(
                        Icons.add_rounded,
                        size: 28,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
        ),
        if (showLockOverlay)
          _AppLockOverlay(
            isAuthenticating: _isAuthenticating,
            onUnlock: _unlock,
          ),
      ],
    );
  }
}

class _AppLockOverlay extends StatelessWidget {
  const _AppLockOverlay({
    required this.isAuthenticating,
    required this.onUnlock,
  });

  final bool isAuthenticating;
  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Image.asset(
                    'lib/assets/new-icon.png',
                    width: 72,
                    height: 72,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Rexxflow is Locked',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Authenticate with Face ID, Touch ID, or device passcode to continue.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.mutedText,
                  ),
                ),
                const SizedBox(height: 28),
                FilledButton.icon(
                  onPressed: isAuthenticating ? null : onUnlock,
                  icon: const Icon(Icons.lock_open_rounded),
                  label: Text(isAuthenticating ? 'Unlocking...' : 'Unlock'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DockItem extends StatelessWidget {
  const _DockItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badgeCount = 0,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final activeColor = colors.dockActive;
    final onActive = Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF0F141E)
        : Colors.white;

    return Tooltip(
      message: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(99),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: selected ? activeColor : Colors.transparent,
            shape: BoxShape.circle,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                icon,
                size: 21,
                color: selected ? onActive : colors.mutedText,
              ),
              if (badgeCount > 0)
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: colors.expense,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
