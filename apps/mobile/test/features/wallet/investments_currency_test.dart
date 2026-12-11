import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';

void main() {
  test('computeInvestmentsSummary separates historical cost rate from live valuation rate', () {
    final egpCar = AccountItem(
      id: '1',
      name: 'Car',
      type: 'investment',
      balance: 450000,
      income: 0,
      expense: 0,
      icon: Icons.directions_car,
      currency: 'EGP',
      purchasePrice: 400000,
    );
    final kwdApartment = AccountItem(
      id: '2',
      name: 'Apartment',
      type: 'investment',
      balance: 9000,
      income: 0,
      expense: 0,
      icon: Icons.apartment,
      currency: 'KWD',
      purchasePrice: 8000,
      initialExchangeRate: 160.0,
    );

    final summary = computeInvestmentsSummary(
      items: [egpCar, kwdApartment],
      baseCurrency: 'EGP',
      exchangeRatesToBase: {'KWD': 162.5},
    );

    // Current valuation uses live rate: 9,000 * 162.5 = 1,462,500 + 450,000 = 1,912,500
    expect(summary.convertedTotal, 1912500.0);
    expect(summary.sortedItems.first.id, '2');
    expect(summary.hasUnconvertedItems, isFalse);
    expect(summary.unconvertedCurrencies, isEmpty);
    // Cost uses historical initialExchangeRate: 400,000 + (8,000 * 160.0 = 1,280,000) = 1,680,000
    // Gain = 1,912,500 - 1,680,000 = 232,500
    expect(summary.totalCostInBase, 1680000.0);
    expect(summary.totalGain, 232500.0);
  });

  test('computeInvestmentsSummary does NOT fall back to initialExchangeRate when live rate is absent', () {
    final egpCar = AccountItem(
      id: '1',
      name: 'Car',
      type: 'investment',
      balance: 450000,
      income: 0,
      expense: 0,
      icon: Icons.directions_car,
      currency: 'EGP',
      purchasePrice: 400000,
    );
    final kwdApartment = AccountItem(
      id: '2',
      name: 'Apartment',
      type: 'investment',
      balance: 9000,
      income: 0,
      expense: 0,
      icon: Icons.apartment,
      currency: 'KWD',
      purchasePrice: 8000,
      initialExchangeRate: 160.0,
    );

    final summary = computeInvestmentsSummary(
      items: [egpCar, kwdApartment],
      baseCurrency: 'EGP',
      exchangeRatesToBase: const {},
    );

    // Must exclude unconverted KWD from EGP total and from gain basis
    expect(summary.convertedTotal, 450000.0);
    expect(summary.hasUnconvertedItems, isTrue);
    expect(summary.unconvertedCurrencies, ['KWD']);
    expect(summary.convertedBalances['2'], isNull);
    expect(summary.totalCostInBase, 400000.0);
    expect(summary.totalGain, 50000.0);
  });
}
