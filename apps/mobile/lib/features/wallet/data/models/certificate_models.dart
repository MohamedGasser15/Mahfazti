class CertificatePreviewModel {
  final double principalAmount;
  final String currency;
  final double annualYieldRate;
  final String payoutFrequency;
  final double expectedPayoutPerPeriod;
  final double expectedMonthlyEquivalent;
  final DateTime firstExpectedPayoutDate;
  final int depositAccountId;
  final String depositAccountName;
  final String depositAccountCurrency;
  final String fundingSource;
  final int? sourceAccountId;
  final String? sourceAccountName;
  final String? sourceAccountCurrency;
  final double? sourceDeductionAmount;
  final double executionExchangeRate;
  final double netWorthImpactInCertCurrency;

  const CertificatePreviewModel({
    required this.principalAmount,
    required this.currency,
    required this.annualYieldRate,
    required this.payoutFrequency,
    required this.expectedPayoutPerPeriod,
    required this.expectedMonthlyEquivalent,
    required this.firstExpectedPayoutDate,
    required this.depositAccountId,
    required this.depositAccountName,
    required this.depositAccountCurrency,
    required this.fundingSource,
    this.sourceAccountId,
    this.sourceAccountName,
    this.sourceAccountCurrency,
    this.sourceDeductionAmount,
    this.executionExchangeRate = 1.0,
    required this.netWorthImpactInCertCurrency,
  });

  factory CertificatePreviewModel.fromJson(Map<String, dynamic> json) {
    return CertificatePreviewModel(
      principalAmount: (json['principalAmount'] as num?)?.toDouble() ?? 0.0,
      currency: json['currency']?.toString() ?? 'EGP',
      annualYieldRate: (json['annualYieldRate'] as num?)?.toDouble() ?? 0.0,
      payoutFrequency: json['payoutFrequency']?.toString() ?? 'monthly',
      expectedPayoutPerPeriod:
          (json['expectedPayoutPerPeriod'] as num?)?.toDouble() ?? 0.0,
      expectedMonthlyEquivalent:
          (json['expectedMonthlyEquivalent'] as num?)?.toDouble() ?? 0.0,
      firstExpectedPayoutDate:
          DateTime.tryParse(json['firstExpectedPayoutDate']?.toString() ?? '') ??
              DateTime.now(),
      depositAccountId: (json['depositAccountId'] as num?)?.toInt() ?? 0,
      depositAccountName: json['depositAccountName']?.toString() ?? '',
      depositAccountCurrency:
          json['depositAccountCurrency']?.toString() ?? 'EGP',
      fundingSource: json['fundingSource']?.toString() ?? 'already_in_bank',
      sourceAccountId: (json['sourceAccountId'] as num?)?.toInt(),
      sourceAccountName: json['sourceAccountName']?.toString(),
      sourceAccountCurrency: json['sourceAccountCurrency']?.toString(),
      sourceDeductionAmount:
          (json['sourceDeductionAmount'] as num?)?.toDouble(),
      executionExchangeRate:
          (json['executionExchangeRate'] as num?)?.toDouble() ?? 1.0,
      netWorthImpactInCertCurrency:
          (json['netWorthImpactInCertCurrency'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class CertificatePayoutModel {
  final int id;
  final int certificateAccountId;
  final int depositAccountId;
  final String depositAccountName;
  final String depositAccountCurrency;
  final DateTime scheduledDate;
  final DateTime paidDate;
  final double amount;
  final double depositedAmount;
  final double exchangeRate;
  final String source; // auto | manual
  final int? walletTransactionId;
  final String? note;

  const CertificatePayoutModel({
    required this.id,
    required this.certificateAccountId,
    required this.depositAccountId,
    required this.depositAccountName,
    required this.depositAccountCurrency,
    required this.scheduledDate,
    required this.paidDate,
    required this.amount,
    required this.depositedAmount,
    this.exchangeRate = 1.0,
    required this.source,
    this.walletTransactionId,
    this.note,
  });

  factory CertificatePayoutModel.fromJson(Map<String, dynamic> json) {
    return CertificatePayoutModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      certificateAccountId:
          (json['certificateAccountId'] as num?)?.toInt() ?? 0,
      depositAccountId: (json['depositAccountId'] as num?)?.toInt() ?? 0,
      depositAccountName: json['depositAccountName']?.toString() ?? '',
      depositAccountCurrency:
          json['depositAccountCurrency']?.toString() ?? 'EGP',
      scheduledDate:
          DateTime.tryParse(json['scheduledDate']?.toString() ?? '') ??
              DateTime.now(),
      paidDate:
          DateTime.tryParse(json['paidDate']?.toString() ?? '') ?? DateTime.now(),
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      depositedAmount: (json['depositedAmount'] as num?)?.toDouble() ?? 0.0,
      exchangeRate: (json['exchangeRate'] as num?)?.toDouble() ?? 1.0,
      source: json['source']?.toString() ?? 'manual',
      walletTransactionId: (json['walletTransactionId'] as num?)?.toInt(),
      note: json['note']?.toString(),
    );
  }
}

class CertificateDetailsModel {
  final int accountId;
  final String name;
  final String currency;
  final String? institutionId;
  final String? institutionNameAr;
  final String? institutionNameEn;
  final double principalAmount;
  final double annualYieldRate;
  final String payoutFrequency;
  final double expectedPayoutPerPeriod;
  final double expectedMonthlyEquivalent;
  final DateTime? startedDate;
  final DateTime? nextExpectedDate;
  final int? depositAccountId;
  final String? depositAccountName;
  final String? depositAccountCurrency;
  final bool depositAccountValid;
  final bool autoAddIncome;
  final bool subscriptionActive;
  final double totalEarned;
  final String? note;
  final List<CertificatePayoutModel> paymentHistory;

  const CertificateDetailsModel({
    required this.accountId,
    required this.name,
    required this.currency,
    this.institutionId,
    this.institutionNameAr,
    this.institutionNameEn,
    required this.principalAmount,
    required this.annualYieldRate,
    required this.payoutFrequency,
    required this.expectedPayoutPerPeriod,
    required this.expectedMonthlyEquivalent,
    this.startedDate,
    this.nextExpectedDate,
    this.depositAccountId,
    this.depositAccountName,
    this.depositAccountCurrency,
    this.depositAccountValid = false,
    this.autoAddIncome = false,
    this.subscriptionActive = false,
    this.totalEarned = 0.0,
    this.note,
    this.paymentHistory = const [],
  });

  factory CertificateDetailsModel.fromJson(Map<String, dynamic> json) {
    final rawHistory = json['paymentHistory'] as List<dynamic>? ?? const [];
    return CertificateDetailsModel(
      accountId: (json['accountId'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '',
      currency: json['currency']?.toString() ?? 'EGP',
      institutionId: json['institutionId']?.toString(),
      institutionNameAr: json['institutionNameAr']?.toString(),
      institutionNameEn: json['institutionNameEn']?.toString(),
      principalAmount: (json['principalAmount'] as num?)?.toDouble() ?? 0.0,
      annualYieldRate: (json['annualYieldRate'] as num?)?.toDouble() ?? 0.0,
      payoutFrequency: json['payoutFrequency']?.toString() ?? 'monthly',
      expectedPayoutPerPeriod:
          (json['expectedPayoutPerPeriod'] as num?)?.toDouble() ?? 0.0,
      expectedMonthlyEquivalent:
          (json['expectedMonthlyEquivalent'] as num?)?.toDouble() ?? 0.0,
      startedDate: json['startedDate'] != null
          ? DateTime.tryParse(json['startedDate'].toString())
          : null,
      nextExpectedDate: json['nextExpectedDate'] != null
          ? DateTime.tryParse(json['nextExpectedDate'].toString())
          : null,
      depositAccountId: (json['depositAccountId'] as num?)?.toInt(),
      depositAccountName: json['depositAccountName']?.toString(),
      depositAccountCurrency: json['depositAccountCurrency']?.toString(),
      depositAccountValid: json['depositAccountValid'] as bool? ?? false,
      autoAddIncome: json['autoAddIncome'] as bool? ?? false,
      subscriptionActive: json['subscriptionActive'] as bool? ?? false,
      totalEarned: (json['totalEarned'] as num?)?.toDouble() ?? 0.0,
      note: json['note']?.toString(),
      paymentHistory: rawHistory
          .whereType<Map<String, dynamic>>()
          .map(CertificatePayoutModel.fromJson)
          .toList(),
    );
  }
}

class CertificateUpcomingItemModel {
  final int certificateAccountId;
  final String certificateName;
  final String currency;
  final double principalAmount;
  final double annualYieldRate;
  final String payoutFrequency;
  final double expectedAmount;
  final double expectedMonthlyEquivalent;
  final DateTime nextExpectedDate;
  final int? depositAccountId;
  final String? depositAccountName;
  final bool autoAddIncome;

  const CertificateUpcomingItemModel({
    required this.certificateAccountId,
    required this.certificateName,
    required this.currency,
    required this.principalAmount,
    required this.annualYieldRate,
    required this.payoutFrequency,
    required this.expectedAmount,
    required this.expectedMonthlyEquivalent,
    required this.nextExpectedDate,
    this.depositAccountId,
    this.depositAccountName,
    this.autoAddIncome = false,
  });

  factory CertificateUpcomingItemModel.fromJson(Map<String, dynamic> json) {
    return CertificateUpcomingItemModel(
      certificateAccountId:
          (json['certificateAccountId'] as num?)?.toInt() ?? 0,
      certificateName: json['certificateName']?.toString() ?? '',
      currency: json['currency']?.toString() ?? 'EGP',
      principalAmount: (json['principalAmount'] as num?)?.toDouble() ?? 0.0,
      annualYieldRate: (json['annualYieldRate'] as num?)?.toDouble() ?? 0.0,
      payoutFrequency: json['payoutFrequency']?.toString() ?? 'monthly',
      expectedAmount: (json['expectedAmount'] as num?)?.toDouble() ?? 0.0,
      expectedMonthlyEquivalent:
          (json['expectedMonthlyEquivalent'] as num?)?.toDouble() ?? 0.0,
      nextExpectedDate:
          DateTime.tryParse(json['nextExpectedDate']?.toString() ?? '') ??
              DateTime.now(),
      depositAccountId: (json['depositAccountId'] as num?)?.toInt(),
      depositAccountName: json['depositAccountName']?.toString(),
      autoAddIncome: json['autoAddIncome'] as bool? ?? false,
    );
  }
}
