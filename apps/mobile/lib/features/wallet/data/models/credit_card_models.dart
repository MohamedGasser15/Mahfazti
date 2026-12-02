class CreditCardStatementModel {
  final int id;
  final int accountId;
  final DateTime cycleStartDate;
  final DateTime closingDate;
  final DateTime dueDate;
  final double statementAmount;
  final double paidAmount;
  final double remainingAmount;
  final String status; // paid_in_full | partially_paid | unpaid | overdue
  final String? note;

  const CreditCardStatementModel({
    required this.id,
    required this.accountId,
    required this.cycleStartDate,
    required this.closingDate,
    required this.dueDate,
    required this.statementAmount,
    required this.paidAmount,
    required this.remainingAmount,
    required this.status,
    this.note,
  });

  factory CreditCardStatementModel.fromJson(Map<String, dynamic> json) {
    return CreditCardStatementModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      accountId: (json['accountId'] as num?)?.toInt() ?? 0,
      cycleStartDate: DateTime.tryParse(json['cycleStartDate']?.toString() ?? '') ?? DateTime.now(),
      closingDate: DateTime.tryParse(json['closingDate']?.toString() ?? '') ?? DateTime.now(),
      dueDate: DateTime.tryParse(json['dueDate']?.toString() ?? '') ?? DateTime.now(),
      statementAmount: (json['statementAmount'] as num?)?.toDouble() ?? 0.0,
      paidAmount: (json['paidAmount'] as num?)?.toDouble() ?? 0.0,
      remainingAmount: (json['remainingAmount'] as num?)?.toDouble() ?? 0.0,
      status: json['status']?.toString() ?? 'unpaid',
      note: json['note']?.toString(),
    );
  }
}

class CreditCardInstallmentItemModel {
  final int id;
  final int planId;
  final int installmentNumber;
  final DateTime dueDate;
  final double amount;
  final double paidAmount;
  final double remainingAmount;
  final String status;
  final DateTime? paidDate;

  const CreditCardInstallmentItemModel({
    required this.id,
    required this.planId,
    required this.installmentNumber,
    required this.dueDate,
    required this.amount,
    this.paidAmount = 0.0,
    double? remainingAmount,
    required this.status,
    this.paidDate,
  }) : remainingAmount = remainingAmount ?? amount;

  factory CreditCardInstallmentItemModel.fromJson(Map<String, dynamic> json) {
    final amt = (json['amount'] as num?)?.toDouble() ?? 0.0;
    return CreditCardInstallmentItemModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      planId: (json['planId'] as num?)?.toInt() ?? 0,
      installmentNumber: (json['installmentNumber'] as num?)?.toInt() ?? 1,
      dueDate: DateTime.tryParse(json['dueDate']?.toString() ?? '') ?? DateTime.now(),
      amount: amt,
      paidAmount: (json['paidAmount'] as num?)?.toDouble() ?? 0.0,
      remainingAmount: (json['remainingAmount'] as num?)?.toDouble() ?? amt,
      status: json['status']?.toString() ?? 'upcoming',
      paidDate: json['paidDate'] != null
          ? DateTime.tryParse(json['paidDate'].toString())
          : null,
    );
  }
}

class CreditCardInstallmentPlanModel {
  final int id;
  final int accountId;
  final String title;
  final double totalAmount;
  final int installmentCount;
  final double monthlyAmount;
  final double interestAmount;
  final DateTime purchaseDate;
  final DateTime startDate;
  final String mode; // already_included | add_purchase
  final int? linkedPurchaseTransactionId;
  final String? note;
  final double remainingAmount;
  final int remainingCount;
  final List<CreditCardInstallmentItemModel> items;

  const CreditCardInstallmentPlanModel({
    required this.id,
    required this.accountId,
    required this.title,
    required this.totalAmount,
    required this.installmentCount,
    required this.monthlyAmount,
    required this.interestAmount,
    required this.purchaseDate,
    required this.startDate,
    required this.mode,
    this.linkedPurchaseTransactionId,
    this.note,
    required this.remainingAmount,
    required this.remainingCount,
    this.items = const [],
  });

  factory CreditCardInstallmentPlanModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List<dynamic>? ?? const [];
    return CreditCardInstallmentPlanModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      accountId: (json['accountId'] as num?)?.toInt() ?? 0,
      title: json['title']?.toString() ?? '',
      totalAmount: (json['totalAmount'] as num?)?.toDouble() ?? 0.0,
      installmentCount: (json['installmentCount'] as num?)?.toInt() ?? 1,
      monthlyAmount: (json['monthlyAmount'] as num?)?.toDouble() ?? 0.0,
      interestAmount: (json['interestAmount'] as num?)?.toDouble() ?? 0.0,
      purchaseDate: DateTime.tryParse(json['purchaseDate']?.toString() ?? '') ?? DateTime.now(),
      startDate: DateTime.tryParse(json['startDate']?.toString() ?? '') ?? DateTime.now(),
      mode: json['mode']?.toString() ?? 'already_included',
      linkedPurchaseTransactionId: (json['linkedPurchaseTransactionId'] as num?)?.toInt(),
      note: json['note']?.toString(),
      remainingAmount: (json['remainingAmount'] as num?)?.toDouble() ?? 0.0,
      remainingCount: (json['remainingCount'] as num?)?.toInt() ?? 0,
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(CreditCardInstallmentItemModel.fromJson)
          .toList(),
    );
  }
}

class CreditCardUpcomingItemModel {
  final String kind; // statement_due | installment_due
  final int accountId;
  final String accountName;
  final String currency;
  final String title;
  final double amount;
  final DateTime dueDate;
  final int? referenceId;

  const CreditCardUpcomingItemModel({
    required this.kind,
    required this.accountId,
    required this.accountName,
    required this.currency,
    required this.title,
    required this.amount,
    required this.dueDate,
    this.referenceId,
  });

  factory CreditCardUpcomingItemModel.fromJson(Map<String, dynamic> json) {
    return CreditCardUpcomingItemModel(
      kind: json['kind']?.toString() ?? 'statement_due',
      accountId: (json['accountId'] as num?)?.toInt() ?? 0,
      accountName: json['accountName']?.toString() ?? '',
      currency: json['currency']?.toString() ?? 'EGP',
      title: json['title']?.toString() ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      dueDate: DateTime.tryParse(json['dueDate']?.toString() ?? '') ?? DateTime.now(),
      referenceId: (json['referenceId'] as num?)?.toInt(),
    );
  }
}

class CreditCardDetailsModel {
  final int accountId;
  final String name;
  final String currency;
  final double creditLimit;
  final double totalYouOwe;
  final double availableCredit;
  final double creditUsed;
  final bool creditBalanceConfirmed;
  final int? billingDay;
  final int? dueDay;
  final double? minPaymentPercentage;
  final int? defaultPaymentAccountId;
  final String? defaultPaymentAccountName;
  final String? defaultPaymentAccountCurrency;
  final bool defaultPaymentAccountValid;
  final CreditCardStatementModel? currentStatement;
  final List<CreditCardStatementModel> statements;
  final double currentCyclePurchases;
  final double dueFromInstallments;
  final double futureInstallmentsTotal;
  final DateTime? nextPaymentDueDate;
  final double nextPaymentDueAmount;
  final List<CreditCardInstallmentPlanModel> installmentPlans;
  final List<CreditCardUpcomingItemModel> upcomingItems;

  const CreditCardDetailsModel({
    required this.accountId,
    required this.name,
    required this.currency,
    required this.creditLimit,
    required this.totalYouOwe,
    required this.availableCredit,
    required this.creditUsed,
    required this.creditBalanceConfirmed,
    this.billingDay,
    this.dueDay,
    this.minPaymentPercentage,
    this.defaultPaymentAccountId,
    this.defaultPaymentAccountName,
    this.defaultPaymentAccountCurrency,
    this.defaultPaymentAccountValid = false,
    this.currentStatement,
    this.statements = const [],
    required this.currentCyclePurchases,
    required this.dueFromInstallments,
    required this.futureInstallmentsTotal,
    this.nextPaymentDueDate,
    required this.nextPaymentDueAmount,
    this.installmentPlans = const [],
    this.upcomingItems = const [],
  });

  factory CreditCardDetailsModel.fromJson(Map<String, dynamic> json) {
    final rawStmts = json['statements'] as List<dynamic>? ?? const [];
    final rawPlans = json['installmentPlans'] as List<dynamic>? ?? const [];
    final rawUpcoming = json['upcomingItems'] as List<dynamic>? ?? const [];
    return CreditCardDetailsModel(
      accountId: (json['accountId'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '',
      currency: json['currency']?.toString() ?? 'EGP',
      creditLimit: (json['creditLimit'] as num?)?.toDouble() ?? 0.0,
      totalYouOwe: (json['totalYouOwe'] as num?)?.toDouble() ?? 0.0,
      availableCredit: (json['availableCredit'] as num?)?.toDouble() ?? 0.0,
      creditUsed: (json['creditUsed'] as num?)?.toDouble() ?? 0.0,
      creditBalanceConfirmed: json['creditBalanceConfirmed'] as bool? ?? true,
      billingDay: (json['billingDay'] as num?)?.toInt(),
      dueDay: (json['dueDay'] as num?)?.toInt(),
      minPaymentPercentage: (json['minPaymentPercentage'] as num?)?.toDouble(),
      defaultPaymentAccountId: (json['defaultPaymentAccountId'] as num?)?.toInt(),
      defaultPaymentAccountName: json['defaultPaymentAccountName']?.toString(),
      defaultPaymentAccountCurrency:
          json['defaultPaymentAccountCurrency']?.toString(),
      defaultPaymentAccountValid:
          json['defaultPaymentAccountValid'] as bool? ?? false,
      currentStatement: json['currentStatement'] is Map<String, dynamic>
          ? CreditCardStatementModel.fromJson(
              json['currentStatement'] as Map<String, dynamic>,
            )
          : null,
      statements: rawStmts
          .whereType<Map<String, dynamic>>()
          .map(CreditCardStatementModel.fromJson)
          .toList(),
      currentCyclePurchases:
          (json['currentCyclePurchases'] as num?)?.toDouble() ?? 0.0,
      dueFromInstallments:
          (json['dueFromInstallments'] as num?)?.toDouble() ?? 0.0,
      futureInstallmentsTotal:
          (json['futureInstallmentsTotal'] as num?)?.toDouble() ?? 0.0,
      nextPaymentDueDate: json['nextPaymentDueDate'] != null
          ? DateTime.tryParse(json['nextPaymentDueDate'].toString())
          : null,
      nextPaymentDueAmount:
          (json['nextPaymentDueAmount'] as num?)?.toDouble() ?? 0.0,
      installmentPlans: rawPlans
          .whereType<Map<String, dynamic>>()
          .map(CreditCardInstallmentPlanModel.fromJson)
          .toList(),
      upcomingItems: rawUpcoming
          .whereType<Map<String, dynamic>>()
          .map(CreditCardUpcomingItemModel.fromJson)
          .toList(),
    );
  }
}
