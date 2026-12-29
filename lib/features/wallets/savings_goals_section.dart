import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../data/database/daos/wallet_dao.dart';
import '../transactions/transaction_form_sheet.dart';
import 'wallet_form_sheet.dart';

class SavingsGoalsSection extends StatelessWidget {
  const SavingsGoalsSection({
    super.key,
    required this.goals,
    required this.currency,
    this.hideValues = false,
    this.title = 'Savings Goals',
  });

  final List<WalletWithBalance> goals;
  final CurrencyPreset currency;
  final bool hideValues;
  final String title;

  String _formatAmount(int minor) {
    if (hideValues) return '••••••';
    return CurrencyFormatter.format(minor, currency);
  }

  void _openEditWallet(BuildContext context, WalletWithBalance item) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => WalletFormSheet(existing: item.wallet),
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

  @override
  Widget build(BuildContext context) {
    if (goals.isEmpty) return const SizedBox.shrink();
    final colors = context.appColors;
    final reachedCount = goals.where((g) => g.isGoalReached).length;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  '$reachedCount/${goals.length} reached',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: colors.mutedText,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                for (var i = 0; i < goals.length; i++) ...[
                  _SavingsGoalTile(
                    item: goals[i],
                    formatAmount: _formatAmount,
                    onTap: () => _openEditWallet(context, goals[i]),
                    onTopUp: () => _openTopUp(context, goals[i]),
                  ),
                  if (i < goals.length - 1)
                    Divider(height: 1, color: colors.cardBorder),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SavingsGoalTile extends StatelessWidget {
  const _SavingsGoalTile({
    required this.item,
    required this.formatAmount,
    required this.onTap,
    required this.onTopUp,
  });

  final WalletWithBalance item;
  final String Function(int minor) formatAmount;
  final VoidCallback onTap;
  final VoidCallback onTopUp;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final w = item.wallet;
    final baseColor = Color(w.colorValue);
    final barColor = item.isGoalReached ? colors.income : baseColor;
    final pctText = '${(item.goalProgress * 100).round()}%';
    final targetMinor = w.targetAmountMinor ?? 0;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: baseColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    appIconFromCode(w.iconCodePoint),
                    size: 18,
                    color: baseColor,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        w.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${formatAmount(item.balanceMinor)} / ${formatAmount(targetMinor)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: colors.mutedText,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                SavingsGoalTopUpButton(onPressed: onTopUp),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: item.goalProgress,
                minHeight: 7,
                backgroundColor: colors.cardBorder.withValues(alpha: 0.6),
                valueColor: AlwaysStoppedAnimation<Color>(barColor),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  item.isGoalReached
                      ? '$pctText funded'
                      : '$pctText • ${formatAmount(item.remainingMinor)} remaining',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: colors.mutedText,
                        fontWeight: FontWeight.w600,
                      ),
                ),
                if (item.isGoalReached || w.targetDate != null)
                  SavingsGoalStatusBadge(item: item),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class SavingsGoalTopUpButton extends StatelessWidget {
  const SavingsGoalTopUpButton({
    super.key,
    required this.onPressed,
  });

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return TextButton.icon(
      style: TextButton.styleFrom(
        backgroundColor: colors.transferSoft,
        foregroundColor: colors.transfer,
        minimumSize: const Size(44, 44),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      onPressed: onPressed,
      icon: const Icon(Icons.swap_horiz_rounded, size: 16),
      label: const Text(
        'Top Up',
        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class SavingsGoalStatusBadge extends StatelessWidget {
  const SavingsGoalStatusBadge({
    super.key,
    required this.item,
  });

  final WalletWithBalance item;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    late final IconData icon;
    late final String label;
    late final Color bg;
    late final Color fg;
    Border? border;

    if (item.isGoalReached) {
      icon = Icons.check_circle_outline_rounded;
      label = 'Goal reached';
      bg = colors.incomeSoft;
      fg = isDark ? colors.income : const Color(0xFF0F766E);
    } else {
      final days = item.daysRemaining;
      if (days == null) return const SizedBox.shrink();
      if (days < 0) {
        final overdue = -days;
        icon = Icons.error_outline_rounded;
        label = 'Overdue by $overdue ${overdue == 1 ? 'day' : 'days'}';
        bg = colors.expenseSoft;
        fg = isDark ? colors.expense : const Color(0xFFBE123C);
      } else if (days == 0) {
        icon = Icons.schedule_rounded;
        label = 'Due today';
        bg = colors.warningSoft;
        fg = isDark ? colors.warning : const Color(0xFF92400E);
      } else if (days <= 7) {
        icon = Icons.schedule_rounded;
        label = '$days ${days == 1 ? 'day' : 'days'} left';
        bg = colors.warningSoft;
        fg = isDark ? colors.warning : const Color(0xFF92400E);
      } else {
        icon = Icons.event_outlined;
        label = '$days days left';
        bg = colors.surfaceCard;
        fg = colors.mutedText;
        border = Border.all(color: colors.cardBorder);
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
        border: border,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: fg,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}
