class MarketAssetSearchItem {
  final String symbol;
  final String name;
  final String? externalId;
  final String assetClass; // stock, etf, crypto
  final String market; // EGX, US, CRYPTO, OTHER
  final String currency;
  final double? price;
  final double? displayPrice;
  final String? displayCurrency;
  final String priceStatus; // live, last_close, cached, manual, unavailable
  final String? priceSource;
  final DateTime? priceUpdatedAt;
  final String? note;
  final String? logoUrl;

  MarketAssetSearchItem({
    required this.symbol,
    required this.name,
    this.externalId,
    required this.assetClass,
    required this.market,
    required this.currency,
    this.price,
    this.displayPrice,
    this.displayCurrency,
    required this.priceStatus,
    this.priceSource,
    this.priceUpdatedAt,
    this.note,
    this.logoUrl,
  });

  factory MarketAssetSearchItem.fromJson(Map<String, dynamic> json) {
    return MarketAssetSearchItem(
      symbol: (json['symbol'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      externalId: json['externalId']?.toString(),
      assetClass: (json['assetClass'] ?? 'stock').toString(),
      market: (json['market'] ?? 'EGX').toString(),
      currency: (json['currency'] ?? 'EGP').toString(),
      price: (json['price'] as num?)?.toDouble(),
      displayPrice: (json['displayPrice'] as num?)?.toDouble(),
      displayCurrency: json['displayCurrency']?.toString(),
      priceStatus: (json['priceStatus'] ?? 'unavailable').toString(),
      priceSource: json['priceSource']?.toString(),
      priceUpdatedAt: json['priceUpdatedAt'] != null
          ? DateTime.tryParse(json['priceUpdatedAt'].toString())
          : null,
      note: json['note']?.toString(),
      logoUrl: json['logoUrl']?.toString(),
    );
  }
}

class MarketPricePoint {
  final DateTime timestamp;
  final double price;
  final String source;

  MarketPricePoint({
    required this.timestamp,
    required this.price,
    required this.source,
  });

  factory MarketPricePoint.fromJson(Map<String, dynamic> json) {
    return MarketPricePoint(
      timestamp: DateTime.parse(json['timestamp'].toString()),
      price: (json['price'] as num).toDouble(),
      source: (json['source'] ?? 'manual_valuation').toString(),
    );
  }
}

class PortfolioPositionModel {
  final int id;
  final int portfolioAccountId;
  final String symbol;
  final String name;
  final String? externalId;
  final String assetClass;
  final String market;
  final String currency;
  final double quantity;
  final bool isQuantityEstimated;
  final bool isQuantityUnknown;
  final bool isQuantityConfirmed;
  final double? averageCostPerUnit;
  final bool hasKnownCostBasis;
  final double? currentPrice;
  final DateTime? marketPriceUpdatedAt;
  final double? manualMarketValue;
  final double? manualUnitPrice;
  final DateTime? manualValuationUpdatedAt;
  final double? userReportedChange;
  final String activePriceSourceType;
  final double marketValue;
  final double? convertedMarketValue;
  final double? totalCostBasis;
  final double? convertedCostBasis;
  final double? fxRateToPortfolio;
  final String? fxSource;
  final DateTime? fxUpdatedAt;
  final bool isConvertedToPortfolioCurrency;
  final double? unrealizedPnL;
  final double? unrealizedPnLPercent;
  final double realizedPnL;
  final double? realizedPnLInPortfolioCurrency;
  final bool hasCompleteRealizedPnLConversion;
  final bool hasUnknownCostRealizedPnL;
  final String priceStatus;
  final String? priceSource;
  final DateTime? priceUpdatedAt;

  PortfolioPositionModel({
    required this.id,
    required this.portfolioAccountId,
    required this.symbol,
    required this.name,
    this.externalId,
    required this.assetClass,
    required this.market,
    required this.currency,
    required this.quantity,
    required this.isQuantityEstimated,
    this.isQuantityUnknown = false,
    this.isQuantityConfirmed = true,
    this.averageCostPerUnit,
    required this.hasKnownCostBasis,
    this.currentPrice,
    this.marketPriceUpdatedAt,
    this.manualMarketValue,
    this.manualUnitPrice,
    this.manualValuationUpdatedAt,
    this.userReportedChange,
    this.activePriceSourceType = 'unavailable',
    required this.marketValue,
    this.convertedMarketValue,
    this.totalCostBasis,
    this.convertedCostBasis,
    this.fxRateToPortfolio,
    this.fxSource,
    this.fxUpdatedAt,
    this.isConvertedToPortfolioCurrency = true,
    this.unrealizedPnL,
    this.unrealizedPnLPercent,
    required this.realizedPnL,
    this.realizedPnLInPortfolioCurrency,
    this.hasCompleteRealizedPnLConversion = true,
    this.hasUnknownCostRealizedPnL = false,
    required this.priceStatus,
    this.priceSource,
    this.priceUpdatedAt,
  });

  factory PortfolioPositionModel.fromJson(Map<String, dynamic> json) {
    return PortfolioPositionModel(
      id: (json['id'] as num).toInt(),
      portfolioAccountId: (json['portfolioAccountId'] as num).toInt(),
      symbol: (json['symbol'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      externalId: json['externalId']?.toString(),
      assetClass: (json['assetClass'] ?? 'stock').toString(),
      market: (json['market'] ?? 'EGX').toString(),
      currency: (json['currency'] ?? 'EGP').toString(),
      quantity: (json['quantity'] as num?)?.toDouble() ?? 0.0,
      isQuantityEstimated: json['isQuantityEstimated'] == true,
      isQuantityUnknown: json['isQuantityUnknown'] == true,
      isQuantityConfirmed: json['isQuantityConfirmed'] != false,
      averageCostPerUnit: (json['averageCostPerUnit'] as num?)?.toDouble(),
      hasKnownCostBasis: json['hasKnownCostBasis'] == true,
      currentPrice: (json['currentPrice'] as num?)?.toDouble(),
      marketPriceUpdatedAt: json['marketPriceUpdatedAt'] != null
          ? DateTime.tryParse(json['marketPriceUpdatedAt'].toString())
          : null,
      manualMarketValue: (json['manualMarketValue'] as num?)?.toDouble(),
      manualUnitPrice: (json['manualUnitPrice'] as num?)?.toDouble(),
      manualValuationUpdatedAt: json['manualValuationUpdatedAt'] != null
          ? DateTime.tryParse(json['manualValuationUpdatedAt'].toString())
          : null,
      userReportedChange: (json['userReportedChange'] as num?)?.toDouble(),
      activePriceSourceType:
          (json['activePriceSourceType'] ?? 'unavailable').toString(),
      marketValue: (json['marketValue'] as num?)?.toDouble() ?? 0.0,
      convertedMarketValue: (json['convertedMarketValue'] as num?)?.toDouble(),
      totalCostBasis: (json['totalCostBasis'] as num?)?.toDouble(),
      convertedCostBasis: (json['convertedCostBasis'] as num?)?.toDouble(),
      fxRateToPortfolio: (json['fxRateToPortfolio'] as num?)?.toDouble(),
      fxSource: json['fxSource']?.toString(),
      fxUpdatedAt: json['fxUpdatedAt'] != null
          ? DateTime.tryParse(json['fxUpdatedAt'].toString())
          : null,
      isConvertedToPortfolioCurrency:
          json['isConvertedToPortfolioCurrency'] != false,
      unrealizedPnL: (json['unrealizedPnL'] as num?)?.toDouble(),
      unrealizedPnLPercent: (json['unrealizedPnLPercent'] as num?)?.toDouble(),
      realizedPnL: (json['realizedPnL'] as num?)?.toDouble() ?? 0.0,
      realizedPnLInPortfolioCurrency:
          (json['realizedPnLInPortfolioCurrency'] as num?)?.toDouble(),
      hasCompleteRealizedPnLConversion:
          json['hasCompleteRealizedPnLConversion'] != false,
      hasUnknownCostRealizedPnL: json['hasUnknownCostRealizedPnL'] == true,
      priceStatus: (json['priceStatus'] ?? 'unavailable').toString(),
      priceSource: json['priceSource']?.toString(),
      priceUpdatedAt: json['priceUpdatedAt'] != null
          ? DateTime.tryParse(json['priceUpdatedAt'].toString())
          : null,
    );
  }
}

class PortfolioTransactionModel {
  final int id;
  final int portfolioAccountId;
  final int? positionId;
  final String? symbol;
  final String? positionName;
  final String type; // TopUp, Withdraw, Buy, Sell, OpeningHolding, Valuation
  final String settlementMode;
  final bool hasHistoricalFxRate;
  final bool isLocked;
  final double? quantity;
  final double? unitPrice;
  final double grossAmount;
  final double feeAmount;
  final String currency;
  final int? fundingAccountId;
  final String? fundingAccountName;
  final bool usesPortfolioCash;
  final double? fundingAccountAmount;
  final String? fundingAccountCurrency;
  final double executionExchangeRate;
  final double? realizedPnL;
  final DateTime transactionDate;
  final String? note;

  PortfolioTransactionModel({
    required this.id,
    required this.portfolioAccountId,
    this.positionId,
    this.symbol,
    this.positionName,
    required this.type,
    this.settlementMode = 'portfolio_cash',
    this.hasHistoricalFxRate = true,
    this.isLocked = false,
    this.quantity,
    this.unitPrice,
    required this.grossAmount,
    required this.feeAmount,
    required this.currency,
    this.fundingAccountId,
    this.fundingAccountName,
    required this.usesPortfolioCash,
    this.fundingAccountAmount,
    this.fundingAccountCurrency,
    required this.executionExchangeRate,
    this.realizedPnL,
    required this.transactionDate,
    this.note,
  });

  factory PortfolioTransactionModel.fromJson(Map<String, dynamic> json) {
    return PortfolioTransactionModel(
      id: (json['id'] as num).toInt(),
      portfolioAccountId: (json['portfolioAccountId'] as num).toInt(),
      positionId: (json['positionId'] as num?)?.toInt(),
      symbol: json['symbol']?.toString(),
      positionName: json['positionName']?.toString(),
      type: (json['type'] ?? '').toString(),
      settlementMode: (json['settlementMode'] ?? 'portfolio_cash').toString(),
      hasHistoricalFxRate: json['hasHistoricalFxRate'] != false,
      isLocked: json['isLocked'] == true,
      quantity: (json['quantity'] as num?)?.toDouble(),
      unitPrice: (json['unitPrice'] as num?)?.toDouble(),
      grossAmount: (json['grossAmount'] as num?)?.toDouble() ?? 0.0,
      feeAmount: (json['feeAmount'] as num?)?.toDouble() ?? 0.0,
      currency: (json['currency'] ?? 'EGP').toString(),
      fundingAccountId: (json['fundingAccountId'] as num?)?.toInt(),
      fundingAccountName: json['fundingAccountName']?.toString(),
      usesPortfolioCash: json['usesPortfolioCash'] == true,
      fundingAccountAmount: (json['fundingAccountAmount'] as num?)?.toDouble(),
      fundingAccountCurrency: json['fundingAccountCurrency']?.toString(),
      executionExchangeRate:
          (json['executionExchangeRate'] as num?)?.toDouble() ?? 1.0,
      realizedPnL: (json['realizedPnL'] as num?)?.toDouble(),
      transactionDate: DateTime.parse(json['transactionDate'].toString()),
      note: json['note']?.toString(),
    );
  }
}

class PortfolioChartPoint {
  final DateTime date;
  final double? value;
  final String pointType; // market, user_valuation, carried, gap
  final int? carriedDays;
  final String? note;

  PortfolioChartPoint({
    required this.date,
    this.value,
    required this.pointType,
    this.carriedDays,
    this.note,
  });

  factory PortfolioChartPoint.fromJson(Map<String, dynamic> json) {
    return PortfolioChartPoint(
      date: DateTime.parse(json['date'].toString()),
      value: (json['value'] as num?)?.toDouble(),
      pointType: (json['pointType'] ?? 'gap').toString(),
      carriedDays: (json['carriedDays'] as num?)?.toInt(),
      note: json['note']?.toString(),
    );
  }
}

class PortfolioChartTradeMarker {
  final DateTime date;
  final String type;
  final String? symbol;
  final double amountInPortfolioCurrency;

  PortfolioChartTradeMarker({
    required this.date,
    required this.type,
    this.symbol,
    required this.amountInPortfolioCurrency,
  });

  factory PortfolioChartTradeMarker.fromJson(Map<String, dynamic> json) {
    return PortfolioChartTradeMarker(
      date: DateTime.parse(json['date'].toString()),
      type: (json['type'] ?? '').toString(),
      symbol: json['symbol']?.toString(),
      amountInPortfolioCurrency:
          (json['amountInPortfolioCurrency'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class PortfolioSummaryModel {
  final int accountId;
  final String name;
  final String brokerPlatform;
  final String currency;
  final double cashBalance;
  final double positionsMarketValue;
  final double totalValue;
  final double knownTotalValue;
  final double? worthNow;
  final double putIn;
  final double tookOut;
  final double openingValue;
  final double? simpleReturn;
  final double? simpleReturnPercent;
  final String? returnIncompleteReason;
  final String status;
  final bool isReadOnly;
  final double? totalCostBasis;
  final bool hasFullCostBasis;
  final double? unrealizedPnL;
  final double? unrealizedPnLPercent;
  final double? realizedPnL;
  final double? knownRealizedPnL;
  final String realizedPnLStatus;
  final String? realizedPnLIncompleteReason;
  final List<String> unconvertedRealizedCurrencies;
  final List<String> unknownCostRealizedSymbols;
  final int positionCount;
  final bool excludeFromTotal;
  final String valuationStatus;
  final List<String> unconvertedCurrencies;
  final List<String> unpricedSymbols;
  final List<PortfolioPositionModel> positions;
  final List<PortfolioChartPoint> chartSeries;
  final List<PortfolioChartTradeMarker> tradeMarkers;

  PortfolioSummaryModel({
    required this.accountId,
    required this.name,
    required this.brokerPlatform,
    required this.currency,
    required this.cashBalance,
    required this.positionsMarketValue,
    required this.totalValue,
    this.knownTotalValue = 0.0,
    this.worthNow,
    this.putIn = 0.0,
    this.tookOut = 0.0,
    this.openingValue = 0.0,
    this.simpleReturn,
    this.simpleReturnPercent,
    this.returnIncompleteReason,
    this.status = 'active',
    this.isReadOnly = false,
    this.totalCostBasis,
    required this.hasFullCostBasis,
    this.unrealizedPnL,
    this.unrealizedPnLPercent,
    required this.realizedPnL,
    this.knownRealizedPnL,
    this.realizedPnLStatus = 'complete',
    this.realizedPnLIncompleteReason,
    this.unconvertedRealizedCurrencies = const [],
    this.unknownCostRealizedSymbols = const [],
    required this.positionCount,
    required this.excludeFromTotal,
    this.valuationStatus = 'complete',
    this.unconvertedCurrencies = const [],
    this.unpricedSymbols = const [],
    required this.positions,
    this.chartSeries = const [],
    this.tradeMarkers = const [],
  });

  factory PortfolioSummaryModel.fromJson(Map<String, dynamic> json) {
    final posRaw = (json['positions'] as List<dynamic>?) ?? const [];
    final unconvRaw =
        (json['unconvertedCurrencies'] as List<dynamic>?) ?? const [];
    final unpricedRaw = (json['unpricedSymbols'] as List<dynamic>?) ?? const [];
    final unconvRealizedRaw =
        (json['unconvertedRealizedCurrencies'] as List<dynamic>?) ?? const [];
    final unknownCostRaw =
        (json['unknownCostRealizedSymbols'] as List<dynamic>?) ?? const [];
    final chartRaw = (json['chartSeries'] as List<dynamic>?) ?? const [];
    final markersRaw = (json['tradeMarkers'] as List<dynamic>?) ?? const [];
    return PortfolioSummaryModel(
      accountId: (json['accountId'] as num).toInt(),
      name: (json['name'] ?? '').toString(),
      brokerPlatform: (json['brokerPlatform'] ?? 'Other').toString(),
      currency: (json['currency'] ?? 'EGP').toString(),
      cashBalance: (json['cashBalance'] as num?)?.toDouble() ?? 0.0,
      positionsMarketValue:
          (json['positionsMarketValue'] as num?)?.toDouble() ?? 0.0,
      totalValue: (json['totalValue'] as num?)?.toDouble() ?? 0.0,
      knownTotalValue: (json['knownTotalValue'] as num?)?.toDouble() ??
          (json['totalValue'] as num?)?.toDouble() ??
          0.0,
      worthNow: (json['worthNow'] as num?)?.toDouble(),
      putIn: (json['putIn'] as num?)?.toDouble() ?? 0.0,
      tookOut: (json['tookOut'] as num?)?.toDouble() ?? 0.0,
      openingValue: (json['openingValue'] as num?)?.toDouble() ?? 0.0,
      simpleReturn: (json['simpleReturn'] as num?)?.toDouble(),
      simpleReturnPercent: (json['simpleReturnPercent'] as num?)?.toDouble(),
      returnIncompleteReason: json['returnIncompleteReason']?.toString(),
      status: (json['status'] ?? 'active').toString(),
      isReadOnly: json['isReadOnly'] == true,
      totalCostBasis: (json['totalCostBasis'] as num?)?.toDouble(),
      hasFullCostBasis: json['hasFullCostBasis'] == true,
      unrealizedPnL: (json['unrealizedPnL'] as num?)?.toDouble(),
      unrealizedPnLPercent: (json['unrealizedPnLPercent'] as num?)?.toDouble(),
      realizedPnL: (json['realizedPnL'] as num?)?.toDouble(),
      knownRealizedPnL: (json['knownRealizedPnL'] as num?)?.toDouble(),
      realizedPnLStatus: (json['realizedPnLStatus'] ?? 'complete').toString(),
      realizedPnLIncompleteReason:
          json['realizedPnLIncompleteReason']?.toString(),
      unconvertedRealizedCurrencies:
          unconvRealizedRaw.map((e) => e.toString()).toList(),
      unknownCostRealizedSymbols:
          unknownCostRaw.map((e) => e.toString()).toList(),
      positionCount: (json['positionCount'] as num?)?.toInt() ?? 0,
      excludeFromTotal: json['excludeFromTotal'] == true,
      valuationStatus: (json['valuationStatus'] ?? 'complete').toString(),
      unconvertedCurrencies: unconvRaw.map((e) => e.toString()).toList(),
      unpricedSymbols: unpricedRaw.map((e) => e.toString()).toList(),
      positions: posRaw
          .map((e) => PortfolioPositionModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      chartSeries: chartRaw
          .map((e) => PortfolioChartPoint.fromJson(e as Map<String, dynamic>))
          .toList(),
      tradeMarkers: markersRaw
          .map((e) =>
              PortfolioChartTradeMarker.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class PortfolioDetailsModel {
  final PortfolioSummaryModel summary;
  final List<PortfolioTransactionModel> transactions;

  PortfolioDetailsModel({
    required this.summary,
    required this.transactions,
  });

  factory PortfolioDetailsModel.fromJson(Map<String, dynamic> json) {
    final txRaw = (json['transactions'] as List<dynamic>?) ?? const [];
    return PortfolioDetailsModel(
      summary: PortfolioSummaryModel.fromJson(
        (json['summary'] as Map<String, dynamic>?) ?? {},
      ),
      transactions: txRaw
          .map((e) =>
              PortfolioTransactionModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
