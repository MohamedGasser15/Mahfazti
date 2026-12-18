import 'dart:convert';
import 'dart:math' as math;
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:my_wallet/core/constants/api_constants.dart';
import 'package:my_wallet/core/constants/app_constants.dart';
import 'package:my_wallet/core/data/data_scope.dart';
import 'package:my_wallet/core/data/request_coordinator.dart';
import 'package:my_wallet/core/data/resource_state.dart';
import 'package:my_wallet/core/data/shared_data_layer.dart';
import 'package:my_wallet/core/services/api_service.dart';
import 'package:my_wallet/core/services/wallet_cache_service.dart';
import 'package:my_wallet/core/services/wallet_data_sync_service.dart';
import 'package:my_wallet/core/utils/api_error_handler.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/data/models/asset_models.dart';
import 'package:my_wallet/features/wallet/data/models/metal_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/certificate_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/savings_goal_repository.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';

class TotalWealthSummaryModel {
  const TotalWealthSummaryModel({
    required this.netWorth,
    required this.totalLiquidBalance,
    required this.totalAssetsValue,
    required this.totalDebtsAndCredit,
    required this.baseCurrency,
    required this.accountsCount,
    this.conversionStatus = 'complete',
    this.unconvertedCurrencies = const [],
  });

  final double netWorth;
  final double totalLiquidBalance;
  final double totalAssetsValue;
  final double totalDebtsAndCredit;
  final String baseCurrency;
  final int accountsCount;
  final String conversionStatus;
  final List<String> unconvertedCurrencies;

  bool get isPartial =>
      conversionStatus.toLowerCase() == 'partial' ||
      unconvertedCurrencies.isNotEmpty;

  factory TotalWealthSummaryModel.fromJson(Map<String, dynamic> json) {
    final rawUnconverted =
        json['unconvertedCurrencies'] ?? json['UnconvertedCurrencies'];
    final unconverted = rawUnconverted is List
        ? rawUnconverted
              .map((e) => e.toString().trim().toUpperCase())
              .where((e) => e.isNotEmpty)
              .toList()
        : const <String>[];
    return TotalWealthSummaryModel(
      netWorth: ((json['netWorth'] ?? json['NetWorth']) as num?)?.toDouble() ?? 0.0,
      totalLiquidBalance:
          ((json['totalLiquidBalance'] ?? json['TotalLiquidBalance']) as num?)
              ?.toDouble() ??
          0.0,
      totalAssetsValue:
          ((json['totalAssetsValue'] ?? json['TotalAssetsValue']) as num?)
              ?.toDouble() ??
          0.0,
      totalDebtsAndCredit:
          ((json['totalDebtsAndCredit'] ?? json['TotalDebtsAndCredit']) as num?)
              ?.toDouble() ??
          0.0,
      baseCurrency:
          ((json['baseCurrency'] ?? json['BaseCurrency']) as String?)
              ?.trim()
              .toUpperCase() ??
          'EGP',
      accountsCount:
          ((json['accountsCount'] ?? json['AccountsCount']) as num?)?.toInt() ??
          0,
      conversionStatus:
          ((json['conversionStatus'] ?? json['ConversionStatus']) as String?)
              ?.trim()
              .toLowerCase() ??
          (unconverted.isEmpty ? 'complete' : 'partial'),
      unconvertedCurrencies: unconverted,
    );
  }

  Map<String, dynamic> toJson() => {
    'netWorth': netWorth,
    'totalLiquidBalance': totalLiquidBalance,
    'totalAssetsValue': totalAssetsValue,
    'totalDebtsAndCredit': totalDebtsAndCredit,
    'baseCurrency': baseCurrency,
    'accountsCount': accountsCount,
    'conversionStatus': conversionStatus,
    'unconvertedCurrencies': unconvertedCurrencies,
  };
}

class WealthHistoryPointModel {
  const WealthHistoryPointModel({
    required this.date,
    required this.netWorth,
    required this.totalLiquidBalance,
    required this.totalAssetsValue,
    required this.totalDebtsAndCredit,
    this.isPartial = false,
    this.coverageSource = 'ledger',
    this.unconvertedCurrencies = const [],
  });

  final DateTime date;
  final double netWorth;
  final double totalLiquidBalance;
  final double totalAssetsValue;
  final double totalDebtsAndCredit;
  final bool isPartial;
  final String coverageSource;
  final List<String> unconvertedCurrencies;

  double get totalAssets => totalLiquidBalance + totalAssetsValue;

  static final RegExp _calendarDatePattern = RegExp(
    r'^(\d{4})-(\d{2})-(\d{2})',
  );

  /// Parses a calendar date (`YYYY-MM-DD...`) without timezone day shifting or
  /// silently falling back to `DateTime.now()`.
  static DateTime parseCalendarDate(dynamic raw) {
    if (raw is DateTime) {
      return DateTime(raw.year, raw.month, raw.day);
    }
    final text = raw?.toString().trim() ?? '';
    if (text.isEmpty) {
      throw const FormatException('Missing wealth history point date');
    }
    final match = _calendarDatePattern.firstMatch(text);
    if (match != null) {
      final year = int.parse(match.group(1)!);
      final month = int.parse(match.group(2)!);
      final day = int.parse(match.group(3)!);
      final candidate = DateTime(year, month, day);
      if (candidate.year == year &&
          candidate.month == month &&
          candidate.day == day) {
        return candidate;
      }
    }
    final parsed = DateTime.tryParse(text);
    if (parsed == null) {
      throw FormatException('Invalid wealth history point date: $text');
    }
    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  factory WealthHistoryPointModel.fromJson(Map<String, dynamic> json) {
    final rawUnconverted =
        json['unconvertedCurrencies'] ?? json['UnconvertedCurrencies'];
    final unconverted = rawUnconverted is List
        ? rawUnconverted
              .map((e) => e.toString().trim().toUpperCase())
              .where((e) => e.isNotEmpty)
              .toList()
        : const <String>[];
    final rawDate = json['date'] ?? json['Date'];
    return WealthHistoryPointModel(
      date: parseCalendarDate(rawDate),
      netWorth:
          ((json['netWorth'] ?? json['NetWorth']) as num?)?.toDouble() ?? 0.0,
      totalLiquidBalance:
          ((json['totalLiquidBalance'] ?? json['TotalLiquidBalance']) as num?)
              ?.toDouble() ??
          0.0,
      totalAssetsValue:
          ((json['totalAssetsValue'] ?? json['TotalAssetsValue']) as num?)
              ?.toDouble() ??
          0.0,
      totalDebtsAndCredit:
          ((json['totalDebtsAndCredit'] ?? json['TotalDebtsAndCredit']) as num?)
              ?.toDouble() ??
          0.0,
      isPartial: (json['isPartial'] ?? json['IsPartial']) == true,
      coverageSource:
          (json['coverageSource'] ?? json['CoverageSource'] ?? 'ledger')
              .toString(),
      unconvertedCurrencies: unconverted,
    );
  }

  Map<String, dynamic> toJson() => {
    'date':
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}',
    'netWorth': netWorth,
    'totalLiquidBalance': totalLiquidBalance,
    'totalAssetsValue': totalAssetsValue,
    'totalDebtsAndCredit': totalDebtsAndCredit,
    'isPartial': isPartial,
    'coverageSource': coverageSource,
    'unconvertedCurrencies': unconvertedCurrencies,
  };
}

class WealthHistoryModel {
  const WealthHistoryModel({
    required this.range,
    required this.baseCurrency,
    this.fromDate,
    this.toDate,
    this.hasHistory = false,
    this.isPartialHistory = false,
    this.partialReasonCodes = const [],
    this.unconvertedCurrencies = const [],
    this.points = const [],
  });

  final String range;
  final String baseCurrency;
  final DateTime? fromDate;
  final DateTime? toDate;
  final bool hasHistory;
  final bool isPartialHistory;
  final List<String> partialReasonCodes;
  final List<String> unconvertedCurrencies;
  final List<WealthHistoryPointModel> points;

  factory WealthHistoryModel.fromJson(Map<String, dynamic> json) {
    final rawPoints = json['points'] ?? json['Points'];
    final rawReasons =
        json['partialReasonCodes'] ?? json['PartialReasonCodes'];
    final rawUnconverted =
        json['unconvertedCurrencies'] ?? json['UnconvertedCurrencies'];
    return WealthHistoryModel(
      range: (json['range'] ?? json['Range'] ?? '1M').toString(),
      baseCurrency:
          (json['baseCurrency'] ?? json['BaseCurrency'] ?? 'EGP').toString(),
      fromDate: json['fromDate'] != null || json['FromDate'] != null
          ? DateTime.tryParse(
              (json['fromDate'] ?? json['FromDate']).toString(),
            )?.toLocal()
          : null,
      toDate: json['toDate'] != null || json['ToDate'] != null
          ? DateTime.tryParse(
              (json['toDate'] ?? json['ToDate']).toString(),
            )?.toLocal()
          : null,
      hasHistory: (json['hasHistory'] ?? json['HasHistory']) == true,
      isPartialHistory:
          (json['isPartialHistory'] ?? json['IsPartialHistory']) == true,
      partialReasonCodes: rawReasons is List
          ? rawReasons.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
          : const <String>[],
      unconvertedCurrencies: rawUnconverted is List
          ? rawUnconverted
                .map((e) => e.toString().trim().toUpperCase())
                .where((e) => e.isNotEmpty)
                .toList()
          : const <String>[],
      points: rawPoints is List
          ? rawPoints
                .whereType<Map<String, dynamic>>()
                .map(WealthHistoryPointModel.fromJson)
                .toList()
          : const <WealthHistoryPointModel>[],
    );
  }

  Map<String, dynamic> toJson() => {
    'range': range,
    'baseCurrency': baseCurrency,
    if (fromDate != null) 'fromDate': fromDate!.toIso8601String(),
    if (toDate != null) 'toDate': toDate!.toIso8601String(),
    'hasHistory': hasHistory,
    'isPartialHistory': isPartialHistory,
    'partialReasonCodes': partialReasonCodes,
    'unconvertedCurrencies': unconvertedCurrencies,
    'points': points.map((p) => p.toJson()).toList(),
  };
}

class AccountRepository {
  final ApiService _apiService = ApiService();
  final SharedDataLayer _dataLayer;

  AccountRepository({SharedDataLayer? dataLayer})
    : _dataLayer = dataLayer ?? SharedDataLayer.instance;

  DataScope metalDetailsScope(String accountId, {String? displayCurrency}) {
    final currency =
        (displayCurrency ??
                SharedPrefs.currency ??
                SharedPrefs.currencyNotifier.value)
            .trim()
            .toUpperCase();
    return DataScope(
      userScope: WalletCacheService.resolveCurrentUserScope(),
      resource: 'metal_details',
      accountId: accountId,
      displayCurrency: currency,
    );
  }

  DataScope assetDetailsScope(String accountId, {String? displayCurrency}) {
    final currency =
        (displayCurrency ??
                SharedPrefs.currency ??
                SharedPrefs.currencyNotifier.value)
            .trim()
            .toUpperCase();
    return DataScope(
      userScope: WalletCacheService.resolveCurrentUserScope(),
      resource: 'asset_details',
      accountId: accountId,
      displayCurrency: currency,
    );
  }

  Stream<ResourceState<MetalAccountDetailsModel>> loadMetalAccountDetailsSwr(
    String accountId, {
    String? displayCurrency,
    RequestPriority priority = RequestPriority.high,
    bool forceRefresh = false,
  }) async* {
    if (_useMock) {
      yield ResourceState<MetalAccountDetailsModel>.empty(isRefreshing: true);
      try {
        final data = await getMetalAccountDetails(accountId);
        yield ResourceState<MetalAccountDetailsModel>(
          data: data,
          freshness: ResourceFreshness.liveFresh,
          isRefreshing: false,
          isOffline: false,
          completeness: CacheCompleteness.complete,
          updatedAt: DateTime.now().toUtc(),
        );
      } catch (e) {
        yield ResourceState<MetalAccountDetailsModel>.empty(
          isRefreshing: false,
          isOffline: NetworkErrorClassifier.isOfflineError(e),
          error: e,
        );
      }
      return;
    }

    final scope = metalDetailsScope(accountId, displayCurrency: displayCurrency);
    yield* _dataLayer
        .loadAndRefresh<Map<String, dynamic>>(
          scope: scope,
          priority: priority,
          forceRefresh: forceRefresh,
          fetcher: () => _fetchMetalDetailsRaw(accountId),
          decoder: (m) => m,
          encoder: (m) => m,
        )
        .map(
          (state) => ResourceState<MetalAccountDetailsModel>(
            data: state.data != null
                ? MetalAccountDetailsModel.fromJson(state.data!)
                : null,
            freshness: state.freshness,
            isRefreshing: state.isRefreshing,
            isOffline: state.isOffline,
            completeness: state.completeness,
            updatedAt: state.updatedAt,
            error: state.error,
            missingFields: state.missingFields,
          ),
        );
  }

  Stream<ResourceState<AssetAccountDetailsModel>> loadAssetAccountDetailsSwr(
    String accountId, {
    String? displayCurrency,
    RequestPriority priority = RequestPriority.high,
    bool forceRefresh = false,
  }) async* {
    if (_useMock) {
      yield ResourceState<AssetAccountDetailsModel>.empty(isRefreshing: true);
      try {
        final data = await _getLocalAssetDetails(accountId);
        yield ResourceState<AssetAccountDetailsModel>(
          data: data,
          freshness: ResourceFreshness.liveFresh,
          isRefreshing: false,
          isOffline: false,
          completeness: CacheCompleteness.complete,
          updatedAt: DateTime.now().toUtc(),
        );
      } catch (e) {
        yield ResourceState<AssetAccountDetailsModel>.empty(
          isRefreshing: false,
          isOffline: NetworkErrorClassifier.isOfflineError(e),
          error: e,
        );
      }
      return;
    }

    final scope = assetDetailsScope(accountId, displayCurrency: displayCurrency);
    yield* _dataLayer
        .loadAndRefresh<Map<String, dynamic>>(
          scope: scope,
          priority: priority,
          forceRefresh: forceRefresh,
          fetcher: () => _fetchAssetDetailsRaw(accountId),
          decoder: (m) => m,
          encoder: (m) => m,
        )
        .map(
          (state) => ResourceState<AssetAccountDetailsModel>(
            data: state.data != null
                ? AssetAccountDetailsModel.fromJson(state.data!)
                : null,
            freshness: state.freshness,
            isRefreshing: state.isRefreshing,
            isOffline: state.isOffline,
            completeness: state.completeness,
            updatedAt: state.updatedAt,
            error: state.error,
            missingFields: state.missingFields,
          ),
        );
  }

  Future<void> _invalidateDetailAfterMutation(
    String resource,
    String accountId,
  ) async {
    await _dataLayer.invalidation.invalidateAfterDetailMutation(
      userScope: WalletCacheService.resolveCurrentUserScope(),
      resource: resource,
      accountId: accountId,
    );
    WalletDataSyncService.notifyDataChanged();
  }

  static const String _customAccountsStorageKey = 'wallet_custom_accounts';
  static const String _accountsOrderStorageKey = 'wallet_accounts_display_order';
  static int _localTxCounter = 0;

  static Future<List<String>> getAccountOrder() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(WalletCacheService.scopedAccountKey(_accountsOrderStorageKey)) ?? const [];
  }

  static Future<void> saveAccountOrder(List<String> orderedIds) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(WalletCacheService.scopedAccountKey(_accountsOrderStorageKey), orderedIds);
  }

  static Future<void> clearAccountOrder() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(WalletCacheService.scopedAccountKey(_accountsOrderStorageKey));
  }

  static Future<List<AccountItem>> applyAccountOrder(
    List<AccountItem> accounts,
  ) async {
    if (accounts.length <= 1) return accounts;
    final orderedIds = await getAccountOrder();
    if (orderedIds.isEmpty) return accounts;
    final rank = <String, int>{};
    for (var i = 0; i < orderedIds.length; i++) {
      rank[orderedIds[i]] = i;
    }
    final indexed = accounts.asMap().entries.toList();
    indexed.sort((a, b) {
      final ra = rank[a.value.id];
      final rb = rank[b.value.id];
      if (ra != null && rb != null) return ra.compareTo(rb);
      if (ra != null) return -1;
      if (rb != null) return 1;
      return a.key.compareTo(b.key);
    });
    return indexed.map((e) => e.value).toList();
  }

  bool get _useMock =>
      (AppConstants.useMockBackend || AppConstants.isTestingEnvironment) &&
      !_apiService.hasTestingDio;

  Future<List<AccountItem>> getAccounts({bool includeArchived = false}) async {
    final result = await getAccountsWithSource(
      includeArchived: includeArchived,
    );
    return result.accounts;
  }

  Future<({List<AccountItem> accounts, bool isFromCache})>
  getAccountsWithSource({bool includeArchived = false}) async {
    final requestScope = WalletCacheService.resolveCurrentUserScope();
    if (_useMock) {
      final all = await _loadLocalAccounts(userScope: requestScope);
      final filtered = includeArchived
          ? all
          : all.where((a) => !a.isArchived).toList();
      return (accounts: await applyAccountOrder(filtered), isFromCache: true);
    }

    try {
      final response = await _apiService.get(
        ApiEndpoints.accounts,
        queryParams: includeArchived ? {'includeArchived': true} : null,
        requiresAuth: true,
      );

      final dynamic raw = response.data;
      final List list = raw is List
          ? raw
          : (raw is Map && raw['data'] is List
                ? raw['data']
                : (raw is Map && raw['accounts'] is List
                      ? raw['accounts']
                      : []));
      final local = await _loadLocalAccounts(userScope: requestScope);
      final accounts = list.map((e) {
        final item = AccountItem.fromJson(e as Map<String, dynamic>);
        final existing = local.cast<AccountItem?>().firstWhere(
          (loc) => loc?.id == item.id,
          orElse: () => null,
        );
        return item.copyWith(
          provider: (item.provider != null && item.provider!.isNotEmpty)
              ? item.provider
              : existing?.provider,
          bankName: (item.bankName != null && item.bankName!.isNotEmpty)
              ? item.bankName
              : existing?.bankName,
        );
      }).toList();

      if (includeArchived) {
        await _cacheLocalAccounts(accounts, userScope: requestScope);
      } else {
        final preservedArchived = local
            .where((a) => a.isArchived && !accounts.any((act) => act.id == a.id))
            .toList();
        await _cacheLocalAccounts([...accounts, ...preservedArchived], userScope: requestScope);
      }
      return (accounts: await applyAccountOrder(accounts), isFromCache: false);
    } on DioException catch (e) {
      debugPrint(
        'Error getting accounts from API: ${e.message}. Using cache fallback.',
      );
      final local = await _loadLocalAccounts(userScope: requestScope);
      if (local.isNotEmpty) {
        final filtered = includeArchived
            ? local
            : local.where((a) => !a.isArchived).toList();
        return (
          accounts: await applyAccountOrder(filtered),
          isFromCache: true,
        );
      }
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    } catch (e) {
      debugPrint('Fallback to local accounts: $e');
      final all = await _loadLocalAccounts(userScope: requestScope);
      final filtered = includeArchived
          ? all
          : all.where((a) => !a.isArchived).toList();
      return (accounts: await applyAccountOrder(filtered), isFromCache: true);
    }
  }

  Future<AccountItem> createAccount(AccountItem account) async {
    if (_useMock) {
      final list = await _loadLocalAccounts();
      final makeMain = list.isEmpty || account.isMain;
      var normalized = makeMain ? account.copyWith(isMain: true) : account;
      final prefs = await SharedPreferences.getInstance();
      AssetTransactionItem? initialTx;

      if (normalized.isAsset) {
        final hasExplicit =
            normalized.purchasePrice != null && normalized.purchasePrice! > 0;
        normalized = normalized.copyWith(
          hasExplicitPurchasePrice: hasExplicit,
        );

        if (normalized.initialFinancialAccountId != null) {
          if (!hasExplicit) {
            throw Exception(
              'A positive purchase amount is required when paying from a financial wallet.',
            );
          }
          final finIndex = list.indexWhere(
            (a) => a.id == normalized.initialFinancialAccountId,
          );
          if (finIndex < 0) {
            throw Exception('Selected financial account not found.');
          }
          final finAcc = list[finIndex];
          if (finAcc.isArchived) {
            throw Exception('Selected financial account is archived or inactive.');
          }
          if (!finAcc.isLiquidPaymentAccount) {
            throw Exception(
              'Initial funding account must be a liquid financial account.',
            );
          }
          final assetCurr = normalized.currency.trim().toUpperCase();
          final finCurr = finAcc.currency.trim().toUpperCase();
          final double rate;
          if (normalized.initialExchangeRate != null &&
              normalized.initialExchangeRate! > 0) {
            rate = normalized.initialExchangeRate!;
          } else if (assetCurr == finCurr) {
            rate = 1.0;
          } else {
            throw Exception(
              'Exchange rate between $assetCurr and $finCurr is unavailable.',
            );
          }
          final deductAmount = double.parse(
            (normalized.purchasePrice! * rate).toStringAsFixed(2),
          );
          if (deductAmount <= 0) {
            throw Exception('Converted funding amount must be greater than zero.');
          }
          list[finIndex] = finAcc.copyWith(
            balance: finAcc.balance - deductAmount,
          );

          final cat = normalized.propertyCategory?.toLowerCase();
          final txType = cat == 'fund'
              ? 'TopUp'
              : (cat == 'business' ? 'AddCapital' : 'Buy');
          final txTitle = cat == 'fund'
              ? 'إيداع افتتاحي - ${normalized.name}'
              : (cat == 'business'
                    ? 'رأس مال افتتاحي - ${normalized.name}'
                    : 'شراء ${normalized.name}');

          initialTx = AssetTransactionItem(
            id: DateTime.now().microsecondsSinceEpoch + (++_localTxCounter),
            accountId: int.tryParse(normalized.id) ?? 0,
            type: txType,
            amount: normalized.purchasePrice!,
            exchangeRate: rate,
            financialAccountAmount: deductAmount,
            currency: normalized.currency,
            financialAccountCurrency: finCurr,
            transactionDate: normalized.purchaseDate ?? DateTime.now(),
            title: txTitle,
            notes: 'تم الخصم من ${finAcc.name}',
            financialAccountId: int.tryParse(finAcc.id),
            financialAccountName: finAcc.name,
            isInitialFunding: true,
            createdAt: DateTime.now(),
          );
        } else if (normalized.balance > 0) {
          initialTx = AssetTransactionItem(
            id: DateTime.now().microsecondsSinceEpoch + (++_localTxCounter),
            accountId: int.tryParse(normalized.id) ?? 0,
            type: 'Valuation',
            amount: normalized.balance,
            currency: normalized.currency,
            transactionDate: normalized.lastValuationDate ?? DateTime.now(),
            title: 'تقييم افتتاحي',
            notes: hasExplicit
                ? 'أصل مملوك مسبقًا بتكلفة شراء مسجلة'
                : 'أصل مملوك مسبقًا (قيمة تقديرية)',
            createdAt: DateTime.now(),
          );
        }
      }
      if (makeMain) {
        for (var i = 0; i < list.length; i++) {
          list[i] = list[i].copyWith(isMain: false);
        }
      }
      list.add(normalized);
      await _cacheLocalAccounts(list);
      if (initialTx != null) {
        await prefs.setString(
          'local_asset_txs_${normalized.id}',
          jsonEncode([initialTx.toJson()]),
        );
      }
      WalletDataSyncService.notifyDataChanged();
      return normalized;
    }

    try {
      if (account.type == 'savings') {
        final createdGoal = await SavingsGoalRepository().createGoal(
          name: account.name,
          currency: account.currency,
          targetAmount: account.targetSavingsGoal ?? 0.0,
          initialContributedAmount: account.balance,
          targetDate: account.targetDate,
        );
        WalletDataSyncService.notifyDataChanged();
        return createdGoal.toGoalAccountItem().copyWith(icon: account.icon);
      }

      if (account.type == 'certificate' &&
          account.certificateDepositAccountId != null) {
        final createdCert = await CertificateRepository().createCertificate(
          name: account.name,
          institutionId: account.provider,
          currency: account.currency,
          principalAmount: account.balance,
          annualYieldRate: account.annualYieldRate ?? 0.0,
          startDate: account.purchaseDate ?? DateTime.now(),
          firstPayoutDate: account.certificateNextPayoutDate,
          maturityDate: account.certificateMaturityDate,
          payoutFrequency: account.certificatePayoutFrequency ?? 'monthly',
          depositAccountId: account.certificateDepositAccountId!,
          autoAddIncome: account.certificateAutoAddIncome,
          fundingSource: account.initialFinancialAccountId != null
              ? 'from_account'
              : 'already_in_bank',
          sourceAccountId: int.tryParse(account.initialFinancialAccountId ?? ''),
          exchangeRate: account.initialExchangeRate,
          note: account.note,
        );
        final certItem = AccountItem(
          id: createdCert.accountId.toString(),
          name: createdCert.name,
          type: 'certificate',
          balance: createdCert.principalAmount,
          icon: account.icon,
          currency: createdCert.currency,
          provider: createdCert.institutionId,
          annualYieldRate: createdCert.annualYieldRate,
          purchaseDate: createdCert.startedDate,
          certificatePayoutFrequency: createdCert.payoutFrequency,
          certificateDepositAccountId: createdCert.depositAccountId,
          certificateAutoAddIncome: createdCert.autoAddIncome,
          certificateSubscriptionActive: createdCert.subscriptionActive,
          certificateNextPayoutDate: createdCert.nextExpectedDate,
          note: createdCert.note,
        );
        WalletDataSyncService.notifyDataChanged();
        return certItem;
      }

      final normType = account.type.toLowerCase().replaceAll(RegExp(r'[-_ ]'), '');
      final isEWallet = normType == 'ewallet' || normType == 'wallet';
      final body = <String, dynamic>{
        'name': account.name,
        'type': isEWallet ? 'ewallet' : account.type,
        'currency': account.currency,
        'balance': account.balance,
        'institutionId': isEWallet ? null : account.provider,
        'eWalletProvider': isEWallet ? account.provider : null,
        'accountNumber': account.accountNumber,
        'iconCode': account.icon.codePoint,
        'isMain': account.isMain,
        'excludeFromTotal': account.excludeFromTotal,
        'notificationMethod': account.notificationMethod,
        'cardNumbersJson': account.cardNumbers != null
            ? jsonEncode(account.cardNumbers)
            : null,
        'receiveAtmWithdrawals': account.receiveAtmWithdrawals,
        'creditLimit': account.creditLimit,
        'billingDay': account.billingDay,
        'dueDay': account.dueDay,
        'minPaymentPercentage': account.minPaymentPercentage,
        'defaultPaymentAccountId': account.defaultPaymentAccountId,
        'autoAddInstapayFee': account.autoAddInstapayFee,
        'metalKarat': account.metalKarat,
        'metalWeightGrams': account.metalWeightGrams,
        'metalPurchasePricePerGram': account.metalPurchasePricePerGram,
        'metalPurchaseDate': account.metalPurchaseDate?.toIso8601String(),
        'autoUpdateMetalPrice': account.autoUpdateMetalPrice,
        'initialFinancialAccountId': int.tryParse(account.initialFinancialAccountId ?? '') ??
            account.initialFinancialAccountId,
        'manualSellingPricePerGram': account.manualSellingPricePerGram,
        'useManualSellingPrice': account.useManualSellingPrice,
        'propertyCategory': account.propertyCategory,
        'investmentPlatform': account.investmentPlatform,
        'totalInvestedAmount': account.totalInvestedAmount,
        if (account.purchasePrice != null) 'purchasePrice': account.purchasePrice,
        if (account.hasExplicitPurchasePrice) 'hasExplicitPurchasePrice': true,
        if (account.purchaseDate != null)
          'purchaseDate': account.purchaseDate!.toIso8601String(),
        if (account.lastValuationDate != null)
          'lastValuationDate': account.lastValuationDate!.toIso8601String(),
        if (account.initialExchangeRate != null &&
            account.initialExchangeRate! > 0)
          'exchangeRate': account.initialExchangeRate,
        'annualYieldRate': account.annualYieldRate,
        'autoEstimateValue': account.autoEstimateValue,
        'estimateRateYearly': account.estimateRateYearly,
        'estimateDirection': account.estimateDirection,
        'reminderFrequency': account.reminderFrequency,
        if (account.targetSavingsGoal != null)
          'targetSavingsGoal': account.targetSavingsGoal,
        'note': account.note,
      };

      final response = await _apiService.post(
        ApiEndpoints.accounts,
        body,
        requiresAuth: true,
      );

      final created = AccountItem.fromJson(
        response.data as Map<String, dynamic>,
      );

      // Update local cache
      final list = await _loadLocalAccounts();
      if (created.isMain) {
        for (var i = 0; i < list.length; i++) {
          list[i] = list[i].copyWith(isMain: false);
        }
      }
      if (created.isLiquidPaymentAccount &&
          account.initialFinancialAccountId != null) {
        final sourceIndex = list.indexWhere(
          (item) => item.id == account.initialFinancialAccountId,
        );
        if (sourceIndex >= 0) {
          final source = list[sourceIndex];
          list[sourceIndex] = source.copyWith(
            balance: source.balance - created.balance,
          );
        }
      }
      list.add(created);
      await _cacheLocalAccounts(list);

      WalletDataSyncService.notifyDataChanged();
      return created;
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    } catch (e) {
      throw Exception('Failed to create account: $e');
    }
  }

  Future<AccountItem> updateAccount(
    AccountItem account, {
    String? adjustmentSourceAccountId,
  }) async {
    final requestScope = WalletCacheService.resolveCurrentUserScope();
    final intId = int.tryParse(account.id);
    if (_useMock || intId == null) {
      final list = await _loadLocalAccounts(userScope: requestScope);
      final wasMain = list.any((item) => item.id == account.id && item.isMain);
      final saved = account.copyWith(isMain: account.isMain || wasMain);
      if (saved.isMain) {
        for (var i = 0; i < list.length; i++) {
          if (list[i].id != saved.id) {
            list[i] = list[i].copyWith(isMain: false);
          }
        }
      }
      final idx = list.indexWhere((a) => a.id == saved.id);
      if (idx >= 0) {
        list[idx] = saved;
        await _cacheLocalAccounts(list, userScope: requestScope);
      }
      WalletDataSyncService.notifyDataChanged();
      return saved;
    }

    try {
      if (account.type == 'savings') {
        final goalRepo = SavingsGoalRepository();
        final allGoals = await goalRepo.getGoals();
        final parsedId = int.tryParse(account.id);
        final matchedGoal = allGoals.where((g) =>
            g.id == parsedId || g.legacySavingsAccountId == parsedId).toList();
        if (matchedGoal.isNotEmpty) {
          final updatedGoal = await goalRepo.updateGoal(
            id: matchedGoal.first.id,
            name: account.name,
            targetAmount: account.targetSavingsGoal ?? 0.0,
          );
          WalletDataSyncService.notifyDataChanged();
          return AccountItem(
            id: account.id,
            name: updatedGoal.name,
            type: 'savings',
            balance: updatedGoal.totalContributedAmount,
            icon: account.icon,
            currency: updatedGoal.currency,
            targetSavingsGoal: updatedGoal.targetAmount > 0
                ? updatedGoal.targetAmount
                : null,
            linkedCertificatesBalance: updatedGoal.linkedCertificatesBalance,
            linkedCertificates: updatedGoal.linkedCertificates,
          );
        }
      }

      if (account.type == 'certificate' &&
          account.certificateDepositAccountId != null) {
        final createdCert = await CertificateRepository().createCertificate(
          name: account.name,
          institutionId: account.provider,
          currency: account.currency,
          principalAmount: account.balance,
          annualYieldRate: account.annualYieldRate ?? 0.0,
          startDate: account.purchaseDate ?? DateTime.now(),
          firstPayoutDate: account.certificateNextPayoutDate,
          maturityDate: account.certificateMaturityDate,
          payoutFrequency: account.certificatePayoutFrequency ?? 'monthly',
          depositAccountId: account.certificateDepositAccountId!,
          autoAddIncome: account.certificateAutoAddIncome,
          fundingSource: account.initialFinancialAccountId != null
              ? 'from_account'
              : 'already_in_bank',
          sourceAccountId: int.tryParse(account.initialFinancialAccountId ?? ''),
          exchangeRate: account.initialExchangeRate,
          note: account.note,
        );
        final certItem = AccountItem(
          id: createdCert.accountId.toString(),
          name: createdCert.name,
          type: 'certificate',
          balance: createdCert.principalAmount,
          icon: account.icon,
          currency: createdCert.currency,
          provider: createdCert.institutionId,
          annualYieldRate: createdCert.annualYieldRate,
          purchaseDate: createdCert.startedDate,
          certificatePayoutFrequency: createdCert.payoutFrequency,
          certificateDepositAccountId: createdCert.depositAccountId,
          certificateAutoAddIncome: createdCert.autoAddIncome,
          certificateSubscriptionActive: createdCert.subscriptionActive,
          certificateNextPayoutDate: createdCert.nextExpectedDate,
          note: createdCert.note,
        );
        WalletDataSyncService.notifyDataChanged();
        return certItem;
      }

      final normType = account.type.toLowerCase().replaceAll(RegExp(r'[-_ ]'), '');
      final isEWallet = normType == 'ewallet' || normType == 'wallet';
      final body = <String, dynamic>{
        'name': account.name,
        'type': isEWallet ? 'ewallet' : account.type,
        'currency': account.currency,
        'balance': account.balance,
        'institutionId': isEWallet ? null : account.provider,
        'eWalletProvider': isEWallet ? account.provider : null,
        'accountNumber': account.accountNumber,
        'iconCode': account.icon.codePoint,
        'isMain': account.isMain,
        'excludeFromTotal': account.excludeFromTotal,
        'notificationMethod': account.notificationMethod,
        'cardNumbersJson': account.cardNumbers != null
            ? jsonEncode(account.cardNumbers)
            : null,
        'receiveAtmWithdrawals': account.receiveAtmWithdrawals,
        'creditLimit': account.creditLimit,
        'billingDay': account.billingDay,
        'dueDay': account.dueDay,
        'minPaymentPercentage': account.minPaymentPercentage,
        'defaultPaymentAccountId': account.defaultPaymentAccountId,
        'autoAddInstapayFee': account.autoAddInstapayFee,
        'metalKarat': account.metalKarat,
        'metalWeightGrams': account.metalWeightGrams,
        'metalPurchasePricePerGram': account.metalPurchasePricePerGram,
        'metalPurchaseDate': account.metalPurchaseDate?.toIso8601String(),
        'autoUpdateMetalPrice': account.autoUpdateMetalPrice,
        'initialFinancialAccountId': account.isLiquidPaymentAccount
            ? int.tryParse(adjustmentSourceAccountId ?? '')
            : account.initialFinancialAccountId,
        'manualSellingPricePerGram': account.manualSellingPricePerGram,
        'useManualSellingPrice': account.useManualSellingPrice,
        'propertyCategory': account.propertyCategory,
        'investmentPlatform': account.investmentPlatform,
        'totalInvestedAmount': account.totalInvestedAmount,
        'annualYieldRate': account.annualYieldRate,
        'autoEstimateValue': account.autoEstimateValue,
        'estimateRateYearly': account.estimateRateYearly,
        'estimateDirection': account.estimateDirection,
        'reminderFrequency': account.reminderFrequency,
        if (account.targetSavingsGoal != null)
          'targetSavingsGoal': account.targetSavingsGoal,
        'note': account.note,
      };

      final response = await _apiService.put(
        '${ApiEndpoints.accounts}/$intId',
        body,
        requiresAuth: true,
      );

      final dynamic raw = response.data;
      final map = raw is Map<String, dynamic>
          ? (raw['data'] is Map<String, dynamic>
              ? raw['data'] as Map<String, dynamic>
              : raw)
          : <String, dynamic>{};
      final fromApi = map.isNotEmpty ? AccountItem.fromJson(map) : account;
      final updated = account.copyWith(
        name: fromApi.name.isNotEmpty ? fromApi.name : account.name,
        type: fromApi.type.isNotEmpty ? fromApi.type : account.type,
        balance: fromApi.balance,
        currency: fromApi.currency.isNotEmpty ? fromApi.currency : account.currency,
        bankName: fromApi.bankName ?? account.bankName,
        provider: fromApi.provider ?? account.provider,
        icon: fromApi.icon,
        isMain: fromApi.isMain,
      );

      final list = await _loadLocalAccounts(userScope: requestScope);
      if (updated.isMain) {
        for (var i = 0; i < list.length; i++) {
          if (list[i].id != updated.id) {
            list[i] = list[i].copyWith(isMain: false);
          }
        }
      }
      final idx = list.indexWhere((a) => a.id == account.id);
      if (idx >= 0) {
        list[idx] = updated;
        await _cacheLocalAccounts(list, userScope: requestScope);
      }

      try {
        final prefs = await SharedPreferences.getInstance();
        final accountKey = WalletCacheService.scopedAccountKey(_customAccountsStorageKey, userScope: requestScope);
        final customStr = prefs.getString(accountKey);
        if (customStr != null) {
          final decoded = jsonDecode(customStr);
          if (decoded is List) {
            final customList = decoded
                .whereType<Map<String, dynamic>>()
                .map(AccountItem.fromJson)
                .toList();
            final cIdx = customList.indexWhere((a) => a.id == updated.id);
            if (cIdx >= 0) {
              customList[cIdx] = updated;
              if (updated.isMain) {
                for (var i = 0; i < customList.length; i++) {
                  if (i != cIdx) {
                    customList[i] = customList[i].copyWith(isMain: false);
                  }
                }
              }
              await prefs.setString(
                accountKey,
                jsonEncode(customList.map((a) => a.toJson()).toList()),
              );
            }
          }
        }
      } catch (_) {}

      await _invalidateDetailAfterMutation(
        updated.isMetal
            ? 'metal_details'
            : updated.isAsset
            ? 'asset_details'
            : updated.isCreditCard
            ? 'credit_card_details'
            : updated.isCertificate
            ? 'certificate_details'
            : 'account_details',
        updated.id,
      );
      return updated;
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    } catch (e) {
      throw Exception('Failed to update account: $e');
    }
  }

  Future<bool> deleteAccount(String id) async {
    final intId = int.tryParse(id);
    if (_useMock || intId == null) {
      final list = await _loadLocalAccounts();
      if (list.any((account) => account.id == id && account.isMain)) {
        throw Exception('The default account cannot be deleted.');
      }
      list.removeWhere((a) => a.id == id);
      await _cacheLocalAccounts(list);
      WalletDataSyncService.notifyDataChanged();
      return true;
    }

    try {
      final cachedAccounts = await _loadLocalAccounts();
      if (cachedAccounts.any((account) => account.id == id && account.isMain)) {
        throw Exception('The default account cannot be deleted.');
      }
      await _apiService.delete(
        '${ApiEndpoints.accounts}/$intId',
        requiresAuth: true,
      );

      final list = await _loadLocalAccounts();
      list.removeWhere((a) => a.id == id);
      await _cacheLocalAccounts(list);

      await _invalidateDetailAfterMutation('account_details', id);
      return true;
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    } catch (e) {
      throw Exception('Failed to delete account: $e');
    }
  }

  Future<List<MetalValuationPoint>> getMetalValuationHistory(
    String accountId, String range,
  ) async {
    if (_useMock) return const [];
    final response = await _apiService.get(
      ApiEndpoints.metalHistory(accountId, range),
      requiresAuth: true,
    );
    return (response.data as List)
        .map((item) => MetalValuationPoint.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<double?> getHistoricalMetalPricePerGram({
    required String metalType,
    required String karat,
    required String currency,
    required DateTime date,
  }) async {
    if (_useMock) return null;
    final response = await _apiService.get(
      ApiEndpoints.metalHistoricalPrice(metalType, karat, currency, date),
      requiresAuth: true,
    );
    if (response.statusCode == 204 || response.data == null) return null;
    final data = response.data as Map<String, dynamic>;
    return (data['pricePerGram'] as num?)?.toDouble();
  }

  Future<MetalAccountDetailsModel> getMetalAccountDetails(String accountId) async {
    if (_useMock) {
      final prefs = await SharedPreferences.getInstance();
      final cachedStr = prefs.getString('metal_details_$accountId');
      if (cachedStr != null && cachedStr.isNotEmpty) {
        return MetalAccountDetailsModel.fromJson(
          jsonDecode(cachedStr) as Map<String, dynamic>,
        );
      }
    }

    final scope = metalDetailsScope(accountId);
    try {
      final raw = await _dataLayer.fetchCoordinated<Map<String, dynamic>>(
        dedupKey: scope.dedupKey,
        priority: RequestPriority.high,
        fetcher: () => _fetchMetalDetailsRaw(accountId),
      );
      return MetalAccountDetailsModel.fromJson(raw);
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<Map<String, dynamic>> _fetchMetalDetailsRaw(String accountId) async {
    try {
      final response = await _apiService.get(
        ApiEndpoints.metalDetails(accountId),
        requiresAuth: true,
      );
      final raw = Map<String, dynamic>.from(
        response.data as Map<String, dynamic>,
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('metal_details_$accountId', jsonEncode(raw));
      return raw;
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    } catch (e) {
      throw Exception('Failed to load metal details: $e');
    }
  }

  Future<MetalTransactionItem> addMetalTransaction(
    String accountId,
    Map<String, dynamic> data,
  ) async {
    if (_useMock) {
      final item = MetalTransactionItem(
        id: ++_localTxCounter,
        accountId: int.tryParse(accountId) ?? 0,
        type: data['type'] ?? 'Buy',
        karat: data['karat'] ?? '21',
        weightGrams: (data['weightGrams'] as num?)?.toDouble() ?? 0.0,
        pricePerGram: (data['pricePerGram'] as num?)?.toDouble() ?? 0.0,
        totalAmount: (data['totalAmount'] as num?)?.toDouble() ?? 0.0,
        currency: data['currency'] ?? 'EGP',
        financialAccountId: data['financialAccountId'],
        transactionDate: DateTime.tryParse(data['transactionDate'] ?? '') ?? DateTime.now(),
        notes: data['notes'],
      );
      WalletDataSyncService.notifyDataChanged();
      return item;
    }

    try {
      final response = await _apiService.post(
        ApiEndpoints.metalTransactions(accountId),
        data,
        requiresAuth: true,
      );
      final item = MetalTransactionItem.fromJson(
        response.data as Map<String, dynamic>,
      );
      try {
        await getAccounts();
      } catch (_) {}
      await _invalidateDetailAfterMutation('metal_details', accountId);
      return item;
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    } catch (e) {
      throw Exception('Failed to add metal transaction: $e');
    }
  }

  Future<bool> deleteMetalTransaction(String accountId, int transactionId) async {
    if (_useMock) {
      WalletDataSyncService.notifyDataChanged();
      return true;
    }

    try {
      await _apiService.delete(
        ApiEndpoints.metalTransactionDelete(accountId, transactionId),
        requiresAuth: true,
      );
      try {
        await getAccounts();
      } catch (_) {}
      await _invalidateDetailAfterMutation('metal_details', accountId);
      return true;
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    } catch (e) {
      throw Exception('Failed to delete metal transaction: $e');
    }
  }

  Future<void> updateMetalSettings(
    String accountId,
    Map<String, dynamic> data,
  ) async {
    if (_useMock) {
      WalletDataSyncService.notifyDataChanged();
      return;
    }

    try {
      await _apiService.put(
        ApiEndpoints.metalSettings(accountId),
        data,
        requiresAuth: true,
      );
      try {
        await getAccounts();
      } catch (_) {}
      await _invalidateDetailAfterMutation('metal_details', accountId);
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    } catch (e) {
      throw Exception('Failed to update metal settings: $e');
    }
  }

  Future<MetalQuotesModel?> getMetalLiveQuotes({String currency = 'EGP'}) async {
    if (_useMock) {
      final prefs = await SharedPreferences.getInstance();
      final cachedStr = prefs.getString('metal_quotes_$currency');
      if (cachedStr != null && cachedStr.isNotEmpty) {
        return MetalQuotesModel.fromJson(
          jsonDecode(cachedStr) as Map<String, dynamic>,
        );
      }
      return null;
    }

    try {
      final response = await _apiService.get(
        '${ApiEndpoints.metalQuotes}?currency=$currency',
        requiresAuth: true,
      );
      return MetalQuotesModel.fromJson(
        response.data as Map<String, dynamic>,
      );
    } catch (e) {
      debugPrint('Error getting metal quotes: $e');
      return null;
    }
  }

  // ==========================================
  // ASSETS REPOSITORY METHODS
  // ==========================================

  Future<AssetAccountDetailsModel> getAssetAccountDetails(String accountId) async {
    if (_useMock) {
      return _getLocalAssetDetails(accountId);
    }

    final scope = assetDetailsScope(accountId);
    final raw = await _dataLayer.fetchCoordinated<Map<String, dynamic>>(
      dedupKey: scope.dedupKey,
      priority: RequestPriority.high,
      fetcher: () => _fetchAssetDetailsRaw(accountId),
    );
    return AssetAccountDetailsModel.fromJson(raw);
  }

  Future<Map<String, dynamic>> _fetchAssetDetailsRaw(String accountId) async {
    try {
      final response = await _apiService.get(
        ApiEndpoints.assetDetails(accountId),
        requiresAuth: true,
      );
      final raw = Map<String, dynamic>.from(
        response.data as Map<String, dynamic>,
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('asset_details_$accountId', jsonEncode(raw));
      return raw;
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    } catch (e) {
      throw Exception('Failed to load asset details: $e');
    }
  }

  Future<TotalWealthSummaryModel?> getTotalWealthSummary() async {
    if (_useMock) return null;
    try {
      final response = await _apiService.get(
        ApiEndpoints.wealthSummary,
        requiresAuth: true,
      );
      final data = response.data;
      if (data is Map<String, dynamic>) {
        return TotalWealthSummaryModel.fromJson(data);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<WealthHistoryModel> getWealthHistory({String range = '1M'}) async {
    if (_useMock) {
      return WealthHistoryModel(range: range, baseCurrency: 'EGP');
    }
    final response = await _apiService.get(
      ApiEndpoints.wealthHistory(range),
      requiresAuth: true,
    );
    final data = response.data;
    if (data is Map<String, dynamic>) {
      return WealthHistoryModel.fromJson(data);
    }
    throw Exception('Invalid wealth history response');
  }

  Future<double?> getExchangeRate(String fromCurrency, String toCurrency) async {
    final from = fromCurrency.trim().toUpperCase();
    final to = toCurrency.trim().toUpperCase();
    if (from.isEmpty || to.isEmpty) return null;
    if (from == to) return 1.0;
    if (_useMock) return null;

    try {
      final response = await _apiService.get(
        ApiEndpoints.exchangeRate(from, to),
        requiresAuth: true,
      );
      final data = response.data;
      if (data is Map<String, dynamic>) {
        final rate = (data['rate'] ?? data['Rate']) as num?;
        if (rate != null && rate > 0) {
          return rate.toDouble();
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<AssetTransactionItem> addAssetTransaction(
    String accountId,
    Map<String, dynamic> data,
  ) async {
    if (_useMock) {
      return _addLocalAssetTransaction(accountId, data);
    }

    try {
      final response = await _apiService.post(
        ApiEndpoints.assetTransactions(accountId),
        data,
        requiresAuth: true,
      );
      final item = AssetTransactionItem.fromJson(
        response.data as Map<String, dynamic>,
      );
      try {
        await getAccounts();
      } catch (_) {}
      await _invalidateDetailAfterMutation('asset_details', accountId);
      return item;
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    } catch (e) {
      throw Exception('Failed to add asset transaction: $e');
    }
  }

  Future<bool> deleteAssetTransaction(String accountId, int transactionId) async {
    if (_useMock) {
      return _deleteLocalAssetTransaction(accountId, transactionId);
    }

    try {
      await _apiService.delete(
        ApiEndpoints.assetTransactionDelete(accountId, transactionId),
        requiresAuth: true,
      );
      try {
        await getAccounts();
      } catch (_) {}
      await _invalidateDetailAfterMutation('asset_details', accountId);
      return true;
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    } catch (e) {
      throw Exception('Failed to delete asset transaction: $e');
    }
  }

  Future<bool> deleteAssetWithOption(
    String accountId,
    String option, {
    String? targetFinancialAccountId,
    double? exchangeRate,
    double? expectedAssetValue,
    double? expectedExchangeRate,
  }) async {
    if (_useMock) {
      return _deleteLocalAssetWithOption(
        accountId,
        option,
        targetFinancialAccountId,
        exchangeRate: exchangeRate,
        expectedAssetValue: expectedAssetValue,
        expectedExchangeRate: expectedExchangeRate,
      );
    }

    try {
      await _apiService.post(
        ApiEndpoints.assetDeleteWithOption(accountId),
        {
          'option': option,
          if (targetFinancialAccountId != null)
            'targetFinancialAccountId': int.tryParse(targetFinancialAccountId) ?? targetFinancialAccountId,
          if (exchangeRate != null && exchangeRate > 0)
            'exchangeRate': exchangeRate,
          if (expectedAssetValue != null)
            'expectedAssetValue': expectedAssetValue,
          if (expectedExchangeRate != null && expectedExchangeRate > 0)
            'expectedExchangeRate': expectedExchangeRate,
        },
        requiresAuth: true,
      );
      try {
        await getAccounts();
      } catch (_) {}
      await _invalidateDetailAfterMutation('asset_details', accountId);
      return true;
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    } catch (e) {
      throw Exception('Failed to delete asset: $e');
    }
  }

  Future<AssetAccountDetailsModel> _getLocalAssetDetails(String accountId) async {
    final accounts = await _loadLocalAccounts();
    final account = accounts.firstWhere(
      (a) => a.id == accountId,
      orElse: () => AccountItem(
        id: accountId,
        name: 'Asset',
        type: 'investment',
        balance: 0,
        icon: Icons.account_balance,
      ),
    );

    final prefs = await SharedPreferences.getInstance();
    final rawTxsStr = prefs.getString('local_asset_txs_$accountId');
    List<AssetTransactionItem> txs = [];
    if (rawTxsStr != null && rawTxsStr.isNotEmpty) {
      final List list = jsonDecode(rawTxsStr);
      txs = list
          .map((e) => AssetTransactionItem.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    double revenues = 0;
    double expenses = 0;
    double topUps = 0;
    double withdrawals = 0;
    double addCapitals = 0;
    double withdrawCapitals = 0;

    for (final t in txs) {
      switch (t.type.toLowerCase()) {
        case 'income':
          revenues += t.amount;
          break;
        case 'expense':
          expenses += t.amount;
          break;
        case 'topup':
          if (!t.isInitialFunding) {
            topUps += t.amount;
          }
          break;
        case 'withdraw':
          withdrawals += t.amount;
          break;
        case 'addcapital':
          if (!t.isInitialFunding) {
            addCapitals += t.amount;
          }
          break;
        case 'withdrawcapital':
          withdrawCapitals += t.amount;
          break;
      }
    }

    final double netProfit = revenues - expenses;
    final cat = account.propertyCategory?.toLowerCase();
    final bool hasExplicitBase =
        account.hasExplicitPurchasePrice && (account.purchasePrice ?? 0) > 0;
    final double? explicitPurchase =
        hasExplicitBase ? account.purchasePrice : null;

    double investedCapital;
    bool hasReliableCostBasis;
    if (cat == 'fund') {
      final baseCap = explicitPurchase ?? 0.0;
      investedCapital = baseCap + topUps - withdrawals;
      hasReliableCostBasis =
          hasExplicitBase || (topUps > 0 && account.purchasePrice == null);
    } else if (cat == 'car' ||
        cat == 'apartment' ||
        cat == 'business' ||
        cat == 'other' ||
        cat == 'somethingelse') {
      final baseCap = explicitPurchase ?? 0.0;
      investedCapital = math.max(0.0, baseCap + addCapitals - withdrawCapitals);
      hasReliableCostBasis =
          hasExplicitBase || (addCapitals > 0 && account.purchasePrice == null);
    } else {
      investedCapital = explicitPurchase ?? 0.0;
      hasReliableCostBasis = hasExplicitBase;
    }

    final double costBasis = hasReliableCostBasis ? investedCapital : 0.0;
    final double valueDiff =
        hasReliableCostBasis ? (account.balance - costBasis) : 0.0;

    final saleTx = txs.where((t) => t.type.toLowerCase() == 'sell').firstOrNull;
    final soldPrice = account.soldPrice ?? saleTx?.amount;
    final soldDate = account.soldDate ?? saleTx?.transactionDate;
    final double? realizedProfitLoss = (soldPrice != null && hasReliableCostBasis)
        ? (soldPrice - costBasis)
        : null;

    String? saleProceedsCurrency;
    if (saleTx != null) {
      saleProceedsCurrency = saleTx.financialAccountCurrency ??
          (saleTx.financialAccountId != null
              ? accounts
                  .where((a) => a.id == saleTx.financialAccountId.toString())
                  .firstOrNull
                  ?.currency
              : null) ??
          saleTx.currency;
    }

    double? estimatedValue;
    if (!account.isArchived &&
        account.autoEstimateValue &&
        (account.estimateRateYearly ?? 0) > 0 &&
        (account.estimateRateYearly ?? 0) <= 100 &&
        (account.estimateDirection == 'up' ||
            account.estimateDirection == 'down')) {
      final anchor = account.lastValuationDate ?? DateTime.now();
      final days = math.max(0, DateTime.now().difference(anchor).inDays);
      final signedRate =
          (account.estimateRateYearly! / 100.0) *
          (account.estimateDirection == 'down' ? -1.0 : 1.0);
      final projected =
          account.balance * math.pow(1.0 + signedRate, days / 365.0);
      if (projected.isFinite && projected >= 0) {
        estimatedValue = double.parse(projected.toStringAsFixed(2));
      }
    }

    final valueHistory = _buildLocalAssetValueHistory(account, txs);

    return AssetAccountDetailsModel(
      account: account,
      currentValue: account.balance,
      estimatedValue: estimatedValue,
      lastValuationDate: account.lastValuationDate,
      purchasePrice: explicitPurchase,
      purchaseDate: account.purchaseDate,
      totalInvestedCapital: investedCapital,
      totalRevenues: revenues,
      totalExpenses: expenses,
      netOperatingProfit: netProfit,
      valueDifference: valueDiff,
      hasReliableCostBasis: hasReliableCostBasis,
      realizedProfitLoss: realizedProfitLoss,
      soldPrice: soldPrice,
      soldDate: soldDate,
      saleProceedsAmount:
          saleTx != null ? (saleTx.financialAccountAmount ?? saleTx.amount) : null,
      saleProceedsCurrency: saleProceedsCurrency,
      saleExchangeRate: saleTx?.exchangeRate,
      saleFinancialAccountName: saleTx?.financialAccountName,
      transactions: txs,
      valueHistory: valueHistory,
    );
  }

  List<AssetValuePoint> _buildLocalAssetValueHistory(
    AccountItem account,
    List<AssetTransactionItem> txs,
  ) {
    final ordered = List<AssetTransactionItem>.from(txs)
      ..sort((a, b) {
        final cmp = a.createdAt.compareTo(b.createdAt);
        if (cmp != 0) return cmp;
        return a.id.compareTo(b.id);
      });

    final points = <AssetValuePoint>[];
    var value = account.purchasePrice ?? account.balance;
    final createdDate =
        account.purchaseDate ??
        (ordered.isNotEmpty ? ordered.first.createdAt : DateTime.now());

    if (account.hasExplicitPurchasePrice &&
        (account.purchasePrice ?? 0) > 0 &&
        account.purchaseDate != null &&
        account.purchaseDate!.isBefore(createdDate)) {
      points.add(
        AssetValuePoint(
          date: account.purchaseDate!,
          value: account.purchasePrice!,
        ),
      );
    }

    if (value > 0 &&
        !ordered.any(
          (t) =>
              !t.isInitialFunding &&
              t.type.toLowerCase() == 'valuation' &&
              t.createdAt.isBefore(createdDate),
        )) {
      points.add(AssetValuePoint(date: createdDate, value: value));
    }

    final isFund = account.propertyCategory?.toLowerCase() == 'fund';
    for (final tx in ordered) {
      if (tx.isInitialFunding) continue;
      switch (tx.type.toLowerCase()) {
        case 'valuation':
          value = tx.amount;
          break;
        case 'topup':
          if (!isFund) continue;
          value += tx.amount;
          break;
        case 'addcapital':
          if (!tx.adjustsMarketValue) continue;
          value += tx.amount;
          break;
        case 'withdraw':
          if (!isFund) continue;
          value = math.max(0.0, value - tx.amount);
          break;
        case 'withdrawcapital':
          if (!tx.adjustsMarketValue) continue;
          value = math.max(0.0, value - tx.amount);
          break;
        case 'sell':
          value = 0.0;
          break;
        default:
          continue;
      }

      var pointDate = tx.createdAt;
      if (points.isNotEmpty && pointDate.isBefore(points.last.date)) {
        pointDate = points.last.date;
      }
      if (points.isNotEmpty &&
          points.last.date.isAtSameMomentAs(pointDate) &&
          points.last.value == value) {
        continue;
      }
      points.add(AssetValuePoint(date: pointDate, value: value));
    }
    return points;
  }

  Future<AssetTransactionItem> _addLocalAssetTransaction(
    String accountId,
    Map<String, dynamic> data,
  ) async {
    final accounts = await _loadLocalAccounts();
    final accIndex = accounts.indexWhere((a) => a.id == accountId);
    if (accIndex < 0) {
      throw Exception('Asset account not found');
    }

    var assetAcc = accounts[accIndex];
    if (!assetAcc.isAsset) {
      throw Exception('Specified account is not an asset or investment account.');
    }
    if (assetAcc.isArchived) {
      throw Exception('Cannot add transactions to an archived or sold asset.');
    }

    final double amount = (data['amount'] as num?)?.toDouble() ?? 0.0;
    if (amount <= 0) {
      throw Exception('Transaction amount must be strictly greater than zero.');
    }

    String type = data['type']?.toString().trim() ?? 'Valuation';
    final validTypes = {
      'Valuation', 'Income', 'Expense', 'TopUp', 'Withdraw',
      'AddCapital', 'WithdrawCapital', 'Buy', 'Sell'
    };
    if (!validTypes.any((t) => t.toLowerCase() == type.toLowerCase())) {
      throw Exception('Unknown asset transaction type \'$type\'.');
    }

    final cat = assetAcc.propertyCategory?.toLowerCase();
    final isPhysicalOrBiz = cat == 'car' ||
        cat == 'apartment' ||
        cat == 'business' ||
        cat == 'somethingelse' ||
        cat == 'other';
    var tLower = type.toLowerCase();
    if (cat == 'fund') {
      if (tLower == 'income' || tLower == 'expense' || tLower == 'addcapital' || tLower == 'withdrawcapital') {
        throw Exception('Transaction type not supported for Money Market Funds. Allowed types: TopUp, Withdraw, Valuation, Buy, Sell.');
      }
    } else if (cat == 'stocks_crypto' || cat == 'stockscrypto') {
      if (tLower == 'topup' || tLower == 'withdraw' || tLower == 'addcapital' || tLower == 'withdrawcapital') {
        throw Exception('Capital transfers are not supported for stocks or crypto.');
      }
    } else if (isPhysicalOrBiz) {
      if (tLower == 'topup') {
        type = 'AddCapital';
        tLower = 'addcapital';
      } else if (tLower == 'withdraw') {
        type = 'WithdrawCapital';
        tLower = 'withdrawcapital';
      }
    }

    final double? newAssetValue = (data['newAssetValue'] as num?)?.toDouble();
    if (newAssetValue != null) {
      if (newAssetValue < 0) {
        throw Exception('Asset market value cannot be negative.');
      }
      if (!isPhysicalOrBiz || (tLower != 'addcapital' && tLower != 'withdrawcapital')) {
        throw Exception('Optional post-transaction valuation is only supported for Top up and Withdraw capital movements.');
      }
    }

    // Prevent creating money on withdrawal
    double recoverableCapital = 0.0;
    if (tLower == 'withdraw') {
      if (amount > assetAcc.balance) {
        throw Exception('Withdrawal amount cannot exceed available asset balance.');
      }
    } else if (tLower == 'withdrawcapital') {
      recoverableCapital = math.max(
        0.0,
        assetAcc.totalInvestedAmount ??
            (assetAcc.hasExplicitPurchasePrice ? (assetAcc.purchasePrice ?? 0.0) : 0.0),
      );
      if (amount > recoverableCapital) {
        throw Exception('Withdrawal amount cannot exceed recoverable capital.');
      }
      if (newAssetValue == null) {
        if (amount > assetAcc.balance) {
          throw Exception(
            'Withdrawal amount cannot exceed available asset value (${assetAcc.balance.toStringAsFixed(2)} ${assetAcc.currency}).',
          );
        }
        final currentNetWorthContribution = math.max(
          0.0,
          assetAcc.balance + assetAcc.pendingCapitalAdjustment,
        );
        if (amount > currentNetWorthContribution) {
          throw Exception(
            'Withdrawal amount exceeds the asset\'s current net worth value (${currentNetWorthContribution.toStringAsFixed(2)} ${assetAcc.currency}).',
          );
        }
      }
    }

    final prefs = await SharedPreferences.getInstance();
    final rawTxsStr = prefs.getString('local_asset_txs_$accountId');
    List<AssetTransactionItem> txs = [];
    if (rawTxsStr != null && rawTxsStr.isNotEmpty) {
      final List list = jsonDecode(rawTxsStr);
      txs = list
          .map((e) => AssetTransactionItem.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    final int? finAccId = (data['financialAccountId'] as num?)?.toInt();
    if (tLower == 'sell') {
      if (data['isPartialSale'] == true) {
        throw Exception('Partial asset sales are not supported yet. Only full sales are allowed.');
      }
      if (txs.any((t) => t.type.toLowerCase() == 'sell')) {
        throw Exception('This asset has already been sold.');
      }
      if (finAccId == null) {
        throw Exception('A receiving financial wallet must be selected when selling an asset.');
      }
    }

    final DateTime txDate = data['transactionDate'] != null
        ? DateTime.tryParse(data['transactionDate'].toString())?.toLocal() ?? DateTime.now()
        : DateTime.now();
    final String title = data['title']?.toString() ?? type;
    final String? notes = data['notes']?.toString();

    String? finAccName;
    String? finAccCurrency;
    double exchangeRate = (data['exchangeRate'] as num?)?.toDouble() ?? 1.0;
    double? finAmountRecorded;

    if (finAccId != null) {
      final finIndex = accounts.indexWhere((a) => a.id == finAccId.toString());
      if (finIndex < 0) {
        throw Exception('Selected financial account not found.');
      }
      final finAcc = accounts[finIndex];
      if (finAcc.isArchived) {
        throw Exception('Selected financial account is archived or inactive.');
      }
      if (!finAcc.isLiquidPaymentAccount) {
        throw Exception('Selected account must be a liquid financial account (cash, bank, or e-wallet), not an asset, investment, or precious metal account.');
      }

      finAccName = finAcc.name;
      final assetCurr = assetAcc.currency.trim().toUpperCase();
      final finCurr = finAcc.currency.trim().toUpperCase();
      finAccCurrency = finCurr;

      if (data['exchangeRate'] != null && exchangeRate > 0) {
        // use provided rate
      } else if (assetCurr == finCurr) {
        exchangeRate = 1.0;
      } else {
        throw Exception(
          'Exchange rate is required when asset and wallet currencies differ ($assetCurr -> $finCurr).',
        );
      }
      finAmountRecorded = double.parse((amount * exchangeRate).toStringAsFixed(2));
      if (finAmountRecorded <= 0) {
        throw Exception('Converted financial account amount must be greater than zero.');
      }

      double delta = 0;
      if (tLower == 'income' || tLower == 'withdraw' || tLower == 'withdrawcapital' || tLower == 'sell') {
        delta = finAmountRecorded;
      } else if (tLower == 'expense' || tLower == 'topup' || tLower == 'addcapital') {
        delta = -finAmountRecorded;
      }
      accounts[finIndex] = finAcc.copyWith(balance: finAcc.balance + delta);
    }

    double? oldValue;
    if (tLower == 'valuation') {
      oldValue = assetAcc.balance;
      assetAcc = assetAcc.copyWith(
        balance: amount,
        pendingCapitalAdjustment: 0.0,
        lastValuationDate: txDate,
      );
    } else if (tLower == 'topup') {
      oldValue = assetAcc.balance;
      assetAcc = assetAcc.copyWith(
        balance: assetAcc.balance + amount,
        totalInvestedAmount: (assetAcc.totalInvestedAmount ?? 0) + amount,
      );
    } else if (tLower == 'withdraw') {
      oldValue = assetAcc.balance;
      assetAcc = assetAcc.copyWith(
        balance: math.max(0.0, assetAcc.balance - amount),
        totalInvestedAmount: assetAcc.totalInvestedAmount != null
            ? math.max(0.0, assetAcc.totalInvestedAmount! - amount)
            : null,
      );
    } else if (tLower == 'addcapital') {
      final baseInvested = assetAcc.totalInvestedAmount ??
          (assetAcc.hasExplicitPurchasePrice ? (assetAcc.purchasePrice ?? 0.0) : 0.0);
      if (newAssetValue == null) {
        oldValue = assetAcc.balance;
      }
      assetAcc = assetAcc.copyWith(
        balance: newAssetValue == null ? (assetAcc.balance + amount) : assetAcc.balance,
        totalInvestedAmount: baseInvested + amount,
      );
    } else if (tLower == 'withdrawcapital') {
      if (newAssetValue == null) {
        oldValue = assetAcc.balance;
      }
      assetAcc = assetAcc.copyWith(
        balance: newAssetValue == null ? math.max(0.0, assetAcc.balance - amount) : assetAcc.balance,
        totalInvestedAmount: math.max(0.0, recoverableCapital - amount),
      );
    } else if (tLower == 'sell') {
      oldValue = assetAcc.balance;
      assetAcc = assetAcc.copyWith(
        balance: 0.0,
        lastValuationDate: txDate,
        status: 'sold',
        soldDate: txDate,
        soldPrice: amount,
        archivedAt: DateTime.now(),
        isMain: false,
      );
    }

    accounts[accIndex] = assetAcc;
    await _cacheLocalAccounts(accounts);

    final int newTxId = DateTime.now().microsecondsSinceEpoch + (++_localTxCounter);
    final int? valTxId = newAssetValue != null
        ? (DateTime.now().microsecondsSinceEpoch + (++_localTxCounter))
        : null;

    final newTx = AssetTransactionItem(
      id: newTxId,
      accountId: int.tryParse(accountId) ?? 0,
      type: type,
      amount: amount,
      oldValue: oldValue,
      exchangeRate: exchangeRate,
      financialAccountAmount: finAmountRecorded,
      currency: assetAcc.currency,
      financialAccountCurrency: finAccCurrency,
      transactionDate: txDate,
      title: title,
      notes: notes,
      financialAccountId: finAccId,
      financialAccountName: finAccName,
      linkedAssetTransactionId: valTxId,
      adjustsMarketValue: newAssetValue == null &&
          (tLower == 'addcapital' || tLower == 'withdrawcapital'),
      createdAt: DateTime.now(),
    );

    txs.insert(0, newTx);

    if (newAssetValue != null && valTxId != null) {
      final prevMarketVal = assetAcc.balance;
      assetAcc = assetAcc.copyWith(
        balance: newAssetValue,
        pendingCapitalAdjustment: 0.0,
        lastValuationDate: txDate,
      );
      accounts[accIndex] = assetAcc;
      await _cacheLocalAccounts(accounts);

      final valTx = AssetTransactionItem(
        id: valTxId,
        accountId: int.tryParse(accountId) ?? 0,
        type: 'Valuation',
        amount: newAssetValue,
        oldValue: prevMarketVal,
        exchangeRate: 1.0,
        currency: assetAcc.currency,
        transactionDate: txDate,
        title: 'تحديث القيمة السوقية',
        notes: notes,
        linkedAssetTransactionId: newTxId,
        createdAt: DateTime.now(),
      );
      txs.insert(0, valTx);
    }

    await prefs.setString(
      'local_asset_txs_$accountId',
      jsonEncode(txs.map((t) => t.toJson()).toList()),
    );

    WalletDataSyncService.notifyDataChanged();
    return newTx;
  }

  Future<bool> _deleteLocalAssetTransaction(String accountId, int transactionId) async {
    final prefs = await SharedPreferences.getInstance();
    final rawTxsStr = prefs.getString('local_asset_txs_$accountId');
    if (rawTxsStr == null || rawTxsStr.isEmpty) return false;

    final List list = jsonDecode(rawTxsStr);
    final txs = list
        .map((e) => AssetTransactionItem.fromJson(e as Map<String, dynamic>))
        .toList();

    final txIndex = txs.indexWhere((t) => t.id == transactionId);
    if (txIndex < 0) return false;

    final tx = txs[txIndex];
    if (tx.isInitialFunding) {
      throw Exception('Initial funding transaction cannot be deleted directly. Delete or archive the asset instead.');
    }
    txs.removeAt(txIndex);

    if (tx.linkedAssetTransactionId != null) {
      final linkedIdx = txs.indexWhere((t) => t.id == tx.linkedAssetTransactionId);
      if (linkedIdx >= 0) {
        final txLower = tx.type.toLowerCase();
        final linkedLower = txs[linkedIdx].type.toLowerCase();
        if ((txLower == 'addcapital' || txLower == 'withdrawcapital') &&
            linkedLower == 'valuation') {
          txs.removeAt(linkedIdx);
        } else {
          final linked = txs[linkedIdx];
          txs[linkedIdx] = AssetTransactionItem(
            id: linked.id,
            accountId: linked.accountId,
            type: linked.type,
            amount: linked.amount,
            oldValue: linked.oldValue,
            exchangeRate: linked.exchangeRate,
            financialAccountAmount: linked.financialAccountAmount,
            currency: linked.currency,
            financialAccountCurrency: linked.financialAccountCurrency,
            transactionDate: linked.transactionDate,
            title: linked.title,
            notes: linked.notes,
            financialAccountId: linked.financialAccountId,
            financialAccountName: linked.financialAccountName,
            linkedWalletTransactionId: linked.linkedWalletTransactionId,
            linkedAssetTransactionId: null,
            isInitialFunding: linked.isInitialFunding,
            createdAt: linked.createdAt,
          );
        }
      }
    }

    await prefs.setString(
      'local_asset_txs_$accountId',
      jsonEncode(txs.map((t) => t.toJson()).toList()),
    );

    final accounts = await _loadLocalAccounts();
    final accIndex = accounts.indexWhere((a) => a.id == accountId);
    if (accIndex < 0) return false;
    var assetAcc = accounts[accIndex];

    if (tx.financialAccountId != null) {
      final finIndex = accounts.indexWhere((a) => a.id == tx.financialAccountId.toString());
      if (finIndex >= 0) {
        final finAcc = accounts[finIndex];
        final tLower = tx.type.toLowerCase();
        final double reverseAmount = tx.financialAccountAmount ?? tx.amount;
        double reverseDelta = 0;
        if (tLower == 'income' || tLower == 'withdraw' || tLower == 'withdrawcapital' || tLower == 'sell') {
          reverseDelta = -reverseAmount;
        } else if (tLower == 'expense' || tLower == 'topup' || tLower == 'addcapital') {
          reverseDelta = reverseAmount;
        }
        accounts[finIndex] = finAcc.copyWith(balance: finAcc.balance + reverseDelta);
      }
    }

    final deletedTypeLower = tx.type.toLowerCase();
    if (deletedTypeLower == 'income' || deletedTypeLower == 'expense') {
      await _cacheLocalAccounts(accounts);
      WalletDataSyncService.notifyDataChanged();
      return true;
    }

    // Reconstruct asset state in recording order (createdAt, then id) from remaining transactions
    final remainingTxs = List<AssetTransactionItem>.from(txs);
    remainingTxs.sort((a, b) {
      final cmp = a.createdAt.compareTo(b.createdAt);
      if (cmp != 0) return cmp;
      return a.id.compareTo(b.id);
    });

    final remainingSale = remainingTxs
        .where((t) => t.type.toLowerCase() == 'sell')
        .lastOrNull;
    if (remainingSale != null) {
      assetAcc = assetAcc.copyWith(
        balance: 0.0,
        status: 'sold',
        soldDate: remainingSale.transactionDate,
        soldPrice: remainingSale.amount,
      );
    } else {
      var note = assetAcc.note ?? '';
      if (note.contains('[Sold / تم البيع]')) {
        note = note.replaceAll('[Sold / تم البيع]', '').trim();
      }

      AssetTransactionItem? latestValuation;
      for (final t in remainingTxs.reversed) {
        if (t.type.toLowerCase() == 'valuation') {
          latestValuation = t;
          break;
        }
      }

      double currentVal;
      DateTime? lastValDate;
      if (latestValuation != null) {
        currentVal = latestValuation.amount;
        lastValDate = latestValuation.transactionDate;

        final subsequentTxs = remainingTxs.where((t) {
          if (t.createdAt.isAfter(latestValuation!.createdAt)) return true;
          if (t.createdAt.isAtSameMomentAs(latestValuation.createdAt) && t.id > latestValuation.id) return true;
          return false;
        });

        final isFund = assetAcc.propertyCategory?.toLowerCase() == 'fund';
        for (final sub in subsequentTxs) {
          if (sub.isInitialFunding) continue;
          final sType = sub.type.toLowerCase();
          if ((sType == 'topup' && isFund) ||
              (sType == 'addcapital' && sub.adjustsMarketValue)) {
            currentVal += sub.amount;
          } else if ((sType == 'withdraw' && isFund) ||
              (sType == 'withdrawcapital' && sub.adjustsMarketValue)) {
            currentVal = math.max(0.0, currentVal - sub.amount);
          }
        }
      } else {
        final isFund = assetAcc.propertyCategory?.toLowerCase() == 'fund';
        currentVal = deletedTypeLower == 'sell' && tx.oldValue != null
            ? tx.oldValue!
            : (assetAcc.purchasePrice ?? tx.oldValue ?? 0.0);
        for (final t in remainingTxs) {
          if (t.isInitialFunding) continue;
          final sType = t.type.toLowerCase();
          if ((sType == 'topup' && isFund) ||
              (sType == 'addcapital' && t.adjustsMarketValue)) {
            currentVal += t.amount;
          } else if ((sType == 'withdraw' && isFund) ||
              (sType == 'withdrawcapital' && t.adjustsMarketValue)) {
            currentVal = math.max(0.0, currentVal - t.amount);
          }
        }
      }

      final cat = assetAcc.propertyCategory?.toLowerCase();
      double? recomputedInvested = assetAcc.totalInvestedAmount;
      double recomputedPending = 0.0;
      if (cat == 'fund') {
        final baseCap = assetAcc.hasExplicitPurchasePrice ? (assetAcc.purchasePrice ?? 0.0) : 0.0;
        final topUps = remainingTxs.where((t) => t.type.toLowerCase() == 'topup' && !t.isInitialFunding).fold(0.0, (s, t) => s + t.amount);
        final withdraws = remainingTxs.where((t) => t.type.toLowerCase() == 'withdraw').fold(0.0, (s, t) => s + t.amount);
        recomputedInvested = (assetAcc.hasExplicitPurchasePrice || topUps > 0)
            ? math.max(0.0, baseCap + topUps - withdraws)
            : null;
      } else if (cat == 'car' || cat == 'apartment' || cat == 'business' || cat == 'other' || cat == 'somethingelse') {
        final baseCap = assetAcc.hasExplicitPurchasePrice ? (assetAcc.purchasePrice ?? 0.0) : 0.0;
        final addCap = remainingTxs.where((t) => t.type.toLowerCase() == 'addcapital' && !t.isInitialFunding).fold(0.0, (s, t) => s + t.amount);
        final withCap = remainingTxs.where((t) => t.type.toLowerCase() == 'withdrawcapital').fold(0.0, (s, t) => s + t.amount);
        recomputedInvested = (assetAcc.hasExplicitPurchasePrice || addCap > 0)
            ? math.max(0.0, baseCap + addCap - withCap)
            : null;

        final postValTxs = latestValuation != null
            ? remainingTxs.where((t) {
                if (t.createdAt.isAfter(latestValuation!.createdAt)) return true;
                if (t.createdAt.isAtSameMomentAs(latestValuation.createdAt) && t.id > latestValuation.id) return true;
                return false;
              })
            : remainingTxs;
        for (final capTx in postValTxs) {
          if (capTx.isInitialFunding || capTx.adjustsMarketValue) continue;
          final cType = capTx.type.toLowerCase();
          if (cType == 'addcapital') {
            recomputedPending += capTx.amount;
          } else if (cType == 'withdrawcapital') {
            recomputedPending -= capTx.amount;
          }
        }
      }

      assetAcc = assetAcc.copyWith(
        balance: math.max(0.0, currentVal),
        lastValuationDate: lastValDate,
        totalInvestedAmount: recomputedInvested,
        pendingCapitalAdjustment: recomputedPending,
        note: note,
        status: 'active',
        clearArchivedFields: true,
      );
    }

    accounts[accIndex] = assetAcc;
    await _cacheLocalAccounts(accounts);
    WalletDataSyncService.notifyDataChanged();
    return true;
  }

  Future<bool> _deleteLocalAssetWithOption(
    String accountId,
    String option,
    String? targetFinancialAccountId, {
    double? exchangeRate,
    double? expectedAssetValue,
    double? expectedExchangeRate,
  }) async {
    final normOption = option.trim();
    final validOptions = {'transferToDefault', 'writeOff'};
    if (!validOptions.any((o) => o.toLowerCase() == normOption.toLowerCase())) {
      throw ArgumentError("Invalid deletion option '$option'. Allowed options are 'transferToDefault' and 'writeOff'.");
    }

    final accounts = await _loadLocalAccounts();
    final accIndex = accounts.indexWhere((a) => a.id == accountId);
    if (accIndex < 0) return false;

    final assetAcc = accounts[accIndex];
    if (!assetAcc.isAsset) {
      throw Exception('Specified account is not an asset or investment account.');
    }
    if (assetAcc.isArchived) {
      throw Exception('Asset is already archived.');
    }

    final prefs = await SharedPreferences.getInstance();
    final rawTxsStr = prefs.getString('local_asset_txs_$accountId');
    List<AssetTransactionItem> txs = [];
    if (rawTxsStr != null && rawTxsStr.isNotEmpty) {
      final List list = jsonDecode(rawTxsStr);
      txs = list
          .map((e) => AssetTransactionItem.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    final now = DateTime.now();

    if (normOption.toLowerCase() == 'transfertodefault') {
      if (assetAcc.balance <= 0) {
        throw Exception('Asset balance is zero or negative. Transferring value requires a positive recorded asset value.');
      }
      if (expectedAssetValue != null &&
          (assetAcc.balance - expectedAssetValue).abs() >= 0.01) {
        throw Exception('Asset value has changed since preview. Please reopen the alert to see the updated amount.');
      }

      int targetIndex = -1;
      if (targetFinancialAccountId != null) {
        targetIndex = accounts.indexWhere((a) => a.id == targetFinancialAccountId);
        if (targetIndex < 0) {
          throw ArgumentError('Target financial account with ID $targetFinancialAccountId was not found.');
        }
        if (accounts[targetIndex].isArchived) {
          throw Exception('Target financial account is archived or inactive.');
        }
        if (!accounts[targetIndex].isLiquidPaymentAccount) {
          throw Exception('Target account must be a liquid financial account (cash, bank, or e-wallet).');
        }
      } else {
        targetIndex = accounts.indexWhere((a) => a.isMain && a.isLiquidPaymentAccount);
        if (targetIndex < 0) {
          throw Exception('No eligible default financial wallet found to receive the asset value.');
        }
      }

      final targetAcc = accounts[targetIndex];
      final assetCurr = assetAcc.currency.trim().toUpperCase();
      final finCurr = targetAcc.currency.trim().toUpperCase();
      final double resolvedRate;
      if (exchangeRate != null && exchangeRate > 0) {
        resolvedRate = exchangeRate;
      } else if (assetCurr == finCurr) {
        resolvedRate = 1.0;
      } else {
        throw Exception(
          'Exchange rate between $assetCurr and $finCurr is unavailable.',
        );
      }
      if (expectedExchangeRate != null &&
          (resolvedRate - expectedExchangeRate).abs() > 0.0001) {
        throw Exception('Exchange rate has changed since preview. Please review and try again.');
      }

      final double proceeds = double.parse((assetAcc.balance * resolvedRate).toStringAsFixed(2));
      if (proceeds <= 0) {
        throw Exception('Converted proceeds amount must be greater than zero.');
      }

      accounts[targetIndex] = targetAcc.copyWith(balance: targetAcc.balance + proceeds);

      final saleTx = AssetTransactionItem(
        id: DateTime.now().microsecondsSinceEpoch + (++_localTxCounter),
        accountId: int.tryParse(accountId) ?? 0,
        type: 'Sell',
        amount: assetAcc.balance,
        oldValue: assetAcc.balance,
        exchangeRate: resolvedRate,
        financialAccountAmount: proceeds,
        currency: assetAcc.currency,
        financialAccountCurrency: finCurr,
        transactionDate: now,
        title: 'Asset Sale - ${assetAcc.name}',
        financialAccountId: int.tryParse(targetAcc.id),
        financialAccountName: targetAcc.name,
        createdAt: now,
      );
      txs.insert(0, saleTx);
      await prefs.setString(
        'local_asset_txs_$accountId',
        jsonEncode(txs.map((t) => t.toJson()).toList()),
      );

      accounts[accIndex] = assetAcc.copyWith(
        balance: 0.0,
        lastValuationDate: now,
        status: 'sold',
        soldDate: now,
        soldPrice: assetAcc.balance,
        archivedAt: now,
        isMain: false,
      );
    } else {
      // writeOff: preserve as removed if asset has any recorded transactions/history
      if (txs.isNotEmpty) {
        accounts[accIndex] = assetAcc.copyWith(
          balance: 0.0,
          status: 'removed',
          archivedAt: now,
          isMain: false,
        );
      } else {
        accounts.removeAt(accIndex);
      }
    }

    await _cacheLocalAccounts(accounts);
    WalletDataSyncService.notifyDataChanged();
    return true;
  }

  Future<List<AccountItem>> _loadLocalAccounts({String? userScope}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final str = prefs.getString(WalletCacheService.scopedAccountKey(_customAccountsStorageKey, userScope: userScope));
      if (str == null || str.isEmpty) return [];
      final List list = jsonDecode(str);
      var accounts = list
          .map((e) => AccountItem.fromJson(e as Map<String, dynamic>))
          .toList();
      final needsMainNameUpdate = accounts.any(
        (account) => account.isMain && account.name == 'كاش البيت',
      );
      if (needsMainNameUpdate) {
        accounts = accounts
            .map(
              (account) => account.isMain && account.name == 'كاش البيت'
                  ? account.copyWith(name: 'الحساب الرئيسي')
                  : account,
            )
            .toList();
        await _cacheLocalAccounts(accounts, userScope: userScope);
      }
      return accounts;
    } catch (_) {
      return [];
    }
  }

  Future<void> _cacheLocalAccounts(List<AccountItem> accounts, {String? userScope}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        WalletCacheService.scopedAccountKey(_customAccountsStorageKey, userScope: userScope),
        jsonEncode(accounts.map((a) => a.toJson()).toList()),
      );
    } catch (_) {}
  }
}
