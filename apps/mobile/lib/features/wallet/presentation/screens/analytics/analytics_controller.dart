import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:my_wallet/core/constants/currency_constants.dart';
import 'package:my_wallet/core/data/data_scope.dart';
import 'package:my_wallet/core/data/request_coordinator.dart';
import 'package:my_wallet/core/data/shared_data_layer.dart';
import 'package:my_wallet/core/services/wallet_cache_service.dart';
import 'package:my_wallet/core/services/wallet_data_sync_service.dart';
import 'package:my_wallet/core/utils/money_formatter.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/data/models/savings_goal_models.dart';
import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/account_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/savings_goal_repository.dart';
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
    Future<WealthHistoryModel?> Function(String range)? wealthHistoryFetcher,
    Future<List<SavingsGoalModel>> Function()? savingsGoalsFetcher,
    this.seedSampleData = false,
  }) : _repository = repository ?? WalletRepository(),
       _accountRepository = accountRepository ?? AccountRepository(),
       _accountsFetcher = accountsFetcher,
       _accountsWithSourceFetcher = accountsWithSourceFetcher,
       _exchangeRateFetcher = exchangeRateFetcher,
       _wealthSummaryFetcher = wealthSummaryFetcher,
       _wealthHistoryFetcher = wealthHistoryFetcher,
       _savingsGoalsFetcher = savingsGoalsFetcher {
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
  final Future<WealthHistoryModel?> Function(String range)? _wealthHistoryFetcher;
  final Future<List<SavingsGoalModel>> Function()? _savingsGoalsFetcher;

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
  bool _initialized = false;
  String _activeUserScope = 'guest';
  Future<void>? _inFlightWealthLoad;
  Future<void>? _inFlightSummaryLoad;
  final Map<String, Future<void>> _inFlightHistoryLoads = {};
  final Map<String, int> _historyRequestIds = {};
  int _wealthRequestId = 0;
  StreamSubscription<void>? _syncSub;

  void _onCurrencyPreferenceChanged() {
    final nextCode = SharedPrefs.currencyNotifier.value.trim().toUpperCase();
    final normalized = nextCode.isEmpty ? 'EGP' : nextCode;
    final changed = normalized != _currencyCode || normalized != _wealthBaseCurrency;
    _currencyCode = normalized;
    if (!changed) {
      _notify();
      return;
    }
    _resetWealthInMemoryState(baseCurrency: normalized);
    _notify();
    unawaited(_hydrateAndRefreshAfterCurrencyChange());
  }

  Future<void> _hydrateAndRefreshAfterCurrencyChange() async {
    await _hydrateWealthFromCache();
    if (_disposed) return;
    _notify();
    await _loadWealth(forceRefresh: true, includeHistory: true);
  }

  //#region Wealth State
  WealthTab _wealthTab = WealthTab.netWorth;
  WealthPeriod _wealthPeriod = WealthPeriod.oneMonth;
  WealthLoadStatus _wealthLoadStatus = WealthLoadStatus.initialLoading;
  String? _wealthError;
  DateTime? _wealthLastUpdatedAt;
  bool _wealthSnapshotDirty = false;

  double _totalAssets = 0.0;
  double _totalDebt = 0.0;
  double _spendable = 0.0;
  double _expectedMonthlyCertificateYield = 0.0;
  double _deltaAmount = 0.0;
  double _deltaPercent = 0.0;
  bool _deltaIsPositive = true;
  bool _hasReliableWealthDelta = false;
  DateTime? _deltaStartDate;
  String _wealthBaseCurrency = 'EGP';
  String _wealthConversionStatus = 'complete';
  List<String> _unconvertedCurrencies = const [];
  bool _isWealthFromCache = false;
  final Map<String, WealthHistoryModel> _wealthHistoryByRange = {};
  final Map<String, DateTime> _wealthHistoryUpdatedAtByRange = {};
  final Map<String, bool> _wealthHistoryDirtyByRange = {};
  final Set<String> _loadingHistoryRanges = {};
  final Map<String, String?> _wealthHistoryErrorsByRange = {};

  List<WealthItem> _assetsList = const [];
  List<WealthItem> _debtList = const [];
  List<SavingsGoalModel> _savingsGoals = const [];
  List<AccountItem> _rawAccounts = const [];
  Map<String, AccountItem> _accountsById = const {};

  List<SavingsGoalModel> get savingsGoals => _savingsGoals;
  List<AccountItem> get rawAccounts => _rawAccounts;
  AccountItem? rawAccountById(String id) => _accountsById[id];

  WealthTab get wealthTab => _wealthTab;
  WealthPeriod get wealthPeriod => _wealthPeriod;
  WealthLoadStatus get wealthLoadStatus => _wealthLoadStatus;
  String? get wealthError => _wealthError;
  DateTime? get wealthLastUpdatedAt => _wealthLastUpdatedAt;
  bool get hasWealthData =>
      _assetsList.isNotEmpty ||
      _debtList.isNotEmpty ||
      _wealthLastUpdatedAt != null ||
      _isWealthFromCache;
  bool get isWealthBackgroundRefreshing =>
      _wealthLoadStatus == WealthLoadStatus.backgroundRefreshing ||
      (isWealthHistoryLoading && hasWealthHistory);
  bool get isWealthStale =>
      _wealthLoadStatus == WealthLoadStatus.staleCache ||
      _wealthSnapshotDirty ||
      (_wealthHistoryDirtyByRange[_wealthPeriod.apiRange] ?? false);

  double get netWorth => _totalAssets - _totalDebt;
  double get totalAssets => _totalAssets;
  double get totalDebt => _totalDebt;
  double get spendable => _spendable;
  double get deltaAmount => _deltaAmount;
  double get deltaPercent => _deltaPercent;
  bool get deltaIsPositive => _deltaIsPositive;
  bool get hasReliableWealthDelta => _hasReliableWealthDelta;
  DateTime? get deltaStartDate => _deltaStartDate;
  String get wealthBaseCurrency => _wealthBaseCurrency;
  String get wealthConversionStatus => _wealthConversionStatus;
  List<String> get unconvertedCurrencies => _unconvertedCurrencies;
  bool get hasUnconvertedCurrencies =>
      _wealthConversionStatus == 'partial' || _unconvertedCurrencies.isNotEmpty;
  bool get isWealthFromCache => _isWealthFromCache;
  bool get isWealthHistoryLoading =>
      _loadingHistoryRanges.contains(_wealthPeriod.apiRange);
  String? get wealthHistoryError =>
      _wealthHistoryErrorsByRange[_wealthPeriod.apiRange];
  DateTime? get wealthHistoryLastUpdatedAt =>
      _wealthHistoryUpdatedAtByRange[_wealthPeriod.apiRange];
  WealthHistoryModel? get wealthHistory =>
      _wealthHistoryByRange[_wealthPeriod.apiRange];
  List<WealthHistoryPointModel> get wealthHistoryPoints =>
      wealthHistory?.points ?? const [];
  bool get hasWealthHistory =>
      (wealthHistory?.hasHistory ?? false) && wealthHistoryPoints.length >= 2;
  bool get isWealthHistoryPartial => wealthHistory?.isPartialHistory ?? false;
  List<String> get wealthHistoryPartialReasons =>
      wealthHistory?.partialReasonCodes ?? const [];

  /// Concise offline/cache banner label including last update timestamp and completeness state.
  String formatWealthOfflineNotice(bool isAr) {
    final ts = _wealthLastUpdatedAt != null
        ? DateFormat('d MMM, h:mm a').format(_wealthLastUpdatedAt!.toLocal())
        : null;
    final notes = <String>[];
    if (isWealthHistoryPartial) {
      notes.add(isAr ? 'بيانات غير مكتملة' : 'Incomplete history');
    }
    if (hasUnconvertedCurrencies) {
      notes.add(isAr ? 'تحويل عملات غير مكتمل' : 'Unconverted currencies');
    }
    final tsPart = ts != null ? ' ($ts)' : '';
    final notesPart = notes.isNotEmpty ? ' • ${notes.join(' · ')}' : '';
    return isAr
        ? 'تعذّر التحديث — عرض آخر بيانات محفوظة$tsPart$notesPart'
        : 'Refresh failed — showing saved data$tsPart$notesPart';
  }

  List<WealthItem> get assetsList => _assetsList;
  List<WealthItem> get debtList => _debtList;

  List<WealthItem> get spendableAccounts => _assetsList
      .where((a) => a.groupKind == WealthGroupKind.spendable)
      .toList();

  List<WealthItem> get thingsYouOwnAccounts => _assetsList
      .where((a) => a.groupKind != WealthGroupKind.spendable)
      .toList();

  static WealthGroupKind classifyAssetGroup({
    required String type,
    String? propertyCategory,
  }) {
    final normType = type.trim().toLowerCase();
    final normProp = (propertyCategory ?? '')
        .trim()
        .toLowerCase()
        .replaceAll('_', '');
    if (normType == 'main' ||
        normType == 'bank' ||
        normType == 'cash' ||
        normType == 'ewallet') {
      return WealthGroupKind.spendable;
    }
    if (normType == 'portfolio' ||
        (normType == 'investment' && normProp == 'stockscrypto')) {
      return WealthGroupKind.stocksAndCrypto;
    }
    if ((normType == 'investment' && normProp == 'car') ||
        normType == 'vehicle') {
      return WealthGroupKind.vehicles;
    }
    if (normType == 'gold' || normType == 'silver') {
      return WealthGroupKind.goldAndSilver;
    }
    if (normType == 'certificate') {
      return WealthGroupKind.bankCertificates;
    }
    if (normType == 'investment' ||
        normType == 'property' ||
        normType == 'real_estate' ||
        normType == 'savings') {
      return WealthGroupKind.investments;
    }
    return WealthGroupKind.otherAssets;
  }

  static IconData iconForGroup(WealthGroupKind kind) {
    switch (kind) {
      case WealthGroupKind.spendable:
        return CupertinoIcons.money_dollar_circle;
      case WealthGroupKind.stocksAndCrypto:
        return CupertinoIcons.chart_bar_alt_fill;
      case WealthGroupKind.investments:
        return CupertinoIcons.briefcase_fill;
      case WealthGroupKind.vehicles:
        return CupertinoIcons.car_detailed;
      case WealthGroupKind.goldAndSilver:
        return CupertinoIcons.sparkles;
      case WealthGroupKind.bankCertificates:
        return CupertinoIcons.doc_checkmark_fill;
      case WealthGroupKind.otherAssets:
        return CupertinoIcons.cube_box_fill;
      case WealthGroupKind.debt:
        return CupertinoIcons.creditcard_fill;
    }
  }

  List<WealthGroup> wealthGroupsForTab(WealthTab tab) {
    const assetOrder = [
      WealthGroupKind.spendable,
      WealthGroupKind.stocksAndCrypto,
      WealthGroupKind.investments,
      WealthGroupKind.vehicles,
      WealthGroupKind.goldAndSilver,
      WealthGroupKind.bankCertificates,
      WealthGroupKind.otherAssets,
    ];

    final groups = <WealthGroup>[];
    if (tab == WealthTab.netWorth || tab == WealthTab.assets) {
      for (final kind in assetOrder) {
        final items = _assetsList.where((i) => i.groupKind == kind).toList();
        if (items.isNotEmpty || kind == WealthGroupKind.spendable) {
          final total = items.fold<double>(0.0, (sum, i) => sum + i.balance);
          groups.add(
            WealthGroup(
              kind: kind,
              items: items,
              total: total,
              icon: iconForGroup(kind),
            ),
          );
        }
      }
    }

    if ((tab == WealthTab.netWorth || tab == WealthTab.debt) &&
        _debtList.isNotEmpty) {
      final debtTotal = _debtList.fold<double>(0.0, (sum, i) => sum + i.balance);
      groups.add(
        WealthGroup(
          kind: WealthGroupKind.debt,
          items: _debtList,
          total: debtTotal,
          icon: iconForGroup(WealthGroupKind.debt),
        ),
      );
    }

    return groups;
  }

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
    _recomputeWealthDeltas();
    _notify();
  }

  Future<void> setWealthPeriod(WealthPeriod period) async {
    if (_wealthPeriod == period) return;
    _wealthPeriod = period;
    final range = period.apiRange;
    final expectedScope = _activeUserScope;
    final expectedCurrency = _wealthBaseCurrency;

    // Immediately hydrate cached history for this specific period if not in memory,
    // so switching periods never shows another period's chart.
    if (!_wealthHistoryByRange.containsKey(range)) {
      final cached = await WalletCacheService.getWealthHistory(
        userScope: expectedScope,
        baseCurrency: expectedCurrency,
        range: range,
      );
      if (cached != null &&
          !_disposed &&
          _wealthPeriod == period &&
          expectedScope == _activeUserScope &&
          expectedScope == WalletCacheService.resolveCurrentUserScope() &&
          expectedCurrency == _wealthBaseCurrency) {
        final rawData = cached['data'];
        if (rawData is Map<String, dynamic>) {
          try {
            _wealthHistoryByRange[range] = WealthHistoryModel.fromJson(rawData);
            final savedAtStr = cached['savedAt']?.toString();
            if (savedAtStr != null) {
              _wealthHistoryUpdatedAtByRange[range] =
                  DateTime.tryParse(savedAtStr)?.toLocal() ?? DateTime.now();
            }
            _wealthHistoryDirtyByRange[range] = cached['dirty'] == true;
          } catch (_) {}
        }
      }
    }

    _recomputeWealthDeltas();
    _notify();

    // Only fetch chart history for the selected period (avoid re-fetching accounts/summary).
    await _loadWealthHistory(range);
  }

  Future<void> refreshWealth({bool forceRefresh = true}) =>
      _loadWealth(forceRefresh: forceRefresh, includeHistory: true);

  double get currentWealthBase {
    return _wealthTab == WealthTab.debt
        ? _totalDebt
        : (_wealthTab == WealthTab.assets ? _totalAssets : netWorth);
  }

  /// Current wealth value for the active tab only when wealth has actually
  /// loaded and the user has non-zero wealth/accounts on that tab.
  double? get knownCurrentChartValue {
    if (!hasWealthData) return null;
    switch (_wealthTab) {
      case WealthTab.assets:
        if (_assetsList.isEmpty || _totalAssets == 0) return null;
        return _totalAssets;
      case WealthTab.debt:
        if (_debtList.isEmpty || _totalDebt == 0) return null;
        return _totalDebt;
      case WealthTab.netWorth:
        if ((_assetsList.isEmpty && _debtList.isEmpty) ||
            (_totalAssets == 0 && _totalDebt == 0)) {
          return null;
        }
        return netWorth;
    }
  }

  List<double> get trendPoints {
    final pts = wealthHistoryPoints;
    if (pts.isEmpty) return const [];
    return pts.map((p) {
      switch (_wealthTab) {
        case WealthTab.assets:
          return p.totalAssets;
        case WealthTab.debt:
          return p.totalDebtsAndCredit;
        case WealthTab.netWorth:
          return p.netWorth;
      }
    }).toList();
  }

  double get chartMinY {
    final pts = trendPoints;
    if (pts.isEmpty) return 0.0;
    final minVal = pts.reduce(math.min);
    final maxVal = pts.reduce(math.max);
    if (minVal == maxVal) {
      if (minVal == 0.0) return -50.0;
      final pad = math.max(minVal.abs() * 0.15, 50.0);
      return minVal - pad;
    }
    final span = maxVal - minVal;
    return minVal - span * 0.10;
  }

  double get chartMaxY {
    final pts = trendPoints;
    if (pts.isEmpty) return 100.0;
    final minVal = pts.reduce(math.min);
    final maxVal = pts.reduce(math.max);
    if (minVal == maxVal) {
      if (maxVal == 0.0) return 50.0;
      final pad = math.max(maxVal.abs() * 0.15, 50.0);
      return maxVal + pad;
    }
    final span = maxVal - minVal;
    return maxVal + span * 0.08;
  }

  void _recomputeWealthDeltas() {
    final rawPts = wealthHistoryPoints;
    final values = trendPoints;
    if (rawPts.length < 2 || values.length < 2 || rawPts.last.isPartial) {
      _hasReliableWealthDelta = false;
      _deltaStartDate = null;
      _deltaAmount = 0.0;
      _deltaPercent = 0.0;
      _deltaIsPositive = true;
      return;
    }

    // Find earliest non-partial point prior to the latest point so we never
    // compare a partial historical point against a complete current point.
    var startIdx = -1;
    for (var i = 0; i < rawPts.length - 1; i++) {
      if (!rawPts[i].isPartial) {
        startIdx = i;
        break;
      }
    }
    if (startIdx < 0) {
      _hasReliableWealthDelta = false;
      _deltaStartDate = null;
      _deltaAmount = 0.0;
      _deltaPercent = 0.0;
      _deltaIsPositive = true;
      return;
    }

    final startVal = values[startIdx];
    final endVal = values.last;
    _hasReliableWealthDelta = true;
    _deltaStartDate = rawPts[startIdx].date;
    _deltaAmount = endVal - startVal;
    _deltaPercent = startVal != 0.0
        ? ((_deltaAmount / startVal.abs()) * 100.0)
        : 0.0;
    _deltaIsPositive = _deltaAmount >= 0.0;
  }

  bool isPointReliableForDelta(int index) {
    final rawPts = wealthHistoryPoints;
    if (!_hasReliableWealthDelta || index < 0 || index >= rawPts.length) {
      return false;
    }
    if (rawPts[index].isPartial) return false;
    if (_deltaStartDate != null && rawPts[index].date.isBefore(_deltaStartDate!)) {
      return false;
    }
    return true;
  }

  /// Returns the actual timestamp of the point nearest to normalized progress [t] in [0, 1].
  DateTime dateForFraction(double t) {
    final pts = wealthHistoryPoints;
    if (pts.isNotEmpty) {
      final idx = (t.clamp(0.0, 1.0) * (pts.length - 1)).round();
      return pts[idx.clamp(0, pts.length - 1)].date;
    }
    final days = _wealthPeriod.days ?? 30;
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
    return ((scrubVal - startVal) / startVal.abs()) * 100.0;
  }

  /// Returns the actual timestamp corresponding to a trend point index.
  DateTime dateForPointIndex(int index) {
    final pts = wealthHistoryPoints;
    if (pts.isEmpty) return DateTime.now();
    final clampedIdx = index.clamp(0, pts.length - 1);
    return pts[clampedIdx].date;
  }

  String firstPointDateLabel({required bool isAr}) {
    final pts = wealthHistoryPoints;
    if (pts.isEmpty) return '—';
    return DateFormat('d MMM', isAr ? 'ar' : 'en').format(pts.first.date);
  }

  String lastPointDateLabel({required bool isAr}) {
    final pts = wealthHistoryPoints;
    if (pts.isEmpty) return isAr ? 'اليوم' : 'Today';
    final last = pts.last.date;
    final now = DateTime.now();
    if (last.year == now.year && last.month == now.month && last.day == now.day) {
      return isAr ? 'اليوم' : 'Today';
    }
    return DateFormat('d MMM', isAr ? 'ar' : 'en').format(last);
  }

  /// Returns localized date string for a trend point index.
  String formatPointDate(int index, {required bool isAr}) {
    final date = dateForPointIndex(index);
    final format = DateFormat('d MMM yyyy', isAr ? 'ar' : 'en');
    return format.format(date);
  }

  String formatShortDate(DateTime date, {required bool isAr}) {
    return DateFormat('d MMM', isAr ? 'ar' : 'en').format(date);
  }

  /// Calculates value difference between reliable comparison start and given point value.
  double deltaForPointIndex(int index, double currentPointVal) {
    final rawPts = wealthHistoryPoints;
    final points = trendPoints;
    if (points.isEmpty || !isPointReliableForDelta(index)) return 0.0;
    final startIdx = rawPts.indexWhere((p) => !p.isPartial);
    if (startIdx < 0 || startIdx >= points.length) return 0.0;
    final startVal = points[startIdx];
    return currentPointVal - startVal;
  }

  /// Calculates percentage change between reliable comparison start and given point value.
  double deltaPercentForPointIndex(int index, double currentPointVal) {
    final rawPts = wealthHistoryPoints;
    final points = trendPoints;
    if (points.isEmpty || !isPointReliableForDelta(index)) return 0.0;
    final startIdx = rawPts.indexWhere((p) => !p.isPartial);
    if (startIdx < 0 || startIdx >= points.length) return 0.0;
    final startVal = points[startIdx];
    if (startVal == 0.0) return 0.0;
    return ((currentPointVal - startVal) / startVal.abs()) * 100.0;
  }

  void _resetForUserSwitch(String newScope) {
    if (newScope == _activeUserScope) return;
    _activeUserScope = newScope;
    final preferredCurrency = _currencyCode.trim().isEmpty
        ? 'EGP'
        : _currencyCode.trim().toUpperCase();
    _resetWealthInMemoryState(baseCurrency: preferredCurrency);
  }

  void _resetWealthInMemoryState({required String baseCurrency}) {
    _wealthRequestId++;
    _inFlightWealthLoad = null;
    _inFlightSummaryLoad = null;
    _inFlightHistoryLoads.clear();
    _historyRequestIds.clear();
    _totalAssets = 0.0;
    _totalDebt = 0.0;
    _spendable = 0.0;
    _expectedMonthlyCertificateYield = 0.0;
    _deltaAmount = 0.0;
    _deltaPercent = 0.0;
    _deltaIsPositive = true;
    _hasReliableWealthDelta = false;
    _deltaStartDate = null;
    _wealthBaseCurrency = baseCurrency;
    _wealthConversionStatus = 'complete';
    _unconvertedCurrencies = const [];
    _isWealthFromCache = false;
    _wealthSnapshotDirty = false;
    _wealthLastUpdatedAt = null;
    _wealthError = null;
    _wealthLoadStatus = WealthLoadStatus.initialLoading;
    _wealthHistoryByRange.clear();
    _wealthHistoryUpdatedAtByRange.clear();
    _wealthHistoryDirtyByRange.clear();
    _wealthHistoryErrorsByRange.clear();
    _loadingHistoryRanges.clear();
    _assetsList = const [];
    _debtList = const [];
    _savingsGoals = const [];
    _rawAccounts = const [];
    _accountsById = const {};
    _summary = null;
    _previousSummary = null;
  }

  Future<void> _hydrateWealthFromCache() async {
    final scope = WalletCacheService.resolveCurrentUserScope();
    _resetForUserSwitch(scope);
    final expectedCurrency = _wealthBaseCurrency;

    final snapshot = await WalletCacheService.getWealthSnapshot(
      userScope: scope,
      baseCurrency: expectedCurrency,
    );
    if (_disposed || scope != _activeUserScope ||
        scope != WalletCacheService.resolveCurrentUserScope() ||
        expectedCurrency != _wealthBaseCurrency) {
      return;
    }
    if (snapshot != null && !_disposed) {
      final rawData = snapshot['data'];
      if (rawData is Map<String, dynamic>) {
        try {
          final summaryJson = rawData['wealthSummary'];
          final backendSummary = summaryJson is Map<String, dynamic>
              ? TotalWealthSummaryModel.fromJson(summaryJson)
              : null;
          final rawAccountsList = rawData['accounts'] as List<dynamic>? ?? const [];
          final accounts = rawAccountsList
              .whereType<Map<String, dynamic>>()
              .map(AccountItem.fromJson)
              .toList();
          final rawGoalsList = rawData['savingsGoals'] as List<dynamic>? ?? const [];
          final goals = rawGoalsList
              .whereType<Map<String, dynamic>>()
              .map(SavingsGoalModel.fromJson)
              .toList();
          final rawRates = rawData['rates'] as Map<String, dynamic>? ?? const {};
          final cachedRates = <String, double?>{};
          rawRates.forEach((k, v) {
            if (v is num && v > 0) {
              cachedRates[k.toUpperCase()] = v.toDouble();
            }
          });

          await _computeAndApplyWealthState(
            accounts: accounts,
            goals: goals,
            backendSummary: backendSummary,
            isFromCache: true,
            presetRates: cachedRates,
            allowHomeFallback: false,
            expectedScope: scope,
            expectedCurrency: expectedCurrency,
          );
          if (_disposed || scope != _activeUserScope ||
              scope != WalletCacheService.resolveCurrentUserScope() ||
              expectedCurrency != _wealthBaseCurrency) {
            return;
          }
          final savedAtStr = snapshot['savedAt']?.toString();
          _wealthLastUpdatedAt = savedAtStr != null
              ? (DateTime.tryParse(savedAtStr)?.toLocal() ?? DateTime.now())
              : DateTime.now();
          _wealthSnapshotDirty = snapshot['dirty'] == true;
          _wealthLoadStatus = _wealthSnapshotDirty
              ? WealthLoadStatus.staleCache
              : WealthLoadStatus.ready;
        } catch (_) {}
      }
    }

    final range = _wealthPeriod.apiRange;
    final historyCache = await WalletCacheService.getWealthHistory(
      userScope: scope,
      baseCurrency: expectedCurrency,
      range: range,
    );
    if (_disposed || scope != _activeUserScope ||
        scope != WalletCacheService.resolveCurrentUserScope() ||
        expectedCurrency != _wealthBaseCurrency) {
      return;
    }
    if (historyCache != null && !_disposed) {
      final rawData = historyCache['data'];
      if (rawData is Map<String, dynamic>) {
        try {
          _wealthHistoryByRange[range] = WealthHistoryModel.fromJson(rawData);
          final savedAtStr = historyCache['savedAt']?.toString();
          if (savedAtStr != null) {
            _wealthHistoryUpdatedAtByRange[range] =
                DateTime.tryParse(savedAtStr)?.toLocal() ?? DateTime.now();
          }
          _wealthHistoryDirtyByRange[range] = historyCache['dirty'] == true;
          _recomputeWealthDeltas();
        } catch (_) {}
      }
    }
  }

  Future<void> _loadWealthHistory(String range, {bool forceRefresh = false}) {
    final existing = _inFlightHistoryLoads[range];
    if (!forceRefresh && existing != null) return existing;

    final requestId = (_historyRequestIds[range] ?? 0) + 1;
    _historyRequestIds[range] = requestId;
    final future = _performLoadWealthHistory(range, requestId);
    _inFlightHistoryLoads[range] = future;
    future.whenComplete(() {
      if (identical(_inFlightHistoryLoads[range], future)) {
        _inFlightHistoryLoads.remove(range);
      }
    });
    return future;
  }

  Future<void> _performLoadWealthHistory(String range, int requestId) async {
    _loadingHistoryRanges.add(range);
    _wealthHistoryErrorsByRange[range] = null;
    _notify();

    final scope = _activeUserScope;
    final expectedCurrency = _wealthBaseCurrency;
    try {
      final history = _wealthHistoryFetcher != null
          ? await _wealthHistoryFetcher(range).timeout(const Duration(seconds: 20))
          : await SharedDataLayer.instance.fetchCoordinated<WealthHistoryModel?>(
              dedupKey: DataScope(
                userScope: scope,
                resource: 'wealth_history',
                periodKey: range,
                displayCurrency: expectedCurrency,
              ).storageKey,
              priority: RequestPriority.high,
              fetcher: () => _accountRepository
                  .getWealthHistory(range: range)
                  .timeout(const Duration(seconds: 20)),
            );
      if (_disposed ||
          scope != _activeUserScope ||
          scope != WalletCacheService.resolveCurrentUserScope() ||
          expectedCurrency != _wealthBaseCurrency ||
          _historyRequestIds[range] != requestId) {
        return;
      }
      if (history != null) {
        _wealthHistoryByRange[range] = history;
        _wealthHistoryUpdatedAtByRange[range] = DateTime.now();
        _wealthHistoryDirtyByRange[range] = false;
        _wealthHistoryErrorsByRange[range] = null;
        unawaited(
          WalletCacheService.saveWealthHistory(
            userScope: scope,
            baseCurrency: history.baseCurrency.trim().isEmpty
                ? _wealthBaseCurrency
                : history.baseCurrency,
            range: range,
            data: history.toJson(),
          ).catchError((_) {}),
        );
      }
    } catch (e) {
      if (_disposed || scope != _activeUserScope ||
          _historyRequestIds[range] != requestId) {
        return;
      }
      _wealthHistoryErrorsByRange[range] = _cleanError(e);
    } finally {
      if (!_disposed && _historyRequestIds[range] == requestId) {
        _loadingHistoryRanges.remove(range);
        _recomputeWealthDeltas();
        _notify();
      }
    }
  }

  Future<void> _loadWealth({
    bool forceRefresh = false,
    bool includeHistory = true,
  }) {
    if (!forceRefresh && _inFlightWealthLoad != null) {
      return _inFlightWealthLoad!;
    }
    final requestId = ++_wealthRequestId;
    final future = _performLoadWealth(
      includeHistory: includeHistory,
      forceRefresh: forceRefresh,
      requestId: requestId,
    );
    _inFlightWealthLoad = future;
    future.whenComplete(() {
      if (identical(_inFlightWealthLoad, future)) {
        _inFlightWealthLoad = null;
      }
    });
    return future;
  }

  Future<void> _performLoadWealth({
    required bool includeHistory,
    required bool forceRefresh,
    required int requestId,
  }) async {
    final currentScope = WalletCacheService.resolveCurrentUserScope();
    if (currentScope != _activeUserScope) {
      await _hydrateWealthFromCache();
    }
    if (_disposed || currentScope != _activeUserScope ||
        requestId != _wealthRequestId) {
      return;
    }

    if (hasWealthData) {
      _wealthLoadStatus = WealthLoadStatus.backgroundRefreshing;
    } else {
      _wealthLoadStatus = WealthLoadStatus.initialLoading;
    }
    _wealthError = null;
    _notify();

    if (includeHistory) {
      unawaited(_loadWealthHistory(
        _wealthPeriod.apiRange,
        forceRefresh: forceRefresh,
      ));
    }

    final expectedCurrency = _wealthBaseCurrency;

    // These requests are independent. Start them together so a cold open does
    // not wait for summary, then accounts, then goals in sequence.
    Future<({List<AccountItem> accounts, bool isFromCache, Object? error})>
    fetchAccounts() async {
      try {
        if (_accountsWithSourceFetcher != null) {
          final result = await _accountsWithSourceFetcher();
          return (
            accounts: result.accounts,
            isFromCache: result.isFromCache,
            error: null,
          );
        }
        if (_accountsFetcher != null) {
          final accounts = await _accountsFetcher();
          return (accounts: accounts, isFromCache: false, error: null);
        }
        final result = await SharedDataLayer.instance
            .fetchCoordinated<({List<AccountItem> accounts, bool isFromCache})>(
              dedupKey: DataScope(
                userScope: currentScope,
                resource: 'wealth_accounts',
                displayCurrency: expectedCurrency,
              ).storageKey,
              priority: RequestPriority.critical,
              fetcher: () => _accountRepository.getAccountsWithSource(),
            );
        return (
          accounts: result.accounts,
          isFromCache: result.isFromCache,
          error: null,
        );
      } catch (error) {
        return (accounts: <AccountItem>[], isFromCache: true, error: error);
      }
    }

    Future<List<SavingsGoalModel>?> fetchGoals() async {
      try {
        return _savingsGoalsFetcher != null
            ? await _savingsGoalsFetcher()
            : await SavingsGoalRepository().getGoals();
      } catch (_) {
        return null;
      }
    }

    final accountsFuture = fetchAccounts();
    final goalsFuture = fetchGoals();

    try {
      TotalWealthSummaryModel? backendSummary;
      var summaryFailed = false;
      try {
        backendSummary = _wealthSummaryFetcher != null
            ? await _wealthSummaryFetcher()
            : await SharedDataLayer.instance.fetchCoordinated<TotalWealthSummaryModel?>(
                dedupKey: DataScope(
                  userScope: currentScope,
                  resource: 'wealth_summary',
                  displayCurrency: expectedCurrency,
                ).storageKey,
                priority: RequestPriority.critical,
                fetcher: () => _accountRepository.getTotalWealthSummary(),
              );
        summaryFailed = backendSummary == null;
      } catch (_) {
        backendSummary = null;
        summaryFailed = true;
      }

      final prefs = await SharedPreferences.getInstance();
      final overridesJson = prefs.getString(WalletCacheService.scopedAccountKey('wallet_override_balances'));
      final namesJson = prefs.getString(WalletCacheService.scopedAccountKey('wallet_override_names'));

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
      bool accountsFetchFailed = false;
      final accountResult = await accountsFuture;
      if (accountResult.error == null) {
        accounts = accountResult.accounts;
        isFromCache = accountResult.isFromCache;
      } else {
        final e = accountResult.error!;
        accountsFetchFailed = true;
        isFromCache = true;
        final customAccountsJson = prefs.getString(WalletCacheService.scopedAccountKey('wallet_custom_accounts'));
        if (customAccountsJson != null) {
          try {
            final list = jsonDecode(customAccountsJson) as List<dynamic>;
            accounts = list
                .whereType<Map<String, dynamic>>()
                .map(AccountItem.fromJson)
                .toList();
          } catch (_) {}
        }
        // If we already have valid cached Wealth data and local fallback has nothing,
        // preserve last good data instead of wiping the screen to zero.
        if (accounts.isEmpty && hasWealthData) {
          if (_disposed || currentScope != _activeUserScope ||
              requestId != _wealthRequestId) {
            return;
          }
          _wealthError = _cleanError(e);
          _wealthLoadStatus = WealthLoadStatus.errorWithCache;
          _notify();
          return;
        }
      }

      final fetchedGoals = await goalsFuture;
      final List<SavingsGoalModel> loadedGoals =
          fetchedGoals ??
          accounts
              .where(
                (a) => a.isIndependentSavingsGoal && a.savingsGoalId != null,
              )
              .map(
                (a) => SavingsGoalModel(
                  id: a.savingsGoalId!,
                  name: a.name,
                  currency: a.currency,
                  targetAmount: a.targetSavingsGoal ?? 0.0,
                  contributedAmount: a.balance,
                  totalContributedAmount: a.balance,
                  totalProgressAmount:
                      a.balance +
                      a.linkedCertificatesBalance +
                      a.linkedGoldBalance,
                  linkedCertificatesBalance: a.linkedCertificatesBalance,
                  linkedGoldBalance: a.linkedGoldBalance,
                  targetDate: a.targetDate,
                ),
              )
              .toList();

      if (_disposed || currentScope != _activeUserScope ||
          currentScope != WalletCacheService.resolveCurrentUserScope() ||
          expectedCurrency != _wealthBaseCurrency ||
          requestId != _wealthRequestId) {
        return;
      }

      if (accountsFetchFailed && summaryFailed && accounts.isEmpty && !hasWealthData) {
        _wealthLoadStatus = WealthLoadStatus.errorWithoutCache;
        _wealthError = 'Failed to load wealth data';
        _recomputeWealthDeltas();
        _notify();
        return;
      }

      final usedRates = await _computeAndApplyWealthState(
        accounts: accounts,
        goals: loadedGoals,
        backendSummary: backendSummary,
        isFromCache: isFromCache,
        overrides: overrides,
        names: names,
        allowHomeFallback: !accountsFetchFailed,
        expectedScope: currentScope,
        expectedCurrency: expectedCurrency,
        expectedRequestId: requestId,
      );

      if (_disposed || currentScope != _activeUserScope ||
          currentScope != WalletCacheService.resolveCurrentUserScope() ||
          expectedCurrency != _wealthBaseCurrency ||
          requestId != _wealthRequestId) {
        return;
      }

      if ((accountsFetchFailed || summaryFailed) && !hasWealthData) {
        _wealthLoadStatus = WealthLoadStatus.errorWithoutCache;
        _wealthError = 'Failed to load wealth data';
      } else if ((accountsFetchFailed || summaryFailed || isFromCache) &&
          hasWealthData) {
        _wealthLoadStatus = WealthLoadStatus.errorWithCache;
        _wealthError = 'Showing saved data — refresh failed';
      } else {
        _wealthLoadStatus = WealthLoadStatus.ready;
        _wealthError = null;
        _wealthSnapshotDirty = false;
        _wealthLastUpdatedAt = DateTime.now();

        if (!isFromCache) {
          final serializableRates = <String, double>{};
          usedRates.forEach((k, v) {
            if (v != null && v > 0) serializableRates[k] = v;
          });
          unawaited(
            WalletCacheService.saveWealthSnapshot(
              userScope: currentScope,
              baseCurrency: _wealthBaseCurrency,
              data: {
                if (backendSummary != null)
                  'wealthSummary': backendSummary.toJson(),
                'accounts': accounts.map((a) => a.toJson()).toList(),
                'savingsGoals': loadedGoals.map((g) => g.toJson()).toList(),
                'rates': serializableRates,
              },
            ).catchError((_) {}),
          );
        }
      }
      _recomputeWealthDeltas();
      _notify();
    } catch (e) {
      if (_disposed || currentScope != _activeUserScope ||
          requestId != _wealthRequestId) {
        return;
      }
      _wealthError = _cleanError(e);
      _wealthLoadStatus = hasWealthData
          ? WealthLoadStatus.errorWithCache
          : WealthLoadStatus.errorWithoutCache;
      _notify();
    }
  }

  Future<Map<String, double?>> _computeAndApplyWealthState({
    required List<AccountItem> accounts,
    required List<SavingsGoalModel> goals,
    required TotalWealthSummaryModel? backendSummary,
    required bool isFromCache,
    Map<String, double> overrides = const {},
    Map<String, String> names = const {},
    Map<String, double?>? presetRates,
    bool allowHomeFallback = true,
    String? expectedScope,
    String? expectedCurrency,
    int? expectedRequestId,
  }) async {
    final baseCurrency = (backendSummary?.baseCurrency ?? 'EGP')
        .trim()
        .toUpperCase();
    final rateCache = <String, double?>{
      if (presetRates != null) ...presetRates,
    };
    final localUnconverted = <String>[];

    Future<double?> resolveRateToBase(String rawCurrency) async {
      final normalized = rawCurrency.trim().isEmpty
          ? baseCurrency
          : rawCurrency.trim().toUpperCase();
      if (normalized == baseCurrency) return 1.0;
      if (rateCache.containsKey(normalized)) return rateCache[normalized];
      if (presetRates != null) return null;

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

      double assets = 0;
      double debt = 0;
      double spendable = 0;
      double expectedMonthlyCertYield = 0;
      final assetsList = <WealthItem>[];
      final debtList = <WealthItem>[];

      final rawAccounts = <AccountItem>[];
      final accountsById = <String, AccountItem>{};
      for (final acc in accounts) {
        if (!acc.isIndependentSavingsGoal) {
          rawAccounts.add(acc);
          accountsById[acc.id] = acc;
        }
        final id = acc.id;
        final name = isFromCache ? (names[id] ?? acc.name) : acc.name;
        final type = acc.type;
        if (acc.isIndependentSavingsGoal) {
          continue;
        }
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
              groupKind: WealthGroupKind.debt,
              balance: debtAmount,
              originalBalance: isForeign ? rawEffectiveBal.abs() : null,
              originalCurrency: isForeign ? currency : null,
              icon: acc.icon != Icons.account_balance_rounded
                  ? acc.icon
                  : Icons.credit_card_rounded,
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
              type == 'ewallet') {
            spendable += bal;
          }
          IconData icon = acc.icon != Icons.account_balance_rounded
              ? acc.icon
              : Icons.account_balance_wallet_rounded;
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

          final groupKind = classifyAssetGroup(
            type: type,
            propertyCategory: acc.propertyCategory,
          );
          assetsList.add(
            WealthItem(
              id: id,
              name: name,
              type: type,
              groupKind: groupKind,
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

      // Include direct cash contributed to independent SavingsGoals once in assets/NetWorth
      // (never in spendable; linked certificates/gold are already counted from their own accounts).
      _savingsGoals = goals;

      var goalAllocatedCashTotal = 0.0;
      for (final g in goals) {
        if (g.legacySavingsAccountId != null || g.contributedAmount <= 0) {
          continue;
        }
        final gCurr = g.currency.trim().isEmpty
            ? baseCurrency
            : g.currency.trim().toUpperCase();
        final backendExcluded =
            backendSummary?.unconvertedCurrencies.contains(gCurr) ?? false;
        final gRate = backendExcluded
            ? null
            : await resolveRateToBase(gCurr);
        if (gRate == null) {
          if (!localUnconverted.contains(gCurr)) {
            localUnconverted.add(gCurr);
          }
          continue;
        }
        final convertedGoalCash =
            ((g.contributedAmount * gRate) * 100).roundToDouble() / 100.0;
        assets += convertedGoalCash;
        goalAllocatedCashTotal =
            ((goalAllocatedCashTotal + convertedGoalCash) * 100)
                .roundToDouble() /
            100.0;
      }

      if (goalAllocatedCashTotal > 0) {
        assetsList.add(
          WealthItem(
            id: 'goal_allocated_cash',
            name: 'مال مخصّص غير قابل للصرف',
            nameEn: 'Allocated non-spendable cash',
            type: 'goal_allocated',
            groupKind: WealthGroupKind.otherAssets,
            balance: goalAllocatedCashTotal,
            icon: Icons.savings_rounded,
            color: const Color(0xFF10B981),
            subtitle: 'مخصّص لأهداف ادخار مستقلة',
            subtitleEn: 'Allocated to savings goals',
          ),
        );
      }

      if (allowHomeFallback &&
          assetsList.isEmpty &&
          debtList.isEmpty &&
          localUnconverted.isEmpty) {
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
            groupKind: WealthGroupKind.spendable,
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

      if (_disposed ||
          (expectedScope != null &&
              (expectedScope != _activeUserScope ||
               expectedScope != WalletCacheService.resolveCurrentUserScope())) ||
          (expectedCurrency != null &&
              expectedCurrency != _wealthBaseCurrency) ||
          (expectedRequestId != null && expectedRequestId != _wealthRequestId)) {
        return rateCache;
      }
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
            (c) => backendSummary.unconvertedCurrencies.contains(c),
          ) &&
          (backendAssetsTotal - assets).abs() <= 0.05 &&
          (backendSummary.totalDebtsAndCredit - debt).abs() <= 0.05;
      _expectedMonthlyCertificateYield = expectedMonthlyCertYield;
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
        _wealthConversionStatus = combinedUnconverted.isEmpty
            ? 'complete'
            : 'partial';
      }
      _unconvertedCurrencies = combinedUnconverted;
      _assetsList = assetsList;
      _debtList = debtList;
      _rawAccounts = rawAccounts;
      _accountsById = accountsById;
      return rateCache;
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
    final currentScope = WalletCacheService.resolveCurrentUserScope();
    if (_initialized) {
      if (currentScope != _activeUserScope) {
        await _hydrateWealthFromCache();
        _notify();
        await load(forceRefresh: true);
      } else if (_wealthSnapshotDirty ||
          _wealthLoadStatus == WealthLoadStatus.errorWithoutCache) {
        await load(forceRefresh: true);
      }
      return;
    }

    _initialized = true;
    final code = await SharedPrefs.getCurrency();
    _currencyCode = code ?? 'EGP';

    await _hydrateWealthFromCache();
    if (hasWealthData) {
      _wealthLoadStatus = _wealthSnapshotDirty
          ? WealthLoadStatus.staleCache
          : WealthLoadStatus.backgroundRefreshing;
      _notify();
    }

    _syncSub ??= WalletDataSyncService.onDataChanged.listen((_) {
      if (!_disposed) {
        _handleExternalDataMutation();
      }
    });

    await load();
  }

  void _handleExternalDataMutation() {
    _wealthSnapshotDirty = true;
    for (final key in _wealthHistoryDirtyByRange.keys.toList()) {
      _wealthHistoryDirtyByRange[key] = true;
    }
    if (hasWealthData) {
      _wealthLoadStatus = WealthLoadStatus.backgroundRefreshing;
      _notify();
    }
    unawaited(load(forceRefresh: true));
  }

  Future<void> load({bool forceRefresh = false}) {
    if (!forceRefresh && _inFlightSummaryLoad != null) {
      return _inFlightSummaryLoad!;
    }
    final future = _performLoad(forceRefresh: forceRefresh);
    _inFlightSummaryLoad = future;
    future.whenComplete(() {
      if (identical(_inFlightSummaryLoad, future)) {
        _inFlightSummaryLoad = null;
      }
    });
    return future;
  }

  Future<void> _performLoad({bool forceRefresh = false}) async {
    final requestId = ++_requestId;
    _errorMessage = null;
    if (_summary == null) {
      _isLoading = true;
    }
    // Pick up currency changes made elsewhere in the app.
    final code = await SharedPrefs.getCurrency();
    if (code != null && code != _currencyCode) {
      _currencyCode = code;
    }
    _notify();

    final wealthFuture = _loadWealth(
      forceRefresh: forceRefresh,
      includeHistory: true,
    );

    try {
      final summary = await _repository.getSummary(
        fromDate: fromDate,
        toDate: toDate,
      );
      if (requestId != _requestId) {
        await wealthFuture;
        return;
      }

      _applySummary(summary);
      _isLoading = false;
      _notify();

      // The comparison window is loaded afterwards so the main numbers show
      // up as fast as possible; a failure there only hides the deltas.
      await _loadPreviousPeriod(requestId);
    } catch (error) {
      if (requestId != _requestId) {
        await wealthFuture;
        return;
      }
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

    await wealthFuture;
  }

  Future<void> refresh() => load(forceRefresh: true);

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
