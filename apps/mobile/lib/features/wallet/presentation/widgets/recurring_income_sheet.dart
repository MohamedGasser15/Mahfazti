import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:my_wallet/core/utils/money_formatter.dart';
import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';
import 'package:neo_cupertino/neo_cupertino.dart';

class RecurringIncomeSheet {
  static Future<void> show({
    required BuildContext context,
    required String currency,
    required DateTime cycleDate,
    required double expectedMonthly,
    required double spentThisCycle,
    required List<WalletTransaction> sources,
    String? accountLabel,
    required VoidCallback onAddRecurringIncome,
    required VoidCallback onAddBankCertificate,
    ValueChanged<WalletTransaction>? onEditSource,
  }) {
    final child = _RecurringIncomeSheetBody(
      currency: currency,
      cycleDate: cycleDate,
      expectedMonthly: expectedMonthly,
      spentThisCycle: spentThisCycle,
      sources: sources,
      accountLabel: accountLabel,
      onAddRecurringIncome: onAddRecurringIncome,
      onAddBankCertificate: onAddBankCertificate,
      onEditSource: onEditSource,
    );

    if (Platform.isIOS) {
      return showNeoModalSheet<void>(
        context: context,
        enableDrag: true,
        builder: (_) => child,
      );
    }

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => child,
    );
  }
}

class _RecurringIncomeSheetBody extends StatelessWidget {
  final String currency;
  final DateTime cycleDate;
  final double expectedMonthly;
  final double spentThisCycle;
  final List<WalletTransaction> sources;
  final String? accountLabel;
  final VoidCallback onAddRecurringIncome;
  final VoidCallback onAddBankCertificate;
  final ValueChanged<WalletTransaction>? onEditSource;

  const _RecurringIncomeSheetBody({
    required this.currency,
    required this.cycleDate,
    required this.expectedMonthly,
    required this.spentThisCycle,
    required this.sources,
    this.accountLabel,
    required this.onAddRecurringIncome,
    required this.onAddBankCertificate,
    this.onEditSource,
  });

  String _formatAmount(double amount) =>
      '$currency ${MoneyFormatter.format(amount)}';

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isIOS = Platform.isIOS;

    final sheetBg = isDarkMode
        ? const Color(0xFF000000)
        : const Color(0xFFF2F2F7);
    final cardBg = isDarkMode ? const Color(0xFF141418) : Colors.white;
    final textPrimary = isDarkMode ? Colors.white : const Color(0xFF111827);
    final textSecondary = isDarkMode
        ? const Color(0xFF8E8E93)
        : const Color(0xFF6B7280);
    final accentBlue = isDarkMode
        ? const Color(0xFF38BDF8)
        : const Color(0xFF0284C7);
    final redInk = isDarkMode
        ? const Color(0xFFF87171)
        : const Color(0xFFDC2626);
    final greenInk = isDarkMode
        ? const Color(0xFF34D399)
        : const Color(0xFF16A34A);
    final borderColor = isDarkMode
        ? const Color(0xFF27272A)
        : const Color(0xFFE2E8F0);

    final monthStr = DateFormat(
      'MMMM yyyy',
      isAr ? 'ar' : 'en_US',
    ).format(cycleDate);
    final delta = expectedMonthly - spentThisCycle;
    final isOverspent = delta < 0;

    return Container(
      decoration: BoxDecoration(
        color: sheetBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4.5,
                  decoration: BoxDecoration(
                    color: isDarkMode
                        ? const Color(0xFF3F3F46)
                        : const Color(0xFFD1D5DB),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                isAr ? 'الدخل المتكرر' : 'Recurring income',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.6,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(
                    Icons.access_time_rounded,
                    size: 14,
                    color: textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    (accountLabel != null && accountLabel!.isNotEmpty)
                        ? '$monthStr · $accountLabel'
                        : monthStr,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Summary Card
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: borderColor, width: 0.7),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAr ? 'المتوقع كل شهر' : 'Expected each month',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _formatAmount(expectedMonthly),
                      textDirection: ui.TextDirection.ltr,
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.6,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isAr
                          ? 'مجموع مصادرك المتوقعة — وليس ما وصل بالفعل'
                          : 'What your sources add up to — not what has arrived yet',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: textSecondary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(height: 1, color: borderColor),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            isAr ? 'المصروف هذه الدورة' : 'Spent this cycle',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: textSecondary,
                            ),
                          ),
                        ),
                        Text(
                          _formatAmount(spentThisCycle),
                          textDirection: ui.TextDirection.ltr,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: redInk,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            isOverspent
                                ? (isAr ? 'تجاوز الدخل بـ' : 'Overspent by')
                                : (isAr ? 'المتبقي' : 'Left over'),
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: textPrimary,
                            ),
                          ),
                        ),
                        Text(
                          _formatAmount(delta.abs()),
                          textDirection: ui.TextDirection.ltr,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: isOverspent ? redInk : greenInk,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 22),
              Text(
                isAr ? 'المصادر' : 'Sources',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 10),

              if (sources.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 26,
                  ),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: borderColor, width: 0.7),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        isIOS
                            ? CupertinoIcons.graph_circle
                            : Icons.trending_up_rounded,
                        size: 28,
                        color: accentBlue,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        isAr
                            ? 'لم يتم إعداد دخل متكرر بعد'
                            : 'No income set up yet',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        isAr
                            ? 'أضف راتبك وأي دخل آخر يصل بشكل منتظم.'
                            : 'Add your salary and anything else that arrives regularly.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.4,
                          color: textSecondary,
                        ),
                      ),
                    ],
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: borderColor, width: 0.7),
                  ),
                  child: Column(
                    children: [
                      for (int i = 0; i < sources.length; i++) ...[
                        if (i > 0) Container(height: 1, color: borderColor),
                        InkWell(
                          onTap: onEditSource == null
                              ? null
                              : () {
                                  Navigator.pop(context);
                                  onEditSource!(sources[i]);
                                },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.payments_outlined,
                                  size: 18,
                                  color: greenInk,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        sources[i].title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w700,
                                          color: textPrimary,
                                        ),
                                      ),
                                      if (sources[i].recurringInterval != null)
                                        Text(
                                          sources[i].recurringInterval!,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: textSecondary,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                Text(
                                  _formatAmount(sources[i].amount),
                                  textDirection: ui.TextDirection.ltr,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                    color: greenInk,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

              const SizedBox(height: 16),

              // + Add recurring income
              _buildActionButton(
                icon: Icons.add_rounded,
                label: isAr ? 'إضافة دخل متكرر' : 'Add recurring income',
                color: accentBlue,
                cardBg: cardBg,
                borderColor: borderColor,
                onTap: () {
                  HapticFeedback.selectionClick();
                  Navigator.pop(context);
                  onAddRecurringIncome();
                },
              ),
              const SizedBox(height: 10),

              // Add bank certificate
              _buildActionButton(
                icon: Icons.workspace_premium_outlined,
                label: isAr ? 'إضافة شهادة بنكية' : 'Add bank certificate',
                color: accentBlue,
                cardBg: cardBg,
                borderColor: borderColor,
                onTap: () {
                  HapticFeedback.selectionClick();
                  Navigator.pop(context);
                  onAddBankCertificate();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required Color cardBg,
    required Color borderColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color: cardBg,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          height: 52,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor, width: 0.7),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 19, color: color),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
