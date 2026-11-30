class MetalValuationPoint {
  final DateTime recordedAt;
  final double value;
  final double weightGrams;
  final String currency;
  final String valuationMethod;

  const MetalValuationPoint({
    required this.recordedAt,
    required this.value,
    required this.weightGrams,
    required this.currency,
    required this.valuationMethod,
  });

  factory MetalValuationPoint.fromJson(Map<String, dynamic> json) =>
      MetalValuationPoint(
        recordedAt: DateTime.parse(json['recordedAt'].toString()).toLocal(),
        value: (json['value'] as num).toDouble(),
        weightGrams: (json['weightGrams'] as num).toDouble(),
        currency: json['currency'] as String? ?? 'EGP',
        valuationMethod: json['valuationMethod'] as String? ?? 'unavailable',
      );
}

class MetalTransactionItem {
  final int id;
  final int accountId;
  final String type; // 'Buy', 'Sell', 'Disposal'
  final String karat;
  final double weightGrams;
  final double pricePerGram;
  final double totalAmount;
  final String currency;
  final double exchangeRateToAccountCurrency;
  final int? financialAccountId;
  final String? financialAccountName;
  final int? linkedWalletTransactionId;
  final DateTime transactionDate;
  final String? notes;
  final DateTime? createdAt;
  final double? costBasisForSoldPortion;
  final double? realizedGainLoss;

  const MetalTransactionItem({
    required this.id,
    required this.accountId,
    required this.type,
    required this.karat,
    required this.weightGrams,
    required this.pricePerGram,
    required this.totalAmount,
    required this.currency,
    this.exchangeRateToAccountCurrency = 1.0,
    this.financialAccountId,
    this.financialAccountName,
    this.linkedWalletTransactionId,
    required this.transactionDate,
    this.notes,
    this.createdAt,
    this.costBasisForSoldPortion,
    this.realizedGainLoss,
  });

  factory MetalTransactionItem.fromJson(Map<String, dynamic> json) {
    return MetalTransactionItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      accountId: (json['accountId'] as num?)?.toInt() ?? 0,
      type: json['type'] as String? ?? 'Buy',
      karat: json['karat']?.toString() ?? '21',
      weightGrams: (json['weightGrams'] as num?)?.toDouble() ?? 0.0,
      pricePerGram: (json['pricePerGram'] as num?)?.toDouble() ?? 0.0,
      totalAmount: (json['totalAmount'] as num?)?.toDouble() ?? 0.0,
      currency: json['currency'] as String? ?? 'EGP',
      exchangeRateToAccountCurrency:
          (json['exchangeRateToAccountCurrency'] as num?)?.toDouble() ?? 1.0,
      financialAccountId: (json['financialAccountId'] as num?)?.toInt(),
      financialAccountName: json['financialAccountName'] as String?,
      linkedWalletTransactionId:
          (json['linkedWalletTransactionId'] as num?)?.toInt(),
      transactionDate: json['transactionDate'] != null
          ? DateTime.tryParse(json['transactionDate'].toString())?.toLocal() ??
              DateTime.now()
          : DateTime.now(),
      notes: json['notes'] as String?,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())?.toLocal()
          : null,
      costBasisForSoldPortion:
          (json['costBasisForSoldPortion'] as num?)?.toDouble(),
      realizedGainLoss: (json['realizedGainLoss'] as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'accountId': accountId,
    'type': type,
    'karat': karat,
    'weightGrams': weightGrams,
    'pricePerGram': pricePerGram,
    'totalAmount': totalAmount,
    'currency': currency,
    'exchangeRateToAccountCurrency': exchangeRateToAccountCurrency,
    'financialAccountId': financialAccountId,
    'financialAccountName': financialAccountName,
    'linkedWalletTransactionId': linkedWalletTransactionId,
    'transactionDate': transactionDate.toIso8601String(),
    'notes': notes,
  };
}

class KaratBreakdownItem {
  final String karat;
  final double weightGrams;
  final double? currentPricePerGram;
  final double? currentValue;
  final double totalCostBasis;
  final double avgCostPerGram;
  final double? unrealizedGainLoss;
  final double? unrealizedGainLossPercentage;
  final String valuationMethod; // 'live', 'cached', 'cost_basis', 'unavailable'

  const KaratBreakdownItem({
    required this.karat,
    required this.weightGrams,
    this.currentPricePerGram,
    this.currentValue,
    required this.totalCostBasis,
    required this.avgCostPerGram,
    this.unrealizedGainLoss,
    this.unrealizedGainLossPercentage,
    this.valuationMethod = 'live',
  });

  factory KaratBreakdownItem.fromJson(Map<String, dynamic> json) {
    return KaratBreakdownItem(
      karat: json['karat']?.toString() ?? '',
      weightGrams: (json['weightGrams'] as num?)?.toDouble() ?? 0.0,
      currentPricePerGram: (json['currentPricePerGram'] as num?)?.toDouble(),
      currentValue: (json['currentValue'] as num?)?.toDouble(),
      totalCostBasis: (json['totalCostBasis'] as num?)?.toDouble() ?? 0.0,
      avgCostPerGram: (json['avgCostPerGram'] as num?)?.toDouble() ?? 0.0,
      unrealizedGainLoss: (json['unrealizedGainLoss'] as num?)?.toDouble(),
      unrealizedGainLossPercentage:
          (json['unrealizedGainLossPercentage'] as num?)?.toDouble(),
      valuationMethod: json['valuationMethod'] as String? ?? 'live',
    );
  }
}

class MetalAccountDetailsModel {
  final int accountId;
  final String accountName;
  final int iconCode;
  final String currency;
  final String metalType; // 'gold' or 'silver'
  final double totalWeightGrams;
  final double currentEstimatedValue;
  final double totalCostBasis;
  final double? unrealizedGainLoss;
  final double? unrealizedGainLossPercentage;
  final DateTime priceUpdatedAt;
  final bool isPriceLive;
  final String priceSource;
  final String overallValuationMethod; // 'live', 'cached', 'cost_basis', 'mixed', 'unavailable', 'zero'
  final bool useManualSellingPrice;
  final double? manualSellingPricePerGram;
  final double? manualEstimatedValue;
  final bool excludeFromTotal;
  final List<KaratBreakdownItem> karatBreakdown;
  final List<MetalTransactionItem> transactions;

  const MetalAccountDetailsModel({
    required this.accountId,
    required this.accountName,
    required this.iconCode,
    required this.currency,
    required this.metalType,
    required this.totalWeightGrams,
    required this.currentEstimatedValue,
    required this.totalCostBasis,
    this.unrealizedGainLoss,
    this.unrealizedGainLossPercentage,
    required this.priceUpdatedAt,
    required this.isPriceLive,
    required this.priceSource,
    this.overallValuationMethod = 'live',
    required this.useManualSellingPrice,
    this.manualSellingPricePerGram,
    this.manualEstimatedValue,
    required this.excludeFromTotal,
    required this.karatBreakdown,
    required this.transactions,
  });

  factory MetalAccountDetailsModel.fromJson(Map<String, dynamic> json) {
    final kbList = (json['karatBreakdown'] as List?)
            ?.map((e) => KaratBreakdownItem.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [];
    final txList = (json['transactions'] as List?)
            ?.map((e) => MetalTransactionItem.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [];

    return MetalAccountDetailsModel(
      accountId: json['accountId'] is num
          ? (json['accountId'] as num).toInt()
          : int.tryParse(json['accountId']?.toString() ?? '') ?? 0,
      accountName: json['accountName'] as String? ?? '',
      iconCode: json['iconCode'] is num
          ? (json['iconCode'] as num).toInt()
          : int.tryParse(json['iconCode']?.toString() ?? '') ?? 0,
      currency: json['currency'] as String? ?? 'EGP',
      metalType: json['metalType'] as String? ?? 'gold',
      totalWeightGrams: (json['totalWeightGrams'] as num?)?.toDouble() ?? 0.0,
      currentEstimatedValue:
          (json['currentEstimatedValue'] as num?)?.toDouble() ?? 0.0,
      totalCostBasis: (json['totalCostBasis'] as num?)?.toDouble() ?? 0.0,
      unrealizedGainLoss: (json['unrealizedGainLoss'] as num?)?.toDouble(),
      unrealizedGainLossPercentage:
          (json['unrealizedGainLossPercentage'] as num?)?.toDouble(),
      priceUpdatedAt: json['priceUpdatedAt'] != null
          ? DateTime.tryParse(json['priceUpdatedAt'].toString())?.toLocal() ??
              DateTime.now()
          : DateTime.now(),
      isPriceLive: json['isPriceLive'] as bool? ?? false,
      priceSource: json['priceSource'] as String? ?? 'gold-api.com',
      overallValuationMethod:
          json['overallValuationMethod'] as String? ?? 'live',
      useManualSellingPrice: json['useManualSellingPrice'] as bool? ?? false,
      manualSellingPricePerGram:
          (json['manualSellingPricePerGram'] as num?)?.toDouble(),
      manualEstimatedValue:
          (json['manualEstimatedValue'] as num?)?.toDouble(),
      excludeFromTotal: json['excludeFromTotal'] as bool? ?? false,
      karatBreakdown: kbList,
      transactions: txList,
    );
  }
}

class MetalQuotesModel {
  final String currency;
  final DateTime updatedAt;
  final bool isLive;
  final String source;
  final bool isGoldLive;
  final bool isSilverLive;
  final bool isRatesLive;
  final String goldSource;
  final String silverSource;
  final DateTime goldUpdatedAt;
  final DateTime silverUpdatedAt;
  final DateTime ratesUpdatedAt;
  final Map<String, double> goldByKarat;
  final Map<String, double> silverByKarat;

  const MetalQuotesModel({
    required this.currency,
    required this.updatedAt,
    required this.isLive,
    required this.source,
    this.isGoldLive = false,
    this.isSilverLive = false,
    this.isRatesLive = false,
    this.goldSource = 'gold-api.com',
    this.silverSource = 'gold-api.com',
    required this.goldUpdatedAt,
    required this.silverUpdatedAt,
    required this.ratesUpdatedAt,
    required this.goldByKarat,
    required this.silverByKarat,
  });

  bool isMetalLive(String metalType) {
    final t = metalType.toLowerCase().trim();
    if (t == 'silver' || t == 'فضة') return isSilverLive;
    return isGoldLive;
  }

  DateTime metalUpdatedAt(String metalType) {
    final t = metalType.toLowerCase().trim();
    if (t == 'silver' || t == 'فضة') return silverUpdatedAt;
    return goldUpdatedAt;
  }

  String metalSource(String metalType) {
    final t = metalType.toLowerCase().trim();
    if (t == 'silver' || t == 'فضة') return silverSource;
    return goldSource;
  }

  factory MetalQuotesModel.fromJson(Map<String, dynamic> json) {
    final goldRaw = (json['goldPricePerGramByKarat'] ?? json['goldByKarat'])
            as Map<String, dynamic>? ??
        {};
    final silverRaw = (json['silverPricePerGramByKarat'] ?? json['silverByKarat'])
            as Map<String, dynamic>? ??
        {};

    final goldMap = <String, double>{};
    goldRaw.forEach((k, v) {
      if (v is num) goldMap[k] = v.toDouble();
    });

    // The pure 24k benchmark can be the only gold quote in older responses.
    final gold24 = goldMap['24'];
    if (gold24 != null && gold24 > 0) {
      for (final karat in [18, 21, 22]) {
        goldMap.putIfAbsent(
          '$karat',
          () => double.parse((gold24 * karat / 24).toStringAsFixed(2)),
        );
      }
    }

    final silverMap = <String, double>{};
    silverRaw.forEach((k, v) {
      if (v is num) silverMap[k] = v.toDouble();
    });

    final defaultDate = json['updatedAt'] != null
        ? DateTime.tryParse(json['updatedAt'].toString())?.toLocal() ?? DateTime.now()
        : DateTime.now();

    return MetalQuotesModel(
      currency: json['currency'] as String? ?? 'EGP',
      updatedAt: defaultDate,
      isLive: json['isLive'] as bool? ?? false,
      source: json['source'] as String? ?? 'gold-api.com',
      isGoldLive: json['isGoldLive'] as bool? ?? (json['isLive'] as bool? ?? false),
      isSilverLive: json['isSilverLive'] as bool? ?? (json['isLive'] as bool? ?? false),
      isRatesLive: json['isRatesLive'] as bool? ?? (json['isLive'] as bool? ?? false),
      goldSource: json['goldSource'] as String? ?? (json['source'] as String? ?? 'gold-api.com'),
      silverSource: json['silverSource'] as String? ?? (json['source'] as String? ?? 'gold-api.com'),
      goldUpdatedAt: json['goldUpdatedAt'] != null
          ? DateTime.tryParse(json['goldUpdatedAt'].toString())?.toLocal() ?? defaultDate
          : defaultDate,
      silverUpdatedAt: json['silverUpdatedAt'] != null
          ? DateTime.tryParse(json['silverUpdatedAt'].toString())?.toLocal() ?? defaultDate
          : defaultDate,
      ratesUpdatedAt: json['ratesUpdatedAt'] != null
          ? DateTime.tryParse(json['ratesUpdatedAt'].toString())?.toLocal() ?? defaultDate
          : defaultDate,
      goldByKarat: goldMap,
      silverByKarat: silverMap,
    );
  }
}
