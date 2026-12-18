import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:my_wallet/core/constants/currency_constants.dart';
import 'package:my_wallet/core/utils/money_formatter.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/l10n/app_localizations.dart';

class WalletHomeData extends Equatable {
  final WalletBalance balance;
  final List<WalletTransaction> recentTransactions;
  final int totalTransactionCount;

  const WalletHomeData({
    required this.balance,
    required this.recentTransactions,
    required this.totalTransactionCount,
  });

  factory WalletHomeData.fromJson(Map<String, dynamic> json) {
    return WalletHomeData(
      balance: WalletBalance.fromJson(json['balance'] as Map<String, dynamic>),
      recentTransactions: (json['recentTransactions'] as List)
          .map((e) => WalletTransaction.fromJson(e as Map<String, dynamic>))
          .toList(),
      totalTransactionCount:
          (json['totalTransactionCount'] as num?)?.toInt() ?? 0,
    );
  }

  factory WalletHomeData.fromMap(Map<String, dynamic> map) =>
      WalletHomeData.fromJson(map);

  Map<String, dynamic> toJson() => {
    'balance': balance.toJson(),
    'recentTransactions': recentTransactions.map((t) => t.toJson()).toList(),
    'totalTransactionCount': totalTransactionCount,
  };

  Map<String, dynamic> toMap() => toJson();

  @override
  List<Object?> get props => [
    balance,
    recentTransactions,
    totalTransactionCount,
  ];
}

class WalletBalance extends Equatable {
  final double totalBalance;
  final double totalDeposits;
  final double totalWithdrawals;
  final String baseCurrency;
  final String conversionStatus;
  final List<String> unconvertedCurrencies;
  final Map<String, double> balancesByCurrency;

  const WalletBalance({
    required this.totalBalance,
    required this.totalDeposits,
    required this.totalWithdrawals,
    this.baseCurrency = 'EGP',
    this.conversionStatus = 'complete',
    this.unconvertedCurrencies = const [],
    this.balancesByCurrency = const {},
  });

  bool get isConversionComplete =>
      conversionStatus.toLowerCase() == 'complete' &&
      unconvertedCurrencies.isEmpty;

  factory WalletBalance.fromJson(Map<String, dynamic> json) {
    final rawUnconverted = json['unconvertedCurrencies'];
    final unconverted = rawUnconverted is List
        ? rawUnconverted.map((e) => e.toString().toUpperCase()).toList()
        : const <String>[];

    final rawByCurrency = json['balancesByCurrency'];
    final byCurrency = <String, double>{};
    if (rawByCurrency is Map) {
      for (final entry in rawByCurrency.entries) {
        final val = entry.value;
        if (val is num) {
          byCurrency[entry.key.toString().toUpperCase()] = val.toDouble();
        }
      }
    }

    return WalletBalance(
      totalBalance: (json['totalBalance'] as num).toDouble(),
      totalDeposits: (json['totalDeposits'] as num).toDouble(),
      totalWithdrawals: (json['totalWithdrawals'] as num).toDouble(),
      baseCurrency:
          (json['baseCurrency'] as String?)?.trim().toUpperCase() ?? 'EGP',
      conversionStatus:
          (json['conversionStatus'] as String?)?.trim().toLowerCase() ??
          (unconverted.isEmpty ? 'complete' : 'partial'),
      unconvertedCurrencies: unconverted,
      balancesByCurrency: byCurrency,
    );
  }

  Map<String, dynamic> toJson() => {
    'totalBalance': totalBalance,
    'totalDeposits': totalDeposits,
    'totalWithdrawals': totalWithdrawals,
    'baseCurrency': baseCurrency,
    'conversionStatus': conversionStatus,
    'unconvertedCurrencies': unconvertedCurrencies,
    'balancesByCurrency': balancesByCurrency,
  };

  String get currencySymbol {
    final code = SharedPrefs.currency ?? 'USD';
    return currencySymbols[code] ?? '\$';
  }

  @override
  List<Object?> get props => [totalBalance, totalDeposits, totalWithdrawals];
}

class WalletTransaction extends Equatable {
  final int id;
  final String? userId;
  final String title;
  final String? description;
  final double amount;
  final DateTime transactionDate;
  final String type;
  final int? categoryId;
  final String? categoryNameAr;
  final String? categoryNameEn;
  final bool isRecurring;
  final String? recurringInterval;
  final DateTime? recurringEndDate;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final int? accountId;
  final String? accountName;
  final int? toAccountId;
  final String? toAccountName;
  final double transferFee;
  final String currency;
  final double? exchangeRate;
  final double? destinationAmount;
  final String? receiptImageUrl;
  final int? recurringBillId;
  final String? tags;

  const WalletTransaction({
    required this.id,
    this.userId,
    required this.title,
    this.description,
    required this.amount,
    required this.transactionDate,
    required this.type,
    this.categoryId,
    this.categoryNameAr,
    this.categoryNameEn,
    this.isRecurring = false,
    this.recurringInterval,
    this.recurringEndDate,
    this.createdAt,
    this.updatedAt,
    this.accountId,
    this.accountName,
    this.toAccountId,
    this.toAccountName,
    this.transferFee = 0.0,
    this.currency = 'EGP',
    this.exchangeRate,
    this.destinationAmount,
    this.receiptImageUrl,
    this.recurringBillId,
    this.tags,
  });

  factory WalletTransaction.fromJson(Map<String, dynamic> json) {
    return WalletTransaction(
      id: json['id'] is int
          ? json['id']
          : int.tryParse(json['id'].toString()) ?? 0,
      userId: json['userId']?.toString(),
      title: json['title'] ?? '',
      description: json['description'],
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      transactionDate: json['transactionDate'] != null
          ? DateTime.parse(json['transactionDate'])
          : DateTime.now(),
      type: json['type'] ?? 'Withdrawal',
      categoryId: json['categoryId'],
      categoryNameAr: json['categoryNameAr'],
      categoryNameEn: json['categoryNameEn'],
      isRecurring: json['isRecurring'] ?? false,
      recurringInterval: json['recurringInterval'],
      recurringEndDate: json['recurringEndDate'] != null
          ? DateTime.parse(json['recurringEndDate'])
          : null,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'])
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'])
          : null,
      accountId: json['accountId'],
      accountName: json['accountName'],
      toAccountId: json['toAccountId'],
      toAccountName: json['toAccountName'],
      transferFee: (json['transferFee'] as num?)?.toDouble() ?? 0.0,
      currency: json['currency'] ?? 'EGP',
      exchangeRate: (json['exchangeRate'] as num?)?.toDouble(),
      destinationAmount: (json['destinationAmount'] as num?)?.toDouble(),
      receiptImageUrl: json['receiptImageUrl'],
      recurringBillId: json['recurringBillId'],
      tags: json['tags'],
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    if (userId != null) 'userId': userId,
    'title': title,
    if (description != null) 'description': description,
    'amount': amount,
    'transactionDate': transactionDate.toIso8601String(),
    'type': type,
    if (categoryId != null) 'categoryId': categoryId,
    if (categoryNameAr != null) 'categoryNameAr': categoryNameAr,
    if (categoryNameEn != null) 'categoryNameEn': categoryNameEn,
    'isRecurring': isRecurring,
    if (recurringInterval != null) 'recurringInterval': recurringInterval,
    if (recurringEndDate != null)
      'recurringEndDate': recurringEndDate!.toIso8601String(),
    if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
    if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
    if (accountId != null) 'accountId': accountId,
    if (accountName != null) 'accountName': accountName,
    if (toAccountId != null) 'toAccountId': toAccountId,
    if (toAccountName != null) 'toAccountName': toAccountName,
    'transferFee': transferFee,
    'currency': currency,
    if (exchangeRate != null) 'exchangeRate': exchangeRate,
    if (destinationAmount != null) 'destinationAmount': destinationAmount,
    if (receiptImageUrl != null) 'receiptImageUrl': receiptImageUrl,
    if (recurringBillId != null) 'recurringBillId': recurringBillId,
    if (tags != null) 'tags': tags,
  };

  bool get isDeposit =>
      type.toLowerCase() == 'deposit' || type.toLowerCase() == 'income';
  bool get isWithdrawal =>
      type.toLowerCase() == 'withdrawal' || type.toLowerCase() == 'expense';
  bool get isTransfer => type.toLowerCase() == 'transfer';
  bool get isOpeningBalance => hasExactTag(tags, 'opening_balance');
  bool get isBalanceAdjustment =>
      isOpeningBalance || hasExactTag(tags, 'balance_adjustment');
  bool get isCreditCardRepayment =>
      isTransfer && (tags?.toLowerCase().contains('cc_repayment') ?? false);

  static const Set<String> _defaultAdjustmentTitles = {
    'initial balance',
    'رصيد افتتاحي',
    'balance adjustment',
    'تسوية رصيد',
  };

  static const Set<String> _defaultTransferTitles = {
    'transfer between accounts',
    'تحويل بين الحسابات',
    'account transfer',
    'تحويل حساب',
    'transfer',
    'تحويل',
  };

  String localizedCategoryName(AppLocalizations l10n, String languageCode) {
    if (isBalanceAdjustment) {
      return l10n.balanceAdjustmentCategory;
    }
    return languageCode == 'ar'
        ? (categoryNameAr ?? categoryNameEn ?? '')
        : (categoryNameEn ?? categoryNameAr ?? '');
  }

  bool _matchesCategoryName(String value) {
    final normalized = value.trim().toLowerCase();
    if (normalized.isEmpty) return false;
    final en = categoryNameEn?.trim().toLowerCase() ?? '';
    final ar = categoryNameAr?.trim().toLowerCase() ?? '';
    return (en.isNotEmpty && normalized == en) ||
        (ar.isNotEmpty && normalized == ar);
  }

  String localizedDisplayTitle(
    AppLocalizations l10n,
    String languageCode, {
    bool preferDescription = false,
  }) {
    final trimmedTitle = title.trim();
    if (isBalanceAdjustment) {
      if (trimmedTitle.isNotEmpty &&
          !_defaultAdjustmentTitles.contains(trimmedTitle.toLowerCase())) {
        return trimmedTitle;
      }
      return isOpeningBalance
          ? l10n.initialBalanceTitle
          : l10n.balanceAdjustmentTitle;
    }

    final raw = (preferDescription && (description?.trim().isNotEmpty ?? false))
        ? description!.trim()
        : trimmedTitle;

    if (isTransfer &&
        (raw.isEmpty || _defaultTransferTitles.contains(raw.toLowerCase()))) {
      return l10n.transferBetweenAccounts;
    }

    final catName = localizedCategoryName(l10n, languageCode);
    if (raw.isEmpty || _matchesCategoryName(raw)) {
      return catName.isNotEmpty ? catName : raw;
    }
    return raw;
  }

  bool shouldShowCategorySubtitle(
    AppLocalizations l10n,
    String languageCode, {
    bool preferDescription = false,
    bool requireDescriptionForSubtitle = false,
  }) {
    if (isBalanceAdjustment) return true;
    final catName = localizedCategoryName(l10n, languageCode).trim();
    if (catName.isEmpty) return false;
    if (requireDescriptionForSubtitle && (description?.trim().isEmpty ?? true)) {
      return false;
    }
    final raw = (preferDescription && (description?.trim().isNotEmpty ?? false))
        ? description!.trim()
        : title.trim();
    if (raw.isEmpty || _matchesCategoryName(raw)) return false;
    if (isTransfer && _defaultTransferTitles.contains(raw.toLowerCase())) {
      return false;
    }
    return true;
  }

  /// Stored card-currency units per 1 source-currency unit (e.g. 50 EGP per 1 USD).
  double get effectiveCardPerSourceRate {
    if (exchangeRate != null && exchangeRate! > 0 && exchangeRate != 1.0) {
      return 1.0 / exchangeRate!;
    }
    if (destinationAmount != null &&
        destinationAmount! > 0 &&
        amount > 0 &&
        destinationAmount != amount) {
      return destinationAmount! / amount;
    }
    return 1.0;
  }

  /// Recalculates card debt reduction from [newSourceAmount] using the stored
  /// transaction rate (rounded to 2 decimal places).
  double computeRepaymentCardAmount(double newSourceAmount) {
    if (newSourceAmount <= 0) return 0.0;
    final raw = (exchangeRate != null && exchangeRate! > 0 && exchangeRate != 1.0)
        ? (newSourceAmount / exchangeRate!)
        : (newSourceAmount * effectiveCardPerSourceRate);
    return (raw * 100).round() / 100.0;
  }

  String get formattedAmount {
    final code = SharedPrefs.currency ?? 'USD';
    final symbol = currencySymbols[code] ?? '\$';
    return '${isDeposit ? '+' : '-'}$symbol${MoneyFormatter.format(amount)}';
  }

  IconData get icon {
    final cat = (categoryNameEn ?? '').toLowerCase();
    switch (cat) {
      case 'food':
        return Icons.restaurant;
      case 'salary':
        return Icons.account_balance_wallet;
      case 'shopping':
        return Icons.shopping_bag;
      case 'transport':
      case 'transportation':
        return Icons.directions_car;
      case 'entertainment':
        return Icons.movie;
      case 'bill':
      case 'bills':
        return Icons.receipt;
      case 'health':
        return Icons.medical_services;
      case 'education':
        return Icons.school;
      default:
        return isDeposit ? Icons.arrow_downward : Icons.arrow_upward;
    }
  }

  @override
  List<Object?> get props => [
    id,
    userId,
    title,
    description,
    amount,
    transactionDate,
    type,
    categoryId,
    categoryNameAr,
    categoryNameEn,
    isRecurring,
    recurringInterval,
    recurringEndDate,
    createdAt,
    updatedAt,
    accountId,
    accountName,
    toAccountId,
    toAccountName,
    transferFee,
    currency,
    exchangeRate,
    destinationAmount,
    receiptImageUrl,
    recurringBillId,
    tags,
  ];
}

class TransactionListResponse extends Equatable {
  final List<WalletTransaction> transactions;
  final int totalCount;
  final int page;
  final int pageSize;
  final int totalPages;
  final double? totalSpent;
  final double? totalReceived;
  final List<String> unconvertedCurrencies;

  const TransactionListResponse({
    required this.transactions,
    required this.totalCount,
    required this.page,
    required this.pageSize,
    required this.totalPages,
    this.totalSpent,
    this.totalReceived,
    this.unconvertedCurrencies = const [],
  });

  factory TransactionListResponse.fromJson(Map<String, dynamic> json) {
    return TransactionListResponse(
      transactions: (json['transactions'] as List)
          .map((e) => WalletTransaction.fromJson(e))
          .toList(),
      totalCount: json['totalCount'],
      page: json['page'],
      pageSize: json['pageSize'],
      totalPages: json['totalPages'],
      totalSpent: (json['totalSpent'] as num?)?.toDouble(),
      totalReceived: (json['totalReceived'] as num?)?.toDouble(),
      unconvertedCurrencies: (json['unconvertedCurrencies'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
    );
  }

  @override
  List<Object?> get props => [
    transactions,
    totalCount,
    page,
    pageSize,
    totalPages,
    totalSpent,
    totalReceived,
    unconvertedCurrencies,
  ];
}

class WalletSummary extends Equatable {
  final double totalIncome;
  final double totalExpenses;
  final double netSavings;
  final List<CategorySummary> expensesByCategory;
  final List<CategorySummary> incomeByCategory;
  final int transactionCount;
  final String baseCurrency;
  final String conversionStatus;
  final List<String> unconvertedCurrencies;

  const WalletSummary({
    required this.totalIncome,
    required this.totalExpenses,
    required this.netSavings,
    required this.expensesByCategory,
    required this.incomeByCategory,
    required this.transactionCount,
    this.baseCurrency = 'EGP',
    this.conversionStatus = 'complete',
    this.unconvertedCurrencies = const [],
  });

  bool get hasUnconvertedCurrencies =>
      conversionStatus.toLowerCase() == 'partial' ||
      unconvertedCurrencies.isNotEmpty;

  factory WalletSummary.fromJson(Map<String, dynamic> json) {
    final rawUnconverted =
        json['unconvertedCurrencies'] ?? json['UnconvertedCurrencies'];
    final unconverted = rawUnconverted is List
        ? rawUnconverted
              .map((e) => e.toString().trim().toUpperCase())
              .where((e) => e.isNotEmpty)
              .toList()
        : const <String>[];
    return WalletSummary(
      totalIncome: (json['totalIncome'] as num?)?.toDouble() ?? 0.0,
      totalExpenses: (json['totalExpenses'] as num?)?.toDouble() ?? 0.0,
      netSavings: (json['netSavings'] as num?)?.toDouble() ?? 0.0,
      expensesByCategory: (json['expensesByCategory'] as List?)
              ?.map((e) => CategorySummary.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      incomeByCategory: (json['incomeByCategory'] as List?)
              ?.map((e) => CategorySummary.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      transactionCount: (json['transactionCount'] as num?)?.toInt() ?? 0,
      baseCurrency: (json['baseCurrency'] as String?) ?? 'EGP',
      conversionStatus: (json['conversionStatus'] as String?) ?? 'complete',
      unconvertedCurrencies: unconverted,
    );
  }

  Map<String, dynamic> toJson() => {
    'totalIncome': totalIncome,
    'totalExpenses': totalExpenses,
    'netSavings': netSavings,
    'expensesByCategory': expensesByCategory.map((e) => e.toJson()).toList(),
    'incomeByCategory': incomeByCategory.map((e) => e.toJson()).toList(),
    'transactionCount': transactionCount,
    'baseCurrency': baseCurrency,
    'conversionStatus': conversionStatus,
    'unconvertedCurrencies': unconvertedCurrencies,
  };

  @override
  List<Object?> get props => [
    totalIncome,
    totalExpenses,
    netSavings,
    expensesByCategory,
    incomeByCategory,
    transactionCount,
    baseCurrency,
    conversionStatus,
    unconvertedCurrencies,
  ];
}

class CategorySummary extends Equatable {
  final int categoryId;
  final String categoryNameAr;
  final String categoryNameEn;
  final double total;
  final double? grossTotal;
  final double? refundTotal;
  final int count;

  const CategorySummary({
    required this.categoryId,
    required this.categoryNameAr,
    required this.categoryNameEn,
    required this.total,
    this.grossTotal,
    this.refundTotal,
    required this.count,
  });

  factory CategorySummary.fromJson(Map<String, dynamic> json) {
    return CategorySummary(
      categoryId: json['categoryId'],
      categoryNameAr: json['categoryNameAr'],
      categoryNameEn: json['categoryNameEn'],
      total: (json['total'] as num).toDouble(),
      grossTotal: (json['grossTotal'] as num?)?.toDouble(),
      refundTotal: (json['refundTotal'] as num?)?.toDouble(),
      count: json['count'],
    );
  }

  Map<String, dynamic> toJson() => {
    'categoryId': categoryId,
    'categoryNameAr': categoryNameAr,
    'categoryNameEn': categoryNameEn,
    'total': total,
    if (grossTotal != null) 'grossTotal': grossTotal,
    if (refundTotal != null) 'refundTotal': refundTotal,
    'count': count,
  };

  @override
  List<Object?> get props => [
    categoryId,
    categoryNameAr,
    categoryNameEn,
    total,
    grossTotal,
    refundTotal,
    count,
  ];
}

/// Checks whether [tags] contains [expectedTag] as an exact token separated by
/// commas, semicolons, or whitespace (case-insensitive).
bool hasExactTag(String? tags, String expectedTag) {
  if (tags == null || tags.trim().isEmpty) return false;
  final target = expectedTag.trim().toLowerCase();
  if (target.isEmpty) return false;
  return tags
      .split(RegExp(r'[,;\s]+'))
      .any((token) => token.trim().toLowerCase() == target);
}

/// Returns true only when [tx] is a Deposit/Income transaction carrying an
/// explicit `refund` tag token.
bool isExplicitRefundTransaction(WalletTransaction tx) {
  final t = tx.type.toLowerCase();
  return (t == 'deposit' || t == 'income') && hasExactTag(tx.tags, 'refund');
}
