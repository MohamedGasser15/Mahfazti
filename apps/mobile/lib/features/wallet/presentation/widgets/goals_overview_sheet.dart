import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:my_wallet/core/utils/money_formatter.dart';
import 'package:my_wallet/features/wallet/data/models/savings_goal_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/savings_goal_repository.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/savings_goal_details_modal.dart';
import 'package:neo_cupertino/neo_cupertino.dart';

class GoalsOverviewSheet {
  static Future<void> show(
    BuildContext context, {
    required List<AccountItem> availableAccounts,
    List<SavingsGoalModel>? initialGoals,
    SavingsGoalRepository? savingsGoalRepository,
    VoidCallback? onCreateGoal,
    VoidCallback? onUpdated,
  }) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    Widget buildBody() => _GoalsOverviewContent(
      availableAccounts: availableAccounts,
      initialGoals: initialGoals,
      savingsGoalRepository: savingsGoalRepository,
      onCreateGoal: onCreateGoal,
      onUpdated: onUpdated,
    );

    if (Platform.isIOS) {
      return GlassModalSheet.show<void>(
        context: context,
        useRootNavigator: true,
        platformViewBackdrop: false,
        halfSize: 0.68,
        fullSize: 0.90,
        initialState: GlassSheetState.full,
        topBorderRadius: 38,
        fullTopBorderRadius: 38,
        bottomMargin: 0,
        bottomBorderRadius: 0,
        fullBottomBorderRadius: 0,
        showDragIndicator: true,
        dragIndicatorColor: isDark
            ? Colors.white.withValues(alpha: 0.35)
            : const Color(0x33000000),
        barrierColor:
            isDark ? const Color(0x80000000) : const Color(0x33000000),
        interactionScale: 1.0,
        stretch: 0,
        enableInteractionGlow: false,
        enableSaturationGlow: false,
        fillThreshold: 1.0,
        expandedColor: const Color(0xFFF7F8F8),
        expandedDarkColor: const Color(0xFF16161A),
        quality: GlassQuality.minimal,
        settings: LiquidGlassSettings(
          thickness: 0,
          blur: 0,
          glassColor:
              isDark ? const Color(0xFF16161A) : const Color(0xFFF7F8F8),
          chromaticAberration: 0,
          lightIntensity: 0,
          ambientStrength: 0,
          fresnelStrength: 0,
          refractiveIndex: 1,
          saturation: 1,
          glowIntensity: 0,
          shadowElevation: 0,
          whitenStrength: 0,
          bodyMode: GlassBodyMode.clear,
        ),
        builder: (sheetCtx) => Material(
          type: MaterialType.transparency,
          child: DefaultTextStyle(
            style: Theme.of(sheetCtx)
                .textTheme
                .bodyMedium!
                .copyWith(decoration: TextDecoration.none),
            child: buildBody(),
          ),
        ),
      );
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => buildBody(),
    );
  }
}

class _GoalsOverviewContent extends StatefulWidget {
  final List<AccountItem> availableAccounts;
  final List<SavingsGoalModel>? initialGoals;
  final SavingsGoalRepository? savingsGoalRepository;
  final VoidCallback? onCreateGoal;
  final VoidCallback? onUpdated;

  const _GoalsOverviewContent({
    required this.availableAccounts,
    this.initialGoals,
    this.savingsGoalRepository,
    this.onCreateGoal,
    this.onUpdated,
  });

  @override
  State<_GoalsOverviewContent> createState() => _GoalsOverviewContentState();
}

class _GoalsOverviewContentState extends State<_GoalsOverviewContent> {
  late final SavingsGoalRepository _repo;
  List<SavingsGoalModel> _goals = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _repo = widget.savingsGoalRepository ?? SavingsGoalRepository();
    if (widget.initialGoals != null) {
      _goals = widget.initialGoals!;
      _loading = false;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final fetched = await _repo.getGoals();
      if (mounted) {
        setState(() {
          _goals = fetched;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final sheetBg = isDark ? const Color(0xFF16161A) : const Color(0xFFF7F8F8);
    final cardBg = isDark ? const Color(0xFF1C1C1E) : Colors.white;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : const Color(0xFFE5E7EB);
    final mutedColor = isDark ? Colors.grey[400]! : const Color(0xFF8E8E93);

    // Group goals by currency so multi-currency goals are never silently omitted or mixed.
    final goalsByCurrency = <String, List<SavingsGoalModel>>{};
    for (final g in _goals) {
      final curr = g.currency.trim().isEmpty
          ? 'EGP'
          : g.currency.trim().toUpperCase();
      goalsByCurrency.putIfAbsent(curr, () => []).add(g);
    }
    final currencyEntries = goalsByCurrency.entries.toList();

    return Container(
      decoration: BoxDecoration(
        color: sheetBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.flag_rounded,
                      color: Color(0xFF10B981),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isAr ? 'أهداف الادخار' : 'Savings Goals',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : Colors.black,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('goals_overview_close_btn'),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                key: const ValueKey('goals_overview_summary_card'),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAr
                          ? 'ملخص تقدم الأهداف'
                          : 'Goals progress summary',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : Colors.black,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isAr
                          ? 'يعرض تقدم الأهداف منفصلًا لكل عملة (قد يختلف عن صافي الثروة؛ الأصول المرتبطة لا تتكرر في ثروتك).'
                          : 'Shows goal progress per currency (may differ from Net Worth; linked assets are never double-counted in wealth).',
                      style: TextStyle(fontSize: 11.5, color: mutedColor),
                    ),
                    const SizedBox(height: 10),
                    if (currencyEntries.isEmpty)
                      Text(
                        '0.00 EGP',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: isDark ? Colors.white : Colors.black,
                        ),
                      )
                    else
                      ...currencyEntries.map((entry) {
                        final curr = entry.key;
                        final list = entry.value;
                        final directCash = list.fold<double>(
                          0.0,
                          (sum, g) => sum + g.totalContributedAmount,
                        );
                        final assetBacked = list.fold<double>(
                          0.0,
                          (sum, g) =>
                              sum +
                              g.linkedCertificatesBalance +
                              g.linkedGoldBalance,
                        );
                        final target = list.fold<double>(
                          0.0,
                          (sum, g) => sum + g.targetAmount,
                        );
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Container(
                            key: ValueKey('goals_summary_currency_$curr'),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: (isDark ? Colors.white : Colors.black)
                                  .withValues(alpha: 0.04),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      isAr
                                          ? 'نقدي مباشر ($curr)'
                                          : 'Direct cash ($curr)',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: mutedColor,
                                      ),
                                    ),
                                    Text(
                                      '${MoneyFormatter.format(directCash)} $curr',
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w900,
                                        color: isDark
                                            ? Colors.white
                                            : Colors.black,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  isAr
                                      ? 'تغطية الذهب والشهادات: ${MoneyFormatter.format(assetBacked)} $curr'
                                      : 'Asset-backed (gold & certs): ${MoneyFormatter.format(assetBacked)} $curr',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF10B981),
                                  ),
                                ),
                                if (target > 0) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    isAr
                                        ? 'إجمالي المستهدف: ${MoneyFormatter.format(target)} $curr'
                                        : 'Total target: ${MoneyFormatter.format(target)} $curr',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: mutedColor,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      }),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text(
                isAr ? 'أهدافك' : 'Your goals',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
              const SizedBox(height: 10),
              if (_loading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else if (_error != null)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: borderColor),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: Color(0xFFEF4444)),
                  ),
                )
              else if (_goals.isEmpty)
                Container(
                  key: const ValueKey('goals_overview_empty_state'),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: borderColor),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.savings_outlined,
                        size: 36,
                        color: mutedColor,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        isAr
                            ? 'لا توجد أهداف ادخار بعد. أنشئ هدفك الأول وتابع تقدمه بوضوح.'
                            : 'No savings goals yet. Start your first goal and track it clearly.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, color: mutedColor),
                      ),
                    ],
                  ),
                )
              else
                ..._goals.map((g) {
                  final status = g.evaluateStatus();
                  final (statusLabel, statusColor) = switch (status) {
                    SavingsGoalStatus.completed => (
                      isAr ? 'مكتمل' : 'Completed',
                      const Color(0xFF10B981),
                    ),
                    SavingsGoalStatus.overdue => (
                      isAr ? 'متأخر عن الموعد' : 'Overdue',
                      const Color(0xFFEF4444),
                    ),
                    SavingsGoalStatus.behind => (
                      isAr ? 'متأخر' : 'Behind',
                      const Color(0xFFD97706),
                    ),
                    SavingsGoalStatus.onTrack => (
                      isAr ? 'على المسار' : 'On track',
                      const Color(0xFF2563EB),
                    ),
                  };
                  final pct = g.targetAmount > 0
                      ? (g.totalProgressAmount / g.targetAmount).clamp(0.0, 1.0)
                      : 0.0;
                  final backed = g.linkedCertificatesBalance + g.linkedGoldBalance;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: InkWell(
                      key: ValueKey('goals_overview_item_${g.id}'),
                      borderRadius: BorderRadius.circular(18),
                      onTap: () async {
                        await SavingsGoalDetailsModal.show(
                          context,
                          goalAccount: g.toGoalAccountItem(),
                          availableAccounts: widget.availableAccounts,
                          onUpdated: () {
                            _load();
                            widget.onUpdated?.call();
                          },
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    g.name,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: isDark
                                          ? Colors.white
                                          : Colors.black,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: statusColor.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    statusLabel,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: statusColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              g.targetAmount > 0
                                  ? '${MoneyFormatter.format(g.totalProgressAmount)} / ${MoneyFormatter.format(g.targetAmount)} ${g.currency}'
                                  : '${MoneyFormatter.format(g.totalProgressAmount)} ${g.currency}',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: isDark ? Colors.white70 : Colors.black87,
                              ),
                            ),
                            if (g.targetAmount > 0) ...[
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: pct,
                                  minHeight: 6,
                                  backgroundColor:
                                      isDark ? Colors.white12 : Colors.black12,
                                  valueColor: const AlwaysStoppedAnimation(
                                    Color(0xFF10B981),
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 6),
                            Text(
                              isAr
                                  ? 'نقدي: ${MoneyFormatter.format(g.totalContributedAmount)} · تغطية أصول: ${MoneyFormatter.format(backed)} ${g.currency}'
                                  : 'Direct cash: ${MoneyFormatter.format(g.totalContributedAmount)} · Asset-backed: ${MoneyFormatter.format(backed)} ${g.currency}',
                              style: TextStyle(fontSize: 11.5, color: mutedColor),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              if (widget.onCreateGoal != null) ...[
                const SizedBox(height: 12),
                SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    key: const ValueKey('goals_overview_create_btn'),
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onCreateGoal!();
                    },
                    icon: const Icon(Icons.add_rounded),
                    label: Text(isAr ? 'إنشاء هدف جديد' : 'Create Goal'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
