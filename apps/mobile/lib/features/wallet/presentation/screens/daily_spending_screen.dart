import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:my_wallet/core/data/offline_session_service.dart';
import 'package:my_wallet/core/data/request_coordinator.dart';
import 'package:my_wallet/core/extensions/context_extensions.dart';
import 'package:my_wallet/core/services/wallet_cache_service.dart';
import 'package:my_wallet/core/services/wallet_data_sync_service.dart';
import 'package:my_wallet/core/utils/money_formatter.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/core/widgets/app_back_button.dart';
import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/account_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/daily_spending_math.dart';
import 'package:neo_cupertino/neo_cupertino.dart';

class DailySpendingScreen extends StatefulWidget {
  final String currency;
  final WalletRepository? walletRepository;
  final AccountRepository? accountRepository;
  final DateTime? initialDate;
  final DateTime? nowOverride;
  final int? initialAccountId;
  final bool initialAllAccounts;

  const DailySpendingScreen({
    super.key,
    this.currency = 'EGP',
    this.walletRepository,
    this.accountRepository,
    this.initialDate,
    this.nowOverride,
    this.initialAccountId,
    this.initialAllAccounts = false,
  });

  @override
  State<DailySpendingScreen> createState() => _DailySpendingScreenState();
}

class _DailySpendingScreenState extends State<DailySpendingScreen> {
  late final WalletRepository _walletRepository =
      widget.walletRepository ?? WalletRepository();
  late final AccountRepository _accountRepository =
      widget.accountRepository ?? AccountRepository();

  StreamSubscription<void>? _syncSubscription;
  late DateTime _selectedDate;
  int? _selectedAccountId;
  String? _selectedAccountName;

  bool _isLoading = true;
  String? _errorMessage;
  int _requestSeq = 0;

  List<double> _dailyTotals = const [];
  double _soFar = 0.0;
  double _usualByNow = 0.0;
  double _onTrackFor = 0.0;
  int? _selectedDayIndex;
  bool _isOffline = false;
  bool _isPartialData = false;
  DateTime? _lastUpdatedAt;
  String _currencyCode = 'EGP';
  String _activeUserScope = 'guest';
  String? _loadedPaceScopeKey;

  @override
  void initState() {
    super.initState();
    _currencyCode = widget.currency.trim().isEmpty
        ? (SharedPrefs.currency ?? 'EGP')
        : widget.currency.trim().toUpperCase();
    _activeUserScope = WalletCacheService.resolveCurrentUserScope();
    SharedPrefs.currencyNotifier.addListener(_onCurrencyChanged);
    final now = widget.nowOverride ?? DateTime.now();
    _selectedDate = widget.initialDate != null
        ? DateTime(widget.initialDate!.year, widget.initialDate!.month, 1)
        : DateTime(now.year, now.month, 1);
    _selectedAccountId = widget.initialAccountId;
    if (widget.initialAllAccounts || widget.initialAccountId != null) {
      // The Home card already supplied the scope; cached spending can render
      // while account names refresh independently.
      unawaited(_loadPaceData());
      unawaited(_loadAccounts(selectDefaultMain: false));
    } else {
      _initialize();
    }
    _syncSubscription = WalletDataSyncService.onDataChanged.listen((_) {
      if (mounted) {
        _loadAccounts(selectDefaultMain: false);
        _loadPaceData(forceRefresh: true);
      }
    });
  }

  void _onCurrencyChanged() {
    if (!mounted) return;
    final next = SharedPrefs.currencyNotifier.value.trim().toUpperCase();
    final normalized = next.isEmpty ? 'EGP' : next;
    if (normalized == _currencyCode) return;
    setState(() {
      _currencyCode = normalized;
      _dailyTotals = const [];
      _soFar = 0.0;
      _usualByNow = 0.0;
      _onTrackFor = 0.0;
      _isOffline = false;
      _isPartialData = false;
      _lastUpdatedAt = null;
      _errorMessage = null;
    });
    _loadPaceData();
  }

  @override
  void dispose() {
    SharedPrefs.currencyNotifier.removeListener(_onCurrencyChanged);
    _syncSubscription?.cancel();
    super.dispose();
  }

  Future<void> _initialize() async {
    await _loadAccounts(
      selectDefaultMain:
          widget.initialAccountId == null && !widget.initialAllAccounts,
    );
    if (mounted) {
      await _loadPaceData();
    }
  }

  Future<void> _loadAccounts({required bool selectDefaultMain}) async {
    try {
      final raw = await _accountRepository.getAccounts(includeArchived: false);
      final active = raw.where((a) => !a.isArchived).toList();
      if (!mounted) return;

      int? nextId = _selectedAccountId;
      String? nextName = _selectedAccountName;

      if (selectDefaultMain && nextId == null) {
        final mainAcc = active.where((a) => a.isMain).firstOrNull;
        if (mainAcc != null) {
          nextId = int.tryParse(mainAcc.id);
          nextName = mainAcc.name;
        }
      } else if (nextId != null) {
        final matched = active
            .where((a) => int.tryParse(a.id) == nextId)
            .firstOrNull;
        if (matched != null) {
          nextName = matched.name;
        } else {
          nextId = null;
          nextName = null;
        }
      }

      setState(() {
        _selectedAccountId = nextId;
        _selectedAccountName = nextName;
      });
    } catch (_) {}
  }

  double _round2(double v) => (v * 100).roundToDouble() / 100;

  Future<({List<WalletTransaction> transactions, bool isOffline, bool isPartial, DateTime? lastUpdatedAt})>
      _fetchAllMonthTransactions(
    DateTime monthStart,
    DateTime monthEnd,
    int? accountId, {
    bool forceRefresh = false,
  }) async {
    TransactionListResponse? firstPage;
    var isOffline = false;
    DateTime? updatedAt;
    await for (final state in _walletRepository.loadTransactionsSwr(
      page: 1,
      pageSize: 50,
      accountId: accountId,
      fromDate: monthStart,
      toDate: monthEnd,
      displayCurrency: _currencyCode,
      priority: RequestPriority.high,
      forceRefresh: forceRefresh,
    )) {
      if (state.data != null) {
        firstPage = state.data;
        updatedAt = state.updatedAt;
      }
      isOffline = state.isOffline;
      if (!state.isRefreshing) break;
    }

    if (firstPage == null) {
      throw Exception('Failed to load daily spending');
    }

    final collected = <WalletTransaction>[...firstPage.transactions];
    var isPartial = false;
    if (isOffline && firstPage.totalPages > 1) {
      final cachedWindow = await _walletRepository.readCachedTransactionWindow(
        fromDate: monthStart,
        toDate: monthEnd,
        accountId: accountId,
        displayCurrency: _currencyCode,
      );
      if (cachedWindow == null) {
        isPartial = true;
      } else {
        collected
          ..clear()
          ..addAll(cachedWindow);
      }
    } else if (firstPage.totalPages > 1) {
      for (int page = 2; page <= firstPage.totalPages; page++) {
        TransactionListResponse? res;
        await for (final state in _walletRepository.loadTransactionsSwr(
          page: page,
          pageSize: 50,
          accountId: accountId,
          fromDate: monthStart,
          toDate: monthEnd,
          displayCurrency: _currencyCode,
          priority: RequestPriority.high,
          forceRefresh: forceRefresh,
        )) {
          if (state.data != null) res = state.data;
          isOffline = isOffline || state.isOffline;
        }
        if (res == null) {
          isPartial = true;
          break;
        }
        collected.addAll(res.transactions);
      }
    }
    return (
      transactions: collected,
      isOffline: isOffline,
      isPartial: isPartial,
      lastUpdatedAt: updatedAt,
    );
  }

  Future<void> _loadPaceData({bool forceRefresh = false}) async {
    final userScope = WalletCacheService.resolveCurrentUserScope();
    if (userScope != _activeUserScope) {
      _activeUserScope = userScope;
      _dailyTotals = const [];
      _soFar = 0.0;
      _usualByNow = 0.0;
      _onTrackFor = 0.0;
      _isOffline = false;
      _isPartialData = false;
      _lastUpdatedAt = null;
    }
    final reqSeq = ++_requestSeq;
    final reqDate = _selectedDate;
    final reqAccount = _selectedAccountId;
    final reqCurrency = _currencyCode;
    final paceScopeKey = '${userScope}_${reqDate.year}_${reqDate.month}'
        '_${reqAccount ?? 'all'}_$reqCurrency';
    if (_loadedPaceScopeKey != paceScopeKey) {
      _dailyTotals = const [];
      _soFar = 0.0;
      _usualByNow = 0.0;
      _onTrackFor = 0.0;
      _lastUpdatedAt = null;
      _isPartialData = false;
    }
    setState(() {
      _isLoading = _dailyTotals.isEmpty;
      _errorMessage = null;
      _selectedDayIndex = null;
    });

    final now = widget.nowOverride ?? DateTime.now();
    final daysInMonth = DateTime(_selectedDate.year, _selectedDate.month + 1, 0).day;
    final isCurrentMonth =
        _selectedDate.year == now.year && _selectedDate.month == now.month;
    final currentDay = isCurrentMonth ? now.day.clamp(1, daysInMonth) : daysInMonth;

    final currentStart = DateTime(_selectedDate.year, _selectedDate.month, 1);
    final currentEnd = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      currentDay,
      23,
      59,
      59,
      999,
    );

    final cachedCurrent = await _walletRepository.readCachedTransactionWindow(
      fromDate: currentStart,
      toDate: currentEnd,
      accountId: reqAccount,
      displayCurrency: reqCurrency,
    );
    if (cachedCurrent != null &&
        mounted &&
        reqSeq == _requestSeq &&
        reqDate == _selectedDate &&
        reqAccount == _selectedAccountId &&
        reqCurrency == _currencyCode &&
        userScope == WalletCacheService.resolveCurrentUserScope()) {
      final cachedDaily = DailySpendingMath.dailyNetTotals(
        cachedCurrent,
        month: currentStart,
        throughDay: currentDay,
        accountId: reqAccount,
      );
      setState(() {
        _dailyTotals = cachedDaily;
        _soFar = DailySpendingMath.sum(cachedDaily);
        _onTrackFor = _round2((_soFar / currentDay) * daysInMonth);
        _isLoading = false;
        _loadedPaceScopeKey = paceScopeKey;
      });
    }

    try {
      final prev1Month = DateTime(_selectedDate.year, _selectedDate.month - 1, 1);
      final prev1Days = DateTime(prev1Month.year, prev1Month.month + 1, 0).day;
      final prev1CapDay = math.min(currentDay, prev1Days);
      final prev1End = DateTime(
        prev1Month.year,
        prev1Month.month,
        prev1CapDay,
        23,
        59,
        59,
        999,
      );

      final prev2Month = DateTime(_selectedDate.year, _selectedDate.month - 2, 1);
      final prev2Days = DateTime(prev2Month.year, prev2Month.month + 1, 0).day;
      final prev2CapDay = math.min(currentDay, prev2Days);
      final prev2End = DateTime(
        prev2Month.year,
        prev2Month.month,
        prev2CapDay,
        23,
        59,
        59,
        999,
      );

      if (cachedCurrent != null) {
        final cachedPrior = await Future.wait([
          _walletRepository.readCachedTransactionWindow(
            fromDate: prev1Month,
            toDate: prev1End,
            accountId: reqAccount,
            displayCurrency: reqCurrency,
          ),
          _walletRepository.readCachedTransactionWindow(
            fromDate: prev2Month,
            toDate: prev2End,
            accountId: reqAccount,
            displayCurrency: reqCurrency,
          ),
        ]);
        if (mounted &&
            reqSeq == _requestSeq &&
            _loadedPaceScopeKey == paceScopeKey) {
          final priorTotals = <double>[];
          for (var i = 0; i < cachedPrior.length; i++) {
            final transactions = cachedPrior[i];
            if (transactions == null) continue;
            final total = DailySpendingMath.sum(
              DailySpendingMath.dailyNetTotals(
                transactions,
                month: i == 0 ? prev1Month : prev2Month,
                throughDay: i == 0 ? prev1CapDay : prev2CapDay,
                accountId: reqAccount,
              ),
            );
            if (total > 0) priorTotals.add(total);
          }
          if (priorTotals.isNotEmpty) {
            setState(() => _usualByNow = _round2(
                  priorTotals.fold<double>(0, (sum, value) => sum + value) /
                      priorTotals.length,
                ));
          }
        }
      }

      final results = await Future.wait([
        _fetchAllMonthTransactions(
          currentStart,
          currentEnd,
          reqAccount,
          forceRefresh: forceRefresh,
        ),
        _fetchAllMonthTransactions(
          prev1Month,
          prev1End,
          reqAccount,
          forceRefresh: forceRefresh,
        ).catchError(
          (_) => (
            transactions: <WalletTransaction>[],
            isOffline: false,
            isPartial: true,
            lastUpdatedAt: null,
          ),
        ),
        _fetchAllMonthTransactions(
          prev2Month,
          prev2End,
          reqAccount,
          forceRefresh: forceRefresh,
        ).catchError(
          (_) => (
            transactions: <WalletTransaction>[],
            isOffline: false,
            isPartial: true,
            lastUpdatedAt: null,
          ),
        ),
      ]);

      if (!mounted ||
          reqSeq != _requestSeq ||
          reqDate != _selectedDate ||
          reqAccount != _selectedAccountId ||
          reqCurrency != _currencyCode ||
          userScope != WalletCacheService.resolveCurrentUserScope()) {
        return;
      }

      final currentRes = results[0];
      final prev1Txs = results[1].transactions;
      final prev2Txs = results[2].transactions;

      final dailyList = DailySpendingMath.dailyNetTotals(
        currentRes.transactions,
        month: currentStart,
        throughDay: currentDay,
        accountId: reqAccount,
      );
      final soFar = DailySpendingMath.sum(dailyList);

      final prev1Total = prev1Txs.isEmpty
          ? 0.0
          : DailySpendingMath.sum(DailySpendingMath.dailyNetTotals(
              prev1Txs,
              month: prev1Month,
              throughDay: prev1CapDay,
              accountId: reqAccount,
            ));
      final prev2Total = prev2Txs.isEmpty
          ? 0.0
          : DailySpendingMath.sum(DailySpendingMath.dailyNetTotals(
              prev2Txs,
              month: prev2Month,
              throughDay: prev2CapDay,
              accountId: reqAccount,
            ));

      final activePriorTotals = <double>[];
      if (prev1Total > 0) activePriorTotals.add(prev1Total);
      if (prev2Total > 0) activePriorTotals.add(prev2Total);

      final usualByNow = activePriorTotals.isNotEmpty
          ? _round2(
              activePriorTotals.fold(0.0, (s, v) => s + v) /
                  activePriorTotals.length,
            )
          : 0.0;
      final onTrackFor = currentDay > 0
          ? _round2((soFar / currentDay) * daysInMonth)
          : 0.0;

      setState(() {
        _dailyTotals = dailyList;
        _soFar = soFar;
        _usualByNow = usualByNow;
        _onTrackFor = onTrackFor;
        _isLoading = false;
        _isOffline = currentRes.isOffline;
        _isPartialData = results.any((result) => result.isPartial);
        _lastUpdatedAt = currentRes.lastUpdatedAt;
        _errorMessage = null;
        _loadedPaceScopeKey = paceScopeKey;
      });
    } catch (e) {
      if (!mounted || reqSeq != _requestSeq) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString();
      });
    }
  }

  String _formatAmount(double amount) {
    return '${widget.currency} ${MoneyFormatter.format(amount)}';
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isIOS = Platform.isIOS;

    final bgScaffold = isDarkMode
        ? const Color(0xFF000000)
        : const Color(0xFFF2F2F7);
    final cardBg = isDarkMode ? const Color(0xFF141418) : Colors.white;
    final textPrimary = isDarkMode ? Colors.white : const Color(0xFF111827);
    final textSecondary = isDarkMode
        ? Colors.grey[400]!
        : const Color(0xFF6B7280);

    final monthFormat = DateFormat('MMMM yyyy', isAr ? 'ar' : 'en_US');
    final monthStr = monthFormat.format(_selectedDate);
    final accountLabel = _selectedAccountId == null
        ? context.l10n.allAccounts4
        : (_selectedAccountName ?? context.l10n.allAccounts4);

    final currentDay = _dailyTotals.length;
    final usualDaily = (currentDay > 0 && _usualByNow > 0)
        ? (_usualByNow / currentDay)
        : 0.0;

    final diff = _round2(_soFar - _usualByNow);
    final pctDiff = _usualByNow > 0
        ? ((_soFar - _usualByNow) / _usualByNow * 100).round()
        : 0;
    final isAhead = diff >= 0;

    return Scaffold(
      backgroundColor: bgScaffold,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          physics: isIOS
              ? const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                )
              : const ClampingScrollPhysics(),
          slivers: [
            SliverAppBar(
              pinned: true,
              elevation: 0,
              scrolledUnderElevation: 0,
              backgroundColor: bgScaffold,
              leadingWidth: 70,
              leading: Center(
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(start: 16),
                  child: _buildCircleGlassButton(
                    icon: appBackIcon(isIOS: isIOS, isRtl: isAr),
                    onPressed: () => Navigator.maybePop(context),
                    isDarkMode: isDarkMode,
                    isIOS: isIOS,
                  ),
                ),
              ),
              title: Text(
                isAr ? 'الإنفاق اليومي' : 'Daily spending',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: textPrimary,
                ),
              ),
              centerTitle: true,
            ),

            // Month & Account Subtitle
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Row(
                  children: [
                    Icon(
                      Icons.access_time_rounded,
                      size: 14,
                      color: textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '$monthStr · $accountLabel',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            if (_isOffline && _dailyTotals.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                sliver: SliverToBoxAdapter(
                  child: Container(
                    key: const ValueKey('daily_spending_offline_banner'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(
                        alpha: isDarkMode ? 0.14 : 0.12,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.amber.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Text(
                      OfflineSessionService.formatOfflineBanner(
                        isAr: isAr,
                        lastUpdatedAt: _lastUpdatedAt,
                        isPartial: _isPartialData,
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isDarkMode
                            ? Colors.amber.shade200
                            : Colors.amber.shade900,
                      ),
                    ),
                  ),
                ),
              ),

            // Main Pace Card
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverToBoxAdapter(
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: isDarkMode ? 0.30 : 0.04,
                        ),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ],
                    border: Border.all(
                      color: isDarkMode
                          ? const Color(0xFF27272A)
                          : const Color(0xFFE2E8F0),
                      width: 0.8,
                    ),
                  ),
                  child: _isLoading
                      ? const Padding(
                          padding: EdgeInsets.symmetric(vertical: 80),
                          child: Center(
                            child: CircularProgressIndicator.adaptive(),
                          ),
                        )
                      : _errorMessage != null && _dailyTotals.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 48),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.cloud_off_rounded,
                                size: 36,
                                color: textSecondary,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                isAr
                                    ? 'تعذّر تحميل بيانات الإنفاق اليومي'
                                    : 'Failed to load daily spending',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: textSecondary,
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextButton(
                                onPressed: _loadPaceData,
                                child: Text(isAr ? 'إعادة المحاولة' : 'Retry'),
                              ),
                            ],
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Header Total + Delta Pill
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _formatAmount(_soFar),
                                        style: TextStyle(
                                          fontSize: 28,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: -0.6,
                                          color: textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        _usualByNow > 0
                                            ? (isAr
                                                  ? (isAhead
                                                        ? 'أعلى من المعتاد ${_formatAmount(_usualByNow)}'
                                                        : 'أقل من المعتاد ${_formatAmount(_usualByNow)}')
                                                  : (isAhead
                                                        ? 'ahead of your usual ${_formatAmount(_usualByNow)}'
                                                        : 'below your usual ${_formatAmount(_usualByNow)}'))
                                            : (isAr
                                                  ? 'لا توجد دورة سابقة للمقارنة بعد'
                                                  : 'No earlier cycle to compare against yet'),
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w500,
                                          color: textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (_usualByNow > 0)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isDarkMode
                                          ? (isAhead
                                                ? const Color(
                                                    0xFFEF4444,
                                                  ).withValues(alpha: 0.16)
                                                : const Color(
                                                    0xFF10B981,
                                                  ).withValues(alpha: 0.16))
                                          : (isAhead
                                                ? const Color(0xFFFEE2E2)
                                                : const Color(0xFFD1FAE5)),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Text(
                                      '${pctDiff >= 0 ? '+' : ''}$pctDiff%',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: isDarkMode
                                            ? (isAhead
                                                  ? const Color(0xFFFCA5A5)
                                                  : const Color(0xFF6EE7B7))
                                            : (isAhead
                                                  ? const Color(0xFFDC2626)
                                                  : const Color(0xFF059669)),
                                      ),
                                    ),
                                  ),
                              ],
                            ),

                            const SizedBox(height: 18),

                            // Interactive Daily Bar Chart
                            _buildDailyBarChart(
                              isDarkMode: isDarkMode,
                              isAr: isAr,
                              usualDaily: usualDaily,
                              textSecondary: textSecondary,
                            ),

                            const SizedBox(height: 14),

                            // Legend
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _buildLegendItem(
                                  color: isDarkMode
                                      ? const Color(0xFF2DD4BF)
                                      : const Color(0xFF0D9488),
                                  label: isAr
                                      ? 'أعلى من يومك المعتاد'
                                      : 'Above your usual day',
                                  textSecondary: textSecondary,
                                ),
                                const SizedBox(width: 18),
                                _buildLegendItem(
                                  color: isDarkMode
                                      ? const Color(0xFF14B8A6)
                                            .withValues(alpha: 0.25)
                                      : const Color(0xFFCCFBF1),
                                  label: isAr ? 'يوم معتاد' : 'Usual day',
                                  textSecondary: textSecondary,
                                ),
                              ],
                            ),

                            const SizedBox(height: 9),
                            Center(
                              child: Text(
                                usualDaily > 0
                                    ? (isAr
                                        ? 'الخط المتقطع: المعتاد يوميًا ${_formatAmount(usualDaily)}'
                                        : 'Dashed line: usual per day ${_formatAmount(usualDaily)}')
                                    : (isAr
                                        ? 'لا توجد بيانات سابقة كافية لرسم خط المعتاد'
                                        : 'Not enough past data for a usual-spending line'),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: textSecondary,
                                ),
                              ),
                            ),

                            const SizedBox(height: 14),

                            // Day 1 ... Day N
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  isAr ? 'اليوم 1' : 'Day 1',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: textSecondary,
                                  ),
                                ),
                                Text(
                                  isAr ? 'اليوم $currentDay' : 'Day $currentDay',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: textSecondary,
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 14),

                            if (_usualByNow > 0) ...[
                              // Summary Callout Box
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: isDarkMode
                                      ? const Color(0xFF1E1E26)
                                      : const Color(0xFFF3F4F6),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Text(
                                  _buildCalloutText(
                                    isAr: isAr,
                                    currentDay: currentDay,
                                    diff: diff,
                                    isAhead: isAhead,
                                  ),
                                  style: TextStyle(
                                    fontSize: 13,
                                    height: 1.45,
                                    fontWeight: FontWeight.w500,
                                    color: isDarkMode
                                        ? Colors.grey[300]
                                        : const Color(0xFF374151),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                            ] else
                              const SizedBox(height: 14),

                            // 3-Column Footer Stats
                            Row(
                              children: [
                                Expanded(
                                  child: _buildStatCol(
                                    label: isAr ? 'حتى الآن' : 'So far',
                                    value: _formatAmount(_soFar),
                                    textPrimary: textPrimary,
                                    textSecondary: textSecondary,
                                  ),
                                ),
                                Expanded(
                                  child: _buildStatCol(
                                    label: isAr
                                        ? 'المعتاد الآن'
                                        : 'Usual by now',
                                    value: _usualByNow > 0
                                        ? _formatAmount(_usualByNow)
                                        : '—',
                                    textPrimary: textPrimary,
                                    textSecondary: textSecondary,
                                  ),
                                ),
                                Expanded(
                                  child: _buildStatCol(
                                    label: isAr
                                        ? 'المتوقع للشهر'
                                        : 'On track for',
                                    value: _formatAmount(_onTrackFor),
                                    textPrimary: textPrimary,
                                    textSecondary: textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                ),
              ),
            ),

            // What is Pace? Section
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 48),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAr ? 'ما هي وتيرة الصرف؟' : 'What is Pace?',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isAr
                          ? 'إجمالي مصروفاتك التراكمي في هذه الدورة مقارنةً بما اعتدت صرفه حتى نفس اليوم خلال آخر دورتين.\n\nتتراوح الدورات بين 28 و31 يومًا، لذا تُرتب برقم اليوم بدلًا من التاريخ. الارتفاع فوق الخط المتقطع يعني أنك تصرف أسرع من المعتاد، ولا يزال أمامك وقت لتعديل ذلك.'
                          : 'Your running total this cycle, against what you had normally spent by the same day over your last 2 cycles.\n\nCycles vary between 28 and 31 days, so they\'re lined up by day number rather than by date. Above the dashed line means you\'re spending faster than usual, with time left to change it.',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.5,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _buildCalloutText({
    required bool isAr,
    required int currentDay,
    required double diff,
    required bool isAhead,
  }) {
    if (_usualByNow <= 0) {
      return isAr
          ? 'حتى اليوم $currentDay صرفت ${_formatAmount(_soFar)}. استمر في تسجيل مصروفاتك لتظهر مقارنة وتيرتك المعتادة.'
          : 'By day $currentDay you\'ve spent ${_formatAmount(_soFar)}. Keep tracking to compare against your usual pace.';
    }
    final absDiffStr = _formatAmount(diff.abs());
    if (isAr) {
      return isAhead
          ? 'حتى اليوم $currentDay صرفت ${_formatAmount(_soFar)}. المعتاد في هذا الوقت ${_formatAmount(_usualByNow)} — أنت أعلى بمقدار $absDiffStr.'
          : 'حتى اليوم $currentDay صرفت ${_formatAmount(_soFar)}. المعتاد في هذا الوقت ${_formatAmount(_usualByNow)} — أنت أقل بمقدار $absDiffStr.';
    }
    return isAhead
        ? 'By day $currentDay you\'ve spent ${_formatAmount(_soFar)}. You\'d normally be at ${_formatAmount(_usualByNow)} — you\'re $absDiffStr ahead.'
        : 'By day $currentDay you\'ve spent ${_formatAmount(_soFar)}. You\'d normally be at ${_formatAmount(_usualByNow)} — you\'re $absDiffStr below.';
  }

  Widget _buildDailyBarChart({
    required bool isDarkMode,
    required bool isAr,
    required double usualDaily,
    required Color textSecondary,
  }) {
    if (_dailyTotals.isEmpty) {
      return const SizedBox(height: 150);
    }

    final safeMax = DailySpendingMath.chartScale(_dailyTotals, usualDaily);
    const chartHeight = 156.0;
    final rawLineBottom = ((usualDaily / safeMax).clamp(0.0, 1.0)) * chartHeight;
    final usualLineBottom = usualDaily > 0
        ? rawLineBottom.clamp(16.0, chartHeight - 8.0)
        : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Text(
            _formatAmount(_dailyTotals.reduce(math.max)),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: textSecondary,
            ),
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: chartHeight,
          child: LayoutBuilder(
            builder: (context, constraints) {
              void selectAtOffset(double dx, {bool haptic = true}) {
                if (_dailyTotals.isEmpty || constraints.maxWidth <= 0) return;
                final isRtl = isAr;
                final normalized = isRtl
                    ? (1.0 - (dx / constraints.maxWidth))
                    : (dx / constraints.maxWidth);
                final idx = (normalized * _dailyTotals.length)
                    .floor()
                    .clamp(0, _dailyTotals.length - 1);
                if (idx != _selectedDayIndex) {
                  if (haptic) {
                    HapticFeedback.selectionClick();
                  }
                  setState(() => _selectedDayIndex = idx);
                }
              }

              void clearSelection() {
                if (_selectedDayIndex != null) {
                  setState(() => _selectedDayIndex = null);
                }
              }

              return MouseRegion(
                onHover: (e) => selectAtOffset(e.localPosition.dx, haptic: false),
                onExit: (_) => clearSelection(),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onLongPressStart: (d) => selectAtOffset(d.localPosition.dx),
                  onLongPressMoveUpdate: (d) =>
                      selectAtOffset(d.localPosition.dx),
                  onLongPressEnd: (_) => clearSelection(),
                  onLongPressCancel: clearSelection,
                  child: Container(
                  width: double.infinity,
                  height: chartHeight,
                  color: Colors.transparent,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
              // Subtle horizontal gridlines
              for (final frac in const [0.25, 0.5, 0.75, 1.0])
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: chartHeight * frac,
                  child: Container(
                    height: 0.7,
                    color: isDarkMode
                        ? Colors.white.withValues(alpha: 0.06)
                        : const Color(0xFFF1F5F9),
                  ),
                ),

              // Bars
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (int i = 0; i < _dailyTotals.length; i++) ...[
                    if (i > 0) const SizedBox(width: 4),
                    Expanded(
                      child: SizedBox(
                        key: ValueKey('daily_bar_${i + 1}'),
                        height: chartHeight,
                        child: Builder(
                          builder: (context) {
                            final val = _dailyTotals[i];
                            if (val <= 0) {
                              return const SizedBox.shrink();
                            }
                            final isSelected = _selectedDayIndex == i;
                            final isAboveUsual = val > usualDaily && usualDaily > 0;
                            final h = DailySpendingMath.barFraction(val, safeMax) *
                                chartHeight;

                            final barColor = isSelected
                                ? (isDarkMode
                                      ? const Color(0xFF99F6E4)
                                      : const Color(0xFF115E59))
                                : isAboveUsual
                                ? (isDarkMode
                                      ? const Color(0xFF2DD4BF)
                                      : const Color(0xFF0D9488))
                                : (isDarkMode
                                      ? const Color(0xFF14B8A6)
                                            .withValues(alpha: 0.25)
                                      : const Color(0xFFCCFBF1));

                            return Align(
                              alignment: Alignment.bottomCenter,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                height: h,
                                decoration: BoxDecoration(
                                  color: barColor,
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(6),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ],
              ),

              // Draw the historical average above the bars so it stays legible.
              if (usualDaily > 0)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: usualLineBottom,
                  child: IgnorePointer(
                    child: CustomPaint(
                      size: const Size(double.infinity, 2),
                      painter: _DashedLinePainter(
                        color: isDarkMode
                            ? Colors.white.withValues(alpha: 0.45)
                            : const Color(0xFF94A3B8),
                      ),
                    ),
                  ),
                ),

              // Tooltip bubble for selected day
              if (_selectedDayIndex != null &&
                  _selectedDayIndex! < _dailyTotals.length)
                Positioned(
                  top: -6,
                  left: 0,
                  right: 0,
                  child: Align(
                    alignment: AlignmentDirectional(
                      _dailyTotals.length <= 1
                          ? 0
                          : ((_selectedDayIndex! / (_dailyTotals.length - 1)) *
                                    2 -
                                1)
                            .clamp(-0.85, 0.85),
                      -1,
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: isDarkMode
                            ? const Color(0xFFF4F4F5)
                            : const Color(0xFF18181B),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.18),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isAr
                                ? 'اليوم ${_selectedDayIndex! + 1}'
                                : 'Day ${_selectedDayIndex! + 1}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: isDarkMode
                                  ? const Color(0xFF52525B)
                                  : Colors.white70,
                            ),
                          ),
                          Text(
                            _formatAmount(_dailyTotals[_selectedDayIndex!]),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: isDarkMode
                                  ? const Color(0xFF18181B)
                                  : Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
                ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildLegendItem({
    required Color color,
    required String label,
    required Color textSecondary,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildStatCol({
    required String label,
    required String value,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: textSecondary,
          ),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCircleGlassButton({
    required IconData icon,
    required VoidCallback onPressed,
    required bool isDarkMode,
    required bool isIOS,
  }) {
    if (isIOS) {
      final glassSettings = isDarkMode
          ? LiquidGlassSettings.ios27Dark.copyWith(
              glassColor: const Color(0x18FFFFFF),
              frostOpacity: 0.65,
            )
          : LiquidGlassSettings.ios27Light.copyWith(
              glassColor: const Color(0x80F8F8F8),
              frostOpacity: 0.65,
            );

      return GlassButton(
        width: 44,
        height: 44,
        shape: const LiquidOval(),
        useOwnLayer: true,
        quality: GlassQuality.premium,
        settings: glassSettings,
        onTap: onPressed,
        icon: Icon(
          icon,
          size: 19,
          color: isDarkMode ? Colors.white : const Color(0xFF0F172A),
        ),
      );
    }

    return Material(
      color: isDarkMode ? const Color(0xFF1E1E24) : Colors.white,
      shape: const CircleBorder(),
      elevation: 2,
      child: InkWell(
        onTap: onPressed,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(
            icon,
            size: 19,
            color: isDarkMode ? Colors.white : const Color(0xFF0F172A),
          ),
        ),
      ),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  final Color color;

  _DashedLinePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.4;
    const dashWidth = 4.0;
    const dashSpace = 4.0;
    double x = 0;
    while (x < size.width) {
      canvas.drawLine(
        Offset(x, size.height / 2),
        Offset(math.min(x + dashWidth, size.width), size.height / 2),
        paint,
      );
      x += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter oldDelegate) =>
      oldDelegate.color != color;
}
