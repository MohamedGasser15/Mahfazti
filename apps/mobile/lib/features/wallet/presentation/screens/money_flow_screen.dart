import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:my_wallet/core/data/offline_session_service.dart';
import 'package:my_wallet/core/data/request_coordinator.dart';
import 'package:my_wallet/core/data/resource_state.dart';
import 'package:my_wallet/core/services/wallet_cache_service.dart';
import 'package:my_wallet/core/services/wallet_data_sync_service.dart';
import 'package:my_wallet/core/utils/money_formatter.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/core/widgets/app_back_button.dart';
import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/income_breakdown_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/spending_breakdown_screen.dart';
import 'package:neo_cupertino/neo_cupertino.dart';

class MoneyFlowScreen extends StatefulWidget {
  final String currency;
  final WalletRepository? walletRepository;
  final DateTime? initialDate;
  final DateTime? nowOverride;
  final int? initialAccountId;
  final String? accountLabel;
  final ValueChanged<WalletTransaction>? onEditTransaction;

  const MoneyFlowScreen({
    super.key,
    this.currency = 'EGP',
    this.walletRepository,
    this.initialDate,
    this.nowOverride,
    this.initialAccountId,
    this.accountLabel,
    this.onEditTransaction,
  });

  @override
  State<MoneyFlowScreen> createState() => _MoneyFlowScreenState();
}

class _CycleSummaryItem {
  final DateTime month;
  final WalletSummary summary;

  const _CycleSummaryItem({required this.month, required this.summary});
}

class _MoneyFlowScreenState extends State<MoneyFlowScreen> {
  late final WalletRepository _walletRepository =
      widget.walletRepository ?? WalletRepository();
  StreamSubscription<void>? _syncSubscription;
  StreamSubscription<ResourceState<WalletSummary>>? _summarySub;
  late DateTime _selectedDate;

  bool _isLoading = true;
  bool _isOffline = false;
  DateTime? _lastUpdatedAt;
  String? _errorMessage;
  WalletSummary? _summary;
  List<_CycleSummaryItem> _cycles = const [];
  bool _hasPriorCycleData = false;
  int _requestSeq = 0;
  String _currencyCode = 'EGP';
  String _activeUserScope = 'guest';
  String _loadedScopeKey = '';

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
    _loadData();
    _syncSubscription = WalletDataSyncService.onDataChanged.listen((_) {
      if (mounted) _loadData(forceRefresh: true);
    });
  }

  void _onCurrencyChanged() {
    if (!mounted) return;
    final next = SharedPrefs.currencyNotifier.value.trim().toUpperCase();
    final normalized = next.isEmpty ? 'EGP' : next;
    if (normalized == _currencyCode) return;
    setState(() {
      _currencyCode = normalized;
      _summary = null;
      _cycles = const [];
      _isOffline = false;
      _lastUpdatedAt = null;
      _errorMessage = null;
    });
    _loadData();
  }

  @override
  void didUpdateWidget(covariant MoneyFlowScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialAccountId != widget.initialAccountId ||
        oldWidget.initialDate != widget.initialDate) {
      if (widget.initialDate != null) {
        _selectedDate = DateTime(
          widget.initialDate!.year,
          widget.initialDate!.month,
          1,
        );
      }
      _summary = null;
      _cycles = const [];
      _loadData();
    }
  }

  @override
  void dispose() {
    SharedPrefs.currencyNotifier.removeListener(_onCurrencyChanged);
    _syncSubscription?.cancel();
    _summarySub?.cancel();
    super.dispose();
  }

  Future<WalletSummary?> _fetchMonthSummary(
    DateTime month, {
    bool forceRefresh = false,
  }) async {
    final fromDate = DateTime(month.year, month.month, 1);
    final toDate = DateTime(
      month.year,
      month.month + 1,
      1,
    ).subtract(const Duration(milliseconds: 1));
    WalletSummary? latest;
    await for (final state in _walletRepository.loadSummarySwr(
      fromDate: fromDate,
      toDate: toDate,
      accountId: widget.initialAccountId,
      displayCurrency: _currencyCode,
      priority: RequestPriority.low,
      forceRefresh: forceRefresh,
    )) {
      if (state.data != null) latest = state.data;
      if (!state.isRefreshing) break;
    }
    return latest;
  }

  Future<void> _loadData({bool forceRefresh = false}) async {
    final userScope = WalletCacheService.resolveCurrentUserScope();
    final targetDate = _selectedDate;
    final reqCurrency = _currencyCode;
    final reqAccount = widget.initialAccountId;
    final scopeKey =
        '${userScope}_${targetDate.year}_${targetDate.month}_${reqAccount ?? 'all'}_$reqCurrency';
    if (userScope != _activeUserScope || _loadedScopeKey != scopeKey) {
      _activeUserScope = userScope;
      _loadedScopeKey = scopeKey;
      _summary = null;
      _cycles = const [];
      _lastUpdatedAt = null;
      _isOffline = false;
    }
    final reqSeq = ++_requestSeq;

    setState(() {
      _isLoading = _summary == null;
      _errorMessage = null;
    });

    unawaited(_summarySub?.cancel());
    if (!mounted) return;

    final fromDate = DateTime(targetDate.year, targetDate.month, 1);
    final toDate = DateTime(
      targetDate.year,
      targetDate.month + 1,
      1,
    ).subtract(const Duration(milliseconds: 1));
    final prev1 = DateTime(targetDate.year, targetDate.month - 1, 1);
    final prev2 = DateTime(targetDate.year, targetDate.month - 2, 1);
    final prev3 = DateTime(targetDate.year, targetDate.month - 3, 1);

    final priorFuture = Future.wait([
      _fetchMonthSummary(prev1, forceRefresh: forceRefresh),
      _fetchMonthSummary(prev2, forceRefresh: forceRefresh),
      _fetchMonthSummary(prev3, forceRefresh: forceRefresh),
    ]);

    final completer = Completer<void>();
    _summarySub = _walletRepository
        .loadSummarySwr(
          fromDate: fromDate,
          toDate: toDate,
          accountId: reqAccount,
          displayCurrency: reqCurrency,
          priority: RequestPriority.high,
          forceRefresh: forceRefresh,
        )
        .listen(
          (state) async {
            if (!mounted ||
                reqSeq != _requestSeq ||
                targetDate != _selectedDate ||
                reqCurrency != _currencyCode ||
                reqAccount != widget.initialAccountId ||
                userScope != WalletCacheService.resolveCurrentUserScope()) {
              if (!completer.isCompleted) completer.complete();
              return;
            }

            if (state.data != null) {
              setState(() {
                _summary = state.data;
                _cycles = [
                  _CycleSummaryItem(month: targetDate, summary: state.data!),
                ];
                _isLoading = false;
                _isOffline = state.isOffline;
                _lastUpdatedAt = state.updatedAt;
                _errorMessage = null;
              });
              final prior = await priorFuture;
              if (!mounted || reqSeq != _requestSeq) {
                if (!completer.isCompleted) completer.complete();
                return;
              }
              final allFour = [
                if (prior[2] != null)
                  _CycleSummaryItem(month: prev3, summary: prior[2]!),
                if (prior[1] != null)
                  _CycleSummaryItem(month: prev2, summary: prior[1]!),
                if (prior[0] != null)
                  _CycleSummaryItem(month: prev1, summary: prior[0]!),
                _CycleSummaryItem(month: targetDate, summary: _summary!),
              ];
              final hasPrior = prior.any(
                (s) =>
                    s != null && (s.totalIncome > 0 || s.totalExpenses > 0),
              );
              setState(() {
                _cycles = allFour;
                _hasPriorCycleData = hasPrior;
              });
            } else if (!state.isRefreshing) {
              setState(() {
                _isLoading = false;
                _isOffline = state.isOffline;
                _lastUpdatedAt = state.updatedAt;
                if (_summary == null) {
                  _errorMessage = state.error?.toString() ?? 'Failed to load summary';
                }
              });
            }

            if (!state.isRefreshing && !completer.isCompleted) {
              completer.complete();
            }
          },
          onError: (Object e) {
            if (!mounted || reqSeq != _requestSeq) {
              if (!completer.isCompleted) completer.complete();
              return;
            }
            setState(() {
              _isLoading = false;
              if (_summary == null) _errorMessage = e.toString();
            });
            if (!completer.isCompleted) completer.complete();
          },
          onDone: () {
            if (!completer.isCompleted) completer.complete();
          },
        );
    return completer.future;
  }

  String _formatAmount(double amount) {
    final code = _summary?.baseCurrency ?? widget.currency;
    return '$code ${MoneyFormatter.format(amount)}';
  }

  String _formatCompactSigned(double net) {
    final sign = net >= 0 ? '+' : '-';
    final abs = net.abs();
    if (abs >= 1000) {
      final k = abs / 1000;
      final str = k == k.roundToDouble()
          ? k.toStringAsFixed(0)
          : k.toStringAsFixed(1);
      return '$sign${str}k';
    }
    return '$sign${abs.round()}';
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
    final innerCardBg = isDarkMode
        ? const Color(0xFF1E1E24)
        : const Color(0xFFF8FAFC);
    final borderColor = isDarkMode
        ? const Color(0xFF27272A)
        : const Color(0xFFE2E8F0);
    final textPrimary = isDarkMode ? Colors.white : const Color(0xFF111827);
    final textSecondary = isDarkMode
        ? Colors.grey[400]!
        : const Color(0xFF6B7280);
    final inAccent = isDarkMode
        ? const Color(0xFF34D399)
        : const Color(0xFF10B981);
    final outAccent = isDarkMode
        ? const Color(0xFF94A3B8)
        : const Color(0xFF64748B);

    final monthStr = DateFormat(
      'MMMM yyyy',
      isAr ? 'ar' : 'en_US',
    ).format(_selectedDate);
    final effectiveAccountLabel =
        (widget.accountLabel != null && widget.accountLabel!.isNotEmpty)
        ? widget.accountLabel!
        : (widget.initialAccountId == null
              ? (isAr ? 'كل الحسابات' : 'All accounts')
              : '');

    final totalIncome = _summary?.totalIncome ?? 0.0;
    final totalExpenses = _summary?.totalExpenses ?? 0.0;
    final kept = totalIncome - totalExpenses;
    final isPositive = kept >= 0;
    final pctDelta = totalIncome > 0
        ? ((kept / totalIncome) * 100).round()
        : (totalExpenses > 0 ? -100 : 0);
    final pctLabel = pctDelta >= 0 ? '+$pctDelta%' : '$pctDelta%';
    final totalVolume = totalIncome + totalExpenses;
    final inRatio = totalVolume > 0
        ? (totalIncome / totalVolume).clamp(0.0, 1.0)
        : 0.0;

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
                isAr ? 'تدفق الأموال' : 'Money Flow',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: textPrimary,
                ),
              ),
              centerTitle: true,
            ),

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
                      effectiveAccountLabel.isNotEmpty
                          ? '$monthStr · $effectiveAccountLabel'
                          : monthStr,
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

            if (_isLoading)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 80),
                  child: Center(child: CircularProgressIndicator.adaptive()),
                ),
              )
            else if (_errorMessage != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 60),
                  child: Column(
                    children: [
                      Icon(
                        Icons.cloud_off_rounded,
                        size: 36,
                        color: textSecondary,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        isAr
                            ? 'تعذّر تحميل تدفق الأموال'
                            : 'Failed to load money flow',
                        style: TextStyle(color: textSecondary),
                      ),
                      TextButton(
                        onPressed: _loadData,
                        child: Text(isAr ? 'إعادة المحاولة' : 'Retry'),
                      ),
                    ],
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 48),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    if (_isOffline) ...[
                      Container(
                        key: const ValueKey('money_flow_offline_banner'),
                        margin: const EdgeInsets.only(bottom: 12),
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
                            isPartial:
                                _summary?.hasUnconvertedCurrencies ?? false,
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
                    ],
                    if (_summary?.hasUnconvertedCurrencies == true) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isDarkMode
                              ? const Color(0xFF2D2212)
                              : const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.info_outline_rounded,
                              size: 16,
                              color: isDarkMode
                                  ? const Color(0xFFFBBF24)
                                  : const Color(0xFFB45309),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                isAr
                                    ? 'الإجمالي لا يشمل عملات بدون سعر صرف: ${_summary!.unconvertedCurrencies.join(', ')}'
                                    : 'Totals exclude currencies without a valid rate: ${_summary!.unconvertedCurrencies.join(', ')}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: isDarkMode
                                      ? const Color(0xFFFDE68A)
                                      : const Color(0xFF92400E),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    // Main Kept Card
                    Container(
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  isAr
                                      ? (isPositive ? 'المتبقي' : 'العجز')
                                      : (isPositive ? 'Kept' : 'Overspent'),
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: textSecondary,
                                  ),
                                ),
                              ),
                              if (totalIncome > 0 || totalExpenses > 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isPositive
                                        ? (isDarkMode
                                              ? const Color(0xFF064E3B)
                                              : const Color(0xFFD1FAE5))
                                        : (isDarkMode
                                              ? const Color(0xFF3B1D22)
                                              : const Color(0xFFFEE2E2)),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    pctLabel,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      color: isPositive
                                          ? (isDarkMode
                                                ? const Color(0xFF6EE7B7)
                                                : const Color(0xFF059669))
                                          : (isDarkMode
                                                ? const Color(0xFFFCA5A5)
                                                : const Color(0xFFDC2626)),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Icon(
                                isPositive
                                    ? Icons.arrow_drop_up_rounded
                                    : Icons.arrow_drop_down_rounded,
                                size: 28,
                                color: isPositive
                                    ? inAccent
                                    : (isDarkMode
                                          ? const Color(0xFFFCA5A5)
                                          : const Color(0xFFEF4444)),
                              ),
                              const SizedBox(width: 2),
                              Expanded(
                                child: Text(
                                  _formatAmount(kept.abs()),
                                  style: TextStyle(
                                    fontSize: 30,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: -0.6,
                                    color: textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isAr
                                ? (isPositive
                                      ? 'الدخل أكبر من المصروفات.'
                                      : 'المصروفات أكبر من الدخل.')
                                : (isPositive
                                      ? 'More came in than you spent.'
                                      : 'You spent more than came in.'),
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                              color: textSecondary,
                            ),
                          ),
                          const SizedBox(height: 14),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: inRatio,
                              minHeight: 6,
                              backgroundColor: borderColor,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                inAccent,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: _buildInOutTile(
                                  dotColor: inAccent,
                                  label: isAr ? 'الداخل' : 'In',
                                  amountStr: _formatAmount(totalIncome),
                                  innerCardBg: innerCardBg,
                                  borderColor: borderColor,
                                  textPrimary: textPrimary,
                                  textSecondary: textSecondary,
                                  isIOS: isIOS,
                                  isAr: isAr,
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => IncomeBreakdownScreen(
                                          currency:
                                              _summary?.baseCurrency ??
                                              widget.currency,
                                          walletRepository:
                                              widget.walletRepository,
                                          initialDate: _selectedDate,
                                          nowOverride: widget.nowOverride,
                                          initialAccountId:
                                              widget.initialAccountId,
                                          accountLabel:
                                              effectiveAccountLabel.isNotEmpty
                                              ? effectiveAccountLabel
                                              : widget.accountLabel,
                                          onEditTransaction:
                                              widget.onEditTransaction,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _buildInOutTile(
                                  dotColor: outAccent,
                                  label: isAr ? 'الخارج' : 'Out',
                                  amountStr: _formatAmount(totalExpenses),
                                  innerCardBg: innerCardBg,
                                  borderColor: borderColor,
                                  textPrimary: textPrimary,
                                  textSecondary: textSecondary,
                                  isIOS: isIOS,
                                  isAr: isAr,
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => SpendingBreakdownScreen(
                                          currency:
                                              _summary?.baseCurrency ??
                                              widget.currency,
                                          walletRepository:
                                              widget.walletRepository,
                                          initialDate: _selectedDate,
                                          nowOverride: widget.nowOverride,
                                          initialAccountId:
                                              widget.initialAccountId,
                                          onEditTransaction:
                                              widget.onEditTransaction,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // BY CYCLE Card
                    Container(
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isAr ? 'حسب الدورة' : 'BY CYCLE',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                              color: textSecondary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (!_hasPriorCycleData)
                            Text(
                              isAr
                                  ? 'سيتم بناء سجل الدورات بدءًا من الدورة القادمة.'
                                  : 'Your cycle history builds up from next cycle.',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: textSecondary,
                              ),
                            )
                          else
                            _buildByCycleChart(
                              isDarkMode: isDarkMode,
                              isAr: isAr,
                              textPrimary: textPrimary,
                              textSecondary: textSecondary,
                            ),
                        ],
                      ),
                    ),
                  ]),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildByCycleChart({
    required bool isDarkMode,
    required bool isAr,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    double maxBar = 1.0;
    for (final c in _cycles) {
      if (c.summary.totalIncome > maxBar) maxBar = c.summary.totalIncome;
      if (c.summary.totalExpenses > maxBar) maxBar = c.summary.totalExpenses;
    }

    final activeCycles = _cycles
        .where((c) => c.summary.totalIncome > 0 || c.summary.totalExpenses > 0)
        .toList();
    final avgKept = activeCycles.isNotEmpty
        ? activeCycles
                  .map((c) => c.summary.totalIncome - c.summary.totalExpenses)
                  .reduce((a, b) => a + b) /
              activeCycles.length
        : 0.0;

    const barMaxHeight = 112.0;
    final inCurrentColor = isDarkMode
        ? const Color(0xFF34D399)
        : const Color(0xFF10B981);
    final inPastColor = isDarkMode
        ? const Color(0xFF065F46)
        : const Color(0xFF6EE7B7);
    final outCurrentColor = isDarkMode
        ? const Color(0xFF94A3B8)
        : const Color(0xFF475569);
    final outPastColor = isDarkMode
        ? const Color(0xFF3F3F46)
        : const Color(0xFFCBD5E1);
    final baselineColor = isDarkMode
        ? const Color(0xFF27272A)
        : const Color(0xFFE2E8F0);

    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (int i = 0; i < _cycles.length; i++)
              Expanded(
                child: Builder(
                  builder: (context) {
                    final c = _cycles[i];
                    final isCurrent = i == _cycles.length - 1;
                    final hasData =
                        c.summary.totalIncome > 0 ||
                        c.summary.totalExpenses > 0;
                    final net = c.summary.totalIncome - c.summary.totalExpenses;
                    final monthLabel = DateFormat(
                      'MMM',
                      isAr ? 'ar' : 'en_US',
                    ).format(c.month);

                    final inH = c.summary.totalIncome > 0
                        ? ((c.summary.totalIncome / maxBar) * barMaxHeight)
                              .clamp(8.0, barMaxHeight)
                        : 0.0;
                    final outH = c.summary.totalExpenses > 0
                        ? ((c.summary.totalExpenses / maxBar) * barMaxHeight)
                              .clamp(8.0, barMaxHeight)
                        : 0.0;

                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          hasData ? _formatCompactSigned(net) : '',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: net >= 0
                                ? (isDarkMode
                                      ? const Color(0xFF6EE7B7)
                                      : const Color(0xFF059669))
                                : (isDarkMode
                                      ? const Color(0xFFFCA5A5)
                                      : const Color(0xFFDC2626)),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: barMaxHeight,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              if (inH > 0)
                                Container(
                                  width: 12,
                                  height: inH,
                                  decoration: BoxDecoration(
                                    color: isCurrent
                                        ? inCurrentColor
                                        : inPastColor,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                              if (inH > 0 && outH > 0)
                                const SizedBox(width: 4),
                              if (outH > 0)
                                Container(
                                  width: 12,
                                  height: outH,
                                  decoration: BoxDecoration(
                                    color: isCurrent
                                        ? outCurrentColor
                                        : outPastColor,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Container(
                          height: 1,
                          color: baselineColor,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          monthLabel,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: isCurrent
                                ? FontWeight.w800
                                : FontWeight.w500,
                            color: isCurrent ? textPrimary : textSecondary,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: inCurrentColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
            Text(
              isAr ? 'الداخل' : 'In',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: textSecondary,
              ),
            ),
            const SizedBox(width: 12),
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: outCurrentColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
            Text(
              isAr ? 'الخارج' : 'Out',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: textSecondary,
              ),
            ),
            const Spacer(),
            Text(
              isAr
                  ? 'متوسط المتبقي ${_formatAmount(avgKept)}'
                  : 'Average kept ${_formatAmount(avgKept)}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: textSecondary,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildInOutTile({
    required Color dotColor,
    required String label,
    required String amountStr,
    required Color innerCardBg,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
    required bool isIOS,
    required bool isAr,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: innerCardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor, width: 0.8),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: textSecondary,
                      ),
                    ),
                  ),
                  Icon(
                    appForwardIcon(isIOS: isIOS, isRtl: isAr),
                    size: 14,
                    color: textSecondary,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  amountStr,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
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
