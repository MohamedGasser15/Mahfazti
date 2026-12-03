import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/features/wallet/data/models/portfolio_models.dart';

void main() {
  group('Portfolio models & status guarantees', () {
    test('parses portfolio summary with unknown cost basis safely', () {
      final summary = PortfolioSummaryModel.fromJson({
        'accountId': 12,
        'name': 'Thndr EGX',
        'brokerPlatform': 'Thndr',
        'currency': 'EGP',
        'cashBalance': 2500.0,
        'positionsMarketValue': 10000.0,
        'totalValue': 12500.0,
        'totalCostBasis': null,
        'hasFullCostBasis': false,
        'unrealizedPnL': null,
        'unrealizedPnLPercent': null,
        'realizedPnL': 0.0,
        'positionCount': 1,
        'excludeFromTotal': false,
        'positions': [
          {
            'id': 1,
            'portfolioAccountId': 12,
            'symbol': 'HRHO',
            'name': 'EFG Holding',
            'assetClass': 'stock',
            'market': 'EGX',
            'currency': 'EGP',
            'quantity': 500.0,
            'isQuantityEstimated': true,
            'averageCostPerUnit': null,
            'hasKnownCostBasis': false,
            'currentPrice': 20.0,
            'marketValue': 10000.0,
            'totalCostBasis': null,
            'unrealizedPnL': null,
            'realizedPnL': 0.0,
            'priceStatus': 'manual',
            'priceSource': 'manual',
          }
        ],
      });

      expect(summary.brokerPlatform, 'Thndr');
      expect(summary.totalValue, 12500.0);
      expect(summary.hasFullCostBasis, isFalse);
      expect(summary.unrealizedPnL, isNull);
      expect(summary.positions.first.isQuantityEstimated, isTrue);
      expect(summary.positions.first.priceStatus, 'manual');
    });

    test('parses market asset search item with explicit price status', () {
      final item = MarketAssetSearchItem.fromJson({
        'symbol': 'BTC',
        'name': 'Bitcoin',
        'externalId': 'bitcoin',
        'assetClass': 'crypto',
        'market': 'CRYPTO',
        'currency': 'USD',
        'price': 60000.0,
        'priceStatus': 'cached',
        'priceSource': 'coingecko',
        'priceUpdatedAt': '2026-11-30T10:00:00Z',
      });

      expect(item.symbol, 'BTC');
      expect(item.priceStatus, 'cached');
      expect(item.priceUpdatedAt, isNotNull);
    });

    test('parses partial FX valuation and foreign-currency position metadata',
        () {
      final summary = PortfolioSummaryModel.fromJson({
        'accountId': 20,
        'name': 'Mixed EGP Portfolio',
        'brokerPlatform': 'Other',
        'currency': 'EGP',
        'cashBalance': 10000.0,
        'positionsMarketValue': 0.0,
        'totalValue': 10000.0,
        'hasFullCostBasis': false,
        'realizedPnL': 0.0,
        'positionCount': 1,
        'excludeFromTotal': false,
        'valuationStatus': 'partial',
        'unconvertedCurrencies': ['USD'],
        'positions': [
          {
            'id': 5,
            'portfolioAccountId': 20,
            'symbol': 'AAPL',
            'name': 'Apple Inc.',
            'assetClass': 'stock',
            'market': 'US',
            'currency': 'USD',
            'quantity': 2.0,
            'isQuantityEstimated': false,
            'hasKnownCostBasis': true,
            'currentPrice': 250.0,
            'marketValue': 500.0,
            'convertedMarketValue': null,
            'isConvertedToPortfolioCurrency': false,
            'realizedPnL': 0.0,
            'priceStatus': 'manual',
          }
        ],
      });

      expect(summary.valuationStatus, 'partial');
      expect(summary.unconvertedCurrencies, ['USD']);
      expect(summary.positions.first.currency, 'USD');
      expect(summary.positions.first.isConvertedToPortfolioCurrency, isFalse);
      expect(summary.positions.first.convertedMarketValue, isNull);
    });

    test('parses partial realized PnL status when execution FX is missing', () {
      final summary = PortfolioSummaryModel.fromJson({
        'accountId': 21,
        'name': 'EGP Portfolio',
        'brokerPlatform': 'Other',
        'currency': 'EGP',
        'cashBalance': 0.0,
        'positionsMarketValue': 0.0,
        'totalValue': 0.0,
        'hasFullCostBasis': true,
        'realizedPnL': null,
        'knownRealizedPnL': 200.0,
        'realizedPnLStatus': 'partial',
        'realizedPnLIncompleteReason': 'unknown_cost',
        'unconvertedRealizedCurrencies': [],
        'unknownCostRealizedSymbols': ['HRHO'],
        'positionCount': 1,
        'excludeFromTotal': false,
        'positions': [],
      });

      expect(summary.realizedPnL, isNull);
      expect(summary.knownRealizedPnL, 200.0);
      expect(summary.realizedPnLStatus, 'partial');
      expect(summary.realizedPnLIncompleteReason, 'unknown_cost');
      expect(summary.unknownCostRealizedSymbols, ['HRHO']);
      expect(summary.unconvertedRealizedCurrencies, isEmpty);
    });
  });
}
