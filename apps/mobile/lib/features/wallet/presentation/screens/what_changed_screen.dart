import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:my_wallet/core/services/wallet_data_sync_service.dart';
import 'package:my_wallet/core/utils/money_formatter.dart';
import 'package:my_wallet/core/widgets/app_back_button.dart';
import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/spending_breakdown_screen.dart';
import 'package:my_wallet/features/wallet/presentation/utils/category_icon_helper.dart';
import 'package:neo_cupertino/neo_cupertino.dart';

class CategoryChangeItem {
  final int categoryId;
  final String nameAr;
  final String nameEn;
  final double previousAmount;
  final double currentAmount;

  const CategoryChangeItem({
    required this.categoryId,
    required this.nameAr,
    required this.nameEn,
    required this.previousAmount,
    required this.currentAmount,
  });

  double get delta => currentAmount - previousAmount;
  double get absDelta => delta.abs();

  int get percentChange {
    if (previousAmount <= 0) {
      return currentAmount > 0 ? 100 : 0;
    }
    return (((currentAmount - previousAmount) / previousAmount) * 100).round();
  }
}

class WhatChangedScreen extends StatefulWidget {
  final String currency;
  final WalletRepository? walletRepository;
  final DateTime? initialDate;
  final DateTime? nowOverride;
  final int? initialAccountId;
  final String? accountLabel;
  final ValueChanged<WalletTransaction>? onEditTransaction;

  const WhatChangedScreen({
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
  State<WhatChangedScreen> createState() => _WhatChangedScreenState();
}

class _WhatChangedScreenState extends State<WhatChangedScreen> {
  late final WalletRepository _walletRepository =
      widget.walletRepository ?? WalletRepository();
  StreamSubscription<void>? _syncSubscription;
  late DateTime _selectedDate;

  bool _isLoading = true;
  String? _errorMessage;
  WalletSummary? _currentSummary;
  WalletSummary? _previousSummary;
  List<CategoryChangeItem> _changes = const [];
  int _requestSeq = 0;

  @override
  void initState() {
    super.initState();
    final now = widget.nowOverride ?? DateTime.now();
    _selectedDate = widget.initialDate != null
        ? DateTime(widget.initialDate!.year, widget.initialDate!.month, 1)
        : DateTime(now.year, now.month, 1);
    _loadData();
    _syncSubscription = WalletDataSyncService.onDataChanged.listen((_) {
      if (mounted) _loadData();
    });
  }

  @override
  void dispose() {
    _syncSubscription?.cancel();
    super.dispose();
  }

  Future<WalletSummary> _fetchMonthSummary(DateTime month) {
    final fromDate = DateTime(month.year, month.month, 1);
    final toDate = DateTime(
      month.year,
      month.month + 1,
      1,
    ).subtract(const Duration(milliseconds: 1));
    return _walletRepository.getSummary(
      fromDate: fromDate,
      toDate: toDate,
      accountId: widget.initialAccountId,
    );
  }

  Future<void> _loadData() async {
    final reqSeq = ++_requestSeq;
    setState(() {
      _isLoading = _currentSummary == null;
      _errorMessage = null;
    });

    final prevMonth = DateTime(_selectedDate.year, _selectedDate.month - 1, 1);

    try {
      final results = await Future.wait([
        _fetchMonthSummary(_selectedDate),
        _fetchMonthSummary(prevMonth),
      ]);
      if (!mounted || reqSeq != _requestSeq) return;

      final curr = results[0];
      final prev = results[1];

      final byId = <int, CategoryChangeItem>{};
      for (final p in prev.expensesByCategory) {
        byId[p.categoryId] = CategoryChangeItem(
          categoryId: p.categoryId,
          nameAr: p.categoryNameAr,
          nameEn: p.categoryNameEn,
          previousAmount: p.total,
          currentAmount: 0,
        );
      }
      for (final c in curr.expensesByCategory) {
        final existing = byId[c.categoryId];
        byId[c.categoryId] = CategoryChangeItem(
          categoryId: c.categoryId,
          nameAr: c.categoryNameAr,
          nameEn: c.categoryNameEn,
          previousAmount: existing?.previousAmount ?? 0,
          currentAmount: c.total,
        );
      }

      final changes = byId.values
          .where((e) => e.previousAmount > 0 || e.currentAmount > 0)
          .toList()
        ..sort((a, b) => b.absDelta.compareTo(a.absDelta));

      setState(() {
        _currentSummary = curr;
        _previousSummary = prev;
        _changes = changes;
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted || reqSeq != _requestSeq) return;
      setState(() {
        _isLoading = false;
        if (_currentSummary == null) _errorMessage = e.toString();
      });
    }
  }

  Future<void> _openCategoryTransactions(CategoryChangeItem item) async {
    HapticFeedback.selectionClick();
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
          categoryId: item.categoryId > 0 ? item.categoryId : null,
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
    final mapped = <CategoryTransactionItem>[];
    for (final t in collected) {
      final typeLower = t.type.toLowerCase();
      final isExpense = typeLower == 'withdrawal' || typeLower == 'expense';
      if (!isExpense) continue;
      if (item.categoryId > 0 && t.categoryId != item.categoryId) continue;
      if (item.categoryId == 0 && t.categoryId != null && t.categoryId != 0) {
        continue;
      }
      final dateStr = DateFormat('MMM dd').format(t.transactionDate);
      final accPart = (t.accountName != null && t.accountName!.isNotEmpty)
          ? ' · ${t.accountName}'
          : '';
      mapped.add(
        CategoryTransactionItem(
          title: t.title,
          subtitle: '$dateStr$accPart',
          amount: t.amount + math.max(0.0, t.transferFee),
          date: t.transactionDate,
          transaction: t,
        ),
      );
    }

    final meta = CategoryIconHelper.getMeta(item.categoryId, item.nameEn);
    final spendingItem = SpendingCategoryItem(
      id: item.categoryId.toString(),
      categoryId: item.categoryId,
      nameAr: item.nameAr,
      nameEn: item.nameEn,
      icon: meta.icon,
      color: meta.color,
      amount: item.currentAmount,
      transactionCount: mapped.length,
      percentage: 0,
      transactions: mapped,
    );

    final displayCurrency = _currentSummary?.baseCurrency ?? widget.currency;
    if (Platform.isAndroid) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => CategoryTransactionsScreen(
            category: spendingItem,
            currency: displayCurrency,
            date: _selectedDate,
            onEditTransaction: widget.onEditTransaction,
          ),
        ),
      );
    } else {
      SpendingBreakdownScreen.openCategorySheet(
        context: context,
        category: spendingItem,
        date: _selectedDate,
        currency: displayCurrency,
        onEditTransaction: widget.onEditTransaction,
      );
    }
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
    final greenInk = isDarkMode
        ? const Color(0xFF34D399)
        : const Color(0xFF16A34A);
    final redInk = isDarkMode
        ? const Color(0xFFF87171)
        : const Color(0xFFEF4444);
    final prevBarColor = isDarkMode
        ? const Color(0xFF64748B)
        : const Color(0xFF9BA8B8);
    final trackColor = isDarkMode
        ? const Color(0xFF222228)
        : const Color(0xFFEEF0F3);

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

    final hasPrevData =
        _previousSummary != null &&
        (_previousSummary!.expensesByCategory.isNotEmpty ||
            _previousSummary!.totalExpenses > 0);
    final totalCurr = _currentSummary?.totalExpenses ?? 0.0;
    final totalPrev = _previousSummary?.totalExpenses ?? 0.0;
    final totalDiff = totalCurr - totalPrev;
    final upCount = _changes.where((c) => c.delta > 0).length;

    double maxAmount = 1.0;
    for (final c in _changes) {
      if (c.previousAmount > maxAmount) maxAmount = c.previousAmount;
      if (c.currentAmount > maxAmount) maxAmount = c.currentAmount;
    }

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
                isAr ? 'ما تغيّر' : 'What changed',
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
                            ? 'تعذّر تحميل التغيرات'
                            : 'Failed to load changes',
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
            else if (!hasPrevData)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 48),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 26,
                      ),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        isAr
                            ? 'لا توجد بيانات للمقارنة بعد. بمجرد توفر دورة سابقة كاملة، ستظهر التغيرات هنا.'
                            : 'Nothing to compare yet. Once you have a full cycle behind you, this shows what moved.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          height: 1.45,
                          color: textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    _buildWhatIsThisSection(
                      isAr: isAr,
                      textPrimary: textPrimary,
                      textSecondary: textSecondary,
                    ),
                  ]),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 48),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${totalDiff >= 0 ? '+' : '-'}${MoneyFormatter.format(totalDiff.abs())}',
                            textDirection: ui.TextDirection.ltr,
                            style: TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.6,
                              color: totalDiff <= 0 ? greenInk : redInk,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isAr
                                ? '${totalDiff <= 0 ? 'أقل من الدورة السابقة' : 'أكثر من الدورة السابقة'} · ارتفع $upCount من ${_changes.length}'
                                : '${totalDiff <= 0 ? 'less than last cycle' : 'more than last cycle'} · $upCount of ${_changes.length} went up',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                              color: textSecondary,
                            ),
                          ),
                          const SizedBox(height: 20),
                          for (int i = 0; i < _changes.length; i++) ...[
                            if (i > 0) const SizedBox(height: 18),
                            _buildChangeRow(
                              item: _changes[i],
                              maxAmount: maxAmount,
                              isAr: isAr,
                              textPrimary: textPrimary,
                              textSecondary: textSecondary,
                              greenInk: greenInk,
                              redInk: redInk,
                              prevBarColor: prevBarColor,
                              trackColor: trackColor,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    _buildWhatIsThisSection(
                      isAr: isAr,
                      textPrimary: textPrimary,
                      textSecondary: textSecondary,
                    ),
                  ]),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildChangeRow({
    required CategoryChangeItem item,
    required double maxAmount,
    required bool isAr,
    required Color textPrimary,
    required Color textSecondary,
    required Color greenInk,
    required Color redInk,
    required Color prevBarColor,
    required Color trackColor,
  }) {
    final meta = CategoryIconHelper.getMeta(item.categoryId, item.nameEn);
    final deltaColor = item.delta <= 0 ? greenInk : redInk;
    final signedDelta =
        '${item.delta >= 0 ? '+' : '-'}${MoneyFormatter.format(item.delta.abs())}';
    final pctStr =
        '${item.percentChange >= 0 ? '+' : ''}${item.percentChange}%';
    final prevRatio = maxAmount > 0
        ? (item.previousAmount / maxAmount).clamp(0.0, 1.0)
        : 0.0;
    final currRatio = maxAmount > 0
        ? (item.currentAmount / maxAmount).clamp(0.0, 1.0)
        : 0.0;

    return InkWell(
      onTap: () => _openCategoryTransactions(item),
      borderRadius: BorderRadius.circular(12),
      child: Column(
        children: [
          Row(
            children: [
              Icon(meta.icon, size: 18, color: meta.color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isAr ? item.nameAr : item.nameEn,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
              ),
              Text(
                signedDelta,
                textDirection: ui.TextDirection.ltr,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: deltaColor,
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 44,
                child: Text(
                  pctStr,
                  textAlign: TextAlign.end,
                  textDirection: ui.TextDirection.ltr,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final maxW = constraints.maxWidth;
                    final prevW = item.previousAmount > 0
                        ? math.max(8.0, maxW * prevRatio)
                        : 8.0;
                    final currW = item.currentAmount > 0
                        ? math.max(8.0, maxW * currRatio)
                        : 8.0;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Stack(
                          children: [
                            Container(
                              width: maxW,
                              height: 8,
                              decoration: BoxDecoration(
                                color: trackColor,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            Container(
                              width: prevW,
                              height: 8,
                              decoration: BoxDecoration(
                                color: prevBarColor,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Stack(
                          children: [
                            Container(
                              width: maxW,
                              height: 8,
                              decoration: BoxDecoration(
                                color: trackColor,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            Container(
                              width: currW,
                              height: 8,
                              decoration: BoxDecoration(
                                color: deltaColor,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(width: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 44),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      MoneyFormatter.format(item.previousAmount),
                      maxLines: 1,
                      textDirection: ui.TextDirection.ltr,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: textSecondary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      MoneyFormatter.format(item.currentAmount),
                      maxLines: 1,
                      textDirection: ui.TextDirection.ltr,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWhatIsThisSection({
    required bool isAr,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isAr ? 'ما هذا؟' : 'What is this?',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            isAr
                ? 'مقارنة كل فئة في هذه الدورة مقابل نفس الفئة في الدورة السابقة.\n\nتُرتب الفئات حسب مقدار التغيّر المالي وليس النسبة المئوية.'
                : 'Each category this cycle against the same category last cycle. Bars to the right rose, bars to the left fell.\n\nSorted by how much each moved in money, not by percentage. A category that doubled from a small base moves less than a big one that rose a little.',
            style: TextStyle(
              fontSize: 14,
              height: 1.5,
              color: textSecondary,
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
