import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:my_wallet/core/extensions/context_extensions.dart';
import 'package:my_wallet/core/themes/ios_system_colors.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:neo_cupertino/neo_cupertino.dart';
import 'package:my_wallet/core/constants/currency_constants.dart';
import 'package:my_wallet/core/data/offline_session_service.dart';
import 'package:my_wallet/core/data/request_coordinator.dart';
import 'package:my_wallet/core/data/resource_state.dart';
import 'package:my_wallet/core/services/message_service.dart';
import 'package:my_wallet/core/services/wallet_cache_service.dart';
import 'package:my_wallet/core/services/wallet_data_sync_service.dart';
import 'package:my_wallet/core/themes/app_surfaces.dart';
import 'package:my_wallet/core/utils/app_responsive.dart';
import 'package:my_wallet/core/utils/money_formatter.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/core/widgets/app_back_button.dart';
import 'package:my_wallet/features/wallet/data/models/budget_models.dart';
import 'package:my_wallet/features/wallet/data/models/category_group_model.dart';
import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/category_group_service.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';
import 'package:my_wallet/features/settings/presentation/screens/categories_management_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/spending_breakdown_screen.dart';
import 'package:my_wallet/features/wallet/presentation/utils/category_icon_helper.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/hero_account_menu.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Detailed Financial Analytics & Money Flow Screen.
/// Provides Account filtering, Date range selection, Money Flow (Spent with Bar Graph,
/// Income, Net Cashflow, Saving Rate), and Monthly Budget overview / setup CTA.
DateTimeRange resolveAnalyticsMonthRange(DateTime picked, {DateTime? now}) {
  final start = DateTime(picked.year, picked.month, 1);
  final end = DateTime(picked.year, picked.month + 1, 0, 23, 59, 59, 999);
  return DateTimeRange(start: start, end: end);
}

class FinancialAnalyticsScreen extends StatefulWidget {
  final WalletRepository? walletRepository;

  const FinancialAnalyticsScreen({super.key, this.walletRepository});

  @override
  State<FinancialAnalyticsScreen> createState() =>
      _FinancialAnalyticsScreenState();
}

class _FinancialAnalyticsScreenState extends State<FinancialAnalyticsScreen> {
  late final WalletRepository _walletRepository =
      widget.walletRepository ?? WalletRepository();
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _dateButtonKey = GlobalKey();

  String _currencyCode = 'EGP';

  // Accounts
  List<AccountItem> _accounts = [];
  String _selectedAccountId = 'all';

  // Date Range (full calendar month, matching Home/MoneyFlow/SpendingBreakdown)
  DateTime _startDate = DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime _endDate = DateTime(
    DateTime.now().year,
    DateTime.now().month + 1,
    0,
    23,
    59,
    59,
    999,
  );

  // Budget
  BudgetDto? _budgetData;

  // Real data models loaded from backend
  WalletHomeData? _homeData;
  WalletSummary? _summary;
  bool _isLoading = true;
  bool _isOffline = false;
  DateTime? _lastUpdatedAt;
  String? _loadError;
  int _requestSeq = 0;
  String _activeUserScope = 'guest';
  StreamSubscription<void>? _syncSub;
  StreamSubscription<ResourceState<WalletHomeData>>? _homeSub;
  StreamSubscription<ResourceState<WalletSummary>>? _summarySub;
  StreamSubscription<ResourceState<BudgetDto>>? _budgetSub;

  // Groups
  List<CategoryGroup> _groups = [];
  Map<int, String> _categoryGroupMap = {};
  bool _modalShowByGroups = false;

  @override
  void initState() {
    super.initState();
    _activeUserScope = WalletCacheService.resolveCurrentUserScope();
    SharedPrefs.currencyNotifier.addListener(_onCurrencyPreferenceChanged);
    _loadData();
    _syncSub = WalletDataSyncService.onDataChanged.listen((_) {
      if (mounted) {
        _loadData(forceRefresh: true);
      }
    });
  }

  @override
  void reassemble() {
    super.reassemble();
    _loadData();
  }

  @override
  void dispose() {
    SharedPrefs.currencyNotifier.removeListener(_onCurrencyPreferenceChanged);
    _syncSub?.cancel();
    _homeSub?.cancel();
    _summarySub?.cancel();
    _budgetSub?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  void _onCurrencyPreferenceChanged() {
    if (!mounted) return;
    final next = SharedPrefs.currencyNotifier.value.trim().toUpperCase();
    final normalized = next.isEmpty ? 'EGP' : next;
    if (normalized == _currencyCode) return;
    setState(() {
      _currencyCode = normalized;
      _homeData = null;
      _summary = null;
      _budgetData = null;
      _isOffline = false;
      _lastUpdatedAt = null;
      _loadError = null;
    });
    unawaited(_loadData());
  }

  Future<void> _loadData({bool forceRefresh = false}) async {
    final userScope = WalletCacheService.resolveCurrentUserScope();
    if (userScope != _activeUserScope) {
      _activeUserScope = userScope;
      _homeData = null;
      _summary = null;
      _budgetData = null;
      _isOffline = false;
      _lastUpdatedAt = null;
      _loadError = null;
    }
    final currency = (SharedPrefs.currency ?? 'EGP').trim().toUpperCase();
    final effectiveCurrency = currency.isEmpty ? 'EGP' : currency;
    if (_currencyCode != effectiveCurrency && mounted) {
      setState(() {
        _currencyCode = effectiveCurrency;
        _homeData = null;
        _summary = null;
        _budgetData = null;
        _isOffline = false;
        _lastUpdatedAt = null;
        _loadError = null;
      });
    }

    final reqSeq = ++_requestSeq;
    final reqStart = _startDate;
    final reqEnd = _endDate;
    final reqAccount = _selectedAccountId;
    final accountId = int.tryParse(reqAccount);

    await _homeSub?.cancel();
    await _summarySub?.cancel();
    await _budgetSub?.cancel();
    if (!mounted) return;

    setState(() {
      _isLoading = _homeData == null;
      _loadError = null;
    });

    final prefs = await SharedPreferences.getInstance();
    final customStr = prefs.getString(
      WalletCacheService.scopedAccountKey('wallet_custom_accounts'),
    );
    final List<AccountItem> customAccs = [];
    if (customStr != null) {
      try {
        final list = jsonDecode(customStr) as List<dynamic>;
        for (final item in list) {
          if (item is Map<String, dynamic>) {
            customAccs.add(AccountItem.fromJson(item));
          }
        }
      } catch (_) {}
    }

    final groups = await CategoryGroupService.getGroups();
    final mappings = await CategoryGroupService.getCategoryGroupMappings();
    if (!mounted || reqSeq != _requestSeq) return;

    void applyHome(ResourceState<WalletHomeData> state) {
      if (!mounted ||
          reqSeq != _requestSeq ||
          reqStart != _startDate ||
          reqEnd != _endDate ||
          reqAccount != _selectedAccountId ||
          effectiveCurrency != _currencyCode ||
          userScope != WalletCacheService.resolveCurrentUserScope()) {
        return;
      }

      final homeData = state.data;
      if (homeData != null) {
        final balance = homeData.balance.totalBalance;
        final income = homeData.balance.totalDeposits;
        final expense = homeData.balance.totalWithdrawals;
        final allAccountsLabel = context.l10n.allAccounts3;
        final mainAccountLabel = context.l10n.mainAccount;

        final accountsList = <AccountItem>[
          AccountItem(
            id: 'all',
            name: allAccountsLabel,
            type: 'all',
            balance: balance,
            income: income,
            expense: expense,
            icon: Icons.account_balance_wallet_rounded,
            isAll: true,
            currency: effectiveCurrency,
          ),
          AccountItem(
            id: 'main',
            name: mainAccountLabel,
            type: 'main',
            balance: balance,
            income: income,
            expense: expense,
            icon: Icons.account_balance_rounded,
            currency: effectiveCurrency,
          ),
          ...customAccs,
        ];

        setState(() {
          _homeData = homeData;
          _accounts = accountsList;
          _groups = groups;
          _categoryGroupMap = mappings;
          _isLoading = false;
          _isOffline = state.isOffline;
          _lastUpdatedAt = state.updatedAt;
          _loadError = null;
        });
      } else if (!state.isRefreshing) {
        setState(() {
          _isLoading = false;
          _isOffline = state.isOffline;
          _lastUpdatedAt = state.updatedAt;
          if (_homeData == null) {
            _loadError = state.error?.toString() ?? 'Failed to load analytics';
          }
        });
      }
    }

    _homeSub = _walletRepository
        .loadHomeDataSwr(
          accountId: accountId,
          fromDate: reqStart,
          toDate: reqEnd,
          displayCurrency: effectiveCurrency,
          priority: RequestPriority.critical,
          forceRefresh: forceRefresh,
        )
        .listen(applyHome);

    _summarySub = _walletRepository
        .loadSummarySwr(
          fromDate: reqStart,
          toDate: reqEnd,
          accountId: accountId,
          displayCurrency: effectiveCurrency,
          priority: RequestPriority.high,
          forceRefresh: forceRefresh,
        )
        .listen((state) {
          if (!mounted ||
              reqSeq != _requestSeq ||
              reqStart != _startDate ||
              reqEnd != _endDate ||
              reqAccount != _selectedAccountId ||
              effectiveCurrency != _currencyCode ||
              userScope != WalletCacheService.resolveCurrentUserScope()) {
            return;
          }
          if (state.data != null) {
            setState(() {
              _summary = state.data;
              if (state.isOffline) _isOffline = true;
              _lastUpdatedAt ??= state.updatedAt;
            });
          }
        });

    _budgetSub = _walletRepository
        .loadBudgetSwr(
          month: reqStart.month,
          year: reqStart.year,
          displayCurrency: effectiveCurrency,
          priority: RequestPriority.normal,
          forceRefresh: forceRefresh,
        )
        .listen((state) {
          if (!mounted ||
              reqSeq != _requestSeq ||
              reqStart != _startDate ||
              effectiveCurrency != _currencyCode ||
              userScope != WalletCacheService.resolveCurrentUserScope()) {
            return;
          }
          final b = state.data;
          if (b != null) {
            setState(() => _budgetData = b);
          }
        });
  }

  // Active Account helper
  AccountItem get _selectedAccount {
    return _accounts.firstWhere(
      (a) => a.id == _selectedAccountId,
      orElse: () => _accounts.isNotEmpty
          ? _accounts.first
          : AccountItem(
              id: 'all',
              name: context.l10n.allAccounts3,
              type: 'all',
              balance: 0.0,
              income: 0.0,
              expense: 0.0,
              icon: Icons.account_balance_wallet_rounded,
              isAll: true,
              currency: _currencyCode,
            ),
    );
  }

  // Active Metrics filtered by account and date range
  double get _currentSpent =>
      _summary?.totalExpenses ?? _homeData?.balance.totalWithdrawals ?? 0.0;

  double get _currentIncome =>
      _summary?.totalIncome ?? _homeData?.balance.totalDeposits ?? 0.0;

  double get _currentNetCashflow => _currentIncome - _currentSpent;

  double get _currentSavingRate {
    if (_currentIncome <= 0) return 0.0;
    final rate = ((_currentIncome - _currentSpent) / _currentIncome) * 100;
    return rate.clamp(0.0, 100.0);
  }

  List<double> get _scaledBars {
    final activeSpent = _currentSpent;
    if (activeSpent <= 0) {
      return List.filled(7, 0.0);
    }

    final txs = (_homeData?.recentTransactions ?? [])
        .where((t) => t.isWithdrawal)
        .toList();

    if (txs.isEmpty) {
      final slice = activeSpent / 7.0;
      return List.filled(7, slice);
    }

    final daily = List.filled(7, 0.0);
    for (final t in txs) {
      final dayIdx = t.transactionDate.weekday % 7;
      daily[dayIdx] += t.amount;
    }
    final sumDaily = daily.reduce((a, b) => a + b);
    if (sumDaily > 0) {
      final scale = activeSpent / sumDaily;
      return daily.map((v) => v * scale).toList();
    }
    return daily;
  }

  String get _formattedDateRange {
    if (_startDate.year == _endDate.year &&
        _startDate.month == _endDate.month) {
      if (_startDate.day == 1 && _endDate.day >= 28) {
        return DateFormat('MMM yyyy', context.l10n.en).format(_startDate);
      }
    }
    final startStr = DateFormat('d MMM', context.l10n.en).format(_startDate);
    final endStr = DateFormat('d MMM', context.l10n.en).format(_endDate);
    return '$startStr - $endStr';
  }

  String _formatMoney(double amount, {bool showSign = false}) {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final symbol = _currencyCode == 'EGP'
        ? (context.l10n.egp)
        : getCurrencySymbol(_currencyCode, isAr: isAr);
    final formattedNumber = MoneyFormatter.format(amount.abs());
    final sign = showSign ? (amount >= 0 ? '+' : '-') : '';
    return isAr
        ? '$sign$formattedNumber $symbol'
        : '$sign$symbol $formattedNumber';
  }

  BoxDecoration _glassCardDecoration(bool isDarkMode) {
    return AppSurfaces.cardDecoration(isDarkMode: isDarkMode, radius: 24);
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final bottomPadding = MediaQuery.paddingOf(context).bottom + 28;
    final isIOS =
        Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;

    return Scaffold(
      backgroundColor: isIOS
          ? resolveIosSystemColor(
              context,
              CupertinoColors.systemGroupedBackground,
            )
          : (isDarkMode ? const Color(0xFF09090C) : const Color(0xFFF8F8FA)),
      appBar: AppBar(
        clipBehavior: Clip.none,
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 52,
        leadingWidth: 58,
        leading: const AppGlassBackButton(),
        centerTitle: true,
        title: AnimatedBuilder(
          animation: _scrollController,
          builder: (context, child) {
            final offset = _scrollController.hasClients
                ? _scrollController.offset
                : 0.0;
            final progress = ((offset - 16.0) / 38.0).clamp(0.0, 1.0);
            if (progress <= 0.0) return const SizedBox.shrink();
            final curve = Curves.easeOutCubic.transform(progress);

            // Travels in along continuous diagonal trajectory
            final incomingX = isAr
                ? (1.0 - curve) * 60.0
                : -(1.0 - curve) * 60.0;
            final incomingY = (1.0 - curve) * 12.0;
            final incomingScale = 0.85 + 0.15 * curve;

            return Transform.translate(
              offset: Offset(incomingX, incomingY),
              child: Transform.scale(
                scale: incomingScale,
                child: Opacity(
                  opacity: progress,
                  child: Text(
                    context.l10n.analytics3,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                      color: isIOS
                          ? resolveIosSystemColor(context, CupertinoColors.label)
                          : (isDarkMode
                                ? Colors.white
                                : const Color(0xFF09090B)),
                      fontFamily: isAr ? 'Cairo' : null,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        flexibleSpace: AnimatedBuilder(
          animation: _scrollController,
          builder: (context, child) {
            final offset = _scrollController.hasClients
                ? _scrollController.offset
                : 0.0;
            final progress = ((offset - 10.0) / 35.0).clamp(0.0, 1.0);
            if (progress <= 0.0) return const SizedBox.shrink();
            return ClipRect(
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(
                  sigmaX: 20.0 * progress,
                  sigmaY: 20.0 * progress,
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color:
                        (isDarkMode
                                ? const Color(0xFF09090C)
                                : const Color(0xFFF8F8FA))
                            .withValues(alpha: 0.82 * progress),
                    border: Border(
                      bottom: BorderSide(
                        color: (isDarkMode ? Colors.white : Colors.black)
                            .withValues(alpha: 0.06 * progress),
                        width: 0.5,
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
      body: _isLoading && _homeData == null
          ? Center(
              child: CupertinoActivityIndicator(
                radius: 14,
                color: isDarkMode ? Colors.white70 : Colors.black54,
              ),
            )
          : SingleChildScrollView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: EdgeInsets.fromLTRB(
                AppResponsive.isTablet(context) ? 48 : 20,
                0,
                AppResponsive.isTablet(context) ? 48 : 20,
                bottomPadding,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Large Animated Hero Title (Settings style)
                  if (_isOffline || (_summary?.hasUnconvertedCurrencies ?? false)) ...[
                    Container(
                      key: const ValueKey('financial_analytics_offline_banner'),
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
                          isPartial: _summary?.hasUnconvertedCurrencies ?? false,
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
                  if (_loadError != null && _homeData == null) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 40),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _loadError!,
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.grey[500]),
                            ),
                            TextButton(
                              onPressed: () => _loadData(forceRefresh: true),
                              child: Text(context.l10n.retry),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  AnimatedBuilder(
                    animation: _scrollController,
                    builder: (context, child) {
                      final offset = _scrollController.hasClients
                          ? _scrollController.offset
                          : 0.0;
                      final progress = (offset / 48.0).clamp(0.0, 1.0);
                      final curve = Curves.easeOutCubic.transform(progress);
                      final deltaX = isAr ? -curve * 30.0 : curve * 30.0;
                      final deltaY = -curve * 10.0;
                      final scale = 1.0 - 0.12 * curve;
                      final opacity = (1.0 - progress * 1.5).clamp(0.0, 1.0);

                      return Transform.translate(
                        offset: Offset(deltaX, deltaY),
                        child: Transform.scale(
                          scale: scale,
                          alignment: isAr
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Opacity(opacity: opacity, child: child),
                        ),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(4, 2, 4, 16),
                      child: Text(
                        context.l10n.analytics3,
                        style: TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.8,
                          height: 1.15,
                          color: isDarkMode
                              ? Colors.white
                              : const Color(0xFF09090B),
                          fontFamily: isAr ? 'Cairo' : null,
                        ),
                      ),
                    ),
                  ),

                  // 2. Control Row: [All Accounts Menu] + [Date Range Selector Pill]
                  _buildControlFiltersRow(isDarkMode, isAr, isIOS),

                  const SizedBox(height: 24),

                  // 3. Money Flow Section Header (Clean Title as in reference image)
                  Text(
                    context.l10n.moneyFlow3,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                      color: isDarkMode
                          ? const Color(0xFFEDEDF0)
                          : const Color(0xFF0F172A),
                      fontFamily: isAr ? 'Cairo' : null,
                    ),
                  ),

                  const SizedBox(height: 14),

                  // 4. Hero Spent Card with Interactive Bar Graph (ابراج graph)
                  _buildSpentHeroBarCard(isDarkMode, isAr, isIOS),

                  const SizedBox(height: 16),

                  // 5. Two-Column Row: Income & Net Cashflow Cards
                  _buildIncomeAndCashflowRow(isDarkMode, isAr),

                  const SizedBox(height: 16),

                  // 6. Saving Rate Card
                  _buildSavingRateCard(isDarkMode, isAr, isIOS),

                  const SizedBox(height: 28),

                  // 7. Monthly Budget Section (Card or CTA Button Thil)
                  _buildBudgetSection(isDarkMode, isAr, isIOS),
                ],
              ),
            ),
    );
  }

  //#region 2. Filter Controls: Account Menu + Date Selector Pill
  Widget _buildControlFiltersRow(bool isDarkMode, bool isAr, bool isIOS) {
    final pillBg = isIOS
        ? resolveIosSystemColor(
            context,
            CupertinoColors.secondarySystemGroupedBackground,
          )
        : (isDarkMode ? const Color(0xFF1C1C1E) : const Color(0xFFF2F2F7));
    final pillBorder = isIOS
        ? resolveIosSystemColor(context, CupertinoColors.separator)
        : (isDarkMode
              ? Colors.white.withValues(alpha: 0.10)
              : Colors.black.withValues(alpha: 0.06));
    final showIosBorder = isIOS && MediaQuery.highContrastOf(context);
    final textPrimary = isIOS
        ? resolveIosSystemColor(context, CupertinoColors.label)
        : (isDarkMode ? const Color(0xFFF4F4F5) : const Color(0xFF18181B));
    final iconColor = isIOS
        ? resolveIosSystemColor(context, CupertinoColors.secondaryLabel)
        : (isDarkMode ? const Color(0xFFA1A1AA) : const Color(0xFF71717A));
    final chevronColor = isIOS
        ? resolveIosSystemColor(context, CupertinoColors.tertiaryLabel)
        : (isDarkMode ? const Color(0xFF71717A) : const Color(0xFFA1A1AA));

    final selectedAcc = _selectedAccount;
    final accLabel = selectedAcc.isAll
        ? (context.l10n.allAccounts3)
        : (selectedAcc.id == 'main'
              ? (context.l10n.mainAccount)
              : (selectedAcc.bankName ?? selectedAcc.name));

    final accountPill = Container(
      height: isIOS ? 36 : 35,
      padding: EdgeInsetsDirectional.fromSTEB(
        isIOS ? 6 : 13,
        0,
        12,
        0,
      ),
      decoration: BoxDecoration(
        color: pillBg,
        borderRadius: BorderRadius.circular(100),
        border: (!isIOS || showIosBorder)
            ? Border.all(color: pillBorder, width: 0.7)
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isIOS) ...[
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: resolveIosSystemColor(
                  context,
                  CupertinoColors.tertiarySystemGroupedBackground,
                ),
                shape: BoxShape.circle,
              ),
              child: Icon(selectedAcc.icon, size: 13, color: textPrimary),
            ),
            const SizedBox(width: 7),
          ] else ...[
            Icon(selectedAcc.icon, size: 14.5, color: iconColor),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              accLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: textPrimary,
                letterSpacing: -0.2,
                fontFamily: isAr ? 'Cairo' : null,
              ),
            ),
          ),
          const SizedBox(width: 5),
          Icon(
            CupertinoIcons.chevron_down,
            size: 10,
            color: chevronColor,
          ),
        ],
      ),
    );

    return Row(
      children: [
        // 1. Account Selector Pill (iOS Native Grouped UIMenu / Android Popup)
        Flexible(
          child: isIOS
              ? IosSingleTapContextMenu(
                  actions: _buildIosAccountMenuItems(isAr),
                  onSelected: (id) {
                    HapticFeedback.selectionClick();
                    setState(() => _selectedAccountId = id);
                    _loadData();
                  },
                  child: accountPill,
                )
              : NeoSingleTapContextMenu(
                  isDark: isDarkMode,
                  actions: _buildAccountMenuItems(isAr),
                  onSelected: (id) {
                    HapticFeedback.selectionClick();
                    setState(() => _selectedAccountId = id);
                    _loadData();
                  },
                  child: accountPill,
                ),
        ),

        const SizedBox(width: 8),

        // 2. Date Range Selector Pill (iOS Native Context Menu / Android Date Picker)
        Builder(
          builder: (context) {
            final datePill = Container(
              key: _dateButtonKey,
              height: isIOS ? 36 : 35,
              padding: const EdgeInsets.symmetric(horizontal: 13),
              decoration: BoxDecoration(
                color: pillBg,
                borderRadius: BorderRadius.circular(100),
                border: (!isIOS || showIosBorder)
                    ? Border.all(color: pillBorder, width: 0.7)
                    : null,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(CupertinoIcons.calendar, size: 14, color: iconColor),
                  const SizedBox(width: 6),
                  Text(
                    _formattedDateRange,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
                      letterSpacing: -0.2,
                      fontFamily: isAr ? 'Cairo' : null,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Icon(
                    CupertinoIcons.chevron_down,
                    size: 10,
                    color: chevronColor,
                  ),
                ],
              ),
            );

            if (isIOS) {
              return IosSingleTapContextMenu(
                actions: _getDateActions(),
                onSelected: (id) =>
                    _handleDateMenuAction(id, isDarkMode, isAr),
                child: datePill,
              );
            }
            return InkWell(
              onTap: () => _pickDate(isDarkMode, isAr, isIOS),
              borderRadius: BorderRadius.circular(100),
              splashColor: Colors.transparent,
              highlightColor: Colors.transparent,
              child: datePill,
            );
          },
        ),
      ],
    );
  }
  //#endregion

  //#region 4. Hero Card: Spent with Bar Graph (الأبراج)
  Widget _buildSpentHeroBarCard(bool isDarkMode, bool isAr, bool isIOS) {
    final textPrimary = isDarkMode
        ? const Color(0xFFEDEDF0)
        : const Color(0xFF0F172A);
    final textSecondary = isDarkMode
        ? const Color(0xFF8A8A96)
        : const Color(0xFF64748B);
    final bars = _scaledBars;
    final maxVal = bars.reduce((a, b) => a > b ? a : b);
    final activeSpent = _currentSpent;

    return Container(
      width: double.infinity,
      decoration: _glassCardDecoration(isDarkMode),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // "Spent" label
          Text(
            context.l10n.spent2,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: textSecondary,
              fontFamily: isAr ? 'Cairo' : null,
            ),
          ),

          const SizedBox(height: 6),

          // Total Spent Amount Display (e.g. EGP 19,725)
          Text(
            _formatMoney(activeSpent),
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.6,
              color: textPrimary,
              fontFamily: isAr ? 'Cairo' : null,
            ),
          ),

          const SizedBox(height: 22),

          // 7 Minimalist Rounded Bars as in reference
          SizedBox(
            height: 38,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(7, (index) {
                final barVal = bars[index];
                final normalized = maxVal > 0
                    ? (barVal / maxVal).clamp(0.08, 1.0)
                    : 0.08;
                final isLast = index == 6;

                return Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 3.5),
                    height: 38 * normalized,
                    decoration: BoxDecoration(
                      color: isLast
                          ? (isDarkMode
                                ? Colors.white
                                : const Color(0xFF18181B))
                          : (isDarkMode
                                ? const Color(0xFF27272A)
                                : const Color(0xFFE4E4E7)),
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
  //#endregion

  //#region 5. Row: Income & Net Cashflow Cards
  Widget _buildIncomeAndCashflowRow(bool isDarkMode, bool isAr) {
    final income = _currentIncome;
    final cashflow = _currentNetCashflow;
    final spent = _currentSpent;
    final isSurplus = cashflow >= 0;
    final textPrimary = isDarkMode
        ? const Color(0xFFEDEDF0)
        : const Color(0xFF0F172A);
    final textSecondary = isDarkMode
        ? const Color(0xFF8A8A96)
        : const Color(0xFF64748B);

    return Row(
      children: [
        // 1. Income Card
        Expanded(
          child: Container(
            height: 152,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            decoration: _glassCardDecoration(isDarkMode),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.income4,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: textSecondary,
                    fontFamily: isAr ? 'Cairo' : null,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _formatMoney(income),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5,
                    color: textPrimary,
                    fontFamily: isAr ? 'Cairo' : null,
                  ),
                ),
                const Spacer(),
                // Single solid thick green bar
                Container(
                  height: 6,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: const Color(0xFF00B569),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(width: 14),

        // 2. Net Cashflow Card
        Expanded(
          child: Container(
            height: 152,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            decoration: _glassCardDecoration(isDarkMode),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.netCashflow,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: textSecondary,
                    fontFamily: isAr ? 'Cairo' : null,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _formatMoney(cashflow),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5,
                    color: textPrimary,
                    fontFamily: isAr ? 'Cairo' : null,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isSurplus
                      ? (context.l10n.positive)
                      : (context.l10n.negative),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isSurplus
                        ? const Color(0xFF00B569)
                        : const Color(0xFFF43F5E),
                    fontFamily: isAr ? 'Cairo' : null,
                  ),
                ),
                const Spacer(),
                // Dual comparison bars: Green (Income) over Red (Spent on gray track)
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      height: 5,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: const Color(0xFF00B569),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    const SizedBox(height: 5),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        height: 5,
                        width: double.infinity,
                        color: isDarkMode
                            ? const Color(0xFF27272A)
                            : const Color(0xFFE4E4E7),
                        child: FractionallySizedBox(
                          alignment: isAr
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          widthFactor: income > 0
                              ? (spent / income).clamp(0.08, 1.0)
                              : 0.82,
                          child: Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFFF43F5E),
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
  //#endregion

  //#region 6. Saving Rate Card
  Widget _buildSavingRateCard(bool isDarkMode, bool isAr, bool isIOS) {
    final rate = _currentSavingRate;
    final income = _currentIncome;
    final spent = _currentSpent;
    final textPrimary = isDarkMode
        ? const Color(0xFFEDEDF0)
        : const Color(0xFF0F172A);
    final textSecondary = isDarkMode
        ? const Color(0xFF8A8A96)
        : const Color(0xFF64748B);

    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        _showSavingRateDetailsModal(isDarkMode, isAr, isIOS);
      },
      borderRadius: BorderRadius.circular(24),
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      child: Container(
        width: double.infinity,
        decoration: _glassCardDecoration(isDarkMode),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header with chevron
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  context.l10n.savingsRate3,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: textSecondary,
                    fontFamily: isAr ? 'Cairo' : null,
                  ),
                ),
                Icon(
                  isAr
                      ? CupertinoIcons.chevron_left
                      : CupertinoIcons.chevron_right,
                  size: 16,
                  color: textSecondary,
                ),
              ],
            ),

            const SizedBox(height: 8),

            // "17% of what you earned"
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${rate.toInt()}% ',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.6,
                      color: textPrimary,
                      fontFamily: isAr ? 'Cairo' : null,
                    ),
                  ),
                  TextSpan(
                    text: context.l10n.ofWhatYouEarned,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: textSecondary,
                      fontFamily: isAr ? 'Cairo' : null,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // Horizontal Progress Bar
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Container(
                height: 6,
                width: double.infinity,
                color: isDarkMode
                    ? const Color(0xFF27272A)
                    : const Color(0xFFE4E4E7),
                child: FractionallySizedBox(
                  alignment: isAr
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  widthFactor: (rate / 100).clamp(0.03, 1.0),
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF00B569),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 10),

            // "Spent EGP 19,725 of EGP 23,880"
            Text(
              isAr
                  ? 'أنفقت ${_formatMoney(spent)} من أصل ${_formatMoney(income)}'
                  : 'Spent ${_formatMoney(spent)} of ${_formatMoney(income)}',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: textSecondary,
                fontFamily: isAr ? 'Cairo' : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showSavingRateDetailsModal(bool isDarkMode, bool isAr, bool isIOS) {
    if (isIOS) {
      final sheetController = GlassModalSheetController();
      GlassModalSheet.present(
        context: context,
        controller: sheetController,
        halfSize: 0.72,
        fullSize: 0.92,
        initialState: GlassSheetState.half,
        showDragIndicator: true,
        builder: (sheetContext) => Material(
          type: MaterialType.transparency,
          child: _buildSavingRateModalContent(
            sheetContext: sheetContext,
            isDarkMode: isDarkMode,
            isAr: isAr,
            isIOS: true,
          ),
        ),
      );
    } else {
      final sheetBg = isDarkMode
          ? const Color(0xFF0C0C0E)
          : const Color(0xFFF4F5F8);
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (sheetContext) {
          return ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            child: Container(
              color: sheetBg,
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.88,
              ),
              child: _buildSavingRateModalContent(
                sheetContext: sheetContext,
                isDarkMode: isDarkMode,
                isAr: isAr,
                isIOS: false,
              ),
            ),
          );
        },
      );
    }
  }

  Widget _buildSavingRateModalContent({
    required BuildContext sheetContext,
    required bool isDarkMode,
    required bool isAr,
    required bool isIOS,
  }) {
    return StatefulBuilder(
      builder: (context, setModalState) {
        final rate = _currentSavingRate;
        final income = _currentIncome;
        final monthStr = DateFormat(
          'MMMM yyyy',
          context.l10n.en,
        ).format(_startDate);

        final cardBg = isDarkMode ? const Color(0xFF18181B) : Colors.white;
        final cardBorder = isDarkMode
            ? const Color(0xFF27272A)
            : const Color(0xFFE4E4E7);
        final textPrimary = isDarkMode
            ? const Color(0xFFEDEDF0)
            : const Color(0xFF0F172A);
        final textSecondary = isDarkMode
            ? const Color(0xFF8A8A96)
            : const Color(0xFF64748B);
        final dragHandleColor = isDarkMode
            ? const Color(0xFF3F3F46)
            : const Color(0xFFD4D4D8);
        final trackColor = isDarkMode
            ? const Color(0xFF27272A)
            : const Color(0xFFF1F1F5);

        final List<SpendingCategoryItem> categories;
        if (_summary != null && _summary!.expensesByCategory.isNotEmpty) {
          final totalExp = _summary!.totalExpenses > 0
              ? _summary!.totalExpenses
              : 1.0;
          categories = _summary!.expensesByCategory.map((c) {
            final meta = CategoryIconHelper.getMeta(
              c.categoryId,
              c.categoryNameEn,
            );
            final pct = ((c.total / totalExp) * 100).clamp(0.0, 100.0);
            return SpendingCategoryItem(
              id: c.categoryId.toString(),
              categoryId: c.categoryId,
              nameAr: c.categoryNameAr,
              nameEn: c.categoryNameEn,
              icon: meta.icon,
              color: meta.color,
              amount: c.total,
              transactionCount: c.count,
              percentage: pct,
            );
          }).toList();
        } else {
          categories = const [];
        }

        final displayCategories = (_modalShowByGroups && _groups.isNotEmpty)
            ? _buildGroupSpendingItems(categories, isAr, isDarkMode)
            : categories;

        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Android only drag handle (iOS GlassModalSheet renders its own native drag indicator)
              if (!isIOS) ...[
                Center(
                  child: Container(
                    width: 40,
                    height: 4.5,
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: dragHandleColor,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
              ] else ...[
                const SizedBox(height: 6),
              ],

              // Date Tag: [Clock Icon] October 2026
              Row(
                children: [
                  Icon(CupertinoIcons.clock, size: 14.5, color: textSecondary),
                  const SizedBox(width: 6),
                  Text(
                    monthStr,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: textSecondary,
                      fontFamily: isAr ? 'Cairo' : null,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // Top Hero Card: "17% kept of the EGP 23,880 that came in"
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 20,
                ),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: cardBorder, width: 0.8),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDarkMode ? 0.25 : 0.03,
                      ),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${rate.toInt()}% ',
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.8,
                          color: textPrimary,
                          fontFamily: isAr ? 'Cairo' : null,
                        ),
                      ),
                      TextSpan(
                        text: isAr
                            ? 'تم توفيرها من أصل ${_formatMoney(income)} دخلت محفظتك'
                            : 'kept of the ${_formatMoney(income)} that came in',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                          color: isDarkMode
                              ? const Color(0xFF94A3B8)
                              : const Color(0xFF64748B),
                          fontFamily: isAr ? 'Cairo' : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 22),

              // Section Title: "Where it goes"
              Text(
                context.l10n.whereItGoes,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  color: textPrimary,
                  fontFamily: isAr ? 'Cairo' : null,
                ),
              ),

              // Filter Switcher: [Categories | Groups]
              if (_groups.isNotEmpty) ...[
                const SizedBox(height: 12),
                _buildGroupTabSwitcher(
                  context: context,
                  isDarkMode: isDarkMode,
                  isAr: isAr,
                  isIOS: isIOS,
                  showByGroups: _modalShowByGroups,
                  onChanged: (val) {
                    setModalState(() => _modalShowByGroups = val);
                    setState(() => _modalShowByGroups = val);
                  },
                ),
              ],

              const SizedBox(height: 14),

              // Categories Card
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 280),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) {
                  return FadeTransition(opacity: animation, child: child);
                },
                child: Container(
                  key: ValueKey<bool>(_modalShowByGroups),
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 20,
                  ),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: cardBorder, width: 0.8),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: isDarkMode ? 0.25 : 0.03,
                        ),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: displayCategories.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 20),
                          child: Center(
                            child: Text(
                              context.l10n.noExpensesRecordedForThisPeriod,
                              style: TextStyle(
                                fontSize: 14,
                                color: textSecondary,
                                fontFamily: isAr ? 'Cairo' : null,
                              ),
                            ),
                          ),
                        )
                      : Column(
                          children: [
                            for (
                              int i = 0;
                              i < displayCategories.length;
                              i++
                            ) ...[
                              _buildSpendingCategoryRow(
                                category: displayCategories[i],
                                isDarkMode: isDarkMode,
                                isAr: isAr,
                                textPrimary: textPrimary,
                                textSecondary: textSecondary,
                                trackColor: trackColor,
                              ),
                              if (i < displayCategories.length - 1)
                                const SizedBox(height: 18),
                            ],
                          ],
                        ),
                ),
              ),

              const SizedBox(height: 20),
            ],
          ),
        );
      },
    );
  }

  Widget _buildGroupTabSwitcher({
    required BuildContext context,
    required bool isDarkMode,
    required bool isAr,
    required bool isIOS,
    required bool showByGroups,
    required ValueChanged<bool> onChanged,
  }) {
    final categoriesLabel = context.l10n.categories;
    final groupsLabel = context.l10n.groups;
    final isGlass = isIOS && PlatformInfo.isIOS26OrHigher();

    if (isGlass) {
      return Center(
        child: SizedBox(
          width: 240,
          child: GlassSegmentedControl(
            selectedIndex: showByGroups ? 1 : 0,
            onSegmentSelected: (idx) {
              HapticFeedback.selectionClick();
              onChanged(idx == 1);
            },
            segments: [
              GlassSegment(label: categoriesLabel),
              GlassSegment(label: groupsLabel),
            ],
            height: 38,
            useOwnLayer: true,
            backgroundColor: isDarkMode
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: 0.06),
            indicatorColor: isDarkMode ? const Color(0xFF27272A) : Colors.white,
            selectedTextStyle: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: isDarkMode ? Colors.white : Colors.black,
              fontFamily: isAr ? 'Cairo' : null,
            ),
            unselectedTextStyle: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: isDarkMode
                  ? Colors.white.withValues(alpha: 0.6)
                  : Colors.black.withValues(alpha: 0.55),
              fontFamily: isAr ? 'Cairo' : null,
            ),
          ),
        ),
      );
    }

    return Center(
      child: Container(
        width: 240,
        height: 38,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: isDarkMode
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDarkMode
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: 0.06),
            width: 0.8,
          ),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final tabWidth = constraints.maxWidth / 2;
            final selectedIndex = showByGroups ? 1 : 0;
            return Stack(
              children: [
                AnimatedPositionedDirectional(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.fastOutSlowIn,
                  start: selectedIndex * tabWidth,
                  top: 0,
                  bottom: 0,
                  width: tabWidth,
                  child: Container(
                    decoration: BoxDecoration(
                      color: isDarkMode
                          ? const Color(0xFF27272A)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(9.5),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: isDarkMode ? 0.35 : 0.08,
                          ),
                          blurRadius: 4,
                          offset: const Offset(0, 1.5),
                        ),
                      ],
                    ),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (showByGroups) {
                            HapticFeedback.selectionClick();
                            onChanged(false);
                          }
                        },
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 200),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: !showByGroups
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: !showByGroups
                                  ? (isDarkMode
                                        ? Colors.white
                                        : const Color(0xFF0F172A))
                                  : (isDarkMode
                                        ? const Color(0xFF94A3B8)
                                        : const Color(0xFF64748B)),
                              fontFamily: isAr ? 'Cairo' : null,
                            ),
                            child: Text(categoriesLabel),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (!showByGroups) {
                            HapticFeedback.selectionClick();
                            onChanged(true);
                          }
                        },
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 200),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: showByGroups
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: showByGroups
                                  ? (isDarkMode
                                        ? Colors.white
                                        : const Color(0xFF0F172A))
                                  : (isDarkMode
                                        ? const Color(0xFF94A3B8)
                                        : const Color(0xFF64748B)),
                              fontFamily: isAr ? 'Cairo' : null,
                            ),
                            child: Text(groupsLabel),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  List<SpendingCategoryItem> _buildGroupSpendingItems(
    List<SpendingCategoryItem> sourceCategories,
    bool isAr,
    bool isDarkMode,
  ) {
    final total = sourceCategories.fold<double>(0.0, (s, c) => s + c.amount);
    final result = <SpendingCategoryItem>[];

    for (final g in _groups) {
      final gCats = sourceCategories.where((c) {
        if (c.categoryId == null) return false;
        return _categoryGroupMap[c.categoryId] == g.id;
      }).toList();

      if (gCats.isEmpty) continue;
      final gAmount = gCats.fold<double>(0.0, (s, c) => s + c.amount);
      if (gAmount <= 0) continue;
      final gTxCount = gCats.fold<int>(0, (s, c) => s + c.transactionCount);
      final gPct = total > 0 ? (gAmount / total) * 100 : 0.0;
      final icons = CategoriesManagementScreen.availableCategoryIcons;
      final gIcon = (g.iconIndex >= 0 && g.iconIndex < icons.length)
          ? icons[g.iconIndex]
          : Icons.folder_rounded;

      result.add(
        SpendingCategoryItem(
          id: 'group_${g.id}',
          nameAr: g.name,
          nameEn: g.name,
          emoji: '',
          icon: gIcon,
          color: Color(g.colorValue),
          amount: gAmount,
          transactionCount: gTxCount,
          percentage: gPct,
        ),
      );
    }

    // Ungrouped
    final ungroupedCats = sourceCategories.where((c) {
      if (c.categoryId == null) return true;
      return _categoryGroupMap[c.categoryId] == null;
    }).toList();

    if (ungroupedCats.isNotEmpty) {
      final uAmount = ungroupedCats.fold<double>(0.0, (s, c) => s + c.amount);
      if (uAmount > 0) {
        final uTxCount = ungroupedCats.fold<int>(
          0,
          (s, c) => s + c.transactionCount,
        );
        final uPct = total > 0 ? (uAmount / total) * 100 : 0.0;

        result.add(
          SpendingCategoryItem(
            id: 'group_ungrouped',
            nameAr: context.l10n.ungrouped,
            nameEn: context.l10n.ungrouped,
            emoji: '',
            icon: CupertinoIcons.square_stack_3d_down_dottedline,
            color: isDarkMode
                ? const Color(0xFF71717A)
                : const Color(0xFF94A3B8),
            amount: uAmount,
            transactionCount: uTxCount,
            percentage: uPct,
          ),
        );
      }
    }

    // Sort by amount descending
    result.sort((a, b) => b.amount.compareTo(a.amount));
    return result;
  }

  Widget _buildSpendingCategoryRow({
    required SpendingCategoryItem category,
    required bool isDarkMode,
    required bool isAr,
    required Color textPrimary,
    required Color textSecondary,
    required Color trackColor,
  }) {
    final meta = (category.categoryId != null)
        ? CategoryIconHelper.getMeta(category.categoryId, category.nameEn)
        : null;
    final catColor = category.color;
    final catIcon = meta?.icon ?? category.icon;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: catColor.withValues(alpha: isDarkMode ? 0.22 : 0.12),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Center(child: Icon(catIcon, size: 16, color: catColor)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                category.localizedName(isAr),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: textPrimary,
                  letterSpacing: -0.2,
                  fontFamily: isAr ? 'Cairo' : null,
                ),
              ),
            ),
            Text(
              '${category.percentage.toInt()}%',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: textSecondary,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              _formatMoney(category.amount),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: textPrimary,
                letterSpacing: -0.2,
                fontFamily: isAr ? 'Cairo' : null,
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox(
            height: 4.5,
            child: LinearProgressIndicator(
              value: (category.percentage / 100).clamp(0.01, 1.0),
              backgroundColor: trackColor,
              valueColor: AlwaysStoppedAnimation<Color>(catColor),
            ),
          ),
        ),
      ],
    );
  }
  //#endregion

  //#region 7. Monthly Budget Section (Card or CTA Button Thil)
  Widget _buildBudgetSection(bool isDarkMode, bool isAr, bool isIOS) {
    final hasBudget = _budgetData != null && _budgetData!.monthlyBudget > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.l10n.monthlyBudget,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
            color: isDarkMode
                ? const Color(0xFFEDEDF0)
                : const Color(0xFF0F172A),
            fontFamily: isAr ? 'Cairo' : null,
          ),
        ),
        const SizedBox(height: 14),
        hasBudget
            ? _buildActiveBudgetCard(isDarkMode, isAr, isIOS)
            : _buildSetBudgetCtaCard(isDarkMode, isAr, isIOS),
      ],
    );
  }

  // Active Budget Overview Card
  Widget _buildActiveBudgetCard(bool isDarkMode, bool isAr, bool isIOS) {
    final budget = _budgetData!.monthlyBudget;
    final spent = _budgetData!.currentSpending > 0
        ? _budgetData!.currentSpending
        : _currentSpent;
    final remaining = budget - spent;
    final ratio = (spent / budget).clamp(0.0, 1.0);
    final percent = (ratio * 100).toInt();

    final cardDecoration = AppSurfaces.cardDecoration(
      isDarkMode: isDarkMode,
      radius: 24,
    );
    final textPrimary = isDarkMode
        ? const Color(0xFFEDEDF0)
        : const Color(0xFF141416);
    final textSecondary = isDarkMode
        ? const Color(0xFF8A8A96)
        : const Color(0xFF71717A);

    final isExceeded = spent > budget;
    final progressColor = isExceeded
        ? const Color(0xFFF43F5E)
        : const Color(0xFF10B981);

    return Container(
      width: double.infinity,
      decoration: cardDecoration,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.monthlyBudget,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: textSecondary,
                      fontFamily: isAr ? 'Cairo' : null,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _formatMoney(budget),
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.5,
                      color: textPrimary,
                    ),
                  ),
                ],
              ),
              // Percentage Badge
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: progressColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$percent%',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: progressColor,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Progress Bar
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Container(
              height: 10,
              width: double.infinity,
              color: isDarkMode
                  ? const Color(0xFF27272A)
                  : const Color(0xFFE4E4E7),
              child: FractionallySizedBox(
                alignment: isAr ? Alignment.centerRight : Alignment.centerLeft,
                widthFactor: ratio.clamp(0.02, 1.0),
                child: Container(
                  decoration: BoxDecoration(
                    color: progressColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(height: 12),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isAr
                    ? (remaining >= 0
                          ? 'متبقي: ${_formatMoney(remaining)}'
                          : 'تجاوزت الميزانية بـ ${_formatMoney(remaining.abs())}')
                    : (remaining >= 0
                          ? 'Remaining: ${_formatMoney(remaining)}'
                          : 'Over budget by ${_formatMoney(remaining.abs())}'),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: remaining >= 0
                      ? const Color(0xFF10B981)
                      : const Color(0xFFF43F5E),
                  fontFamily: isAr ? 'Cairo' : null,
                ),
              ),
              // Edit Budget Action Button
              InkWell(
                onTap: () => _showSetBudgetDialog(isDarkMode, isAr, isIOS),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        context.l10n.edit,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: isDarkMode ? Colors.white : Colors.black,
                          fontFamily: isAr ? 'Cairo' : null,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        isAr
                            ? Icons.chevron_left_rounded
                            : Icons.chevron_right_rounded,
                        size: 16,
                        color: isDarkMode ? Colors.white : Colors.black,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // No Budget Set -> Call-to-action Card with Prominent Button ("button thil")
  Widget _buildSetBudgetCtaCard(bool isDarkMode, bool isAr, bool isIOS) {
    final textPrimary = isDarkMode
        ? const Color(0xFFEDEDF0)
        : const Color(0xFF141416);
    final textSecondary = isDarkMode
        ? const Color(0xFF8A8A96)
        : const Color(0xFF71717A);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      decoration: _glassCardDecoration(isDarkMode),
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: isDarkMode
                  ? const Color(0xFF1C1C24)
                  : const Color(0xFFF1F1F5),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Icon(
                Icons.account_balance_wallet_outlined,
                size: 24,
                color: textSecondary,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            context.l10n.noMonthlyBudgetSet,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: textPrimary,
              fontFamily: isAr ? 'Cairo' : null,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            context.l10n.setAMonthlySpendingLimitTo,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: textSecondary,
              fontFamily: isAr ? 'Cairo' : null,
            ),
          ),
          const SizedBox(height: 20),
          // Prominent Button ("button تقيل")
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: () {
                HapticFeedback.selectionClick();
                _showSetBudgetDialog(isDarkMode, isAr, isIOS);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: isDarkMode
                    ? Colors.white
                    : const Color(0xFF09090C),
                foregroundColor: isDarkMode
                    ? const Color(0xFF09090C)
                    : Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                elevation: 0,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.add_rounded, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      context.l10n.setMonthlyBudget2,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        fontFamily: isAr ? 'Cairo' : null,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
  //#endregion

  //#region Account Menu Items & Native iOS Menu
  String _sfSymbolForAccount(AccountItem acc) {
    if (acc.isAll) return 'tray.full';
    if (acc.id == 'main') return 'building.columns';
    switch (acc.type.toLowerCase()) {
      case 'bank':
        return 'building.columns';
      case 'cash':
        return 'banknote';
      case 'e_wallet':
      case 'ewallet':
        return 'iphone';
      case 'credit_card':
        return 'creditcard.fill';
      default:
        return 'creditcard';
    }
  }

  String _accountLabel(AccountItem acc) => acc.isAll
      ? context.l10n.allAccounts3
      : (acc.id == 'main'
            ? context.l10n.mainAccount
            : (acc.bankName ?? acc.name));

  List<IosContextMenuItem> _buildIosAccountMenuItems(bool isAr) {
    final grouped = <HeroAccountMenuGroup?, List<AccountItem>>{};
    for (final acc in _accounts) {
      if (acc.isAll) continue;
      final group = classifyHeroAccountGroup(acc);
      (grouped[group] ??= []).add(acc);
    }

    final items = <IosContextMenuItem>[
      IosContextMenuAction(
        id: 'all',
        title: context.l10n.allAccounts3,
        iconSystemName: 'tray.full',
        icon: CupertinoIcons.tray_full,
        showTrailingCheckmark: _selectedAccountId == 'all',
      ),
    ];

    void addSubmenu(
      HeroAccountMenuGroup? group,
      String title,
      String iconSystemName,
    ) {
      final list = grouped[group];
      if (list == null || list.isEmpty) return;
      items.add(
        IosContextMenuSubmenu(
          title: title,
          iconSystemName: iconSystemName,
          children: [
            for (final acc in list)
              IosContextMenuAction(
                id: acc.id,
                title: _accountLabel(acc),
                iconSystemName: _sfSymbolForAccount(acc),
                icon: acc.icon,
                showTrailingCheckmark: acc.id == _selectedAccountId,
              ),
          ],
        ),
      );
    }

    final l10n = context.l10n;
    addSubmenu(HeroAccountMenuGroup.spendable, l10n.spendableLabel, 'banknote');
    addSubmenu(
      HeroAccountMenuGroup.invested,
      l10n.investedLabel,
      'chart.line.uptrend.xyaxis',
    );
    addSubmenu(HeroAccountMenuGroup.debt, l10n.debt, 'creditcard');
    addSubmenu(null, l10n.otherAccounts, 'square.grid.2x2');
    return items;
  }

  List<NeoContextMenuAction> _buildAccountMenuItems(bool isAr) {
    return _accounts.map((acc) {
      final isSelected = acc.id == _selectedAccountId;
      final accName = acc.isAll
          ? (context.l10n.allAccounts3)
          : (acc.id == 'main'
                ? (context.l10n.mainAccount)
                : (acc.bankName ?? acc.name));

      String? sfSymbol;
      if (acc.id == 'all') {
        sfSymbol = 'tray.full';
      } else if (acc.id == 'main') {
        sfSymbol = 'building.columns';
      } else {
        sfSymbol = 'creditcard';
      }

      return NeoContextMenuAction(
        id: acc.id,
        title: accName,
        icon: acc.icon,
        iconSystemName: sfSymbol,
        showTrailingCheckmark: isSelected,
      );
    }).toList();
  }
  //#endregion

  bool get _canNavigateToNextMonth {
    final now = DateTime.now();
    return _startDate.year < now.year ||
        (_startDate.year == now.year && _startDate.month < now.month);
  }

  void _navigateMonth(int offset) {
    final now = DateTime.now();
    final month = DateTime(_startDate.year, _startDate.month + offset, 1);
    if (month.isAfter(DateTime(now.year, now.month, 1))) return;
    final range = resolveAnalyticsMonthRange(month, now: now);
    setState(() {
      _startDate = range.start;
      _endDate = range.end;
    });
    _loadData();
  }

  List<IosContextMenuItem> _getDateActions() => [
    IosContextMenuAction(
      id: 'date_previous_month',
      title: context.l10n.previousMonth,
      iconSystemName: 'chevron.left',
      icon: CupertinoIcons.chevron_left,
    ),
    if (_canNavigateToNextMonth)
      IosContextMenuAction(
        id: 'date_next_month',
        title: context.l10n.nextMonth,
        iconSystemName: 'chevron.right',
        icon: CupertinoIcons.chevron_right,
      ),
    const IosContextMenuDivider(),
    IosContextMenuAction(
      id: 'date_by_month',
      title: context.l10n.byMonth,
      iconSystemName: 'calendar',
      icon: CupertinoIcons.calendar,
    ),
    IosContextMenuAction(
      id: 'date_picker',
      title: context.l10n.customRangeDots,
      iconSystemName: 'calendar.badge.plus',
      icon: CupertinoIcons.calendar_badge_plus,
    ),
  ];

  void _handleDateMenuAction(String id, bool isDarkMode, bool isAr) {
    HapticFeedback.selectionClick();
    switch (id) {
      case 'date_previous_month':
        _navigateMonth(-1);
        break;
      case 'date_next_month':
        _navigateMonth(1);
        break;
      case 'date_by_month':
        _showDateFilterSheet(isDarkMode, isAr, byMonth: true);
        break;
      case 'date_picker':
        _showDateFilterSheet(isDarkMode, isAr);
        break;
    }
  }

  void _showDateFilterSheet(
    bool isDarkMode,
    bool isAr, {
    bool byMonth = false,
  }) {
    final labelColor = resolveIosSystemColor(context, CupertinoColors.label);
    final secondaryColor = resolveIosSystemColor(
      context,
      CupertinoColors.secondaryLabel,
    );
    final separatorColor = resolveIosSystemColor(
      context,
      CupertinoColors.separator,
    );
    final cardSurfaceColor = resolveIosSystemColor(
      context,
      CupertinoColors.secondarySystemGroupedBackground,
    );
    final chipSurfaceColor = resolveIosSystemColor(
      context,
      CupertinoColors.tertiarySystemGroupedBackground,
    );

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    DateTime tempStart = DateTime(
      _startDate.year,
      _startDate.month,
      _startDate.day,
    );
    if (tempStart.isAfter(today)) tempStart = today;

    DateTime tempEnd = DateTime(_endDate.year, _endDate.month, _endDate.day);
    if (tempEnd.isAfter(today)) tempEnd = today;
    if (tempEnd.isBefore(tempStart)) tempEnd = tempStart;

    int selectedYear = tempStart.year.clamp(2020, now.year).toInt();
    int selectedMonth = tempStart.month.clamp(
      1,
      selectedYear == now.year ? now.month : 12,
    );

    final monthNames = isAr
        ? const [
            'يناير',
            'فبراير',
            'مارس',
            'أبريل',
            'مايو',
            'يونيو',
            'يوليو',
            'أغسطس',
            'سبتمبر',
            'أكتوبر',
            'نوفمبر',
            'ديسمبر',
          ]
        : const [
            'Jan',
            'Feb',
            'Mar',
            'Apr',
            'May',
            'Jun',
            'Jul',
            'Aug',
            'Sep',
            'Oct',
            'Nov',
            'Dec',
          ];
    final years = List.generate(now.year - 2020 + 1, (i) => 2020 + i);

    final GlobalKey fromCardKey = GlobalKey();
    final GlobalKey toCardKey = GlobalKey();

    String formatDatePill(DateTime d) =>
        DateFormat('d MMM yyyy', isAr ? 'ar' : 'en').format(d);

    showGlassModalSheet(
      context: context,
      halfSize: byMonth ? 0.50 : 0.52,
      fullSize: 0.78,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final dayCount = tempEnd.difference(tempStart).inDays + 1;

          void applyDaysPreset(int days) {
            HapticFeedback.selectionClick();
            setSheetState(() {
              tempEnd = today;
              tempStart = today.subtract(Duration(days: days - 1));
            });
          }

          void applyThisMonthPreset() {
            HapticFeedback.selectionClick();
            setSheetState(() {
              tempStart = DateTime(today.year, today.month, 1);
              tempEnd = today;
            });
          }

          Future<void> openDatePicker(bool isFrom) async {
            HapticFeedback.selectionClick();
            final key = isFrom ? fromCardKey : toCardKey;
            final renderBox =
                key.currentContext?.findRenderObject() as RenderBox?;
            final picked = await showCupertinoCalendarPicker(
              ctx,
              widgetRenderBox: renderBox,
              minimumDate: isFrom ? DateTime(2020) : tempStart,
              maximumDate: today,
              initialDate: isFrom
                  ? tempStart
                  : (tempEnd.isBefore(tempStart) ? tempStart : tempEnd),
              currentDate: today,
              mainColor: isDarkMode ? Colors.white : const Color(0xFF09090B),
            );
            if (picked != null) {
              final clamped = picked.isAfter(today) ? today : picked;
              setSheetState(() {
                if (isFrom) {
                  tempStart = clamped;
                  if (tempEnd.isBefore(tempStart)) {
                    tempEnd = tempStart;
                  }
                } else {
                  tempEnd = clamped;
                }
              });
            }
          }

          Widget buildPresetChip(String label, VoidCallback onTap) {
            return Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: chipSurfaceColor,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: labelColor,
                    ),
                  ),
                ),
              ),
            );
          }

          Widget buildDateCard({
            required Key cardKey,
            required String label,
            required DateTime date,
            required VoidCallback onTap,
          }) {
            return Expanded(
              child: Material(
                key: cardKey,
                color: Colors.transparent,
                child: InkWell(
                  onTap: onTap,
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: cardSurfaceColor,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              label,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: secondaryColor,
                              ),
                            ),
                            Icon(
                              CupertinoIcons.calendar,
                              size: 15,
                              color: labelColor,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          formatDatePill(date),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                            color: labelColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }

          return SafeArea(
            top: false,
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Material(
                type: MaterialType.transparency,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            byMonth
                                ? context.l10n.selectMonth
                                : context.l10n.customRange,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                              color: labelColor,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: chipSurfaceColor,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              byMonth
                                  ? '${monthNames[selectedMonth - 1]} $selectedYear'
                                  : context.l10n.daysCount(dayCount),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: labelColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (!byMonth) ...[
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              buildPresetChip(
                                context.l10n.last7Days,
                                () => applyDaysPreset(7),
                              ),
                              const SizedBox(width: 8),
                              buildPresetChip(
                                context.l10n.last30Days,
                                () => applyDaysPreset(30),
                              ),
                              const SizedBox(width: 8),
                              buildPresetChip(
                                context.l10n.thisMonth,
                                applyThisMonthPreset,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            buildDateCard(
                              cardKey: fromCardKey,
                              label: context.l10n.from,
                              date: tempStart,
                              onTap: () => openDatePicker(true),
                            ),
                            const SizedBox(width: 12),
                            buildDateCard(
                              cardKey: toCardKey,
                              label: context.l10n.to,
                              date: tempEnd,
                              onTap: () => openDatePicker(false),
                            ),
                          ],
                        ),
                      ] else ...[
                        Container(
                          height: 190,
                          decoration: BoxDecoration(
                            color: cardSurfaceColor,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: Builder(
                                  builder: (context) {
                                    final availableMonthsCount =
                                        selectedYear == now.year
                                        ? now.month
                                        : 12;
                                    final clampedIndex = (selectedMonth - 1)
                                        .clamp(0, availableMonthsCount - 1);
                                    return CupertinoPicker(
                                      key: ValueKey(
                                        'analytics-month-$selectedYear-$availableMonthsCount',
                                      ),
                                      scrollController:
                                          FixedExtentScrollController(
                                            initialItem: clampedIndex,
                                          ),
                                      itemExtent: 44,
                                      diameterRatio: 1.25,
                                      useMagnifier: true,
                                      magnification: 1.10,
                                      selectionOverlay: Container(
                                        margin: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          color:
                                              (isDarkMode
                                                      ? Colors.white
                                                      : Colors.black)
                                                  .withValues(alpha: 0.08),
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                      ),
                                      onSelectedItemChanged: (index) {
                                        HapticFeedback.selectionClick();
                                        setSheetState(
                                          () => selectedMonth = index + 1,
                                        );
                                      },
                                      children: List.generate(
                                        availableMonthsCount,
                                        (index) => Center(
                                          child: Text(
                                            monthNames[index],
                                            style: TextStyle(
                                              fontSize: 17,
                                              fontWeight: FontWeight.w700,
                                              color: labelColor,
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              Container(
                                width: 1,
                                height: 130,
                                color: separatorColor,
                              ),
                              Expanded(
                                flex: 2,
                                child: CupertinoPicker(
                                  scrollController: FixedExtentScrollController(
                                    initialItem: years
                                        .indexOf(selectedYear)
                                        .clamp(0, years.length - 1),
                                  ),
                                  itemExtent: 44,
                                  diameterRatio: 1.25,
                                  useMagnifier: true,
                                  magnification: 1.10,
                                  selectionOverlay: Container(
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          (isDarkMode
                                                  ? Colors.white
                                                  : Colors.black)
                                              .withValues(alpha: 0.08),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  onSelectedItemChanged: (index) {
                                    HapticFeedback.selectionClick();
                                    setSheetState(() {
                                      selectedYear = years[index];
                                      final maxMonth = selectedYear == now.year
                                          ? now.month
                                          : 12;
                                      if (selectedMonth > maxMonth) {
                                        selectedMonth = maxMonth;
                                      }
                                    });
                                  },
                                  children: years
                                      .map(
                                        (y) => Center(
                                          child: Text(
                                            '$y',
                                            style: TextStyle(
                                              fontSize: 17,
                                              fontWeight: FontWeight.w700,
                                              color: labelColor,
                                            ),
                                          ),
                                        ),
                                      )
                                      .toList(),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () {
                                HapticFeedback.selectionClick();
                                final range = resolveAnalyticsMonthRange(
                                  DateTime(now.year, now.month, 1),
                                  now: now,
                                );
                                setState(() {
                                  _startDate = range.start;
                                  _endDate = range.end;
                                });
                                _loadData();
                                Navigator.pop(ctx);
                              },
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                side: BorderSide(color: separatorColor),
                              ),
                              child: Text(
                                context.l10n.reset,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: labelColor,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () {
                                HapticFeedback.mediumImpact();
                                if (byMonth) {
                                  final range = resolveAnalyticsMonthRange(
                                    DateTime(selectedYear, selectedMonth, 1),
                                    now: now,
                                  );
                                  setState(() {
                                    _startDate = range.start;
                                    _endDate = range.end;
                                  });
                                } else {
                                  setState(() {
                                    _startDate = DateTime(
                                      tempStart.year,
                                      tempStart.month,
                                      tempStart.day,
                                    );
                                    _endDate = DateTime(
                                      tempEnd.year,
                                      tempEnd.month,
                                      tempEnd.day,
                                      23,
                                      59,
                                      59,
                                      999,
                                    );
                                  });
                                }
                                _loadData();
                                Navigator.pop(ctx);
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: isDarkMode
                                    ? Colors.white
                                    : const Color(0xFF09090B),
                                foregroundColor: isDarkMode
                                    ? const Color(0xFF09090B)
                                    : Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                elevation: 0,
                              ),
                              child: Text(
                                context.l10n.apply,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  //#region Month Picker (iOS Cupertino Month-Year Wheel Picker / Android DatePicker)
  Future<void> _pickDate(bool isDarkMode, bool isAr, bool isIOS) async {
    HapticFeedback.selectionClick();
    final now = DateTime.now();
    final currentYear = now.year;
    final currentMonth = now.month;

    if (isIOS) {
      int tempYear = _startDate.year > currentYear
          ? currentYear
          : _startDate.year;
      int tempMonth = _startDate.month;
      if (tempYear == currentYear && tempMonth > currentMonth) {
        tempMonth = currentMonth;
      }

      final months = isAr
          ? [
              'يناير',
              'فبراير',
              'مارس',
              'أبريل',
              'مايو',
              'يونيو',
              'يوليو',
              'أغسطس',
              'سبتمبر',
              'أكتوبر',
              'نوفمبر',
              'ديسمبر',
            ]
          : [
              'January',
              'February',
              'March',
              'April',
              'May',
              'June',
              'July',
              'August',
              'September',
              'October',
              'November',
              'December',
            ];

      // Years only up to currentYear (no future years)
      final years = List.generate(6, (i) => (currentYear - 5) + i);

      int initialYearIdx = years.indexOf(tempYear);
      if (initialYearIdx < 0) initialYearIdx = years.indexOf(currentYear);
      if (initialYearIdx < 0) initialYearIdx = years.length - 1;

      final monthController = FixedExtentScrollController(
        initialItem: (tempMonth - 1).clamp(0, 11),
      );
      final yearController = FixedExtentScrollController(
        initialItem: initialYearIdx,
      );

      final picked = await showCupertinoModalPopup<DateTime>(
        context: context,
        builder: (ctx) {
          final bg = isDarkMode
              ? const Color(0xFF1C1C1E)
              : const Color(0xFFF2F2F7);
          final textPrimary = isDarkMode
              ? Colors.white
              : const Color(0xFF09090B);
          final textSecondary = isDarkMode
              ? const Color(0xFF8E8E93)
              : const Color(0xFF6C6C70);

          return Directionality(
            textDirection: isAr ? ui.TextDirection.rtl : ui.TextDirection.ltr,
            child: StatefulBuilder(
              builder: (ctx, setModalState) {
                final isFutureSelected =
                    (tempYear == currentYear && tempMonth > currentMonth) ||
                    (tempYear > currentYear);

                return Container(
                  height: 310,
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(20),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Column(
                      children: [
                        // Header Bar
                        Container(
                          height: 48,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                color: isDarkMode
                                    ? Colors.white.withValues(alpha: 0.10)
                                    : Colors.black.withValues(alpha: 0.08),
                                width: 0.5,
                              ),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              CupertinoButton(
                                padding: EdgeInsets.zero,
                                onPressed: () => Navigator.pop(ctx),
                                child: Text(
                                  context.l10n.cancel,
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: textSecondary,
                                    fontWeight: FontWeight.w500,
                                    fontFamily: isAr ? 'Cairo' : null,
                                  ),
                                ),
                              ),
                              Text(
                                context.l10n.selectMonth2,
                                style: TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w700,
                                  color: textPrimary,
                                  letterSpacing: -0.3,
                                  fontFamily: isAr ? 'Cairo' : null,
                                ),
                              ),
                              CupertinoButton(
                                padding: EdgeInsets.zero,
                                onPressed: isFutureSelected
                                    ? null
                                    : () {
                                        HapticFeedback.selectionClick();
                                        Navigator.pop(
                                          ctx,
                                          DateTime(tempYear, tempMonth, 1),
                                        );
                                      },
                                child: Text(
                                  context.l10n.done,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: isFutureSelected
                                        ? (isDarkMode
                                              ? Colors.white24
                                              : Colors.black26)
                                        : (isDarkMode
                                              ? Colors.white
                                              : Colors.black),
                                    fontFamily: isAr ? 'Cairo' : null,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Wheels Row with explicit Directionality
                        Expanded(
                          child: Directionality(
                            textDirection: isAr
                                ? ui.TextDirection.rtl
                                : ui.TextDirection.ltr,
                            child: Row(
                              children: [
                                // Month Picker Wheel
                                Expanded(
                                  flex: 3,
                                  child: CupertinoPicker(
                                    scrollController: monthController,
                                    itemExtent: 40,
                                    useMagnifier: true,
                                    magnification: 1.15,
                                    selectionOverlay: Container(
                                      decoration: BoxDecoration(
                                        color: isDarkMode
                                            ? Colors.white.withValues(
                                                alpha: 0.07,
                                              )
                                            : Colors.black.withValues(
                                                alpha: 0.05,
                                              ),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    onSelectedItemChanged: (idx) {
                                      final selectedM = idx + 1;
                                      if (tempYear == currentYear &&
                                          selectedM > currentMonth) {
                                        HapticFeedback.lightImpact();
                                        setModalState(() {
                                          tempMonth = currentMonth;
                                        });
                                        Future.delayed(
                                          const Duration(milliseconds: 120),
                                          () {
                                            if (monthController.hasClients) {
                                              monthController.animateToItem(
                                                currentMonth - 1,
                                                duration: const Duration(
                                                  milliseconds: 260,
                                                ),
                                                curve: Curves.easeOutBack,
                                              );
                                            }
                                          },
                                        );
                                      } else {
                                        HapticFeedback.selectionClick();
                                        setModalState(() {
                                          tempMonth = selectedM;
                                        });
                                      }
                                    },
                                    children: List.generate(12, (idx) {
                                      final isItemFuture =
                                          tempYear == currentYear &&
                                          (idx + 1) > currentMonth;

                                      return Center(
                                        child: Text(
                                          months[idx],
                                          style: TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w600,
                                            color: isItemFuture
                                                ? (isDarkMode
                                                      ? const Color(0xFF3F3F46)
                                                      : const Color(0xFFD4D4D8))
                                                : textPrimary,
                                            fontFamily: isAr ? 'Cairo' : null,
                                          ),
                                        ),
                                      );
                                    }),
                                  ),
                                ),

                                // Year Picker Wheel (Max currentYear)
                                Expanded(
                                  flex: 2,
                                  child: CupertinoPicker(
                                    scrollController: yearController,
                                    itemExtent: 40,
                                    useMagnifier: true,
                                    magnification: 1.15,
                                    selectionOverlay: Container(
                                      decoration: BoxDecoration(
                                        color: isDarkMode
                                            ? Colors.white.withValues(
                                                alpha: 0.07,
                                              )
                                            : Colors.black.withValues(
                                                alpha: 0.05,
                                              ),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    onSelectedItemChanged: (idx) {
                                      final y = years[idx];
                                      HapticFeedback.selectionClick();
                                      setModalState(() {
                                        tempYear = y;
                                        if (tempYear == currentYear &&
                                            tempMonth > currentMonth) {
                                          tempMonth = currentMonth;
                                          if (monthController.hasClients) {
                                            monthController.animateToItem(
                                              currentMonth - 1,
                                              duration: const Duration(
                                                milliseconds: 250,
                                              ),
                                              curve: Curves.easeOut,
                                            );
                                          }
                                        }
                                      });
                                    },
                                    children: List.generate(years.length, (
                                      idx,
                                    ) {
                                      return Center(
                                        child: Text(
                                          '${years[idx]}',
                                          style: TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w600,
                                            color: textPrimary,
                                            fontFamily: isAr ? 'Cairo' : null,
                                          ),
                                        ),
                                      );
                                    }),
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
              },
            ),
          );
        },
      );

      if (picked != null) {
        HapticFeedback.selectionClick();
        final range = resolveAnalyticsMonthRange(picked, now: now);
        setState(() {
          _startDate = range.start;
          _endDate = range.end;
        });
        _loadData();
      }
    } else {
      // Android
      final picked = await showDatePicker(
        context: context,
        initialDate: _startDate.isAfter(now) ? now : _startDate,
        firstDate: DateTime(2020),
        lastDate: now,
      );
      if (picked != null) {
        HapticFeedback.selectionClick();
        final range = resolveAnalyticsMonthRange(picked, now: now);
        setState(() {
          _startDate = range.start;
          _endDate = range.end;
        });
        _loadData();
      }
    }
  }
  //#endregion

  //#region Set Monthly Budget Modal Dialog
  //#region Set Monthly Budget (iOS Input Alert vs Android Modal Sheet)
  void _showSetBudgetDialog(bool isDarkMode, bool isAr, bool isIOS) {
    if (isIOS) {
      _showIOSBudgetInputDialog(isDarkMode, isAr);
    } else {
      _showAndroidBudgetModalSheet(isDarkMode, isAr);
    }
  }

  // 1. iOS: Native Input Alert Dialog (from neo_cupertino)
  Future<void> _showIOSBudgetInputDialog(bool isDarkMode, bool isAr) async {
    HapticFeedback.selectionClick();
    final currentVal = (_budgetData != null && _budgetData!.monthlyBudget > 0)
        ? _budgetData!.monthlyBudget.toInt().toString()
        : '';
    final hasActiveBudget =
        _budgetData != null && _budgetData!.monthlyBudget > 0;

    final result = await NeoNativeAlert.inputShow(
      context: context,
      title: context.l10n.monthlyBudget,
      message: context.l10n.enterYourTargetMonthlySpendingLimit,
      input: NeoAlertDialogInput(
        placeholder: context.l10n.amountEG25000,
        initialValue: currentVal,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
      ),
      isDark: isDarkMode,
      tint: isDarkMode ? const Color(0xFFFFFFFF) : const Color(0xFF1C1C1E),
      actions: [
        DialogAction(
          title: context.l10n.cancel,
          role: DialogActionRole.cancel,
          onPressed: () {},
        ),
        if (hasActiveBudget)
          DialogAction(
            title: context.l10n.remove2,
            role: DialogActionRole.destructive,
            onPressed: () async {
              HapticFeedback.mediumImpact();
              final prefs = await SharedPreferences.getInstance();
              await prefs.setBool('user_has_set_monthly_budget', false);
              await prefs.remove('cached_budget');
              setState(() {
                _budgetData = null;
              });
              await _walletRepository.updateMonthlyBudget(0.0);
              WalletDataSyncService.notifyDataChanged();
              if (mounted) {
                MessageService.showSuccess(
                  context: context,
                  message: context.l10n.budgetRemoved,
                );
              }
            },
          ),
        DialogAction(
          title: context.l10n.save,
          role: DialogActionRole.standard,
          onPressed: () {},
        ),
      ],
    );

    if (result != null && result.trim().isNotEmpty) {
      final parsed = MoneyFormatter.parse(result);
      if (parsed != null && parsed > 0) {
        HapticFeedback.mediumImpact();
        final updated = _budgetData != null
            ? _budgetData!.copyWith(monthlyBudget: parsed)
            : BudgetDto(
                monthlyBudget: parsed,
                currentSpending: _currentSpent,
                categoryBudgets: BudgetDto.defaultSeed().categoryBudgets,
              );

        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('user_has_set_monthly_budget', true);
        setState(() => _budgetData = updated);
        await _walletRepository.updateMonthlyBudget(parsed);
        await WalletCacheService.saveBudget(updated.toJson());
        WalletDataSyncService.notifyDataChanged();

        if (mounted) {
          MessageService.showSuccess(
            context: context,
            message: context.l10n.monthlyBudgetUpdatedSuccessfully,
          );
        }
      }
    }
  }

  // 2. Android: Bottom Modal Sheet
  void _showAndroidBudgetModalSheet(bool isDarkMode, bool isAr) {
    HapticFeedback.selectionClick();
    final currentVal = (_budgetData != null && _budgetData!.monthlyBudget > 0)
        ? _budgetData!.monthlyBudget.toInt().toString()
        : '24000';
    final controller = TextEditingController(text: currentVal);
    final textPrimary = isDarkMode
        ? const Color(0xFFEDEDF0)
        : const Color(0xFF141416);
    final cardBg = isDarkMode ? const Color(0xFF141418) : Colors.white;
    final borderColor = isDarkMode
        ? const Color(0xFF27272A)
        : const Color(0xFFE4E4E7);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            left: 20,
            right: 20,
            top: 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDarkMode
                        ? const Color(0xFF3F3F46)
                        : const Color(0xFFD4D4D8),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                context.l10n.setMonthlyBudget,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                  fontFamily: isAr ? 'Cairo' : null,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                context.l10n.enterYourTargetMonthlySpendingLimit2,
                style: TextStyle(
                  fontSize: 12.5,
                  color: isDarkMode
                      ? const Color(0xFF8A8A96)
                      : const Color(0xFF71717A),
                  fontFamily: isAr ? 'Cairo' : null,
                ),
              ),
              const SizedBox(height: 16),

              // Amount Input Field
              Container(
                decoration: BoxDecoration(
                  color: isDarkMode
                      ? const Color(0xFF1C1C24)
                      : const Color(0xFFF1F1F5),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                child: TextField(
                  controller: controller,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: const [MoneyInputFormatter()],
                  autofocus: true,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    suffixText: _currencyCode,
                    suffixStyle: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: isDarkMode ? Colors.white60 : Colors.black54,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // Preset Quick Chips
              Wrap(
                spacing: 8,
                children: [10000, 20000, 24000, 35000].map((preset) {
                  return ActionChip(
                    label: Text(
                      _formatMoney(preset.toDouble()),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      controller.text = MoneyFormatter.formatForInput(preset);
                    },
                  );
                }).toList(),
              ),

              const SizedBox(height: 20),

              // Save Button & Reset
              Row(
                children: [
                  if (_budgetData != null && _budgetData!.monthlyBudget > 0)
                    TextButton(
                      onPressed: () async {
                        HapticFeedback.mediumImpact();
                        Navigator.pop(ctx);
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.setBool(
                          'user_has_set_monthly_budget',
                          false,
                        );
                        await prefs.remove('cached_budget');
                        setState(() {
                          _budgetData = null;
                        });
                        await _walletRepository.updateMonthlyBudget(0.0);
                        WalletDataSyncService.notifyDataChanged();
                        if (mounted) {
                          MessageService.showSuccess(
                            context: context,
                            message: context.l10n.budgetRemoved,
                          );
                        }
                      },
                      child: Text(
                        context.l10n.remove3,
                        style: const TextStyle(
                          color: Color(0xFFF43F5E),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  const Spacer(),
                  ElevatedButton(
                    onPressed: () async {
                      final parsed = MoneyFormatter.parse(controller.text);
                      if (parsed == null || parsed <= 0) return;
                      HapticFeedback.mediumImpact();
                      Navigator.pop(ctx);

                      final updated = _budgetData != null
                          ? _budgetData!.copyWith(monthlyBudget: parsed)
                          : BudgetDto(
                              monthlyBudget: parsed,
                              currentSpending: _currentSpent,
                              categoryBudgets:
                                  BudgetDto.defaultSeed().categoryBudgets,
                            );

                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setBool('user_has_set_monthly_budget', true);
                      setState(() => _budgetData = updated);
                      await _walletRepository.updateMonthlyBudget(parsed);
                      await WalletCacheService.saveBudget(updated.toJson());
                      WalletDataSyncService.notifyDataChanged();

                      if (mounted) {
                        MessageService.showSuccess(
                          context: context,
                          message: context.l10n.monthlyBudgetUpdatedSuccessfully,
                        );
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isDarkMode ? Colors.white : Colors.black,
                      foregroundColor: isDarkMode ? Colors.black : Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                    ),
                    child: Text(
                      context.l10n.saveBudget,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        fontFamily: isAr ? 'Cairo' : null,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
  //#endregion
}
