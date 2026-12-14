import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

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
import 'package:my_wallet/features/wallet/presentation/screens/spending_breakdown_screen.dart';
import 'package:my_wallet/features/wallet/presentation/utils/category_icon_helper.dart';
import 'package:neo_cupertino/neo_cupertino.dart';

class IncomeBreakdownScreen extends StatefulWidget {
  final String currency;
  final WalletRepository? walletRepository;
  final DateTime? initialDate;
  final DateTime? nowOverride;
  final int? initialAccountId;
  final String? accountLabel;
  final ValueChanged<WalletTransaction>? onEditTransaction;

  const IncomeBreakdownScreen({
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
  State<IncomeBreakdownScreen> createState() => _IncomeBreakdownScreenState();
}

class _IncomeFlowRow {
  final CategorySummary category;
  final WalletTransaction? standaloneTx;

  const _IncomeFlowRow({required this.category, this.standaloneTx});
}

class _IncomeBreakdownScreenState extends State<IncomeBreakdownScreen> {
  static const _excludedTags = <String>[
    'asset_purchase',
    'asset_capital',
    'asset_transfer',
    'balance_adjustment',
  ];

  late final WalletRepository _walletRepository =
      widget.walletRepository ?? WalletRepository();
  StreamSubscription<void>? _syncSubscription;
  late DateTime _selectedDate;

  bool _isLoading = true;
  String? _errorMessage;
  WalletSummary? _summary;
  List<_IncomeFlowRow> _expenseRows = const [];
  List<_IncomeFlowRow> _incomeRows = const [];
  int _requestSeq = 0;
  StreamSubscription<ResourceState<WalletSummary>>? _summarySub;
  bool _isOffline = false;
  DateTime? _lastUpdatedAt;
  String _currencyCode = 'EGP';
  String _activeUserScope = 'guest';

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
      _expenseRows = const [];
      _incomeRows = const [];
      _isOffline = false;
      _lastUpdatedAt = null;
      _errorMessage = null;
    });
    _loadData();
  }

  @override
  void dispose() {
    SharedPrefs.currencyNotifier.removeListener(_onCurrencyChanged);
    _syncSubscription?.cancel();
    _summarySub?.cancel();
    super.dispose();
  }

  Future<void> _loadData({bool forceRefresh = false}) async {
    final userScope = WalletCacheService.resolveCurrentUserScope();
    if (userScope != _activeUserScope) {
      _activeUserScope = userScope;
      _summary = null;
      _expenseRows = const [];
      _incomeRows = const [];
      _isOffline = false;
      _lastUpdatedAt = null;
    }
    final reqSeq = ++_requestSeq;
    final targetDate = _selectedDate;
    final reqCurrency = _currencyCode;
    final reqAccount = widget.initialAccountId;

    setState(() {
      _isLoading = _summary == null;
      _errorMessage = null;
    });

    await _summarySub?.cancel();
    if (!mounted) return;

    final fromDate = DateTime(targetDate.year, targetDate.month, 1);
    final toDate = DateTime(
      targetDate.year,
      targetDate.month + 1,
      1,
    ).subtract(const Duration(milliseconds: 1));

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

            final summary = state.data;
            if (summary != null) {
              final hasUncatExp = summary.expensesByCategory.any(
                (c) => c.categoryId == 0,
              );
              final hasUncatInc = summary.incomeByCategory.any(
                (c) => c.categoryId == 0,
              );

              List<WalletTransaction> uncatTxs = const [];
              if ((hasUncatExp || hasUncatInc) && !state.isOffline) {
                try {
                  final collected = <WalletTransaction>[];
                  int page = 1;
                  int totalPages = 1;
                  do {
                    final res = await _walletRepository.getTransactions(
                      page: page,
                      pageSize: 50,
                      accountId: reqAccount,
                      fromDate: fromDate,
                      toDate: toDate,
                    );
                    collected.addAll(res.transactions);
                    totalPages = res.totalPages;
                    page++;
                  } while (page <= totalPages);
                  if (!mounted || reqSeq != _requestSeq) {
                    if (!completer.isCompleted) completer.complete();
                    return;
                  }
                  uncatTxs = collected
                      .where(
                        (t) =>
                            (t.categoryId == null || t.categoryId == 0) &&
                            !_isExcludedTag(t.tags),
                      )
                      .toList();
                } catch (_) {}
              }

              List<_IncomeFlowRow> buildRows(
                List<CategorySummary> cats, {
                required bool isIncome,
              }) {
                final rows = <_IncomeFlowRow>[];
                for (final cat in cats) {
                  if (cat.categoryId == 0) {
                    final matching = uncatTxs.where((t) {
                      final typeLower = t.type.toLowerCase();
                      final isDep =
                          typeLower == 'deposit' || typeLower == 'income';
                      final isExp =
                          typeLower == 'withdrawal' || typeLower == 'expense';
                      if (isIncome && !isDep) return false;
                      if (!isIncome && !isExp) return false;
                      if (t.tags?.toLowerCase().contains('refund') ?? false) {
                        return false;
                      }
                      return t.amount > 0;
                    }).toList();

                    if (matching.isNotEmpty) {
                      for (final tx in matching) {
                        final effAmount = isIncome
                            ? tx.amount
                            : tx.amount + math.max(0.0, tx.transferFee);
                        rows.add(
                          _IncomeFlowRow(
                            category: CategorySummary(
                              categoryId: 0,
                              categoryNameAr: tx.title,
                              categoryNameEn: tx.title,
                              total: effAmount,
                              count: 1,
                            ),
                            standaloneTx: tx,
                          ),
                        );
                      }
                      continue;
                    }
                  }
                  rows.add(_IncomeFlowRow(category: cat));
                }
                rows.sort((a, b) => b.category.total.compareTo(a.category.total));
                return rows;
              }

              final expenseRows = buildRows(
                summary.expensesByCategory,
                isIncome: false,
              );
              final incomeRows = buildRows(
                summary.incomeByCategory,
                isIncome: true,
              );

              setState(() {
                _summary = summary;
                _expenseRows = expenseRows;
                _incomeRows = incomeRows;
                _isLoading = false;
                _isOffline = state.isOffline;
                _lastUpdatedAt = state.updatedAt;
                _errorMessage = null;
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

  bool _isExcludedTag(String? tags) {
    if (tags == null || tags.isEmpty) return false;
    final lower = tags.toLowerCase();
    return _excludedTags.any(lower.contains);
  }

  Future<void> _openCategoryTransactions({
    required CategorySummary cat,
    required bool isIncome,
    required Color color,
    required IconData icon,
    WalletTransaction? standaloneTx,
  }) async {
    HapticFeedback.selectionClick();
    final mapped = <CategoryTransactionItem>[];
    if (standaloneTx != null) {
      final dateStr = DateFormat('MMM dd').format(standaloneTx.transactionDate);
      final accPart =
          (standaloneTx.accountName != null &&
              standaloneTx.accountName!.isNotEmpty)
          ? ' · ${standaloneTx.accountName}'
          : '';
      mapped.add(
        CategoryTransactionItem(
          title: standaloneTx.title,
          subtitle: '$dateStr$accPart',
          amount: isIncome
              ? standaloneTx.amount
              : standaloneTx.amount + math.max(0.0, standaloneTx.transferFee),
          date: standaloneTx.transactionDate,
          transaction: standaloneTx,
        ),
      );
    } else {
      final fromDate = DateTime(_selectedDate.year, _selectedDate.month, 1);
      final toDate = DateTime(
        _selectedDate.year,
        _selectedDate.month + 1,
        1,
      ).subtract(const Duration(milliseconds: 1));

      final collected = <WalletTransaction>[];
      try {
        int page = 1;
        int totalPages = 1;
        do {
          final res = await _walletRepository.getTransactions(
            page: page,
            pageSize: 50,
            categoryId: cat.categoryId > 0 ? cat.categoryId : null,
            accountId: widget.initialAccountId,
            fromDate: fromDate,
            toDate: toDate,
          );
          collected.addAll(res.transactions);
          totalPages = res.totalPages;
          page++;
        } while (page <= totalPages);
      } catch (_) {}

      if (!mounted) return;
      for (final t in collected) {
        if (_isExcludedTag(t.tags)) continue;
        final typeLower = t.type.toLowerCase();
        final isTransfer = typeLower == 'transfer';
        final isDeposit = typeLower == 'deposit' || typeLower == 'income';
        final isExpense = typeLower == 'withdrawal' || typeLower == 'expense';

        if (!isIncome && cat.categoryId == -1) {
          if (!isTransfer || t.transferFee <= 0) continue;
          if (widget.initialAccountId != null &&
              t.accountId != widget.initialAccountId) {
            continue;
          }
          final rate = t.currency.toUpperCase() != 'EGP'
              ? (t.exchangeRate ?? 0.0)
              : 1.0;
          if (rate <= 0) continue;
          final dateStr = DateFormat('MMM dd').format(t.transactionDate);
          final accPart = (t.accountName != null && t.accountName!.isNotEmpty)
              ? ' · ${t.accountName}'
              : '';
          mapped.add(
            CategoryTransactionItem(
              title: t.title,
              subtitle: '$dateStr$accPart',
              amount: t.transferFee * rate,
              date: t.transactionDate,
              transaction: t,
            ),
          );
          continue;
        }

        if (isIncome && !isDeposit) continue;
        if (isIncome && (t.tags?.toLowerCase().contains('refund') ?? false)) {
          continue;
        }
        if (!isIncome && !isExpense && !isDeposit) continue;
        if (cat.categoryId > 0 && t.categoryId != cat.categoryId) continue;
        if (cat.categoryId == 0 && t.categoryId != null && t.categoryId != 0) {
          continue;
        }

        final isRefundTx = !isIncome && isDeposit;
        final rate = t.currency.toUpperCase() != 'EGP'
            ? (t.exchangeRate ?? 0.0)
            : 1.0;
        if (rate <= 0) continue;
        final rawAmount = isIncome
            ? t.amount
            : (isRefundTx ? t.amount : t.amount + math.max(0.0, t.transferFee));

        final dateStr = DateFormat('MMM dd').format(t.transactionDate);
        final accPart = (t.accountName != null && t.accountName!.isNotEmpty)
            ? ' · ${t.accountName}'
            : '';
        mapped.add(
          CategoryTransactionItem(
            title: t.title,
            subtitle: '$dateStr$accPart',
            amount: rawAmount * rate,
            isRefund: isRefundTx,
            date: t.transactionDate,
            transaction: t,
          ),
        );
      }
    }

    final item = SpendingCategoryItem(
      id: '${isIncome ? 'inc' : 'exp'}_${cat.categoryId}',
      categoryId: cat.categoryId,
      nameAr: cat.categoryNameAr,
      nameEn: cat.categoryNameEn,
      icon: icon,
      color: color,
      amount: cat.total,
      transactionCount: mapped.isNotEmpty ? mapped.length : cat.count,
      percentage: 0,
      transactions: mapped,
    );

    final displayCurrency = _summary?.baseCurrency ?? widget.currency;
    if (Platform.isAndroid) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => CategoryTransactionsScreen(
            category: item,
            currency: displayCurrency,
            date: _selectedDate,
            onEditTransaction: widget.onEditTransaction,
          ),
        ),
      );
    } else {
      SpendingBreakdownScreen.openCategorySheet(
        context: context,
        category: item,
        date: _selectedDate,
        currency: displayCurrency,
        onEditTransaction: widget.onEditTransaction,
      );
    }
  }

  String _formatAmount(double amount) {
    final code = _summary?.baseCurrency ?? widget.currency;
    return '$code ${MoneyFormatter.format(amount)}';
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
        ? const Color(0xFF8E8E93)
        : const Color(0xFF6B7280);
    final dividerColor = isDarkMode
        ? const Color(0xFF222228)
        : const Color(0xFFF3F4F6);
    final trackColor = isDarkMode
        ? const Color(0xFF27272A)
        : const Color(0xFFF3F4F6);
    final emeraldAccent = isDarkMode
        ? const Color(0xFF34D399)
        : const Color(0xFF10B981);
    final coralAccent = isDarkMode
        ? const Color(0xFFF87171)
        : const Color(0xFFDC2626);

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

    final summary = _summary;
    final totalIncome = summary?.totalIncome ?? 0.0;
    final totalExpenses = summary?.totalExpenses ?? 0.0;
    final savings = math.max(0.0, totalIncome - totalExpenses);
    final keptPct = totalIncome > 0
        ? ((savings / totalIncome) * 100).clamp(0, 100).round()
        : 0;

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
                isAr ? 'تفصيل الدخل' : 'Income breakdown',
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
                            ? 'تعذّر تحميل تفصيل الدخل'
                            : 'Failed to load income breakdown',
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
                        key: const ValueKey('income_breakdown_offline_banner'),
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
                            isPartial: summary?.hasUnconvertedCurrencies ?? false,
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
                    if (summary?.hasUnconvertedCurrencies == true) ...[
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
                                    ? 'الإجمالي لا يشمل عملات بدون سعر صرف: ${summary!.unconvertedCurrencies.join(', ')}'
                                    : 'Totals exclude currencies without a valid rate: ${summary!.unconvertedCurrencies.join(', ')}',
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
                    // Kept Summary Card
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: (totalExpenses > totalIncome && totalIncome > 0)
                          ? RichText(
                              text: TextSpan(
                                children: [
                                  TextSpan(
                                    text:
                                        '${_formatAmount(totalExpenses - totalIncome)} ',
                                    style: TextStyle(
                                      fontSize: 26,
                                      fontWeight: FontWeight.w800,
                                      color: coralAccent,
                                    ),
                                  ),
                                  TextSpan(
                                    text: isAr
                                        ? 'أكثر من ${_formatAmount(totalIncome)} الذي دخل'
                                        : 'more than the ${_formatAmount(totalIncome)} that came in',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w500,
                                      color: textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : RichText(
                              text: TextSpan(
                                children: [
                                  TextSpan(
                                    text: '$keptPct% ',
                                    style: TextStyle(
                                      fontSize: 26,
                                      fontWeight: FontWeight.w800,
                                      color: textPrimary,
                                    ),
                                  ),
                                  TextSpan(
                                    text: isAr
                                        ? 'محفوظ من ${_formatAmount(totalIncome)} الذي دخل'
                                        : 'kept of the ${_formatAmount(totalIncome)} that came in',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w500,
                                      color: textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    ),

                    const SizedBox(height: 22),

                    // Where it goes
                    Text(
                      isAr ? 'أين يذهب' : 'Where it goes',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        children: [
                          for (int i = 0; i < _expenseRows.length; i++) ...[
                            if (i > 0)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                child: Container(
                                  height: 1,
                                  color: dividerColor,
                                ),
                              ),
                            Builder(
                              builder: (context) {
                                final entry = _expenseRows[i];
                                final cat = entry.category;
                                final meta = CategoryIconHelper.getMeta(
                                  cat.categoryId,
                                  cat.categoryNameEn,
                                );
                                final pct = totalIncome > 0
                                    ? ((cat.total / totalIncome) * 100).round()
                                    : (totalExpenses > 0
                                          ? ((cat.total / totalExpenses) * 100)
                                                .round()
                                          : 0);
                                final ratio = totalIncome > 0
                                    ? (cat.total / totalIncome).clamp(0.0, 1.0)
                                    : (totalExpenses > 0
                                          ? (cat.total / totalExpenses).clamp(
                                              0.0,
                                              1.0,
                                            )
                                          : 0.0);
                                return _buildFlowBarRow(
                                  icon: meta.icon,
                                  color: meta.color,
                                  title: isAr
                                      ? cat.categoryNameAr
                                      : cat.categoryNameEn,
                                  percent: pct,
                                  amountStr: _formatAmount(cat.total),
                                  ratio: ratio,
                                  textPrimary: textPrimary,
                                  textSecondary: textSecondary,
                                  trackColor: trackColor,
                                  onTap: () => _openCategoryTransactions(
                                    cat: cat,
                                    isIncome: false,
                                    color: meta.color,
                                    icon: meta.icon,
                                    standaloneTx: entry.standaloneTx,
                                  ),
                                );
                              },
                            ),
                          ],
                          if (savings > 0 || _expenseRows.isEmpty) ...[
                            if (_expenseRows.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                child: Container(
                                  height: 1,
                                  color: dividerColor,
                                ),
                              ),
                            _buildFlowBarRow(
                              icon: Icons.savings_rounded,
                              color: emeraldAccent,
                              title: isAr ? 'المدخرات' : 'Savings',
                              percent: keptPct,
                              percentColor: emeraldAccent,
                              amountStr: _formatAmount(savings),
                              ratio: totalIncome > 0
                                  ? (savings / totalIncome).clamp(0.0, 1.0)
                                  : 0.0,
                              textPrimary: textPrimary,
                              textSecondary: textSecondary,
                              trackColor: trackColor,
                              onTap: null,
                            ),
                          ],
                        ],
                      ),
                    ),

                    const SizedBox(height: 22),

                    // Where it comes from
                    Text(
                      isAr ? 'من أين يأتي' : 'Where it comes from',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: _incomeRows.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Text(
                                isAr
                                    ? 'لا يوجد دخل مسجل في هذا الشهر'
                                    : 'No income recorded this month',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: textSecondary,
                                ),
                              ),
                            )
                          : Column(
                              children: [
                                for (int i = 0; i < _incomeRows.length; i++) ...[
                                  if (i > 0)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                      child: Container(
                                        height: 1,
                                        color: dividerColor,
                                      ),
                                    ),
                                  Builder(
                                    builder: (context) {
                                      final entry = _incomeRows[i];
                                      final cat = entry.category;
                                      final pct = totalIncome > 0
                                          ? ((cat.total / totalIncome) * 100)
                                                .round()
                                          : 0;
                                      final ratio = totalIncome > 0
                                          ? (cat.total / totalIncome).clamp(
                                              0.0,
                                              1.0,
                                            )
                                          : 0.0;
                                      const barColor = Color(0xFFF59E0B);
                                      return _buildFlowBarRow(
                                        icon: Icons.payments_rounded,
                                        color: barColor,
                                        title: isAr
                                            ? cat.categoryNameAr
                                            : cat.categoryNameEn,
                                        percent: pct,
                                        amountStr: _formatAmount(cat.total),
                                        ratio: ratio,
                                        textPrimary: textPrimary,
                                        textSecondary: textSecondary,
                                        trackColor: trackColor,
                                        onTap: () => _openCategoryTransactions(
                                          cat: cat,
                                          isIncome: true,
                                          color: barColor,
                                          icon: Icons.payments_rounded,
                                          standaloneTx: entry.standaloneTx,
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ],
                            ),
                    ),

                    const SizedBox(height: 18),
                    Text(
                      isAr
                          ? 'اضغط على أي صف لعرض معاملاته.'
                          : 'Tap a row to see its transactions.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: textSecondary,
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

  Widget _buildFlowBarRow({
    required IconData icon,
    required Color color,
    required String title,
    required int percent,
    Color? percentColor,
    required String amountStr,
    required double ratio,
    required Color textPrimary,
    required Color textSecondary,
    required Color trackColor,
    required VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: textPrimary,
                  ),
                ),
              ),
              Text(
                '$percent%',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: percentColor != null
                      ? FontWeight.w600
                      : FontWeight.w500,
                  color: percentColor ?? textSecondary,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                amountStr,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: ratio > 0 ? math.max(0.02, ratio) : 0.0,
              minHeight: 4,
              backgroundColor: trackColor,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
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
