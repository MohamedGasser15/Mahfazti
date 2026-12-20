import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:my_wallet/features/wallet/data/models/portfolio_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/portfolio_repository.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/add_stocks_crypto_flow_sheet.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:my_wallet/l10n/app_localizations.dart';

void main() {
  test('most used writable portfolio ranks first, with holdings as fallback',
      () async {
    SharedPreferences.setMockInitialValues({});
    await PortfolioRepository.recordPortfolioUsage(2);
    await PortfolioRepository.recordPortfolioUsage(2);
    final usage = await PortfolioRepository.loadPortfolioUsageCounts();
    expect(usage[2], 2);

    PortfolioSummaryModel portfolio(int id, int holdings, {bool readOnly = false}) =>
        PortfolioSummaryModel(
          accountId: id,
          name: 'Portfolio $id',
          brokerPlatform: 'Other',
          currency: 'EGP',
          cashBalance: 0,
          positionsMarketValue: 0,
          totalValue: 0,
          hasFullCostBasis: false,
          realizedPnL: null,
          positionCount: holdings,
          excludeFromTotal: false,
          isReadOnly: readOnly,
          positions: const [],
        );

    final portfolios = [
      portfolio(1, 8),
      portfolio(3, 20, readOnly: true),
      portfolio(2, 1),
    ];
    expect(
      PortfolioRepository.rankPortfoliosByUsage(portfolios, usage)
          .map((p) => p.accountId),
      [2, 1, 3],
    );
    expect(
      PortfolioRepository.rankPortfoliosByUsage(portfolios, {})
          .map((p) => p.accountId),
      [1, 2, 3],
    );
  });

  group('AccountItem portfolio & spendable classification', () {
    test('portfolio is not isAsset, not spendable, not liquid; savings is goal-only', () {
      final cash = AccountItem(
        id: '1',
        name: 'Cash',
        type: 'cash',
        balance: 1000,
        income: 0,
        expense: 0,
        icon: Icons.wallet,
      );
      final savings = AccountItem(
        id: '2',
        name: 'Emergency Fund',
        type: 'savings',
        balance: 5000,
        income: 0,
        expense: 0,
        icon: Icons.savings,
      );
      final cert = AccountItem(
        id: '3',
        name: 'Bank Cert',
        type: 'certificate',
        balance: 50000,
        income: 0,
        expense: 0,
        icon: Icons.verified,
      );
      final portfolio = AccountItem(
        id: '4',
        name: 'Thndr',
        type: 'portfolio',
        balance: 15000,
        income: 0,
        expense: 0,
        icon: Icons.candlestick_chart,
        portfolioValuationStatus: 'complete',
      );

      expect(portfolio.isPortfolio, isTrue);
      expect(portfolio.isAsset, isFalse);
      expect(portfolio.isLiquidPaymentAccount, isFalse);
      expect(portfolio.isSpendableAccount, isFalse);

      expect(cert.isCertificate, isTrue);
      expect(cert.isLiquidPaymentAccount, isFalse);
      expect(cert.isSpendableAccount, isFalse);

      expect(savings.isLiquidPaymentAccount, isFalse);
      expect(savings.isSpendableAccount, isFalse);

      expect(cash.isLiquidPaymentAccount, isTrue);
      expect(cash.isSpendableAccount, isTrue);

      final summary = computeSpendableBalanceSummary(
        accounts: [cash, savings, cert, portfolio],
        baseCurrency: 'EGP',
        exchangeRatesToBase: const {},
      );
      expect(summary.convertedTotal, 1000.0); // 1000 cash only (savings goal excluded)
    });
  });

  group('PortfolioSummaryModel & PortfolioPositionModel parsing', () {
    test('parses partial valuation, unknown qty, userReportedChange, and chart gaps', () {
      final summary = PortfolioSummaryModel.fromJson({
        'accountId': 10,
        'name': 'Thndr',
        'brokerPlatform': 'Thndr',
        'currency': 'EGP',
        'cashBalance': 2000,
        'positionsMarketValue': 15000,
        'totalValue': 17000,
        'knownTotalValue': 17000,
        'worthNow': null,
        'putIn': 2000,
        'tookOut': 0,
        'openingValue': 15000,
        'simpleReturn': null,
        'simpleReturnPercent': null,
        'returnIncompleteReason': 'unknown_cost',
        'status': 'active',
        'isReadOnly': false,
        'hasFullCostBasis': false,
        'realizedPnL': null,
        'realizedPnLStatus': 'complete',
        'positionCount': 1,
        'excludeFromTotal': false,
        'valuationStatus': 'partial',
        'unconvertedCurrencies': ['USD'],
        'unpricedSymbols': ['AAPL'],
        'positions': [
          {
            'id': 1,
            'portfolioAccountId': 10,
            'symbol': 'FWRY',
            'name': 'Fawry',
            'assetClass': 'stock',
            'market': 'EGX',
            'currency': 'EGP',
            'quantity': 0,
            'isQuantityEstimated': false,
            'isQuantityUnknown': true,
            'isQuantityConfirmed': true,
            'hasKnownCostBasis': false,
            'manualMarketValue': 15000,
            'userReportedChange': 1200,
            'activePriceSourceType': 'manual',
            'marketValue': 15000,
            'realizedPnL': 0,
            'priceStatus': 'manual',
          }
        ],
        'chartSeries': [
          {
            'date': '2026-11-28T00:00:00Z',
            'value': 15000,
            'pointType': 'user_valuation',
          },
          {
            'date': '2026-11-29T00:00:00Z',
            'value': null,
            'pointType': 'gap',
          },
          {
            'date': '2026-11-30T00:00:00Z',
            'value': 17000,
            'pointType': 'carried',
            'carriedDays': 2,
          },
        ],
      });

      expect(summary.valuationStatus, 'partial');
      expect(summary.worthNow, isNull);
      expect(summary.knownTotalValue, 17000);
      expect(summary.putIn, 2000);
      expect(summary.openingValue, 15000);
      expect(summary.simpleReturn, isNull);
      expect(summary.unpricedSymbols, ['AAPL']);
      expect(summary.positions.single.isQuantityUnknown, isTrue);
      expect(summary.positions.single.userReportedChange, 1200);
      expect(summary.chartSeries.length, 3);
      expect(summary.chartSeries[1].pointType, 'gap');
      expect(summary.chartSeries[1].value, isNull);
      expect(summary.chartSeries[2].carriedDays, 2);
    });
  });

  group('iOS Light & Dark Widget Rendering', () {
    testWidgets('AddStocksCryptoFlowSheet renders cleanly in light and dark iOS themes without overflow', (tester) async {
      for (final brightness in [Brightness.light, Brightness.dark]) {
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: ThemeData(
              brightness: brightness,
              platform: TargetPlatform.iOS,
            ),
            home: const Scaffold(
              body: AddStocksCryptoFlowSheet(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(find.byType(AddStocksCryptoFlowSheet), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      }
    });
  });

  testWidgets('saved popular assets open a current-value form without a quantity checkbox',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'portfolio_popular_v1_EGP': jsonEncode({
        'fetchedAt': DateTime.now().toIso8601String(),
        'items': [
          {
            'symbol': 'AAPL',
            'name': 'Apple cached',
            'assetClass': 'stock',
            'market': 'US',
            'currency': 'USD',
            'price': 200,
            'priceStatus': 'live',
          },
        ],
      }),
    });

    final saved = await PortfolioRepository.loadSavedPopularAssets('EGP');
    expect(saved?.isFresh, isTrue);
    expect(saved?.items.single.symbol, 'AAPL');

    await tester.pumpWidget(const MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: AddStocksCryptoFlowSheet()),
    ));
    await tester.pump();
    expect(find.text('Apple cached'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.tap(find.text('Apple cached'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('What is it worth now?'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '1000');
    await tester.pump();
    expect(find.byType(Checkbox), findsNothing);
    expect(find.textContaining('Estimated quantity'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
