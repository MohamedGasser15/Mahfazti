import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';

class AssetValuePoint {
  final DateTime date;
  final double value;

  const AssetValuePoint({required this.date, required this.value});

  factory AssetValuePoint.fromJson(Map<String, dynamic> json) => AssetValuePoint(
    date: DateTime.parse((json['date'] ?? json['Date']).toString()).toLocal(),
    value: ((json['value'] ?? json['Value']) as num).toDouble(),
  );

  Map<String, dynamic> toJson() => {
    'date': date.toIso8601String(),
    'value': value,
  };
}

class AssetTransactionItem {
  final int id;
  final int accountId;
  final String type; // 'Valuation', 'Income', 'Expense', 'TopUp', 'Withdraw', 'AddCapital', 'WithdrawCapital', 'Buy', 'Sell'
  final double amount;
  final double? oldValue;
  final double exchangeRate;
  final double? financialAccountAmount;
  final String currency;
  final String? financialAccountCurrency;
  final DateTime transactionDate;
  final String title;
  final String? notes;
  final int? financialAccountId;
  final String? financialAccountName;
  final int? linkedWalletTransactionId;
  final int? linkedAssetTransactionId;
  final bool isInitialFunding;
  final bool adjustsMarketValue;
  final DateTime createdAt;

  const AssetTransactionItem({
    required this.id,
    required this.accountId,
    required this.type,
    required this.amount,
    this.oldValue,
    this.exchangeRate = 1.0,
    this.financialAccountAmount,
    this.currency = 'EGP',
    this.financialAccountCurrency,
    required this.transactionDate,
    required this.title,
    this.notes,
    this.financialAccountId,
    this.financialAccountName,
    this.linkedWalletTransactionId,
    this.linkedAssetTransactionId,
    this.isInitialFunding = false,
    this.adjustsMarketValue = false,
    required this.createdAt,
  });

  factory AssetTransactionItem.fromJson(Map<String, dynamic> json) {
    return AssetTransactionItem(
      id: (json['id'] ?? json['Id'] as num?)?.toInt() ?? 0,
      accountId: (json['accountId'] ?? json['AccountId'] as num?)?.toInt() ?? 0,
      type: (json['type'] ?? json['Type']) as String? ?? 'Valuation',
      amount: ((json['amount'] ?? json['Amount']) as num?)?.toDouble() ?? 0.0,
      oldValue: ((json['oldValue'] ?? json['OldValue']) as num?)?.toDouble(),
      exchangeRate: ((json['exchangeRate'] ?? json['ExchangeRate']) as num?)?.toDouble() ?? 1.0,
      financialAccountAmount: ((json['financialAccountAmount'] ?? json['FinancialAccountAmount']) as num?)?.toDouble(),
      currency: (json['currency'] ?? json['Currency']) as String? ?? 'EGP',
      financialAccountCurrency: (json['financialAccountCurrency'] ?? json['FinancialAccountCurrency']) as String?,
      transactionDate: json['transactionDate'] != null || json['TransactionDate'] != null
          ? DateTime.tryParse((json['transactionDate'] ?? json['TransactionDate']).toString())?.toLocal() ?? DateTime.now()
          : DateTime.now(),
      title: (json['title'] ?? json['Title']) as String? ?? '',
      notes: (json['notes'] ?? json['Notes']) as String?,
      financialAccountId: (json['financialAccountId'] ?? json['FinancialAccountId'] as num?)?.toInt(),
      financialAccountName: (json['financialAccountName'] ?? json['FinancialAccountName']) as String?,
      linkedWalletTransactionId: (json['linkedWalletTransactionId'] ?? json['LinkedWalletTransactionId'] as num?)?.toInt(),
      linkedAssetTransactionId: (json['linkedAssetTransactionId'] ?? json['LinkedAssetTransactionId'] as num?)?.toInt(),
      isInitialFunding: (json['isInitialFunding'] ?? json['IsInitialFunding']) as bool? ?? false,
      adjustsMarketValue: (json['adjustsMarketValue'] ?? json['AdjustsMarketValue']) as bool? ?? false,
      createdAt: json['createdAt'] != null || json['CreatedAt'] != null
          ? DateTime.tryParse((json['createdAt'] ?? json['CreatedAt']).toString())?.toLocal() ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'accountId': accountId,
    'type': type,
    'amount': amount,
    if (oldValue != null) 'oldValue': oldValue,
    'exchangeRate': exchangeRate,
    if (financialAccountAmount != null) 'financialAccountAmount': financialAccountAmount,
    'currency': currency,
    if (financialAccountCurrency != null) 'financialAccountCurrency': financialAccountCurrency,
    'transactionDate': transactionDate.toIso8601String(),
    'title': title,
    if (notes != null) 'notes': notes,
    if (financialAccountId != null) 'financialAccountId': financialAccountId,
    if (financialAccountName != null) 'financialAccountName': financialAccountName,
    if (linkedWalletTransactionId != null) 'linkedWalletTransactionId': linkedWalletTransactionId,
    if (linkedAssetTransactionId != null) 'linkedAssetTransactionId': linkedAssetTransactionId,
    if (isInitialFunding) 'isInitialFunding': true,
    if (adjustsMarketValue) 'adjustsMarketValue': true,
    'createdAt': createdAt.toIso8601String(),
  };
}

class AssetAccountDetailsModel {
  final AccountItem account;
  final double currentValue;
  final double? estimatedValue;
  final DateTime? lastValuationDate;
  final double? purchasePrice;
  final DateTime? purchaseDate;
  final double totalInvestedCapital;
  final double totalRevenues;
  final double totalExpenses;
  final double netOperatingProfit;
  final double valueDifference;
  final bool hasReliableCostBasis;
  final double? realizedProfitLoss;
  final double? soldPrice;
  final DateTime? soldDate;
  final double? saleProceedsAmount;
  final String? saleProceedsCurrency;
  final double? saleExchangeRate;
  final String? saleFinancialAccountName;
  final List<AssetTransactionItem> transactions;
  final List<AssetValuePoint> valueHistory;

  const AssetAccountDetailsModel({
    required this.account,
    required this.currentValue,
    this.estimatedValue,
    this.lastValuationDate,
    this.purchasePrice,
    this.purchaseDate,
    required this.totalInvestedCapital,
    required this.totalRevenues,
    required this.totalExpenses,
    required this.netOperatingProfit,
    required this.valueDifference,
    this.hasReliableCostBasis = true,
    this.realizedProfitLoss,
    this.soldPrice,
    this.soldDate,
    this.saleProceedsAmount,
    this.saleProceedsCurrency,
    this.saleExchangeRate,
    this.saleFinancialAccountName,
    required this.transactions,
    this.valueHistory = const [],
  });

  factory AssetAccountDetailsModel.fromJson(Map<String, dynamic> json) {
    final rawAccount = json['account'] ?? json['Account'];
    AccountItem parsedAccount;
    if (rawAccount is Map<String, dynamic>) {
      parsedAccount = AccountItem.fromJson(rawAccount);
    } else {
      parsedAccount = AccountItem.fromJson(json);
    }

    final rawTxList = json['transactions'] ?? json['Transactions'];
    final rawHistory = json['valueHistory'] ?? json['ValueHistory'];
    final history = <AssetValuePoint>[];
    if (rawHistory is List) {
      for (final item in rawHistory) {
        if (item is Map<String, dynamic>) {
          history.add(AssetValuePoint.fromJson(item));
        }
      }
    }
    final List<AssetTransactionItem> txList = [];
    if (rawTxList is List) {
      for (final item in rawTxList) {
        if (item is Map<String, dynamic>) {
          txList.add(AssetTransactionItem.fromJson(item));
        }
      }
    }

    final pPrice = ((json['purchasePrice'] ?? json['PurchasePrice']) as num?)?.toDouble() ?? parsedAccount.purchasePrice;
    final totInvested = ((json['totalInvestedCapital'] ?? json['TotalInvestedCapital']) as num?)?.toDouble() ?? 0.0;
    final rawReliable = json['hasReliableCostBasis'] ?? json['HasReliableCostBasis'];
    final hasReliable = rawReliable is bool
        ? rawReliable
        : ((pPrice != null && pPrice > 0) || totInvested > 0);

    return AssetAccountDetailsModel(
      account: parsedAccount,
      currentValue: ((json['currentValue'] ?? json['CurrentValue']) as num?)?.toDouble() ?? parsedAccount.balance,
      estimatedValue: ((json['estimatedValue'] ?? json['EstimatedValue']) as num?)?.toDouble(),
      lastValuationDate: json['lastValuationDate'] != null || json['LastValuationDate'] != null
          ? DateTime.tryParse((json['lastValuationDate'] ?? json['LastValuationDate']).toString())?.toLocal()
          : parsedAccount.lastValuationDate,
      purchasePrice: pPrice,
      purchaseDate: json['purchaseDate'] != null || json['PurchaseDate'] != null
          ? DateTime.tryParse((json['purchaseDate'] ?? json['PurchaseDate']).toString())?.toLocal()
          : parsedAccount.purchaseDate,
      totalInvestedCapital: totInvested,
      totalRevenues: ((json['totalRevenues'] ?? json['TotalRevenues']) as num?)?.toDouble() ?? 0.0,
      totalExpenses: ((json['totalExpenses'] ?? json['TotalExpenses']) as num?)?.toDouble() ?? 0.0,
      netOperatingProfit: ((json['netOperatingProfit'] ?? json['NetOperatingProfit']) as num?)?.toDouble() ?? 0.0,
      valueDifference: ((json['valueDifference'] ?? json['ValueDifference']) as num?)?.toDouble() ?? 0.0,
      hasReliableCostBasis: hasReliable,
      realizedProfitLoss: ((json['realizedProfitLoss'] ?? json['RealizedProfitLoss']) as num?)?.toDouble(),
      soldPrice: ((json['soldPrice'] ?? json['SoldPrice']) as num?)?.toDouble() ?? parsedAccount.soldPrice,
      soldDate: json['soldDate'] != null || json['SoldDate'] != null
          ? DateTime.tryParse((json['soldDate'] ?? json['SoldDate']).toString())?.toLocal()
          : parsedAccount.soldDate,
      saleProceedsAmount: ((json['saleProceedsAmount'] ?? json['SaleProceedsAmount']) as num?)?.toDouble(),
      saleProceedsCurrency: (json['saleProceedsCurrency'] ?? json['SaleProceedsCurrency']) as String?,
      saleExchangeRate: ((json['saleExchangeRate'] ?? json['SaleExchangeRate']) as num?)?.toDouble(),
      saleFinancialAccountName: (json['saleFinancialAccountName'] ?? json['SaleFinancialAccountName']) as String?,
      transactions: txList,
      valueHistory: history,
    );
  }

  Map<String, dynamic> toJson() => {
    'account': account.toJson(),
    'currentValue': currentValue,
    if (estimatedValue != null) 'estimatedValue': estimatedValue,
    if (lastValuationDate != null) 'lastValuationDate': lastValuationDate!.toIso8601String(),
    if (purchasePrice != null) 'purchasePrice': purchasePrice,
    if (purchaseDate != null) 'purchaseDate': purchaseDate!.toIso8601String(),
    'totalInvestedCapital': totalInvestedCapital,
    'totalRevenues': totalRevenues,
    'totalExpenses': totalExpenses,
    'netOperatingProfit': netOperatingProfit,
    'valueDifference': valueDifference,
    'hasReliableCostBasis': hasReliableCostBasis,
    if (realizedProfitLoss != null) 'realizedProfitLoss': realizedProfitLoss,
    if (soldPrice != null) 'soldPrice': soldPrice,
    if (soldDate != null) 'soldDate': soldDate!.toIso8601String(),
    if (saleProceedsAmount != null) 'saleProceedsAmount': saleProceedsAmount,
    if (saleProceedsCurrency != null) 'saleProceedsCurrency': saleProceedsCurrency,
    if (saleExchangeRate != null) 'saleExchangeRate': saleExchangeRate,
    if (saleFinancialAccountName != null) 'saleFinancialAccountName': saleFinancialAccountName,
    'transactions': transactions.map((t) => t.toJson()).toList(),
    'valueHistory': valueHistory.map((p) => p.toJson()).toList(),
  };
}
