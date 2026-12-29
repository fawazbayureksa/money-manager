import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/transaction_tile.dart';
import '../../data/database/daos/report_dao.dart';
import '../../data/database/daos/transaction_dao.dart';
import '../budgets/budget_progress_section.dart';
import '../settings/settings_screen.dart';
import '../transactions/transaction_form_sheet.dart';
import '../wallets/savings_goals_section.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  ReportPeriod _period = ReportPeriod.month;
  int? _selectedWalletId;
  bool _searching = false;
  String _searchQuery = '';
  bool _hideValues = true;

  String _displayAmount(int amountMinor, CurrencyPreset currency) {
    if (_hideValues) return '••••••';
    return CurrencyFormatter.format(amountMinor, currency);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final flags = ref.watch(featureFlagsProvider);
    final currency = ref.watch(settingsProvider).currency;
    final netWorth = ref.watch(totalNetWorthProvider);
    final wallets = ref.watch(walletsProvider).valueOrNull ?? [];
    final dueBills = ref.watch(dueBillsProvider);
    final budgets = ref.watch(currentMonthBudgetsProvider).valueOrNull ?? [];
    final savingsGoals = ref.watch(savingsGoalsProvider);

    final range = AppDateUtils.periodRange(_period, DateTime.now());
    final db = ref.watch(databaseProvider);

    final summaryStream = db.reportDao.watchPeriodSummary(
      range.start,
      range.end,
      walletId: _selectedWalletId,
    );
    final txStream = db.transactionDao.watchTransactions(
      start: range.start,
      end: range.end,
      walletId: _selectedWalletId,
      searchQuery: _searchQuery,
    );

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.asset(
                        'lib/assets/new-icon.png',
                        width: 36,
                        height: 36,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _searching
                          ? TextField(
                              autofocus: true,
                              decoration: const InputDecoration(
                                hintText: 'Search notes or categories...',
                                border: InputBorder.none,
                                isDense: true,
                              ),
                              onChanged: (v) =>
                                  setState(() => _searchQuery = v),
                            )
                          : Text(
                              'Rexxflow',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip:
                          _searching ? 'Close search' : 'Search transactions',
                      icon: Icon(
                        _searching ? Icons.close_rounded : Icons.search_rounded,
                      ),
                      onPressed: () {
                        setState(() {
                          _searching = !_searching;
                          if (!_searching) _searchQuery = '';
                        });
                      },
                    ),
                    Flexible(
                      child: _PeriodPill(
                        period: _period,
                        onChanged: (p) => setState(() => _period = p),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Settings',
                      icon: const Icon(Icons.settings_outlined),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const SettingsScreen(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),

            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            'Total Net Worth',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: colors.mutedText),
                          ),
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          icon: Icon(
                            _hideValues
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            size: 18,
                            color: colors.mutedText,
                          ),
                          tooltip: _hideValues ? 'Show values' : 'Hide values',
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 44,
                            minHeight: 44,
                          ),
                          onPressed: () {
                            setState(() => _hideValues = !_hideValues);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _displayAmount(netWorth, currency),
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 44,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: wallets.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (_, index) {
                          final item = wallets[index];
                          final selected = _selectedWalletId == item.wallet.id;
                          final wColor = Color(item.wallet.colorValue);
                          return InkWell(
                            onTap: () {
                              setState(() {
                                _selectedWalletId = selected
                                    ? null
                                    : item.wallet.id;
                              });
                            },
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: selected
                                    ? Theme.of(context).colorScheme.primary
                                    : colors.surfaceCard,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: selected
                                      ? Theme.of(context).colorScheme.primary
                                      : colors.cardBorder,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    appIconFromCode(item.wallet.iconCodePoint),
                                    size: 16,
                                    color: selected
                                        ? Theme.of(context)
                                              .colorScheme
                                              .onPrimary
                                        : wColor,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${item.wallet.name} • ${_displayAmount(item.balanceMinor, currency)}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.w600,
                                          color: selected
                                              ? Theme.of(context)
                                                    .colorScheme
                                                    .onPrimary
                                              : null,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),

            if (flags.enableRecurringBills && dueBills.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: colors.warningSoft,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.notifications_active_outlined,
                          color: colors.warning,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${dueBills.first.bill.title} due • ${_displayAmount(dueBills.first.bill.amountMinor, currency)}'
                            '${dueBills.length > 1 ? ' (+${dueBills.length - 1} more)' : ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () async {
                            await ref
                                .read(databaseProvider)
                                .billDao
                                .markAsPaid(dueBills.first.bill);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Paid "${dueBills.first.bill.title}"',
                                  ),
                                ),
                              );
                            }
                          },
                          child: const Text('Pay'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            SliverToBoxAdapter(
              child: StreamBuilder<PeriodSummary>(
                stream: summaryStream,
                builder: (context, snapshot) {
                  final summary =
                      snapshot.data ??
                      const PeriodSummary(incomeMinor: 0, expenseMinor: 0);
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    child: Row(
                      children: [
                        Expanded(
                          child: _SummaryCard(
                            label: 'Income',
                            amountText: _displayAmount(
                              summary.incomeMinor,
                              currency,
                            ),
                            background: colors.incomeSoft,
                            accent: colors.income,
                            icon: Icons.south_west_rounded,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _SummaryCard(
                            label: 'Expense',
                            amountText: _displayAmount(
                              summary.expenseMinor,
                              currency,
                            ),
                            background: colors.expenseSoft,
                            accent: colors.expense,
                            icon: Icons.north_east_rounded,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),

            if (flags.enableBudgets)
              SliverToBoxAdapter(
                child: BudgetProgressSection(
                  budgets: budgets,
                  currency: currency,
                  hideValues: _hideValues,
                ),
              ),

            if (flags.enableSavingsGoals && savingsGoals.isNotEmpty)
              SliverToBoxAdapter(
                child: SavingsGoalsSection(
                  goals: savingsGoals,
                  currency: currency,
                  hideValues: _hideValues,
                ),
              ),

            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
                child: Text(
                  'Activity',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ),

            StreamBuilder<List<TransactionDetail>>(
              stream: txStream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Center(
                        child: Text(
                          'Could not load transactions. Reopen the app or restore from backup.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: colors.expense),
                        ),
                      ),
                    ),
                  );
                }
                if (!snapshot.hasData) {
                  return const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(
                        child: CircularProgressIndicator(
                          semanticsLabel: 'Loading transactions',
                        ),
                      ),
                    ),
                  );
                }
                final txs = snapshot.data!;
                if (txs.isEmpty) {
                  return SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(40),
                      child: Column(
                        children: [
                          Icon(
                            Icons.receipt_long_outlined,
                            size: 44,
                            color: colors.mutedText,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'No transactions in this period',
                            style: TextStyle(color: colors.mutedText),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Tap + below to add one',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: colors.mutedText),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final grouped = _groupByDay(txs);
                return SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
                  sliver: SliverList.separated(
                    itemCount: grouped.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, index) {
                      final entry = grouped[index];
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(left: 4, bottom: 6),
                            child: Text(
                              entry.label,
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(
                                    color: colors.mutedText,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                          Card(
                            child: Column(
                              children: [
                                for (
                                  var i = 0;
                                  i < entry.items.length;
                                  i++
                                ) ...[
                                  TransactionTile(
                                    detail: entry.items[i],
                                    currency: currency,
                                    hideAmount: _hideValues,
                                    onTap: () {
                                      showModalBottomSheet<void>(
                                        context: context,
                                        isScrollControlled: true,
                                        showDragHandle: true,
                                        builder: (_) => TransactionFormSheet(
                                          existing: entry.items[i],
                                        ),
                                      );
                                    },
                                  ),
                                  if (i < entry.items.length - 1)
                                    Divider(
                                      height: 1,
                                      indent: 68,
                                      color: colors.cardBorder,
                                    ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  List<({String label, List<TransactionDetail> items})> _groupByDay(
    List<TransactionDetail> txs,
  ) {
    final map = <String, List<TransactionDetail>>{};
    for (final tx in txs) {
      final label = AppDateUtils.dayGroupLabel(tx.transaction.transactionDate);
      map.putIfAbsent(label, () => []).add(tx);
    }
    return map.entries.map((e) => (label: e.key, items: e.value)).toList();
  }
}

class _PeriodPill extends StatelessWidget {
  const _PeriodPill({required this.period, required this.onChanged});

  final ReportPeriod period;
  final ValueChanged<ReportPeriod> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final label = _labelFor(period);

    return PopupMenuButton<ReportPeriod>(
      initialValue: period,
      onSelected: onChanged,
      offset: const Offset(0, 44),
      elevation: 4,
      color: colors.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.cardBorder),
      ),
      itemBuilder: (context) => [
        _buildMenuItem(
          context,
          itemValue: ReportPeriod.week,
          icon: Icons.view_week_rounded,
        ),
        _buildMenuItem(
          context,
          itemValue: ReportPeriod.month,
          icon: Icons.calendar_month_rounded,
        ),
        _buildMenuItem(
          context,
          itemValue: ReportPeriod.year,
          icon: Icons.calendar_today_rounded,
        ),
      ],
      child: Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: colors.surfaceCard,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colors.cardBorder),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: colors.transferSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(_iconFor(period), size: 9, color: colors.transfer),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 18,
              color: colors.mutedText,
            ),
          ],
        ),
      ),
    );
  }

  String _labelFor(ReportPeriod value) => switch (value) {
    ReportPeriod.week => 'This Week',
    ReportPeriod.month => 'This Month',
    ReportPeriod.year => 'This Year',
  };

  IconData _iconFor(ReportPeriod value) => switch (value) {
    ReportPeriod.week => Icons.view_week_rounded,
    ReportPeriod.month => Icons.calendar_month_rounded,
    ReportPeriod.year => Icons.calendar_today_rounded,
  };

  PopupMenuItem<ReportPeriod> _buildMenuItem(
    BuildContext context, {
    required ReportPeriod itemValue,
    required IconData icon,
  }) {
    final colors = context.appColors;
    final selected = period == itemValue;
    return PopupMenuItem<ReportPeriod>(
      value: itemValue,
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: colors.transferSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 14, color: colors.transfer),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _labelFor(itemValue),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          if (selected)
            Icon(Icons.check_rounded, size: 18, color: colors.transfer),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.label,
    required this.amountText,
    required this.background,
    required this.accent,
    required this.icon,
  });

  final String label;
  final String amountText;
  final Color background;
  final Color accent;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 14,
                backgroundColor: accent.withValues(alpha: 0.18),
                child: Icon(icon, size: 15, color: accent),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(fontWeight: FontWeight.w600, color: accent),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            amountText,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}
