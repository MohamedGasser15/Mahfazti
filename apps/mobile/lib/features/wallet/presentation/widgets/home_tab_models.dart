import 'package:flutter/material.dart';
import 'package:my_wallet/core/widgets/app_icon_picker_modal.dart';
import '../../data/models/wallet_models.dart';

enum TransactionType { all, income, expense, transfer }

class TransactionFilter {
  final TransactionType type;
  final String label;

  TransactionFilter({required this.type, required this.label});
}

class AccountItem {
  final String id;
  final String name;
  final String
  type; // 'all', 'cash', 'bank', 'ewallet', 'savings', 'credit_card', 'investment', 'gold', 'silver', 'certificate'
  final double balance;
  final double income;
  final double expense;
  final IconData icon;
  final bool isAll;
  final bool isMain;
  final String? accountNumber;
  final String currency;
  final String? bankName;
  final String? provider;
  final String? notificationMethod; // 'sms' or 'notification'
  final List<String>? cardNumbers;
  final double? creditLimit;
  final int? billingDay;
  final int? dueDay;
  final double? minPaymentPercentage;
  final bool creditBalanceConfirmed;
  final int? defaultPaymentAccountId;
  final double? availableBalance;
  final bool excludeFromTotal;
  final bool receiveAtmWithdrawals;
  final bool autoAddInstapayFee;
  final String? metalKarat;
  final double? metalWeightGrams;
  final double? metalPurchasePricePerGram;
  final DateTime? metalPurchaseDate;
  final double? metalCurrentPricePerGram;
  final bool autoUpdateMetalPrice;
  final String? initialFinancialAccountId;
  final double? manualSellingPricePerGram;
  final bool useManualSellingPrice;
  final String?
  propertyCategory; // 'fund', 'apartment', 'car', 'business', 'other'
  final double? annualYieldRate; // e.g. 22.5% for money market funds
  final bool autoEstimateValue; // true if auto-adjusting value
  final double? estimateRateYearly; // e.g. 10.0%
  final String? estimateDirection; // 'up' or 'down'
  final String? reminderFrequency; // 'monthly', '3_months', '6_months', 'never'
  final String? note;
  final double?
  totalInvestedAmount; // Cost basis for stocks/crypto to compute P&L
  final double pendingCapitalAdjustment;
  final String?
  investmentPlatform; // e.g. 'egx', 'us_stocks', 'crypto', 'other'
  final double? purchasePrice;
  final bool hasExplicitPurchasePrice;
  final DateTime? purchaseDate;
  final DateTime? lastValuationDate;
  final double? initialExchangeRate;
  final String status; // 'active', 'sold', 'removed'
  final DateTime? archivedAt;
  final DateTime? soldDate;
  final double? soldPrice;
  final String? certificatePayoutFrequency;
  final int? certificateDepositAccountId;
  final bool certificateAutoAddIncome;
  final bool certificateSubscriptionActive;
  final DateTime? certificateNextPayoutDate;
  final DateTime? certificateMaturityDate;
  final bool certificateMaturityAcknowledged;
  final double? targetSavingsGoal;
  final DateTime? targetDate;
  final int? savingsGoalId;
  final int? legacySavingsAccountId;
  final double linkedCertificatesBalance;
  final List<GoalLinkedCertificateItem> linkedCertificates;
  final double linkedGoldBalance;
  final List<GoalLinkedGoldItem> linkedGoldAccounts;
  final String portfolioValuationStatus;
  final double? portfolioCashBalance;
  final double? portfolioPositionsValue;
  final DateTime? createdAt;

  bool get isSavingsGoal => type.toLowerCase() == 'savings';
  bool get isIndependentSavingsGoal =>
      isSavingsGoal && savingsGoalId != null && legacySavingsAccountId == null;

  bool get isMetal =>
      type.toLowerCase() == 'gold' || type.toLowerCase() == 'silver';
  bool get isPortfolio => type.toLowerCase() == 'portfolio';
  bool get isCertificate => type.toLowerCase() == 'certificate';
  bool get isCertificateMatured {
    if (!isCertificate) return false;
    if (status.toLowerCase() == 'matured') return true;
    final mat = certificateMaturityDate;
    if (mat == null) return false;
    final today = DateUtils.dateOnly(DateTime.now());
    final matDay = DateTime(mat.year, mat.month, mat.day);
    return !matDay.isAfter(today);
  }
  bool get isAsset =>
      propertyCategory != null || type.toLowerCase() == 'investment';
  bool get isFinancialAccount => !isAll && !isMetal && !isAsset;
  bool get isLiquidPaymentAccount =>
      !isAll &&
      !isArchived &&
      (type == 'cash' || type == 'bank' || type == 'ewallet');
  bool get isSpendableAccount =>
      isFinancialAccount &&
      !isPortfolio &&
      !isCertificate &&
      !isCreditCard &&
      !isSavingsGoal;
  bool get isArchived => status.toLowerCase() != 'active';
  bool get isSold => status.toLowerCase() == 'sold';
  bool get isRemoved => status.toLowerCase() == 'removed';
  bool get isCreditCard => type.toLowerCase() == 'credit_card';
  double get spendableContribution => isCreditCard ? 0.0 : balance;
  double get signedNetContribution => isCreditCard ? -balance : balance;
  double? get computedAvailableCredit => isCreditCard && creditLimit != null
      ? (creditLimit! - balance).clamp(0.0, double.infinity)
      : availableBalance;

  const AccountItem({
    required this.id,
    required this.name,
    required this.type,
    required this.balance,
    this.income = 0.0,
    this.expense = 0.0,
    required this.icon,
    this.isAll = false,
    this.isMain = false,
    this.accountNumber,
    this.currency = 'EGP',
    this.bankName,
    this.provider,
    this.notificationMethod,
    this.cardNumbers,
    this.creditLimit,
    this.billingDay,
    this.dueDay,
    this.minPaymentPercentage,
    this.creditBalanceConfirmed = true,
    this.defaultPaymentAccountId,
    this.availableBalance,
    this.excludeFromTotal = false,
    this.receiveAtmWithdrawals = false,
    this.autoAddInstapayFee = false,
    this.metalKarat,
    this.metalWeightGrams,
    this.metalPurchasePricePerGram,
    this.metalPurchaseDate,
    this.metalCurrentPricePerGram,
    this.autoUpdateMetalPrice = true,
    this.initialFinancialAccountId,
    this.manualSellingPricePerGram,
    this.useManualSellingPrice = false,
    this.propertyCategory,
    this.annualYieldRate,
    this.autoEstimateValue = false,
    this.estimateRateYearly,
    this.estimateDirection,
    this.reminderFrequency,
    this.note,
    this.totalInvestedAmount,
    this.pendingCapitalAdjustment = 0.0,
    this.investmentPlatform,
    this.purchasePrice,
    this.hasExplicitPurchasePrice = false,
    this.purchaseDate,
    this.lastValuationDate,
    this.initialExchangeRate,
    this.status = 'active',
    this.archivedAt,
    this.soldDate,
    this.soldPrice,
    this.certificatePayoutFrequency,
    this.certificateDepositAccountId,
    this.certificateAutoAddIncome = false,
    this.certificateSubscriptionActive = false,
    this.certificateNextPayoutDate,
    this.certificateMaturityDate,
    this.certificateMaturityAcknowledged = false,
    this.targetSavingsGoal,
    this.targetDate,
    this.savingsGoalId,
    this.legacySavingsAccountId,
    this.linkedCertificatesBalance = 0.0,
    this.linkedCertificates = const [],
    this.linkedGoldBalance = 0.0,
    this.linkedGoldAccounts = const [],
    this.portfolioValuationStatus = 'complete',
    this.portfolioCashBalance,
    this.portfolioPositionsValue,
    this.createdAt,
  });

  AccountItem copyWith({
    String? id,
    String? name,
    String? type,
    double? balance,
    double? income,
    double? expense,
    IconData? icon,
    bool? isAll,
    bool? isMain,
    String? accountNumber,
    String? currency,
    String? bankName,
    String? provider,
    String? notificationMethod,
    List<String>? cardNumbers,
    double? creditLimit,
    int? billingDay,
    int? dueDay,
    double? minPaymentPercentage,
    bool? creditBalanceConfirmed,
    int? defaultPaymentAccountId,
    bool clearDefaultPaymentAccountId = false,
    double? availableBalance,
    bool? excludeFromTotal,
    bool? receiveAtmWithdrawals,
    bool? autoAddInstapayFee,
    String? metalKarat,
    double? metalWeightGrams,
    double? metalPurchasePricePerGram,
    DateTime? metalPurchaseDate,
    double? metalCurrentPricePerGram,
    bool? autoUpdateMetalPrice,
    String? initialFinancialAccountId,
    double? manualSellingPricePerGram,
    bool? useManualSellingPrice,
    String? propertyCategory,
    double? annualYieldRate,
    bool? autoEstimateValue,
    double? estimateRateYearly,
    String? estimateDirection,
    String? reminderFrequency,
    String? note,
    double? totalInvestedAmount,
    double? pendingCapitalAdjustment,
    String? investmentPlatform,
    double? purchasePrice,
    bool? hasExplicitPurchasePrice,
    DateTime? purchaseDate,
    DateTime? lastValuationDate,
    double? initialExchangeRate,
    String? status,
    DateTime? archivedAt,
    DateTime? soldDate,
    double? soldPrice,
    String? certificatePayoutFrequency,
    int? certificateDepositAccountId,
    bool? certificateAutoAddIncome,
    bool? certificateSubscriptionActive,
    DateTime? certificateNextPayoutDate,
    DateTime? certificateMaturityDate,
    bool? certificateMaturityAcknowledged,
    double? targetSavingsGoal,
    DateTime? targetDate,
    int? savingsGoalId,
    int? legacySavingsAccountId,
    double? linkedCertificatesBalance,
    List<GoalLinkedCertificateItem>? linkedCertificates,
    double? linkedGoldBalance,
    List<GoalLinkedGoldItem>? linkedGoldAccounts,
    String? portfolioValuationStatus,
    double? portfolioCashBalance,
    double? portfolioPositionsValue,
    DateTime? createdAt,
    bool clearArchivedFields = false,
    bool clearAccountNumber = false,
    bool clearBankName = false,
    bool clearProvider = false,
    bool clearNotificationMethod = false,
    bool clearCardNumbers = false,
    bool clearCreditLimit = false,
    bool clearBillingDay = false,
    bool clearDueDay = false,
    bool clearMinPaymentPercentage = false,
    bool clearAvailableBalance = false,
  }) {
    return AccountItem(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      balance: balance ?? this.balance,
      income: income ?? this.income,
      expense: expense ?? this.expense,
      icon: icon ?? this.icon,
      isAll: isAll ?? this.isAll,
      isMain: isMain ?? this.isMain,
      accountNumber: clearAccountNumber
          ? null
          : accountNumber ?? this.accountNumber,
      currency: currency ?? this.currency,
      bankName: clearBankName ? null : bankName ?? this.bankName,
      provider: clearProvider ? null : provider ?? this.provider,
      notificationMethod: clearNotificationMethod
          ? null
          : notificationMethod ?? this.notificationMethod,
      cardNumbers: clearCardNumbers ? null : cardNumbers ?? this.cardNumbers,
      creditLimit: clearCreditLimit ? null : creditLimit ?? this.creditLimit,
      billingDay: clearBillingDay ? null : billingDay ?? this.billingDay,
      dueDay: clearDueDay ? null : dueDay ?? this.dueDay,
      minPaymentPercentage: clearMinPaymentPercentage
          ? null
          : minPaymentPercentage ?? this.minPaymentPercentage,
      creditBalanceConfirmed:
          creditBalanceConfirmed ?? this.creditBalanceConfirmed,
      defaultPaymentAccountId: clearDefaultPaymentAccountId
          ? null
          : defaultPaymentAccountId ?? this.defaultPaymentAccountId,
      availableBalance: clearAvailableBalance
          ? null
          : availableBalance ?? this.availableBalance,
      excludeFromTotal: excludeFromTotal ?? this.excludeFromTotal,
      receiveAtmWithdrawals:
          receiveAtmWithdrawals ?? this.receiveAtmWithdrawals,
      autoAddInstapayFee: autoAddInstapayFee ?? this.autoAddInstapayFee,
      metalKarat: metalKarat ?? this.metalKarat,
      metalWeightGrams: metalWeightGrams ?? this.metalWeightGrams,
      metalPurchasePricePerGram:
          metalPurchasePricePerGram ?? this.metalPurchasePricePerGram,
      metalPurchaseDate: metalPurchaseDate ?? this.metalPurchaseDate,
      metalCurrentPricePerGram:
          metalCurrentPricePerGram ?? this.metalCurrentPricePerGram,
      autoUpdateMetalPrice: autoUpdateMetalPrice ?? this.autoUpdateMetalPrice,
      initialFinancialAccountId:
          initialFinancialAccountId ?? this.initialFinancialAccountId,
      manualSellingPricePerGram:
          manualSellingPricePerGram ?? this.manualSellingPricePerGram,
      useManualSellingPrice:
          useManualSellingPrice ?? this.useManualSellingPrice,
      propertyCategory: propertyCategory ?? this.propertyCategory,
      annualYieldRate: annualYieldRate ?? this.annualYieldRate,
      autoEstimateValue: autoEstimateValue ?? this.autoEstimateValue,
      estimateRateYearly: estimateRateYearly ?? this.estimateRateYearly,
      estimateDirection: estimateDirection ?? this.estimateDirection,
      reminderFrequency: reminderFrequency ?? this.reminderFrequency,
      note: note ?? this.note,
      totalInvestedAmount: totalInvestedAmount ?? this.totalInvestedAmount,
      pendingCapitalAdjustment:
          pendingCapitalAdjustment ?? this.pendingCapitalAdjustment,
      investmentPlatform: investmentPlatform ?? this.investmentPlatform,
      purchasePrice: purchasePrice ?? this.purchasePrice,
      hasExplicitPurchasePrice:
          hasExplicitPurchasePrice ?? this.hasExplicitPurchasePrice,
      purchaseDate: purchaseDate ?? this.purchaseDate,
      lastValuationDate: lastValuationDate ?? this.lastValuationDate,
      initialExchangeRate: initialExchangeRate ?? this.initialExchangeRate,
      status: status ?? this.status,
      archivedAt: clearArchivedFields ? null : (archivedAt ?? this.archivedAt),
      soldDate: clearArchivedFields ? null : (soldDate ?? this.soldDate),
      soldPrice: clearArchivedFields ? null : (soldPrice ?? this.soldPrice),
      certificatePayoutFrequency:
          certificatePayoutFrequency ?? this.certificatePayoutFrequency,
      certificateDepositAccountId:
          certificateDepositAccountId ?? this.certificateDepositAccountId,
      certificateAutoAddIncome:
          certificateAutoAddIncome ?? this.certificateAutoAddIncome,
      certificateSubscriptionActive:
          certificateSubscriptionActive ?? this.certificateSubscriptionActive,
      certificateNextPayoutDate:
          certificateNextPayoutDate ?? this.certificateNextPayoutDate,
      certificateMaturityDate:
          certificateMaturityDate ?? this.certificateMaturityDate,
      certificateMaturityAcknowledged:
          certificateMaturityAcknowledged ?? this.certificateMaturityAcknowledged,
      targetSavingsGoal: targetSavingsGoal ?? this.targetSavingsGoal,
      targetDate: targetDate ?? this.targetDate,
      savingsGoalId: savingsGoalId ?? this.savingsGoalId,
      legacySavingsAccountId:
          legacySavingsAccountId ?? this.legacySavingsAccountId,
      linkedCertificatesBalance:
          linkedCertificatesBalance ?? this.linkedCertificatesBalance,
      linkedCertificates: linkedCertificates ?? this.linkedCertificates,
      linkedGoldBalance: linkedGoldBalance ?? this.linkedGoldBalance,
      linkedGoldAccounts: linkedGoldAccounts ?? this.linkedGoldAccounts,
      portfolioValuationStatus:
          portfolioValuationStatus ?? this.portfolioValuationStatus,
      portfolioCashBalance: portfolioCashBalance ?? this.portfolioCashBalance,
      portfolioPositionsValue:
          portfolioPositionsValue ?? this.portfolioPositionsValue,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'type': type,
    'balance': balance,
    'income': income,
    'expense': expense,
    'icon': icon.codePoint,
    'isAll': isAll,
    'isMain': isMain,
    'accountNumber': accountNumber,
    'currency': currency,
    if (bankName != null) 'bankName': bankName,
    if (provider != null) 'provider': provider,
    if (provider != null) 'eWalletProvider': provider,
    if (notificationMethod != null) 'notificationMethod': notificationMethod,
    if (cardNumbers != null) 'cardNumbers': cardNumbers,
    if (creditLimit != null) 'creditLimit': creditLimit,
    if (billingDay != null) 'billingDay': billingDay,
    if (dueDay != null) 'dueDay': dueDay,
    if (minPaymentPercentage != null)
      'minPaymentPercentage': minPaymentPercentage,
    'creditBalanceConfirmed': creditBalanceConfirmed,
    if (defaultPaymentAccountId != null)
      'defaultPaymentAccountId': defaultPaymentAccountId,
    if (availableBalance != null) 'availableBalance': availableBalance,
    if (excludeFromTotal) 'excludeFromTotal': excludeFromTotal,
    if (receiveAtmWithdrawals) 'receiveAtmWithdrawals': receiveAtmWithdrawals,
    if (autoAddInstapayFee) 'autoAddInstapayFee': autoAddInstapayFee,
    if (metalKarat != null) 'metalKarat': metalKarat,
    if (metalWeightGrams != null) 'metalWeightGrams': metalWeightGrams,
    if (metalPurchasePricePerGram != null)
      'metalPurchasePricePerGram': metalPurchasePricePerGram,
    if (metalPurchaseDate != null)
      'metalPurchaseDate': metalPurchaseDate!.toIso8601String(),
    if (metalCurrentPricePerGram != null)
      'metalCurrentPricePerGram': metalCurrentPricePerGram,
    if (!autoUpdateMetalPrice) 'autoUpdateMetalPrice': autoUpdateMetalPrice,
    if (initialFinancialAccountId != null)
      'initialFinancialAccountId': initialFinancialAccountId,
    if (manualSellingPricePerGram != null)
      'manualSellingPricePerGram': manualSellingPricePerGram,
    if (useManualSellingPrice) 'useManualSellingPrice': useManualSellingPrice,
    if (propertyCategory != null) 'propertyCategory': propertyCategory,
    if (annualYieldRate != null) 'annualYieldRate': annualYieldRate,
    if (autoEstimateValue) 'autoEstimateValue': autoEstimateValue,
    if (estimateRateYearly != null) 'estimateRateYearly': estimateRateYearly,
    if (estimateDirection != null) 'estimateDirection': estimateDirection,
    if (reminderFrequency != null) 'reminderFrequency': reminderFrequency,
    if (note != null) 'note': note,
    if (totalInvestedAmount != null) 'totalInvestedAmount': totalInvestedAmount,
    if (pendingCapitalAdjustment != 0.0)
      'pendingCapitalAdjustment': pendingCapitalAdjustment,
    if (investmentPlatform != null) 'investmentPlatform': investmentPlatform,
    if (purchasePrice != null) 'purchasePrice': purchasePrice,
    if (hasExplicitPurchasePrice) 'hasExplicitPurchasePrice': true,
    if (purchaseDate != null) 'purchaseDate': purchaseDate!.toIso8601String(),
    if (lastValuationDate != null)
      'lastValuationDate': lastValuationDate!.toIso8601String(),
    'status': status,
    if (archivedAt != null) 'archivedAt': archivedAt!.toIso8601String(),
    if (soldDate != null) 'soldDate': soldDate!.toIso8601String(),
    if (soldPrice != null) 'soldPrice': soldPrice,
    if (targetSavingsGoal != null) 'targetSavingsGoal': targetSavingsGoal,
    if (targetDate != null) 'targetDate': targetDate!.toIso8601String(),
    if (savingsGoalId != null) 'savingsGoalId': savingsGoalId,
    if (legacySavingsAccountId != null)
      'legacySavingsAccountId': legacySavingsAccountId,
    if (linkedCertificatesBalance != 0.0)
      'linkedCertificatesBalance': linkedCertificatesBalance,
    if (linkedCertificates.isNotEmpty)
      'linkedCertificates': linkedCertificates.map((c) => c.toJson()).toList(),
    if (linkedGoldBalance != 0.0)
      'linkedGoldBalance': linkedGoldBalance,
    if (linkedGoldAccounts.isNotEmpty)
      'linkedGoldAccounts': linkedGoldAccounts.map((g) => g.toJson()).toList(),
      if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
  };

  factory AccountItem.fromJson(Map<String, dynamic> json) {
    final isMainFlag = (json['isMain'] ?? json['IsMain']) as bool? ?? false;
    final accountType = (json['type'] ?? json['Type']) as String? ?? 'bank';
    final fallbackDefaultIcon =
        (isMainFlag || accountType.toLowerCase() == 'cash')
        ? Icons.account_balance_wallet_rounded
        : Icons.account_balance_rounded;
    final codePoint =
        (json['icon'] as num?)?.toInt() ??
        (json['Icon'] as num?)?.toInt() ??
        (json['iconCode'] as num?)?.toInt() ??
        (json['IconCode'] as num?)?.toInt() ??
        fallbackDefaultIcon.codePoint;
    IconData resolvedIcon = fallbackDefaultIcon;
    bool foundIcon = false;
    for (final icon in kAvailableAccountIcons) {
      if (icon.codePoint == codePoint) {
        resolvedIcon = icon;
        foundIcon = true;
        break;
      }
    }
    if (!foundIcon) {
      for (final appIcon in kAppIconItems) {
        if (appIcon.icon.codePoint == codePoint) {
          resolvedIcon = appIcon.icon;
          break;
        }
      }
    }

    List<String>? cards;
    final rawCards = json['cardNumbers'] ?? json['CardNumbers'];
    final rawCardsJson = json['cardNumbersJson'] ?? json['CardNumbersJson'];
    if (rawCards is List) {
      cards = rawCards.map((e) => e.toString()).toList();
    } else if (rawCardsJson is String && rawCardsJson.isNotEmpty) {
      try {
        final decoded = rawCardsJson
            .replaceAll('[', '')
            .replaceAll(']', '')
            .replaceAll('"', '');
        cards = decoded
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();
      } catch (_) {}
    }

    return AccountItem(
      id: (json['id'] ?? json['Id'])?.toString() ?? '',
      name: (json['name'] ?? json['Name']) as String? ?? '',
      type: (json['type'] ?? json['Type']) as String? ?? 'bank',
      balance:
          ((json['balance'] ?? json['Balance']) as num?)?.toDouble() ?? 0.0,
      income: ((json['income'] ?? json['Income']) as num?)?.toDouble() ?? 0.0,
      expense:
          ((json['expense'] ?? json['Expense']) as num?)?.toDouble() ?? 0.0,
      icon: resolvedIcon,
      isAll: (json['isAll'] ?? json['IsAll']) as bool? ?? false,
      isMain: (json['isMain'] ?? json['IsMain']) as bool? ?? false,
      accountNumber:
          (json['accountNumber'] ?? json['AccountNumber']) as String?,
      currency: (json['currency'] ?? json['Currency']) as String? ?? 'EGP',
      bankName:
          (json['bankName'] ??
                  json['BankName'] ??
                  json['institutionNameAr'] ??
                  json['InstitutionNameAr'] ??
                  json['institutionNameEn'] ??
                  json['InstitutionNameEn'])
              as String?,
      provider:
          (json['eWalletProvider'] ??
                  json['EWalletProvider'] ??
                  json['provider'] ??
                  json['Provider'] ??
                  json['institutionId'] ??
                  json['InstitutionId'])
              as String?,
      notificationMethod: json['notificationMethod'] as String?,
      cardNumbers: cards,
      creditLimit: (json['creditLimit'] as num?)?.toDouble(),
      billingDay: json['billingDay'] as int?,
      dueDay: json['dueDay'] as int?,
      minPaymentPercentage: (json['minPaymentPercentage'] as num?)?.toDouble(),
      creditBalanceConfirmed: json['creditBalanceConfirmed'] as bool? ?? true,
      defaultPaymentAccountId:
          (json['defaultPaymentAccountId'] as num?)?.toInt(),
      availableBalance: (json['availableBalance'] as num?)?.toDouble(),
      excludeFromTotal: json['excludeFromTotal'] as bool? ?? false,
      receiveAtmWithdrawals: json['receiveAtmWithdrawals'] as bool? ?? false,
      autoAddInstapayFee: json['autoAddInstapayFee'] as bool? ?? false,
      metalKarat: json['metalKarat'] as String?,
      metalWeightGrams: (json['metalWeightGrams'] as num?)?.toDouble(),
      metalPurchasePricePerGram: (json['metalPurchasePricePerGram'] as num?)
          ?.toDouble(),
      metalPurchaseDate: json['metalPurchaseDate'] != null
          ? DateTime.tryParse(json['metalPurchaseDate'] as String)
          : null,
      metalCurrentPricePerGram: (json['metalCurrentPricePerGram'] as num?)
          ?.toDouble(),
      autoUpdateMetalPrice: json['autoUpdateMetalPrice'] as bool? ?? true,
      initialFinancialAccountId:
          (json['initialFinancialAccountId'] ??
                  json['InitialFinancialAccountId'])
              ?.toString(),
      manualSellingPricePerGram: (json['manualSellingPricePerGram'] as num?)
          ?.toDouble(),
      useManualSellingPrice: json['useManualSellingPrice'] as bool? ?? false,
      propertyCategory:
          (json['propertyCategory'] ?? json['PropertyCategory']) as String?,
      annualYieldRate:
          ((json['annualYieldRate'] ?? json['AnnualYieldRate']) as num?)
              ?.toDouble(),
      autoEstimateValue:
          (json['autoEstimateValue'] ?? json['AutoEstimateValue']) as bool? ??
          false,
      estimateRateYearly:
          ((json['estimateRateYearly'] ?? json['EstimateRateYearly']) as num?)
              ?.toDouble(),
      estimateDirection:
          (json['estimateDirection'] ?? json['EstimateDirection']) as String?,
      reminderFrequency:
          (json['reminderFrequency'] ?? json['ReminderFrequency']) as String?,
      note: (json['note'] ?? json['Note']) as String?,
      totalInvestedAmount:
          ((json['totalInvestedAmount'] ?? json['TotalInvestedAmount']) as num?)
              ?.toDouble(),
      pendingCapitalAdjustment:
          ((json['pendingCapitalAdjustment'] ??
                      json['PendingCapitalAdjustment'])
                  as num?)
              ?.toDouble() ??
          0.0,
      investmentPlatform:
          (json['investmentPlatform'] ?? json['InvestmentPlatform']) as String?,
      purchasePrice: ((json['purchasePrice'] ?? json['PurchasePrice']) as num?)
          ?.toDouble(),
      hasExplicitPurchasePrice:
          (json['hasExplicitPurchasePrice'] ?? json['HasExplicitPurchasePrice'])
              as bool? ??
          false,
      purchaseDate: json['purchaseDate'] != null || json['PurchaseDate'] != null
          ? DateTime.tryParse(
              (json['purchaseDate'] ?? json['PurchaseDate']).toString(),
            )
          : null,
      lastValuationDate:
          json['lastValuationDate'] != null || json['LastValuationDate'] != null
          ? DateTime.tryParse(
              (json['lastValuationDate'] ?? json['LastValuationDate'])
                  .toString(),
            )
          : null,
      status:
          ((json['status'] ?? json['Status']) as String?)?.toLowerCase() ??
          'active',
      archivedAt: json['archivedAt'] != null || json['ArchivedAt'] != null
          ? DateTime.tryParse(
              (json['archivedAt'] ?? json['ArchivedAt']).toString(),
            )?.toLocal()
          : null,
      soldDate: json['soldDate'] != null || json['SoldDate'] != null
          ? DateTime.tryParse(
              (json['soldDate'] ?? json['SoldDate']).toString(),
            )?.toLocal()
          : null,
      soldPrice: ((json['soldPrice'] ?? json['SoldPrice']) as num?)?.toDouble(),
      certificatePayoutFrequency: json['certificatePayoutFrequency'] as String?,
      certificateDepositAccountId:
          (json['certificateDepositAccountId'] as num?)?.toInt(),
      certificateAutoAddIncome:
          json['certificateAutoAddIncome'] as bool? ?? false,
      certificateSubscriptionActive:
          json['certificateSubscriptionActive'] as bool? ?? false,
      certificateNextPayoutDate: json['certificateNextPayoutDate'] != null
          ? DateTime.tryParse(json['certificateNextPayoutDate'].toString())
          : null,
      certificateMaturityDate: json['certificateMaturityDate'] != null
          ? DateTime.tryParse(json['certificateMaturityDate'].toString())
          : null,
      certificateMaturityAcknowledged:
          json['certificateMaturityAcknowledged'] as bool? ?? false,
      targetSavingsGoal: (json['targetSavingsGoal'] as num?)?.toDouble() ??
          ((json['type']?.toString().toLowerCase() == 'savings' &&
                  json['accountNumber'] != null)
              ? double.tryParse(
                  json['accountNumber'].toString().trim().replaceAll(',', ''),
                )
              : null),
      targetDate: json['targetDate'] != null
          ? DateTime.tryParse(json['targetDate'].toString())
          : null,
      savingsGoalId: (json['savingsGoalId'] as num?)?.toInt(),
      legacySavingsAccountId:
          (json['legacySavingsAccountId'] as num?)?.toInt(),
      linkedCertificatesBalance:
          (json['linkedCertificatesBalance'] as num?)?.toDouble() ?? 0.0,
      linkedCertificates: (json['linkedCertificates'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(GoalLinkedCertificateItem.fromJson)
          .toList(),
      linkedGoldBalance:
          (json['linkedGoldBalance'] as num?)?.toDouble() ?? 0.0,
      linkedGoldAccounts: (json['linkedGoldAccounts'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(GoalLinkedGoldItem.fromJson)
          .toList(),
      portfolioValuationStatus:
          (json['portfolioValuationStatus'] ?? 'complete').toString(),
      portfolioCashBalance: (json['portfolioCashBalance'] as num?)?.toDouble(),
      portfolioPositionsValue:
          (json['portfolioPositionsValue'] as num?)?.toDouble(),
      createdAt: (json['createdAt'] ?? json['CreatedAt']) != null
          ? DateTime.tryParse(
              (json['createdAt'] ?? json['CreatedAt']).toString(),
            )
          : null,
    );
  }
}

class GoalLinkedCertificateItem {
  final int certificateAccountId;
  final String certificateName;
  final String currency;
  final double certificatePrincipal;
  final double effectiveContribution;
  final int sharedAcrossGoalsCount;
  final bool isMatured;

  const GoalLinkedCertificateItem({
    required this.certificateAccountId,
    required this.certificateName,
    required this.currency,
    required this.certificatePrincipal,
    required this.effectiveContribution,
    this.sharedAcrossGoalsCount = 1,
    this.isMatured = false,
  });

  Map<String, dynamic> toJson() => {
    'certificateAccountId': certificateAccountId,
    'certificateName': certificateName,
    'currency': currency,
    'certificatePrincipal': certificatePrincipal,
    'effectiveContribution': effectiveContribution,
    'sharedAcrossGoalsCount': sharedAcrossGoalsCount,
    'isMatured': isMatured,
  };

  factory GoalLinkedCertificateItem.fromJson(Map<String, dynamic> json) {
    return GoalLinkedCertificateItem(
      certificateAccountId:
          (json['certificateAccountId'] as num?)?.toInt() ?? 0,
      certificateName: json['certificateName']?.toString() ?? '',
      currency: json['currency']?.toString() ?? 'EGP',
      certificatePrincipal:
          (json['certificatePrincipal'] as num?)?.toDouble() ?? 0.0,
      effectiveContribution:
          (json['effectiveContribution'] as num?)?.toDouble() ?? 0.0,
      sharedAcrossGoalsCount:
          (json['sharedAcrossGoalsCount'] as num?)?.toInt() ?? 1,
      isMatured: json['isMatured'] as bool? ?? false,
    );
  }
}

class GoalLinkedGoldItem {
  final int goldAccountId;
  final String goldAccountName;
  final String currency;
  final String? metalKarat;
  final double? metalWeightGrams;
  final double goldCurrentValue;
  final double effectiveContribution;
  final int sharedAcrossGoalsCount;

  const GoalLinkedGoldItem({
    required this.goldAccountId,
    required this.goldAccountName,
    required this.currency,
    this.metalKarat,
    this.metalWeightGrams,
    required this.goldCurrentValue,
    required this.effectiveContribution,
    this.sharedAcrossGoalsCount = 1,
  });

  Map<String, dynamic> toJson() => {
    'goldAccountId': goldAccountId,
    'goldAccountName': goldAccountName,
    'currency': currency,
    if (metalKarat != null) 'metalKarat': metalKarat,
    if (metalWeightGrams != null) 'metalWeightGrams': metalWeightGrams,
    'goldCurrentValue': goldCurrentValue,
    'effectiveContribution': effectiveContribution,
    'sharedAcrossGoalsCount': sharedAcrossGoalsCount,
  };

  factory GoalLinkedGoldItem.fromJson(Map<String, dynamic> json) {
    return GoalLinkedGoldItem(
      goldAccountId: (json['goldAccountId'] as num?)?.toInt() ?? 0,
      goldAccountName: json['goldAccountName']?.toString() ?? '',
      currency: json['currency']?.toString() ?? 'EGP',
      metalKarat: json['metalKarat']?.toString(),
      metalWeightGrams: (json['metalWeightGrams'] as num?)?.toDouble(),
      goldCurrentValue: (json['goldCurrentValue'] as num?)?.toDouble() ?? 0.0,
      effectiveContribution:
          (json['effectiveContribution'] as num?)?.toDouble() ?? 0.0,
      sharedAcrossGoalsCount:
          (json['sharedAcrossGoalsCount'] as num?)?.toInt() ?? 1,
    );
  }
}

const List<IconData> kAvailableAccountIcons = [
  // Banks & Cards
  Icons.account_balance_rounded,
  Icons.account_balance_outlined,
  Icons.credit_card_rounded,
  Icons.credit_card_outlined,
  Icons.wallet_outlined,
  Icons.wallet_rounded,
  Icons.shield_outlined,
  Icons.shield_rounded,
  Icons.lock_outline_rounded,
  Icons.lock_rounded,

  // Cash & Money
  Icons.payments_rounded,
  Icons.payments_outlined,
  Icons.account_balance_wallet_rounded,
  Icons.account_balance_wallet_outlined,
  Icons.savings_rounded,
  Icons.savings_outlined,
  Icons.monetization_on_rounded,
  Icons.attach_money_rounded,
  Icons.currency_exchange_rounded,
  Icons.receipt_long_rounded,

  // Wallets & Tech
  Icons.smartphone_rounded,
  Icons.smartphone_outlined,
  Icons.send_to_mobile_rounded,
  Icons.phone_iphone_rounded,
  Icons.phone_android_rounded,
  Icons.cell_tower_rounded,
  Icons.payment_rounded,
  Icons.qr_code_rounded,
  Icons.contactless_rounded,
  Icons.wifi_rounded,
  Icons.devices_rounded,

  // Investments & Assets
  Icons.diamond_rounded,
  Icons.diamond_outlined,
  Icons.circle_outlined,
  Icons.verified_outlined,
  Icons.card_membership_rounded,
  Icons.trending_up_rounded,
  Icons.view_in_ar_outlined,
  Icons.pie_chart_outline_rounded,
  Icons.pie_chart_rounded,
  Icons.show_chart_rounded,
  Icons.storefront_rounded,
  Icons.business_center_rounded,
  Icons.work_rounded,
  Icons.handshake_rounded,

  // Lifestyle & Goals
  Icons.home_rounded,
  Icons.apartment_rounded,
  Icons.directions_car_rounded,
  Icons.two_wheeler_rounded,
  Icons.flight_takeoff_rounded,
  Icons.shopping_bag_outlined,
  Icons.shopping_bag_rounded,
  Icons.shopping_cart_rounded,
  Icons.restaurant_rounded,
  Icons.local_cafe_rounded,
  Icons.fitness_center_rounded,
  Icons.medical_services_rounded,
  Icons.school_outlined,
  Icons.school_rounded,
  Icons.card_giftcard_rounded,
  Icons.celebration_rounded,
  Icons.sports_esports_rounded,
  Icons.movie_rounded,
  Icons.pets_rounded,
  Icons.child_care_rounded,
  Icons.lightbulb_rounded,
  Icons.local_shipping_rounded,
  Icons.spa_rounded,
  Icons.construction_rounded,
  Icons.volunteer_activism_rounded,
  Icons.family_restroom_rounded,
  Icons.stars_rounded,
  Icons.auto_awesome_rounded,
];

/// Canonical IDs for the Get Started onboarding cards in display order.
abstract final class GetStartedCardId {
  static const String recordTransaction = 'record_transaction';
  static const String setBudget = 'set_budget';
  static const String exploreInsights = 'explore_insights';
}

/// Resolves the ordered list of Get Started card IDs visible for the user's
/// current state and local dismissals.
List<String> resolveVisibleGetStartedCardIds({
  required bool hasAnyTransaction,
  required bool hasMonthlyBudget,
  required bool hasExploredInsights,
  required Set<String> dismissedCardIds,
}) {
  return [
    if (!dismissedCardIds.contains(GetStartedCardId.recordTransaction) &&
        !hasAnyTransaction)
      GetStartedCardId.recordTransaction,
    if (!dismissedCardIds.contains(GetStartedCardId.setBudget) &&
        !hasMonthlyBudget)
      GetStartedCardId.setBudget,
    if (!dismissedCardIds.contains(GetStartedCardId.exploreInsights) &&
        hasAnyTransaction &&
        !hasExploredInsights)
      GetStartedCardId.exploreInsights,
  ];
}

typedef CreditDebtSummary = CurrencyAmountSummary;

class CurrencyAmountSummary {
  final double? convertedTotal;
  final String baseCurrency;
  final Map<String, double> amountsByCurrency;
  final bool isConvertedComplete;

  const CurrencyAmountSummary({
    required this.convertedTotal,
    required this.baseCurrency,
    required this.amountsByCurrency,
    required this.isConvertedComplete,
  });

  Map<String, double> get debtsByCurrency => amountsByCurrency;
  bool get hasDebt => amountsByCurrency.values.any((v) => v > 0);
  bool get hasAmount => amountsByCurrency.isNotEmpty;
}

CurrencyAmountSummary _computeCurrencySummary({
  required Iterable<AccountItem> accounts,
  required String baseCurrency,
  required bool positiveOnly,
  Map<String, double> overrides = const {},
  Map<String, double> exchangeRatesToBase = const {},
}) {
  final normalizedBase = baseCurrency.trim().toUpperCase().isEmpty
      ? 'EGP'
      : baseCurrency.trim().toUpperCase();
  final byCurrency = <String, double>{};

  for (final acc in accounts) {
    final bal = overrides[acc.id] ?? acc.balance;
    if (positiveOnly && bal <= 0) continue;
    final curr = acc.currency.trim().toUpperCase().isEmpty
        ? normalizedBase
        : acc.currency.trim().toUpperCase();
    byCurrency[curr] = (byCurrency[curr] ?? 0.0) + bal;
  }

  if (byCurrency.isEmpty) {
    return CurrencyAmountSummary(
      convertedTotal: 0.0,
      baseCurrency: normalizedBase,
      amountsByCurrency: const {},
      isConvertedComplete: true,
    );
  }

  double totalInBase = 0.0;
  for (final entry in byCurrency.entries) {
    if (entry.key == normalizedBase) {
      totalInBase += entry.value;
    } else {
      final rate = exchangeRatesToBase[entry.key];
      if (rate == null || rate <= 0) {
        return CurrencyAmountSummary(
          convertedTotal: null,
          baseCurrency: normalizedBase,
          amountsByCurrency: Map.unmodifiable(byCurrency),
          isConvertedComplete: false,
        );
      }
      totalInBase += entry.value * rate;
    }
  }

  return CurrencyAmountSummary(
    convertedTotal: totalInBase,
    baseCurrency: normalizedBase,
    amountsByCurrency: Map.unmodifiable(byCurrency),
    isConvertedComplete: true,
  );
}

CurrencyAmountSummary computeCreditDebtSummary({
  required List<AccountItem> accounts,
  required String baseCurrency,
  Map<String, double> overrides = const {},
  Map<String, double> exchangeRatesToBase = const {},
}) {
  return _computeCurrencySummary(
    accounts: accounts.where((a) => a.isCreditCard && !a.excludeFromTotal),
    baseCurrency: baseCurrency,
    positiveOnly: true,
    overrides: overrides,
    exchangeRatesToBase: exchangeRatesToBase,
  );
}

CurrencyAmountSummary computeSpendableBalanceSummary({
  required List<AccountItem> accounts,
  required String baseCurrency,
  Map<String, double> overrides = const {},
  Map<String, double> exchangeRatesToBase = const {},
}) {
  return _computeCurrencySummary(
    accounts: accounts.where(
      (a) => a.isSpendableAccount && !a.excludeFromTotal,
    ),
    baseCurrency: baseCurrency,
    positiveOnly: false,
    overrides: overrides,
    exchangeRatesToBase: exchangeRatesToBase,
  );
}

CurrencyAmountSummary resolveAllAccountsDisplay({
  required WalletBalance? backendBalance,
  required CurrencyAmountSummary localSpendableSummary,
  required bool hasCustomAccounts,
}) {
  if (backendBalance != null) {
    if (backendBalance.isConversionComplete) {
      return CurrencyAmountSummary(
        convertedTotal: backendBalance.totalBalance,
        baseCurrency: backendBalance.baseCurrency,
        amountsByCurrency: backendBalance.balancesByCurrency,
        isConvertedComplete: true,
      );
    }

    if (hasCustomAccounts && localSpendableSummary.isConvertedComplete) {
      return localSpendableSummary;
    }

    final separated = hasCustomAccounts && localSpendableSummary.hasAmount
        ? localSpendableSummary.amountsByCurrency
        : backendBalance.balancesByCurrency;
    return CurrencyAmountSummary(
      convertedTotal: null,
      baseCurrency: backendBalance.baseCurrency,
      amountsByCurrency: separated,
      isConvertedComplete: false,
    );
  }

  return localSpendableSummary;
}

double? convertAccountAmountToBase(
  double amount, {
  required String accountCurrency,
  required String baseCurrency,
  Map<String, double> exchangeRatesToBase = const {},
  double? fallbackExchangeRate,
}) {
  final normAcc = accountCurrency.trim().toUpperCase();
  final normBase = baseCurrency.trim().toUpperCase().isEmpty
      ? 'EGP'
      : baseCurrency.trim().toUpperCase();
  if (normAcc.isEmpty || normAcc == normBase) return amount;
  final rate = exchangeRatesToBase[normAcc];
  if (rate != null && rate > 0) return amount * rate;
  if (fallbackExchangeRate != null && fallbackExchangeRate > 0) {
    return amount * fallbackExchangeRate;
  }
  return null;
}

class InvestmentsSummary {
  final List<AccountItem> sortedItems;
  final Map<String, double?> convertedBalances;
  final double convertedTotal;
  final double totalCostInBase;
  final double valueWithBasisInBase;
  final bool hasGainBasis;
  final bool hasUnconvertedItems;
  final List<String> unconvertedCurrencies;

  const InvestmentsSummary({
    required this.sortedItems,
    required this.convertedBalances,
    required this.convertedTotal,
    required this.totalCostInBase,
    required this.valueWithBasisInBase,
    required this.hasGainBasis,
    required this.hasUnconvertedItems,
    this.unconvertedCurrencies = const [],
  });

  double get totalGain => valueWithBasisInBase - totalCostInBase;
  double get totalGainPct =>
      hasGainBasis && totalCostInBase > 0 ? (totalGain / totalCostInBase) * 100 : 0.0;
}

InvestmentsSummary computeInvestmentsSummary({
  required Iterable<AccountItem> items,
  required String baseCurrency,
  Map<String, double> exchangeRatesToBase = const {},
}) {
  final convertedBalances = <String, double?>{};
  final unconverted = <String>{};
  final list = items.toList();
  double total = 0.0;
  double costWithBasis = 0.0;
  double valueWithBasis = 0.0;

  for (final item in list) {
    // Current valuation strictly requires a live market exchange rate;
    // never fall back to historical initialExchangeRate or 1:1.
    final convertedBal = convertAccountAmountToBase(
      item.balance,
      accountCurrency: item.currency,
      baseCurrency: baseCurrency,
      exchangeRatesToBase: exchangeRatesToBase,
    );
    convertedBalances[item.id] = convertedBal;
    if (convertedBal == null) {
      final normCurr = item.currency.trim().toUpperCase();
      if (normCurr.isNotEmpty) unconverted.add(normCurr);
      continue;
    }
    total += convertedBal;

    final cost = item.purchasePrice;
    if (cost != null && cost > 0) {
      // Historical purchase cost uses recorded funding rate first, then live rate.
      final normAcc = item.currency.trim().toUpperCase();
      final normBase = baseCurrency.trim().toUpperCase().isEmpty
          ? 'EGP'
          : baseCurrency.trim().toUpperCase();
      final double? convertedCost;
      if (normAcc.isEmpty || normAcc == normBase) {
        convertedCost = cost;
      } else if (item.initialExchangeRate != null &&
          item.initialExchangeRate! > 0) {
        convertedCost = cost * item.initialExchangeRate!;
      } else {
        convertedCost = convertAccountAmountToBase(
          cost,
          accountCurrency: item.currency,
          baseCurrency: baseCurrency,
          exchangeRatesToBase: exchangeRatesToBase,
        );
      }
      if (convertedCost != null) {
        costWithBasis += convertedCost;
        valueWithBasis += convertedBal;
      }
    }
  }

  list.sort((a, b) {
    final bVal = convertedBalances[b.id] ?? b.balance;
    final aVal = convertedBalances[a.id] ?? a.balance;
    return bVal.compareTo(aVal);
  });

  return InvestmentsSummary(
    sortedItems: list,
    convertedBalances: convertedBalances,
    convertedTotal: total,
    totalCostInBase: costWithBasis,
    valueWithBasisInBase: valueWithBasis,
    hasGainBasis: costWithBasis > 0,
    hasUnconvertedItems: unconverted.isNotEmpty,
    unconvertedCurrencies: unconverted.toList()..sort(),
  );
}
