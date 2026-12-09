import 'dart:math' as math;

import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';

/// The daily totals used by both the Home insight and its detail screen.
class DailySpendingMath {
  static const _excludedTags = <String>[
    'asset_purchase',
    'asset_capital',
    'asset_transfer',
    'balance_adjustment',
  ];

  static double _round2(double value) => (value * 100).roundToDouble() / 100;

  static List<double> dailyNetTotals(
    List<WalletTransaction> transactions, {
    required DateTime month,
    required int throughDay,
    int? accountId,
  }) {
    final gross = List<double>.filled(throughDay, 0);
    final refunds = List<double>.filled(throughDay, 0);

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

      if (type == 'transfer') {
        if (transaction.transferFee > 0) {
          gross[index] += _round2(transaction.transferFee * rate);
        }
      } else if (type == 'withdrawal' || type == 'expense') {
        gross[index] += _round2(
          (transaction.amount + math.max(0, transaction.transferFee)) * rate,
        );
      } else if ((type == 'deposit' || type == 'income') &&
          (tags.contains('refund') ||
              (transaction.categoryId != null &&
                  transaction.categoryType != null &&
                  transaction.categoryType!.toLowerCase() != 'income'))) {
        refunds[index] += _round2(transaction.amount * rate);
      }
    }

    return List<double>.generate(
      throughDay,
      (index) => math.max(0, _round2(gross[index] - refunds[index])),
    );
  }

  static double sum(List<double> totals) =>
      _round2(totals.fold(0, (total, value) => total + value));
}
