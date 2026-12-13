class RecurringIncomePayout {
  final int id;
  final int recurringIncomeSourceId;
  final DateTime scheduledDate;
  final DateTime recordedDate;
  final double sourceAmount;
  final double creditedAmount;
  final double exchangeRate;
  final int walletTransactionId;
  final String recordingType;

  const RecurringIncomePayout({
    required this.id,
    required this.recurringIncomeSourceId,
    required this.scheduledDate,
    required this.recordedDate,
    required this.sourceAmount,
    required this.creditedAmount,
    required this.exchangeRate,
    required this.walletTransactionId,
    required this.recordingType,
  });

  factory RecurringIncomePayout.fromJson(Map<String, dynamic> json) {
    return RecurringIncomePayout(
      id: (json['id'] as num?)?.toInt() ?? 0,
      recurringIncomeSourceId:
          (json['recurringIncomeSourceId'] as num?)?.toInt() ?? 0,
      scheduledDate: DateTime.parse(json['scheduledDate'].toString()),
      recordedDate: DateTime.parse(json['recordedDate'].toString()),
      sourceAmount: (json['sourceAmount'] as num?)?.toDouble() ?? 0.0,
      creditedAmount: (json['creditedAmount'] as num?)?.toDouble() ?? 0.0,
      exchangeRate: (json['exchangeRate'] as num?)?.toDouble() ?? 1.0,
      walletTransactionId:
          (json['walletTransactionId'] as num?)?.toInt() ?? 0,
      recordingType: (json['recordingType'] ?? 'manual').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'recurringIncomeSourceId': recurringIncomeSourceId,
    'scheduledDate': scheduledDate.toIso8601String(),
    'recordedDate': recordedDate.toIso8601String(),
    'sourceAmount': sourceAmount,
    'creditedAmount': creditedAmount,
    'exchangeRate': exchangeRate,
    'walletTransactionId': walletTransactionId,
    'recordingType': recordingType,
  };
}

class RecurringIncomeSource {
  final int id;
  final String name;
  final int iconCode;
  final double expectedAmount;
  final String currency;
  final int? categoryId;
  final String? categoryNameAr;
  final String? categoryNameEn;
  final int depositAccountId;
  final String? depositAccountName;
  final String? depositAccountCurrency;
  final String frequency;
  final int? customInterval;
  final String? customUnit;
  final DateTime nextExpectedDate;
  final String recordingMode;
  final String? notes;
  final bool isActive;
  final DateTime? lastPayoutDate;
  final double? lastPayoutAmount;
  final String? lastPayoutType;
  final List<RecurringIncomePayout> recentPayouts;

  const RecurringIncomeSource({
    required this.id,
    required this.name,
    this.iconCode = 0,
    required this.expectedAmount,
    this.currency = 'EGP',
    this.categoryId,
    this.categoryNameAr,
    this.categoryNameEn,
    required this.depositAccountId,
    this.depositAccountName,
    this.depositAccountCurrency,
    this.frequency = 'monthly',
    this.customInterval,
    this.customUnit,
    required this.nextExpectedDate,
    this.recordingMode = 'manual',
    this.notes,
    this.isActive = true,
    this.lastPayoutDate,
    this.lastPayoutAmount,
    this.lastPayoutType,
    this.recentPayouts = const [],
  });

  bool get isAutoAdd => recordingMode.toLowerCase() == 'auto';

  factory RecurringIncomeSource.fromJson(Map<String, dynamic> json) {
    final rawPayouts = json['recentPayouts'] as List?;
    return RecurringIncomeSource(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: (json['name'] ?? '').toString(),
      iconCode: (json['iconCode'] as num?)?.toInt() ?? 0,
      expectedAmount: (json['expectedAmount'] as num?)?.toDouble() ?? 0.0,
      currency: (json['currency'] ?? 'EGP').toString(),
      categoryId: (json['categoryId'] as num?)?.toInt(),
      categoryNameAr: json['categoryNameAr']?.toString(),
      categoryNameEn: json['categoryNameEn']?.toString(),
      depositAccountId: (json['depositAccountId'] as num?)?.toInt() ?? 0,
      depositAccountName: json['depositAccountName']?.toString(),
      depositAccountCurrency: json['depositAccountCurrency']?.toString(),
      frequency: (json['frequency'] ?? 'monthly').toString(),
      customInterval: (json['customInterval'] as num?)?.toInt(),
      customUnit: json['customUnit']?.toString(),
      nextExpectedDate: DateTime.parse(json['nextExpectedDate'].toString()),
      recordingMode: (json['recordingMode'] ?? 'manual').toString(),
      notes: json['notes']?.toString(),
      isActive: json['isActive'] as bool? ?? true,
      lastPayoutDate: json['lastPayoutDate'] != null
          ? DateTime.tryParse(json['lastPayoutDate'].toString())
          : null,
      lastPayoutAmount: (json['lastPayoutAmount'] as num?)?.toDouble(),
      lastPayoutType: json['lastPayoutType']?.toString(),
      recentPayouts: rawPayouts == null
          ? const []
          : rawPayouts
                .map(
                  (e) =>
                      RecurringIncomePayout.fromJson(e as Map<String, dynamic>),
                )
                .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'iconCode': iconCode,
    'expectedAmount': expectedAmount,
    'currency': currency,
    if (categoryId != null) 'categoryId': categoryId,
    if (categoryNameAr != null) 'categoryNameAr': categoryNameAr,
    if (categoryNameEn != null) 'categoryNameEn': categoryNameEn,
    'depositAccountId': depositAccountId,
    if (depositAccountName != null) 'depositAccountName': depositAccountName,
    if (depositAccountCurrency != null)
      'depositAccountCurrency': depositAccountCurrency,
    'frequency': frequency,
    if (customInterval != null) 'customInterval': customInterval,
    if (customUnit != null) 'customUnit': customUnit,
    'nextExpectedDate': nextExpectedDate.toIso8601String(),
    'recordingMode': recordingMode,
    if (notes != null) 'notes': notes,
    'isActive': isActive,
    if (lastPayoutDate != null)
      'lastPayoutDate': lastPayoutDate!.toIso8601String(),
    if (lastPayoutAmount != null) 'lastPayoutAmount': lastPayoutAmount,
    if (lastPayoutType != null) 'lastPayoutType': lastPayoutType,
    'recentPayouts': recentPayouts.map((p) => p.toJson()).toList(),
  };
}

class RecurringIncomeOverview {
  final double expectedEachMonth;
  final double receivedThisCycle;
  final double spentThisCycle;
  final String baseCurrency;
  final int legacyRecurringCount;
  final List<RecurringIncomeSource> sources;

  const RecurringIncomeOverview({
    required this.expectedEachMonth,
    required this.receivedThisCycle,
    required this.spentThisCycle,
    this.baseCurrency = 'EGP',
    this.legacyRecurringCount = 0,
    this.sources = const [],
  });

  factory RecurringIncomeOverview.fromJson(Map<String, dynamic> json) {
    final rawSources = json['sources'] as List?;
    return RecurringIncomeOverview(
      expectedEachMonth:
          (json['expectedEachMonth'] as num?)?.toDouble() ?? 0.0,
      receivedThisCycle:
          (json['receivedThisCycle'] as num?)?.toDouble() ?? 0.0,
      spentThisCycle: (json['spentThisCycle'] as num?)?.toDouble() ?? 0.0,
      baseCurrency: (json['baseCurrency'] ?? 'EGP').toString(),
      legacyRecurringCount:
          (json['legacyRecurringCount'] as num?)?.toInt() ?? 0,
      sources: rawSources == null
          ? const []
          : rawSources
                .map(
                  (e) => RecurringIncomeSource.fromJson(
                    e as Map<String, dynamic>,
                  ),
                )
                .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'expectedEachMonth': expectedEachMonth,
    'receivedThisCycle': receivedThisCycle,
    'spentThisCycle': spentThisCycle,
    'baseCurrency': baseCurrency,
    'legacyRecurringCount': legacyRecurringCount,
    'sources': sources.map((s) => s.toJson()).toList(),
  };
}
