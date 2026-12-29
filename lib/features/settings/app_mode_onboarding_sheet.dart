import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';

/// Guided two-step hint shown on first install (and accessible from Settings)
/// explaining that Simple (Lite) Mode is active by default and letting the user
/// choose between Simple Mode and Full Mode.
class AppModeOnboardingSheet extends ConsumerStatefulWidget {
  const AppModeOnboardingSheet({
    super.key,
    this.isFirstInstall = true,
  });

  final bool isFirstInstall;

  @override
  ConsumerState<AppModeOnboardingSheet> createState() =>
      _AppModeOnboardingSheetState();
}

class _AppModeOnboardingSheetState
    extends ConsumerState<AppModeOnboardingSheet> {
  int _step = 0;
  late bool _selectedFullMode;

  @override
  void initState() {
    super.initState();
    _selectedFullMode = ref.read(settingsProvider).fullModeEnabled;
  }

  Future<void> _applyMode(bool fullMode) async {
    await ref
        .read(settingsProvider.notifier)
        .completeModeOnboarding(fullModeEnabled: fullMode);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final badgeFg = isDark ? colors.income : const Color(0xFF0F766E);

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Step progress indicator
              Row(
                children: [
                  Text(
                    'Step ${_step + 1} of 2',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: colors.mutedText,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Row(
                      children: [
                        Expanded(
                          child: Container(
                            height: 5,
                            decoration: BoxDecoration(
                              color: colors.transfer,
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Container(
                            height: 5,
                            decoration: BoxDecoration(
                              color: _step == 1
                                  ? colors.transfer
                                  : colors.cardBorder,
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              if (_step == 0) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: colors.incomeSoft,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.check_circle_outline_rounded,
                          size: 14,
                          color: badgeFg,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            widget.isFirstInstall
                                ? 'Simple Mode (Lite) active by default'
                                : (_selectedFullMode
                                    ? 'Currently in Full Mode'
                                    : 'Currently in Simple Mode (Lite)'),
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: badgeFg,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  widget.isFirstInstall
                      ? 'Start simple, add tools when you need them'
                      : 'Two ways to use Rexxflow',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Rexxflow starts in Simple Mode (Lite) so logging daily income, expenses, transfers, and wallet balances stays quick and clutter-free.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: colors.mutedText,
                      ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colors.surfaceCard,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: colors.cardBorder),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: colors.transferSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.dashboard_customize_outlined,
                          size: 20,
                          color: colors.transfer,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Want planning features too?',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Full Mode unlocks Monthly Budgets, Recurring Bills & Reminders, and Savings Goals. Next, pick the mode that fits you.',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: colors.mutedText),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 48,
                  child: FilledButton(
                    onPressed: () => setState(() => _step = 1),
                    child: const Text(
                      'Next: Choose Mode',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 44,
                  child: TextButton(
                    onPressed: () => _applyMode(false),
                    child: const Text('Keep Simple Mode (Lite)'),
                  ),
                ),
              ] else ...[
                Text(
                  'Choose Your App Mode',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  'You can change this anytime in Settings > App Mode. Switching modes never deletes your data.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.mutedText,
                      ),
                ),
                const SizedBox(height: 14),
                _ModeOptionCard(
                  title: 'Simple Mode (Lite)',
                  tag: 'Default',
                  icon: Icons.account_balance_wallet_outlined,
                  description:
                      'Transactions (income, expense, transfer), multi-wallet balances, categories, reports, and backups.',
                  selected: !_selectedFullMode,
                  onTap: () => setState(() => _selectedFullMode = false),
                ),
                const SizedBox(height: 10),
                _ModeOptionCard(
                  title: 'Full Mode',
                  tag: 'All Features',
                  icon: Icons.dashboard_customize_outlined,
                  description:
                      'Everything in Simple Mode plus Monthly Budgets, Recurring Bills & Reminders, and Savings Goals.',
                  selected: _selectedFullMode,
                  onTap: () => setState(() => _selectedFullMode = true),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    SizedBox(
                      height: 48,
                      child: OutlinedButton(
                        onPressed: () => setState(() => _step = 0),
                        child: const Text('Back'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: FilledButton(
                          onPressed: () => _applyMode(_selectedFullMode),
                          child: Text(
                            _selectedFullMode
                                ? 'Activate Full Mode'
                                : 'Use Simple Mode',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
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

class _ModeOptionCard extends StatelessWidget {
  const _ModeOptionCard({
    required this.title,
    required this.tag,
    required this.icon,
    required this.description,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String tag;
  final IconData icon;
  final String description;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Material(
      color: selected ? colors.transferSoft : colors.surfaceCard,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? colors.transfer : colors.cardBorder,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: selected
                      ? colors.transfer.withValues(alpha: 0.16)
                      : colors.canvas,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  size: 20,
                  color: selected ? colors.transfer : colors.mutedText,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          title,
                          style:
                              Theme.of(context).textTheme.bodyLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? colors.surfaceCard
                                : colors.canvas,
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(
                              color: selected
                                  ? colors.transfer.withValues(alpha: 0.4)
                                  : colors.cardBorder,
                            ),
                          ),
                          child: Text(
                            tag,
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: selected
                                      ? colors.transfer
                                      : colors.mutedText,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      description,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: colors.mutedText,
                          ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: selected ? colors.transfer : colors.mutedText,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
