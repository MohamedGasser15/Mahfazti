import 'dart:math' as math;

import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';

/// The daily totals used by both the Home insight and its detail screen.
class DailySpendingMath {
  static const _excludedTags = <String>[
    'asset_purchase',
    'asset_capital',
    'asset_transfer',
    'asset_sale',
    'asset_liquidation',
    'balance_adjustment',
    'opening_balance',
  ];

  static double _round2(double value) => (value * 100).roundToDouble() / 100;

  static List<double> dailyNetTotals(
    List<WalletTransaction> transactions, {
    required DateTime month,
    required int throughDay,
    int? accountId,
  }) {
    final grossByCategory = <int, List<double>>{};
    final refundsByCategory = <int, double>{};

    for (final transaction in transactions) {
      // The transactions endpoint also returns transfers received by this
      // account; their fees belong to the source account only.
      if (accountId != null && transaction.accountId != accountId) continue;
      final tags = (transaction.tags ?? '').toLowerCase();
      if (_excludedTags.any(tags.contains)) continue;

      final date = transaction.transactionDate.toLocal();
      if (date.year != month.year || date.month != month.month) continue;
      final index = date.day - 1;
      if (index < 0 || index >= throughDay) continue;

      final foreign = transaction.currency.toUpperCase() != 'EGP';
      final savedRate = transaction.exchangeRate ?? 0;
      if (foreign && savedRate <= 0) continue;
      final rate = foreign ? savedRate : 1.0;
      final type = transaction.type.toLowerCase();
      final categoryId = transaction.categoryId ?? 0;

      if (type == 'transfer') {
        if (transaction.transferFee > 0) {
          final gross = grossByCategory.putIfAbsent(
            -1,
            () => List<double>.filled(throughDay, 0),
          );
          gross[index] += _round2(transaction.transferFee * rate);
        }
      } else if (type == 'withdrawal' || type == 'expense') {
        final gross = grossByCategory.putIfAbsent(
          categoryId,
          () => List<double>.filled(throughDay, 0),
        );
        gross[index] += _round2(
          (transaction.amount + math.max(0, transaction.transferFee)) * rate,
        );
      } else if ((type == 'deposit' || type == 'income') &&
          (tags.contains('refund') ||
              (transaction.categoryId != null &&
                  transaction.categoryType != null &&
                  transaction.categoryType!.toLowerCase() != 'income'))) {
        refundsByCategory[categoryId] =
            (refundsByCategory[categoryId] ?? 0) +
            _round2(transaction.amount * rate);
      }
    }

    // The server nets refunds against the expense category over the selected
    // period. Allocate refunds to the latest expense days in that category so
    // non-negative chart bars add up to the same category net and headline.
    final totals = List<double>.filled(throughDay, 0);
    for (final entry in grossByCategory.entries) {
      final gross = entry.value;
      var remainingRefund = refundsByCategory[entry.key] ?? 0.0;
      for (var index = throughDay - 1; index >= 0; index--) {
        final appliedRefund = math.min(gross[index], remainingRefund);
        totals[index] += _round2(gross[index] - appliedRefund);
        remainingRefund = _round2(remainingRefund - appliedRefund);
      }
    }
    return totals.map(_round2).toList();
  }

  static double sum(List<double> totals) =>
      _round2(totals.fold(0, (total, value) => total + value));

  /// Keep the Home preview and the detail chart on the same monthly scale.
  static double chartScale(List<double> totals, double usualDaily) {
    final highestDay = totals.isEmpty ? 0.0 : totals.reduce(math.max);
    final scale = math.max(usualDaily * 1.2, highestDay);
    return scale > 0 ? scale : 1.0;
  }

  static double barFraction(double amount, double scale) =>
      amount > 0 ? (amount / scale).clamp(0.04, 1.0) : 0.0;
}
