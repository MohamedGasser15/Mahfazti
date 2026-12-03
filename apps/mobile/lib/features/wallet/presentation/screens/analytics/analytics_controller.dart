import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:my_wallet/core/constants/currency_constants.dart';
import 'package:my_wallet/core/services/wallet_cache_service.dart';
import 'package:my_wallet/core/services/wallet_data_sync_service.dart';
import 'package:my_wallet/core/utils/money_formatter.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/account_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/analytics/analytics_models.dart';
import 'package:my_wallet/features/wallet/presentation/screens/analytics/analytics_seed.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Shared state + calculations for both the iOS and the Android analytics views.
class AnalyticsController extends ChangeNotifier {
  AnalyticsController({
    WalletRepository? repository,
    AccountRepository? accountRepository,
    Future<List<AccountItem>> Function()? accountsFetcher,
    Future<({List<AccountItem> accounts, bool isFromCache})> Function()?
    accountsWithSourceFetcher,
    Future<double?> Function(String from, String to)? exchangeRateFetcher,
    Future<TotalWealthSummaryModel?> Function()? wealthSummaryFetcher,
    this.seedSampleData = false,
  }) : _repository = repository ?? WalletRepository(),
       _accountRepository = accountRepository ?? AccountRepository(),
       _accountsFetcher = accountsFetcher,
       _accountsWithSourceFetcher = accountsWithSourceFetcher,
       _exchangeRateFetcher = exchangeRateFetcher,
       _wealthSummaryFetcher = wealthSummaryFetcher {
    SharedPrefs.currencyNotifier.addListener(_onCurrencyPreferenceChanged);
    _currencyCode = SharedPrefs.currencyNotifier.value;
  }

  final WalletRepository _repository;
  final AccountRepository _accountRepository;
  final Future<List<AccountItem>> Function()? _accountsFetcher;
  final Future<({List<AccountItem> accounts, bool isFromCache})> Function()?
  _accountsWithSourceFetcher;
  final Future<double?> Function(String from, String to)? _exchangeRateFetcher;
  final Future<TotalWealthSummaryModel?> Function()? _wealthSummaryFetcher;

  /// When enabled, the bundled sample transactions fill in periods where the
  /// API has no data (or is unreachable) so the demo dashboard stays useful.
  final bool seedSampleData;

  AnalyticsPeriod _period = AnalyticsPeriod.last30;
  DateTime? _customFrom;
  DateTime? _customTo;

  WalletSummary? _summary;
  WalletSummary? _previousSummary;

  /// True when [_summary] came from the bundled sample data instead of the API.
  bool _summaryIsSeeded = false;

  bool _isLoading = true;
  String? _errorMessage;
  String _currencyCode = 'EGP';

  int _requestId = 0;
  bool _disposed = false;
  StreamSubscription<void>? _syncSub;

  void _onCurrencyPreferenceChanged() {
    _currencyCode = SharedPrefs.currencyNotifier.value;
    _notify();
  }

  //#region Wealth State
  WealthTab _wealthTab = WealthTab.netWorth;
  WealthPeriod _wealthPeriod = WealthPeriod.oneMonth;

  double _totalAssets = 0.0;
  double _totalDebt = 0.0;
  double _spendable = 0.0;
  double _expectedMonthlyCertificateYield = 0.0;
  double _deltaAmount = 0.0;
  double _deltaPercent = 0.0;
  bool _deltaIsPositive = true;
  String _wealthBaseCurrency = 'EGP';
  String _wealthConversionStatus = 'complete';
  List<String> _unconvertedCurrencies = const [];
  bool _isWealthFromCache = false;

  List<WealthItem> _assetsList = const [];
  List<WealthItem> _debtList = const [];

  WealthTab get wealthTab => _wealthTab;
  WealthPeriod get wealthPeriod => _wealthPeriod;

  double get netWorth => _totalAssets - _totalDebt;
  double get totalAssets => _totalAssets;
  double get totalDebt => _totalDebt;
  double get spendable => _spendable;
  double get deltaAmount => _deltaAmount;
  double get deltaPercent => _deltaPercent;
  bool get deltaIsPositive => _deltaIsPositive;
  String get wealthBaseCurrency => _wealthBaseCurrency;
  String get wealthConversionStatus => _wealthConversionStatus;
  List<String> get unconvertedCurrencies => _unconvertedCurrencies;
  bool get hasUnconvertedCurrencies =>
      _wealthConversionStatus == 'partial' || _unconvertedCurrencies.isNotEmpty;
  bool get isWealthFromCache => _isWealthFromCache;

  List<WealthItem> get assetsList => _assetsList;
  List<WealthItem> get debtList => _debtList;

  List<WealthItem> get spendableAccounts => _assetsList
      .where(
        (a) =>
            a.type == 'main' ||
            a.type == 'bank' ||
            a.type == 'cash' ||
            a.type == 'ewallet' ||
            a.type == 'savings',
      )
      .toList();

  List<WealthItem> get thingsYouOwnAccounts => _assetsList
      .where(
        (a) =>
            a.type != 'main' &&
            a.type != 'bank' &&
            a.type != 'cash' &&
            a.type != 'ewallet' &&
            a.type != 'savings',
      )
      .toList();

  /// Total monthly expense average from current summary (or fallback based on real transactions).
  double get monthlyExpenseAverage => totalExpenses;

  /// Emergency fund runway in months (how many months spendable cash lasts).
  double get runwayMonths =>
      monthlyExpenseAverage > 0 ? (spendable / monthlyExpenseAverage) : 0.0;

  /// Total gold & silver value.
  double get goldAssetsTotal => _assetsList
      .where((a) => a.type == 'gold' || a.type == 'silver')
      .fold(0.0, (sum, a) => sum + a.balance);

  /// Total certificates & deposits value.
  double get certificatesTotal => _assetsList
      .where((a) => a.type == 'certificate' || a.type == 'savings')
      .fold(0.0, (sum, a) => sum + a.balance);

  /// Total liquid bank & cash value.
  double get liquidCashTotal => _assetsList
      .where((a) => a.type == 'bank' || a.type == 'cash' || a.type == 'ewallet')
      .fold(0.0, (sum, a) => sum + a.balance);

  /// Total properties & other investments.
  double get propertiesTotal => _assetsList
      .where(
        (a) =>
            a.type == 'investment' ||
            a.type == 'property' ||
            a.type == 'real_estate',
      )
      .fold(0.0, (sum, a) => sum + a.balance);

  /// Expected monthly passive income from active certificates using each certificate's actual rate.
  double get estimatedMonthlyYield => _expectedMonthlyCertificateYield;

  /// Pure helper to compute expected monthly certificate yield from actual certificate settings.
  static double computeMonthlyCertificateYieldForAccount({
    required double principalInBase,
    required double? annualYieldRate,
    required bool subscriptionActive,
  }) {
    if (!subscriptionActive || annualYieldRate == null || annualYieldRate <= 0 || principalInBase <= 0) {
      return 0.0;
    }
    return ((principalInBase * (annualYieldRate / 100.0) / 12.0) * 100).roundToDouble() / 100.0;
  }

  /// Debt to Asset ratio percentage (0..100%).
  double get debtRatio => _totalAssets > 0
      ? ((_totalDebt / _totalAssets) * 100.0).clamp(0.0, 100.0)
      : 0.0;

  void setWealthTab(WealthTab tab) {
    if (_wealthTab == tab) return;
    _wealthTab = tab;
    _notify();
  }

  Future<void> setWealthPeriod(WealthPeriod period) async {
    if (_wealthPeriod == period) return;
    _wealthPeriod = period;
    _notify();
    // Reload wealth data from API for the newly selected period
    await _loadWealth();
  }

  double get currentWealthBase {
    final base = _wealthTab == WealthTab.debt
        ? _totalDebt
        : (_wealthTab == WealthTab.assets ? _totalAssets : netWorth);
    return base <= 0 ? 0.0 : base;
  }

  List<double> get trendPoints {
    // Only return points if genuine historical data is tracked.
    // Fake multiplier curves are removed to prevent displaying manufactured trends.
    return const [];
  }

  /// Calculates the timestamp corresponding to a normalized progress fraction [t] in [0, 1].
  DateTime dateForFraction(double t) {
    final days = _wealthPeriod.days ?? 1095;
    final clampedT = t.clamp(0.0, 1.0);
    final daysAgo = ((1.0 - clampedT) * days).round();
    return DateTime.now().subtract(Duration(days: daysAgo));
  }

  /// Returns localized date string for a progress fraction [t] in [0, 1].
  String formatFractionDate(double t, {required bool isAr}) {
    final date = dateForFraction(t);
    final format = DateFormat('d MMM yyyy', isAr ? 'ar' : 'en');
    return format.format(date);
  }

  /// Calculates value difference between start of current period and given scrub value.
  double deltaForValue(double scrubVal) {
    final points = trendPoints;
    if (points.isEmpty) return 0.0;
    final startVal = points.first;
    return scrubVal - startVal;
  }

  /// Calculates percentage change between start of current period and given scrub value.
  double deltaPercentForValue(double scrubVal) {
    final points = trendPoints;
    if (points.isEmpty || points.first == 0) return 0.0;
    final startVal = points.first;
    return ((scrubVal - startVal) / startVal) * 100.0;
  }

  /// Calculates the timestamp corresponding to a trend point index.
  DateTime dateForPointIndex(int index) {
    final points = trendPoints;
    if (points.isEmpty) return DateTime.now();
    final days = _wealthPeriod.days ?? 1095;
    if (points.length <= 1) return DateTime.now();
    final clampedIdx = index.clamp(0, points.length - 1);
    final daysAgo =
        ((points.length - 1 - clampedIdx) / (points.length - 1) * days).round();
    return DateTime.now().subtract(Duration(days: daysAgo));
  }

  /// Returns localized date string for a trend point index.
  String formatPointDate(int index, {required bool isAr}) {
    final date = dateForPointIndex(index);
    final format = DateFormat('d MMM yyyy', isAr ? 'ar' : 'en');
    return format.format(date);
  }

  /// Calculates value difference between start of current period and given point value.
  double deltaForPointIndex(int index, double currentPointVal) {
    final points = trendPoints;
    if (points.isEmpty) return 0.0;
    final startVal = points.first;
    return currentPointVal - startVal;
  }

  /// Calculates percentage change between start of current period and given point value.
  double deltaPercentForPointIndex(int index, double currentPointVal) {
    final points = trendPoints;
    if (points.isEmpty || points.first == 0) return 0.0;
    final startVal = points.first;
    return ((currentPointVal - startVal) / startVal) * 100.0;
  }

  Future<void> _loadWealth() async {
    try {
      TotalWealthSummaryModel? backendSummary;
      try {
        backendSummary = _wealthSummaryFetcher != null
            ? await _wealthSummaryFetcher()
            : await _accountRepository.getTotalWealthSummary();
      } catch (_) {
        backendSummary = null;
      }

      final baseCurrency = (backendSummary?.baseCurrency ?? 'EGP')
          .trim()
          .toUpperCase();
      final rateCache = <String, double?>{};
      final localUnconverted = <String>[];

      Future<double?> resolveRateToBase(String rawCurrency) async {
        final normalized = rawCurrency.trim().isEmpty
            ? baseCurrency
            : rawCurrency.trim().toUpperCase();
        if (normalized == baseCurrency) return 1.0;
        if (rateCache.containsKey(normalized)) return rateCache[normalized];

        double? fetched;
        try {
          fetched = _exchangeRateFetcher != null
              ? await _exchangeRateFetcher(normalized, baseCurrency)
              : await _accountRepository.getExchangeRate(
                  normalized,
                  baseCurrency,
                );
        } catch (_) {
          fetched = null;
        }
        final valid = (fetched != null && fetched > 0) ? fetched : null;
        rateCache[normalized] = valid;
        return valid;
      }

      final prefs = await SharedPreferences.getInstance();
      final overridesJson = prefs.getString('wallet_override_balances');
      final namesJson = prefs.getString('wallet_override_names');

      final overrides = <String, double>{};
      if (overridesJson != null) {
        try {
          final decoded = jsonDecode(overridesJson) as Map<String, dynamic>;
          decoded.forEach((key, val) {
            if (val is num) overrides[key] = val.toDouble();
          });
        } catch (_) {}
      }

      final names = <String, String>{};
      if (namesJson != null) {
        try {
          final decoded = jsonDecode(namesJson) as Map<String, dynamic>;
          decoded.forEach((key, val) {
            if (val is String) names[key] = val;
          });
        } catch (_) {}
      }

      List<AccountItem> accounts = const [];
      bool isFromCache = false;
      try {
        if (_accountsWithSourceFetcher != null) {
          final res = await _accountsWithSourceFetcher();
          accounts = res.accounts;
          isFromCache = res.isFromCache;
        } else if (_accountsFetcher != null) {
          accounts = await _accountsFetcher();
          isFromCache = false;
        } else {
          final res = await _accountRepository.getAccountsWithSource();
          accounts = res.accounts;
          isFromCache = res.isFromCache;
        }
      } catch (_) {
        isFromCache = true;
        final customAccountsJson = prefs.getString('wallet_custom_accounts');
        if (customAccountsJson != null) {
          try {
            final list = jsonDecode(customAccountsJson) as List<dynamic>;
            accounts = list
                .whereType<Map<String, dynamic>>()
                .map(AccountItem.fromJson)
                .toList();
          } catch (_) {}
        }
      }

      double assets = 0;
      double debt = 0;
      double spendable = 0;
      double expectedMonthlyCertYield = 0;
      final assetsList = <WealthItem>[];
      final debtList = <WealthItem>[];

      for (final acc in accounts) {
        final id = acc.id;
        final name = isFromCache ? (names[id] ?? acc.name) : acc.name;
        final type = acc.type;
        final statusLower = acc.status.toLowerCase();
        if (acc.excludeFromTotal ||
            statusLower == 'closed' ||
            statusLower == 'written_off' ||
            statusLower == 'sold' ||
            statusLower == 'removed' ||
            (acc.isArchived && acc.type.toLowerCase() != 'portfolio')) {
          continue;
        }

        final currency = acc.currency.trim().isEmpty
            ? baseCurrency
            : acc.currency.trim().toUpperCase();
        final backendExcluded =
            backendSummary?.unconvertedCurrencies.contains(currency) ?? false;
        final rateToBase = backendExcluded
            ? null
            : await resolveRateToBase(currency);
        if (rateToBase == null) {
          if (!localUnconverted.contains(currency)) {
            localUnconverted.add(currency);
          }
          continue;
        }

        final rawBal = isFromCache ? (overrides[id] ?? acc.balance) : acc.balance;
        final pendingCap = acc.pendingCapitalAdjustment;
        final rawEffectiveBal = (type == 'investment' || type == 'certificate')
            ? math.max(0.0, rawBal + pendingCap)
            : rawBal;
        final bal =
            (rawEffectiveBal * rateToBase * 100).roundToDouble() / 100.0;
        final isForeign = currency != baseCurrency;
        final fmt = NumberFormat('#,##0.##', 'en_US');
        final originalTag = isForeign
            ? '${fmt.format(rawEffectiveBal.abs())} $currency'
            : null;

        if (type == 'credit_card' || bal < 0) {
          final debtAmount = bal.abs();
          debt += debtAmount;
          debtList.add(
            WealthItem(
              id: id,
              name: name,
              type: type,
              balance: debtAmount,
              originalBalance: isForeign ? rawEffectiveBal.abs() : null,
              originalCurrency: isForeign ? currency : null,
              icon: Icons.credit_card_rounded,
              color: const Color(0xFFF87171),
              subtitle: originalTag != null
                  ? 'بطاقة ائتمان / التزام · $originalTag'
                  : 'بطاقة ائتمان / التزام',
              subtitleEn: originalTag != null
                  ? 'Credit / Liability · $originalTag'
                  : 'Credit / Liability',
            ),
          );
        } else {
          assets += bal;
          if (type == 'main' ||
              type == 'bank' ||
              type == 'cash' ||
              type == 'ewallet' ||
              type == 'savings') {
            spendable += bal;
          }
          IconData icon = Icons.account_balance_wallet_rounded;
          Color color = const Color(0xFF38BDF8);
          String subtitle = 'حساب مالي';

          if (type == 'gold') {
            icon = Icons.auto_awesome_rounded;
            color = const Color(0xFFFBBF24);
            final karat = acc.metalKarat ?? '21';
            final grams = acc.metalWeightGrams ?? 0.0;
            subtitle = 'ذهب عيار $karat · ${grams.toStringAsFixed(1)} جم';
          } else if (type == 'silver') {
            icon = Icons.blur_on_rounded;
            color = const Color(0xFFE2E8F0);
            final karat = acc.metalKarat ?? '925';
            final grams = acc.metalWeightGrams ?? 0.0;
            subtitle = 'فضة عيار $karat · ${grams.toStringAsFixed(1)} جم';
          } else if (type == 'portfolio') {
            icon = Icons.candlestick_chart_rounded;
            color = const Color(0xFF6366F1);
            final broker = acc.investmentPlatform ?? 'Other';
            subtitle = 'محفظة استثمارية · $broker';
          } else if (type == 'certificate') {
            icon = Icons.verified_rounded;
            color = const Color(0xFF34D399);
            final certRate = acc.annualYieldRate;
            subtitle = certRate != null && certRate > 0
                ? 'شهادة ادخار بنكية · ${certRate.toStringAsFixed(1)}%'
                : 'شهادة ادخار بنكية';
            expectedMonthlyCertYield += computeMonthlyCertificateYieldForAccount(
              principalInBase: bal,
              annualYieldRate: certRate,
              subscriptionActive: acc.certificateSubscriptionActive,
            );
          } else if (type == 'investment') {
            final propCat = acc.propertyCategory;
            if (propCat == 'stocks_crypto') {
              final platform = acc.investmentPlatform;
              final invested = acc.totalInvestedAmount;
              if (platform == 'crypto') {
                icon = CupertinoIcons.bitcoin;
              } else if (platform == 'us_stocks') {
                icon = CupertinoIcons.globe;
              } else {
                icon = CupertinoIcons.chart_bar_alt_fill;
              }
              if (invested != null && invested > 0) {
                final pnl = rawEffectiveBal - invested;
                final pct = (pnl / invested) * 100;
                final sign = pnl >= 0 ? '+' : '';
                subtitle =
                    '${platform == "crypto" ? "كريبتو" : (platform == "us_stocks" ? "أسهم عالمية" : "بورصة")} · $sign${pct.toStringAsFixed(1)}%';
              } else {
                subtitle = platform == 'crypto'
                    ? 'عملات رقمية'
                    : (platform == 'us_stocks'
                          ? 'أسهم أمريكية وعالمية'
                          : (platform == 'egx'
                                ? 'البورصة المصرية'
                                : 'محفظة استثمارية'));
              }
            } else if (propCat == 'fund') {
              icon = CupertinoIcons.chart_pie_fill;
              final rate = acc.annualYieldRate?.toString() ?? '';
              subtitle = rate.isNotEmpty
                  ? 'صندوق نقدي · $rate% سنوياً'
                  : 'صندوق استثماري';
            } else if (propCat == 'apartment') {
              icon = CupertinoIcons.building_2_fill;
              subtitle = 'عقار / شقة';
            } else if (propCat == 'car') {
              icon = CupertinoIcons.car_detailed;
              subtitle = 'سيارة';
            } else if (propCat == 'business') {
              icon = CupertinoIcons.briefcase_fill;
              subtitle = 'مشروع / شركة';
            } else {
              icon = CupertinoIcons.cube_box_fill;
              subtitle = 'أصل استثماري';
            }
            if (pendingCap.abs() >= 0.01 &&
                (propCat == 'car' ||
                    propCat == 'apartment' ||
                    propCat == 'business' ||
                    propCat == 'other' ||
                    propCat == 'somethingelse')) {
              final sign = pendingCap > 0 ? '+' : '-';
              subtitle =
                  '$subtitle · سوقي ${fmt.format(rawBal)} ($sign${fmt.format(pendingCap.abs())} غير مُقيّم)';
            }
            color = const Color(0xFFA78BFA);
          } else if (type == 'savings') {
            icon = Icons.savings_rounded;
            color = const Color(0xFF10B981);
            subtitle = 'خزنة ادخار / جمعية';
          }

          if (originalTag != null) {
            subtitle = '$subtitle · $originalTag';
          }

          assetsList.add(
            WealthItem(
              id: id,
              name: name,
              type: type,
              balance: bal,
              originalBalance: isForeign ? rawEffectiveBal : null,
              originalCurrency: isForeign ? currency : null,
              icon: icon,
              color: color,
              subtitle: subtitle,
            ),
          );
        }
      }

      if (assetsList.isEmpty && debtList.isEmpty && localUnconverted.isEmpty) {
        // Try to load fresh balance from API for the selected wealth period,
        // falling back to the cached home data when the API is unreachable.
        double realBalance = 0.0;
        try {
          final now = DateTime.now();
          final days = _wealthPeriod.days;
          final fromDate = days != null
              ? DateTime(
                  now.year,
                  now.month,
                  now.day,
                ).subtract(Duration(days: days - 1))
              : DateTime(2000);
          final toDate = DateTime(now.year, now.month, now.day, 23, 59, 59);
          final homeData = await _repository.getHomeData(
            fromDate: fromDate,
            toDate: toDate,
          );
          realBalance = homeData.balance.totalBalance;
        } catch (_) {
          // Fallback: use cached home data
          final cachedHome = await WalletCacheService.getHome();
          realBalance = cachedHome != null
              ? (WalletHomeData.fromJson(cachedHome).balance.totalBalance)
              : 0.0;
        }
        assetsList.add(
          WealthItem(
            id: 'main',
            name: 'الحساب الرئيسي',
            nameEn: 'Main Account',
            type: 'main',
            balance: realBalance,
            icon: Icons.account_balance_wallet_rounded,
            color: const Color(0xFF38BDF8),
            subtitle: 'الحساب الأساسي',
            subtitleEn: 'Primary Account',
          ),
        );
        assets = realBalance;
        spendable = realBalance;
      }

      final combinedUnconverted = <String>{
        ...?backendSummary?.unconvertedCurrencies,
        ...localUnconverted,
      }.toList();

      _wealthBaseCurrency = baseCurrency;
      _isWealthFromCache = isFromCache;
      final backendAssetsTotal = backendSummary != null
          ? (backendSummary.totalLiquidBalance +
                backendSummary.totalAssetsValue)
          : 0.0;
      final useBackendTotals =
          !isFromCache &&
          backendSummary != null &&
          localUnconverted.every(
            (c) => backendSummary!.unconvertedCurrencies.contains(c),
          ) &&
          (backendAssetsTotal - assets).abs() <= 0.05 &&
          (backendSummary.totalDebtsAndCredit - debt).abs() <= 0.05;
      if (useBackendTotals) {
        _totalAssets =
            backendSummary.totalLiquidBalance + backendSummary.totalAssetsValue;
        _totalDebt = backendSummary.totalDebtsAndCredit;
        _spendable = backendSummary.totalLiquidBalance;
        _wealthConversionStatus =
            backendSummary.isPartial || combinedUnconverted.isNotEmpty
            ? 'partial'
            : 'complete';
      } else {
        _totalAssets = assets;
        _totalDebt = debt;
        _spendable = spendable;
        _expectedMonthlyCertificateYield = expectedMonthlyCertYield;
        _wealthConversionStatus = combinedUnconverted.isEmpty
            ? 'complete'
            : 'partial';
      }
      _unconvertedCurrencies = combinedUnconverted;
      _assetsList = assetsList;
      _debtList = debtList;
      _deltaAmount = 0.0;
      _deltaPercent = 0.0;
      _deltaIsPositive = true;
      _notify();
    } catch (_) {}
  }
  //#endregion

  //#region Public state

  AnalyticsPeriod get period => _period;
  WalletSummary? get summary => _summary;
  WalletSummary? get previousSummary => _previousSummary;

  bool get isLoading => _isLoading;
  bool get hasData => _summary != null;
  String? get errorMessage => _errorMessage;

  List<CategorySummary> get expenseCategories =>
      _summary?.expensesByCategory ?? const [];
  List<CategorySummary> get incomeCategories =>
      _summary?.incomeByCategory ?? const [];

  double get totalIncome => _summary?.totalIncome ?? 0;
  double get totalExpenses => _summary?.totalExpenses ?? 0;
  double get netSavings => _summary?.netSavings ?? 0;
  int get transactionCount => _summary?.transactionCount ?? 0;

  bool get isEmpty =>
      _summary == null ||
      (_summary!.transactionCount == 0 &&
          totalIncome == 0 &&
          totalExpenses == 0);

  /// Savings rate as a percentage (0..100), `null` when there is no income.
  double? get savingsRate {
    if (totalIncome <= 0) return null;
    return (netSavings / totalIncome) * 100;
  }

  double get dailyAverage {
    final days = dayCount;
    if (days <= 0) return 0;
    return totalExpenses / days;
  }

  /// Percentage change of the net savings vs. the previous period.
  double? get netChangePercent =>
      _changePercent(netSavings, _previousSummary?.netSavings);

  /// Percentage change of the expenses vs. the previous period.
  double? get expensesChangePercent =>
      _changePercent(totalExpenses, _previousSummary?.totalExpenses);

  /// Percentage change of the income vs. the previous period.
  double? get incomeChangePercent =>
      _changePercent(totalIncome, _previousSummary?.totalIncome);

  //#endregion

  //#region Date range

  DateTime get fromDate {
    if (_period == AnalyticsPeriod.custom) {
      final from = _customFrom ?? _defaultFrom;
      return DateTime(from.year, from.month, from.day);
    }
    final now = DateTime.now();
    final days = _period.days ?? 30;
    return DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: days - 1));
  }

  DateTime get toDate {
    if (_period == AnalyticsPeriod.custom) {
      final to = _customTo ?? DateTime.now();
      return DateTime(to.year, to.month, to.day, 23, 59, 59);
    }
    return DateTime.now();
  }

  int get dayCount {
    final days = toDate.difference(fromDate).inDays + 1;
    return days < 1 ? 1 : days;
  }

  DateTime get previousFromDate {
    final previousEnd = DateTime(
      fromDate.year,
      fromDate.month,
      fromDate.day,
    ).subtract(const Duration(days: 1));
    final start = previousEnd.subtract(Duration(days: dayCount - 1));
    return DateTime(start.year, start.month, start.day);
  }

  DateTime get previousToDate {
    final previousEnd = DateTime(
      fromDate.year,
      fromDate.month,
      fromDate.day,
    ).subtract(const Duration(days: 1));
    return DateTime(
      previousEnd.year,
      previousEnd.month,
      previousEnd.day,
      23,
      59,
      59,
    );
  }

  DateTime get _defaultFrom {
    final now = DateTime.now();
    return DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(const Duration(days: 29));
  }

  //#endregion

  //#region Loading

  Future<void> initialize() async {
    final code = await SharedPrefs.getCurrency();
    _currencyCode = code ?? 'EGP';
    await _loadWealth();
    await load();
    _syncSub ??= WalletDataSyncService.onDataChanged.listen((_) {
      if (!_disposed) {
        load();
      }
    });
  }

  Future<void> load() async {
    final requestId = ++_requestId;
    _errorMessage = null;
    await _loadWealth();
    if (_summary == null) {
      _isLoading = true;
    }
    // Pick up currency changes made elsewhere in the app.
    final code = await SharedPrefs.getCurrency();
    if (code != null && code != _currencyCode) {
      _currencyCode = code;
    }
    _notify();

    try {
      final summary = await _repository.getSummary(
        fromDate: fromDate,
        toDate: toDate,
      );
      if (requestId != _requestId) return;

      _applySummary(summary);
      _isLoading = false;
      _notify();

      // The comparison window is loaded afterwards so the main numbers show
      // up as fast as possible; a failure there only hides the deltas.
      await _loadPreviousPeriod(requestId);
    } catch (error) {
      if (requestId != _requestId) return;
      _isLoading = false;

      final seeded = _withSeedData(null, fromDate, toDate);
      if (seeded != null) {
        // Keep the dashboard populated even when the API is unreachable.
        _summary = seeded;
        _summaryIsSeeded = true;
        _errorMessage = _cleanError(error);
        _notify();
        await _loadPreviousPeriod(requestId);
      } else {
        _errorMessage = _cleanError(error);
        _notify();
      }
    }
  }

  Future<void> refresh() => load();

  Future<void> setPeriod(
    AnalyticsPeriod period, {
    DateTime? from,
    DateTime? to,
  }) async {
    if (period == AnalyticsPeriod.custom) {
      if (from != null) _customFrom = from;
      if (to != null) _customTo = to;
      if (_customFrom == null || _customTo == null) return;
    }

    _period = period;
    _summary = null;
    _previousSummary = null;
    _isLoading = true;
    _errorMessage = null;
    _notify();

    await load();
  }

  Future<void> _loadPreviousPeriod(int requestId) async {
    WalletSummary? previous;

    if (_summaryIsSeeded) {
      // The sample data is too sparse for a literal previous window, so derive
      // a plausible comparison from the current numbers instead.
      final current = _summary;
      if (current != null && !isBlankSummary(current)) {
        previous = scaleSampleSummary(current);
      }
    } else {
      try {
        previous = await _repository.getSummary(
          fromDate: previousFromDate,
          toDate: previousToDate,
        );
      } catch (_) {
        // Comparison is a nice-to-have; leave the deltas hidden.
      }
    }

    if (requestId != _requestId) return;
    _previousSummary = previous;
    _notify();
  }

  /// Stores [summary], seeding it when it has no content.
  void _applySummary(WalletSummary summary) {
    final hasRealData = !isBlankSummary(summary);
    if (hasRealData) {
      _summary = summary;
      _summaryIsSeeded = false;
      return;
    }

    final seeded = _withSeedData(summary, fromDate, toDate);
    _summary = seeded;
    _summaryIsSeeded =
        seeded != null &&
        !identical(seeded, summary) &&
        !isBlankSummary(seeded);
  }

  /// Returns [summary] when it has content, otherwise the sample summary for
  /// the requested range (or `null` when seeding is disabled).
  WalletSummary? _withSeedData(
    WalletSummary? summary,
    DateTime from,
    DateTime to,
  ) {
    if (summary != null && !isBlankSummary(summary)) return summary;
    if (!seedSampleData) return summary;

    final seeded = buildSampleSummary(from: from, to: to);
    if (!isBlankSummary(seeded)) return seeded;
    return summary;
  }

  String _cleanError(Object error) {
    final text = error.toString();
    return text.startsWith('Exception: ')
        ? text.substring('Exception: '.length)
        : text;
  }

  //#endregion

  //#region Formatting

  String formatAmount(
    double amount, {
    required bool isAr,
    bool decimals = true,
    bool withSign = false,
    String? currencyCode,
  }) {
    final symbol = getCurrencySymbol(currencyCode ?? _currencyCode, isAr: isAr);
    final value = MoneyFormatter.format(
      amount.abs(),
      maxDecimals: decimals ? 2 : 0,
    );
    final negative = amount < 0;
    final sign = withSign ? (negative ? '−' : '+') : (negative ? '−' : '');
    return isAr ? '$sign$value $symbol' : '$sign$symbol $value';
  }

  String formatWealthAmount(
    double amount, {
    required bool isAr,
    bool decimals = true,
    bool withSign = false,
  }) => formatAmount(
    amount,
    isAr: isAr,
    decimals: decimals,
    withSign: withSign,
    currencyCode: _wealthBaseCurrency,
  );

  String formatPercent(double value, {bool withSign = true}) {
    final absolute = value.abs();
    final digits = absolute >= 100 ? 0 : 1;
    final sign = withSign ? (value >= 0 ? '+' : '−') : (value < 0 ? '−' : '');
    // Keep the sign on the left even inside RTL layouts.
    return '\u200E$sign${absolute.toStringAsFixed(digits)}%';
  }

  //#endregion

  double? _changePercent(double current, double? previous) {
    if (previous == null || previous == 0) return null;
    return ((current - previous) / previous) * 100;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    SharedPrefs.currencyNotifier.removeListener(_onCurrencyPreferenceChanged);
    _syncSub?.cancel();
    super.dispose();
  }
}
