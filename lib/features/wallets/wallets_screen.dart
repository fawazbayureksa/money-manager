import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../data/database/daos/wallet_dao.dart';
import '../settings/settings_screen.dart';
import '../transactions/transaction_form_sheet.dart';
import 'savings_goals_section.dart';
import 'wallet_form_sheet.dart';

class WalletsScreen extends ConsumerStatefulWidget {
  const WalletsScreen({super.key});

  @override
  ConsumerState<WalletsScreen> createState() => _WalletsScreenState();
}

class _WalletsScreenState extends ConsumerState<WalletsScreen> {
  bool _showArchived = false;
  bool _hideValues = true;

  String _displayAmount(int amountMinor, CurrencyPreset currency) {
    if (_hideValues) return '••••••';
    return CurrencyFormatter.format(amountMinor, currency);
  }

  @override
  Widget build(BuildContext context) {
    final walletsAsync = ref.watch(
      _showArchived ? allWalletsProvider : walletsProvider,
    );
    final netWorth = ref.watch(totalNetWorthProvider);
    final currency = ref.watch(settingsProvider).currency;
    final flags = ref.watch(featureFlagsProvider);
    final colors = context.appColors;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Wallets',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: _showArchived ? 'Hide archived' : 'Show archived',
            icon: Icon(
              _showArchived
                  ? Icons.visibility_off_outlined
                  : Icons.archive_outlined,
            ),
            onPressed: () => setState(() => _showArchived = !_showArchived),
          ),
          IconButton(
            icon: const Icon(Icons.add_circle_outline_rounded),
            tooltip: 'Add Wallet',
            onPressed: () => _openForm(context),
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Settings',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
            },
          ),
        ],
      ),
      body: walletsAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(semanticsLabel: 'Loading wallets'),
        ),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Could not load wallets: $e. Tap + above to create a wallet or restore a backup in Settings.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.expense),
            ),
          ),
        ),
        data: (items) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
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
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color: colors.mutedText,
                                  ),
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
                      const SizedBox(height: 6),
                      Text(
                        _displayAmount(netWorth, currency),
                        style: Theme.of(context)
                            .textTheme
                            .headlineMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${items.where((w) => !w.wallet.isArchived).length} active wallets',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colors.mutedText,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: Column(
                    children: [
                      Icon(
                        Icons.account_balance_wallet_outlined,
                        size: 44,
                        color: colors.mutedText,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'No active wallets yet',
                        style: TextStyle(color: colors.mutedText),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Tap + in the top bar to add your first wallet',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colors.mutedText,
                            ),
                      ),
                    ],
                  ),
                )
              else
                ...items.map((item) => _WalletCard(
                    item: item,
                    currency: currency,
                    hideValues: _hideValues,
                    showSavingsGoal: flags.enableSavingsGoals,
                    onEdit: () => _openForm(context, existing: item),
                    onTopUp: flags.enableSavingsGoals &&
                            item.hasSavingsGoal &&
                            !item.wallet.isArchived
                        ? () => _openTopUp(context, item)
                        : null,
                    onDeleteOrArchive: () => _confirmDeleteOrArchive(context, item),
                  )),
            ],
          );
        },
      ),
    );
  }

  void _openForm(BuildContext context, {WalletWithBalance? existing}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => WalletFormSheet(existing: existing?.wallet),
    );
  }

  void _openTopUp(BuildContext context, WalletWithBalance item) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => TransactionFormSheet(
        initialTxType: 'transfer',
        initialDestinationWalletId: item.wallet.id,
      ),
    );
  }

  Future<void> _confirmDeleteOrArchive(
    BuildContext context,
    WalletWithBalance item,
  ) async {
    final dao = ref.read(databaseProvider).walletDao;
    final w = item.wallet;

    if (w.isArchived) {
      await dao.setArchived(w.id, false);
      return;
    }

    if (item.transactionCount == 0) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Delete "${w.name}"?'),
          content: const Text('This wallet has no transactions yet.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete'),
            ),
          ],
        ),
      );
      if (confirm == true) {
        await dao.deleteWalletWithTransactions(w.id);
      }
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Manage "${w.name}"'),
        content: Text(
          'This wallet has ${item.transactionCount} transactions. '
          'Archiving hides it from new entries while preserving your report history.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await dao.deleteWalletWithTransactions(w.id);
            },
            child: Text(
              'Delete All',
              style: TextStyle(color: context.appColors.expense),
            ),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await dao.setArchived(w.id, true);
            },
            child: const Text('Archive'),
          ),
        ],
      ),
    );
  }
}

class _WalletCard extends StatelessWidget {
  const _WalletCard({
    required this.item,
    required this.currency,
    required this.hideValues,
    required this.onEdit,
    required this.onDeleteOrArchive,
    this.showSavingsGoal = true,
    this.onTopUp,
  });

  final WalletWithBalance item;
  final CurrencyPreset currency;
  final bool hideValues;
  final bool showSavingsGoal;
  final VoidCallback onEdit;
  final VoidCallback onDeleteOrArchive;
  final VoidCallback? onTopUp;

  String _formatAmount(int minor) {
    if (hideValues) return '••••••';
    return CurrencyFormatter.format(minor, currency);
  }

  @override
  Widget build(BuildContext context) {
    final w = item.wallet;
    final color = Color(w.colorValue);
    final colors = context.appColors;
    final hasGoal = showSavingsGoal && item.hasSavingsGoal;
    final barColor = item.isGoalReached ? colors.income : color;
    final pctText = '${(item.goalProgress * 100).round()}%';

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: onEdit,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(appIconFromCode(w.iconCodePoint), color: color),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                w.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                            if (w.isArchived) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.surfaceCard,
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(color: colors.cardBorder),
                                ),
                                child: Text(
                                  'Archived',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: colors.mutedText,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${w.walletType.toUpperCase()} • ${item.transactionCount} tx',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: colors.mutedText,
                                  ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          _formatAmount(item.balanceMinor),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: !hideValues && item.balanceMinor < 0
                                        ? colors.expense
                                        : null,
                                  ),
                        ),
                        IconButton(
                          tooltip: w.isArchived
                              ? 'Unarchive wallet'
                              : 'Manage wallet',
                          constraints: const BoxConstraints(
                            minWidth: 44,
                            minHeight: 44,
                          ),
                          icon: Icon(
                            w.isArchived
                                ? Icons.unarchive_outlined
                                : Icons.more_horiz_rounded,
                            size: 20,
                            color: colors.mutedText,
                          ),
                          onPressed: onDeleteOrArchive,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (hasGoal) ...[
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: item.goalProgress,
                    minHeight: 8,
                    backgroundColor: colors.cardBorder.withValues(alpha: 0.6),
                    valueColor: AlwaysStoppedAnimation<Color>(barColor),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '$pctText • ${_formatAmount(item.balanceMinor)} / ${_formatAmount(w.targetAmountMinor!)}',
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(
                                  color: colors.mutedText,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                          if (item.isGoalReached || w.targetDate != null)
                            SavingsGoalStatusBadge(item: item),
                        ],
                      ),
                    ),
                    if (onTopUp != null) ...[
                      const SizedBox(width: 8),
                      SavingsGoalTopUpButton(onPressed: onTopUp!),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
