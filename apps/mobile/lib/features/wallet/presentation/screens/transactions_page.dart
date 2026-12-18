import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:my_wallet/core/widgets/app_adaptive_search_field.dart';
import 'package:flutter/services.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:intl/intl.dart';
import 'package:neo_cupertino/neo_cupertino.dart';

import 'package:my_wallet/core/constants/app_constants.dart';
import 'package:my_wallet/core/constants/currency_constants.dart';
import 'package:my_wallet/core/data/request_coordinator.dart';
import 'package:my_wallet/core/data/resource_state.dart';
import 'package:my_wallet/core/extensions/context_extensions.dart';
import 'package:my_wallet/core/services/api_service.dart';
import 'package:my_wallet/core/services/message_service.dart';
import 'package:my_wallet/core/services/wallet_cache_service.dart';
import 'package:my_wallet/core/themes/app_surfaces.dart';
import 'package:my_wallet/core/themes/ios_system_colors.dart';
import 'package:my_wallet/core/services/wallet_data_sync_service.dart';
import 'package:my_wallet/core/utils/app_responsive.dart';
import 'package:my_wallet/core/utils/money_formatter.dart';
import 'package:my_wallet/core/utils/navigation_service.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/core/widgets/app_back_button.dart';
import 'package:my_wallet/core/widgets/app_progress_indicator.dart';
import 'package:my_wallet/core/widgets/app_shimmer.dart';
import 'package:my_wallet/core/widgets/app_states.dart';
import 'package:my_wallet/features/wallet/data/models/category_model.dart';
import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/account_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/category_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/asset_account_details_modal.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/hero_account_menu.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/inferred_wallet_label.dart';

/// Full-screen Transactions View for Mahfazti.
///
/// Features authentic iOS 26 Liquid Glass styling on Apple platforms and
/// clean Material 3 styling on Android, complete with pagination, search,
/// type tabs, date range filter, and swipe-to-delete.
class TransactionsPage extends StatefulWidget {
  final List<WalletTransaction>? initialTransactions;
  final String? initialAccountId;
  final String? initialAccountName;
  final DateTime? initialFromDate;
  final DateTime? initialToDate;

  /// Opens the transaction editor (same sheet as "Add Transaction").
  /// Provided by the caller — typically the Home tab state.
  final Future<void> Function(WalletTransaction transaction)? onEditTransaction;
  final WalletRepository? walletRepository;
  final AccountRepository? accountRepository;
  final CategoryRepository? categoryRepository;

  const TransactionsPage({
    super.key,
    this.initialTransactions,
    this.initialAccountId,
    this.initialAccountName,
    this.initialFromDate,
    this.initialToDate,
    this.onEditTransaction,
    this.walletRepository,
    this.accountRepository,
    this.categoryRepository,
  });

  @override
  State<TransactionsPage> createState() => _TransactionsPageState();
}

/// Backward compatibility alias
typedef TransactionsTab = TransactionsPage;

typedef _AccountMenuSection = ({
  String title,
  String iconSystemName,
  IconData icon,
  List<AccountItem> accounts,
});

class _CategoryFilterItem {
  final int? id;
  final String nameEn;
  final String nameAr;
  final IconData icon;
  final int transactionCount;

  const _CategoryFilterItem({
    this.id,
    required this.nameEn,
    required this.nameAr,
    required this.icon,
    required this.transactionCount,
  });
}

class _GroupedListItem {
  final bool isHeader;
  final String? headerTitle;
  final int count;
  final WalletTransaction? transaction;

  const _GroupedListItem.header({required this.headerTitle, this.count = 0})
    : isHeader = true,
      transaction = null;

  const _GroupedListItem.transaction(this.transaction)
    : isHeader = false,
      headerTitle = null,
      count = 0;
}

/// One date bucket (Today / Yesterday / This Week …) with its transactions.
class _DateSection {
  final String title;
  final List<WalletTransaction> transactions;

  const _DateSection(this.title, this.transactions);
}

class _TransactionsPageState extends State<TransactionsPage> {
  late final WalletRepository _walletRepository =
      widget.walletRepository ?? WalletRepository();
  late final AccountRepository _accountRepository =
      widget.accountRepository ?? AccountRepository();
  late final CategoryRepository _categoryRepository =
      widget.categoryRepository ?? CategoryRepository();
  StreamSubscription<WalletDataMutationEvent>? _syncSubscription;
  StreamSubscription<ResourceState<TransactionListResponse>>? _swrSub;
  String _activeUserScope = WalletCacheService.resolveCurrentUserScope();
  String _displayCurrency =
      (SharedPrefs.currency ?? SharedPrefs.currencyNotifier.value)
          .trim()
          .toUpperCase();
  List<WalletTransaction> _transactions = [];
  List<WalletTransaction> _filteredTransactions = [];
  List<AccountItem> _accounts = [];
  List<Category> _categories = [];
  bool _isLoading = true;
  String? _errorMessage;
  int _currentPage = 1;
  int _totalPages = 1;
  double? _serverTotalSpent;
  double? _serverTotalReceived;
  List<String> _unconvertedCurrencies = const [];
  bool _hasSummaryTotals = false;
  bool _isLoadingMore = false;
  int? _loadingMorePage;
  bool _isOffline = false;
  bool _isPartialData = false;
  DateTime? _lastUpdatedAt;
  int _requestSeq = 0;
  Timer? _searchDebounce;
  final ScrollController _scrollController = ScrollController();
  final FocusNode _searchFocusNode = FocusNode();
  final TextEditingController _searchController = TextEditingController();

  // Filters
  String? _selectedType; // null = all, "Deposit", "Withdrawal"
  String _selectedAccountId = 'all';
  String _selectedAccountName = '';
  int? _selectedCategoryId; // null = all
  String _searchQuery = '';
  DateTime? _fromDate;
  DateTime? _toDate;
  String _sortBy = 'newest'; // 'newest', 'oldest', 'highest'

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _fromDate = widget.initialFromDate ?? DateTime(now.year, now.month, 1);
    _toDate = widget.initialToDate ??
        DateTime(now.year, now.month + 1, 0, 23, 59, 59, 999);
    final initialAccId = widget.initialAccountId?.trim();
    if (initialAccId != null &&
        initialAccId.isNotEmpty &&
        initialAccId != 'all') {
      _selectedAccountId = initialAccId;
      _selectedAccountName = widget.initialAccountName?.trim() ?? '';
    }
    if (widget.initialTransactions != null &&
        widget.initialTransactions!.isNotEmpty) {
      _transactions = List.from(widget.initialTransactions!);
      _filteredTransactions = List.from(widget.initialTransactions!);
      _isLoading = false;
    }

    SharedPrefs.currencyNotifier.addListener(_onCurrencyPreferenceChanged);
    _loadAccounts();
    _loadCategories();
    _loadTransactions(
      page: 1,
      preserveInitialRows:
          widget.initialTransactions != null &&
          widget.initialTransactions!.isNotEmpty,
    );
    _syncSubscription = WalletDataSyncService.onMutation.listen((event) {
      if (mounted) {
        final currentScope = WalletCacheService.resolveCurrentUserScope();
        final switchedUser = currentScope != _activeUserScope;
        if (switchedUser) {
          _resetForUserSwitch(currentScope);
        } else {
          _applyTransactionMutationImmediately(event);
        }
        _loadAccounts();
        _loadCategories();
        _loadTransactions(page: 1, forceRefresh: !switchedUser);
      }
    });
    _scrollController.addListener(_onScroll);
    _searchController.addListener(_onSearchChanged);
  }

  bool _matchesTransactionsScope(WalletTransaction tx) {
    if (_selectedAccountId != 'all') {
      final accId = int.tryParse(_selectedAccountId);
      if (accId != null && tx.accountId != accId && tx.toAccountId != accId) {
        return false;
      }
    }
    if (_selectedType != null &&
        _selectedType!.isNotEmpty &&
        (tx.isBalanceAdjustment ||
            tx.type.toLowerCase() != _selectedType!.toLowerCase())) {
      return false;
    }
    if (_selectedCategoryId != null && tx.categoryId != _selectedCategoryId) {
      return false;
    }
    if (_fromDate != null && tx.transactionDate.isBefore(_fromDate!)) {
      return false;
    }
    if (_toDate != null && tx.transactionDate.isAfter(_toDate!)) {
      return false;
    }
    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.trim().toLowerCase();
      final inTitle = tx.title.toLowerCase().contains(q);
      final inDesc = (tx.description ?? '').toLowerCase().contains(q);
      if (!inTitle && !inDesc) return false;
    }
    return true;
  }

  void _applyTransactionMutationImmediately(WalletDataMutationEvent event) {
    if (_transactions.isEmpty && event.kind != WalletMutationKind.created) {
      return;
    }
    final list = List<WalletTransaction>.from(_transactions);
    var changed = false;

    if (event.kind == WalletMutationKind.deleted &&
        event.deletedTransactionId != null) {
      final before = list.length;
      list.removeWhere((t) => t.id == event.deletedTransactionId);
      changed = list.length != before;
    } else if (event.kind == WalletMutationKind.created &&
        event.transaction != null) {
      final tx = event.transaction!;
      list.removeWhere((t) => t.id == tx.id);
      if (_matchesTransactionsScope(tx)) {
        list.insert(0, tx);
        list.sort((a, b) => b.transactionDate.compareTo(a.transactionDate));
      }
      changed = true;
    } else if (event.kind == WalletMutationKind.updated &&
        event.transaction != null) {
      final tx = event.transaction!;
      final idx = list.indexWhere((t) => t.id == tx.id);
      if (_matchesTransactionsScope(tx)) {
        if (idx >= 0) {
          list[idx] = tx;
        } else {
          list.insert(0, tx);
        }
        list.sort((a, b) => b.transactionDate.compareTo(a.transactionDate));
        changed = true;
      } else if (idx >= 0) {
        list.removeAt(idx);
        changed = true;
      }
    }

    if (changed && mounted) {
      setState(() {
        _transactions = list;
        _applyFilters();
      });
    }
  }

  @override
  void dispose() {
    SharedPrefs.currencyNotifier.removeListener(_onCurrencyPreferenceChanged);
    _searchDebounce?.cancel();
    _syncSubscription?.cancel();
    unawaited(_swrSub?.cancel());
    _scrollController.dispose();
    _searchFocusNode.dispose();
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onCurrencyPreferenceChanged() {
    if (!mounted) return;
    final nextCurrency =
        SharedPrefs.currencyNotifier.value.trim().toUpperCase();
    if (nextCurrency.isEmpty || nextCurrency == _displayCurrency) return;
    setState(() {
      _displayCurrency = nextCurrency;
    });
    _loadTransactions(page: 1);
  }

  void _resetForUserSwitch(String nextScope) {
    unawaited(_swrSub?.cancel());
    _requestSeq++;
    _activeUserScope = nextScope;
    _transactions = [];
    _filteredTransactions = [];
    _accounts = [];
    _categories = [];
    _currentPage = 1;
    _totalPages = 1;
    _serverTotalSpent = null;
    _serverTotalReceived = null;
    _unconvertedCurrencies = const [];
    _hasSummaryTotals = false;
    _isLoadingMore = false;
    _loadingMorePage = null;
    _isOffline = false;
    _isPartialData = false;
    _lastUpdatedAt = null;
    _errorMessage = null;
    _isLoading = true;
  }

  bool _matchesCurrentScope({
    required String expectedUserScope,
    required String expectedAccountId,
    required String? expectedType,
    required int? expectedCategoryId,
    required String expectedSearchQuery,
    required DateTime? expectedFromDate,
    required DateTime? expectedToDate,
    required String expectedCurrency,
  }) {
    if (expectedUserScope != WalletCacheService.resolveCurrentUserScope()) {
      return false;
    }
    if (expectedAccountId != _selectedAccountId) return false;
    if (expectedType != _selectedType) return false;
    if (expectedCategoryId != _selectedCategoryId) return false;
    if (expectedSearchQuery != _searchQuery) return false;
    if (expectedFromDate != _fromDate || expectedToDate != _toDate) {
      return false;
    }
    final activeCurrency =
        (SharedPrefs.currency ?? SharedPrefs.currencyNotifier.value)
            .trim()
            .toUpperCase();
    return expectedCurrency == activeCurrency;
  }

  // ================== Helper Methods ==================

  String _formatAmount(double amount) {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final code = _displayCurrency.isEmpty ? 'EGP' : _displayCurrency;
    final symbol = getCurrencySymbol(code, isAr: isAr);
    return '$symbol ${MoneyFormatter.format(amount)}';
  }

  String _formatTransactionAmount(
    WalletTransaction transaction,
    double amount, {
    String? currencyCode,
  }) {
    final currency = (currencyCode ?? transaction.currency).trim().toUpperCase();
    final code = currency.isEmpty ? 'EGP' : currency;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final label = code == 'EGP'
        ? getCurrencySymbol(code, isAr: isAr)
        : code;
    return '$label ${MoneyFormatter.format(amount)}';
  }

  Future<void> _loadAccounts() async {
    final expectedUserScope = WalletCacheService.resolveCurrentUserScope();
    try {
      final accounts = await _accountRepository.getAccounts(
        includeArchived: false,
      );
      if (!mounted ||
          expectedUserScope != WalletCacheService.resolveCurrentUserScope()) {
        return;
      }
      final selectedAcc = _selectedAccountId == 'all'
          ? null
          : accounts
                .where((a) => a.id.toString() == _selectedAccountId)
                .firstOrNull;
      setState(() {
        _accounts = accounts.where((a) => !a.isArchived).toList();
        if (_selectedAccountId != 'all' && selectedAcc == null) {
          _selectedAccountId = 'all';
          _selectedAccountName = '';
        } else if (selectedAcc != null) {
          _selectedAccountName = selectedAcc.name;
        }
      });
    } catch (_) {}
  }

  Future<void> _loadCategories() async {
    final expectedUserScope = WalletCacheService.resolveCurrentUserScope();
    try {
      final categories = await _categoryRepository.getAllCategories();
      if (!mounted ||
          expectedUserScope != WalletCacheService.resolveCurrentUserScope()) {
        return;
      }
      setState(() {
        _categories = categories.where((c) => c.isActive).toList();
      });
    } catch (_) {}
  }

  // ================== Data Loading ==================

  Future<void> _loadTransactions({
    int page = 1,
    bool forceRefresh = false,
    bool preserveInitialRows = false,
  }) async {
    if (!mounted) return;

    if (page > 1) {
      await _fetchMoreTransactions(page);
      return;
    }

    final currentUserScope = WalletCacheService.resolveCurrentUserScope();
    if (currentUserScope != _activeUserScope) {
      _resetForUserSwitch(currentUserScope);
    }

    unawaited(_swrSub?.cancel());
    final reqSeq = ++_requestSeq;
    _isLoadingMore = false;
    _loadingMorePage = null;

    final expectedAccountId = _selectedAccountId;
    final expectedType = _selectedType;
    final expectedCategoryId = _selectedCategoryId;
    final expectedSearchQuery = _searchQuery;
    final expectedFromDate = _fromDate;
    final expectedToDate = _toDate;
    final expectedCurrency =
        (SharedPrefs.currency ?? SharedPrefs.currencyNotifier.value)
            .trim()
            .toUpperCase();
    _displayCurrency = expectedCurrency;

    if (AppConstants.useMockBackend && !ApiService().hasTestingDio) {
      setState(() {
        if (!forceRefresh) {
          _transactions = [];
          _filteredTransactions = [];
        }
        _serverTotalSpent = null;
        _serverTotalReceived = null;
        _unconvertedCurrencies = const [];
        _hasSummaryTotals = false;
        if (_transactions.isEmpty) {
          _isLoading = true;
        }
        _errorMessage = null;
      });
      await _fetchFromMockApi(reqSeq: reqSeq);
      return;
    }

    // When switching scopes (non-forceRefresh), clear previous scope rows/totals
    // immediately so rows/totals from another filter/account never leak.
    if (!forceRefresh && !preserveInitialRows) {
      setState(() {
        _transactions = [];
        _filteredTransactions = [];
        _currentPage = 1;
        _totalPages = 1;
        _serverTotalSpent = null;
        _serverTotalReceived = null;
        _unconvertedCurrencies = const [];
        _hasSummaryTotals = false;
        _isOffline = false;
        _isPartialData = false;
        _lastUpdatedAt = null;
        _isLoading = true;
        _errorMessage = null;
      });
    } else if (_transactions.isEmpty) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    final completer = Completer<void>();

    _swrSub = _walletRepository
        .loadTransactionsSwr(
          page: 1,
          pageSize: 20,
          type: expectedType,
          accountId: int.tryParse(expectedAccountId),
          categoryId: expectedCategoryId,
          searchQuery: expectedSearchQuery.isEmpty ? null : expectedSearchQuery,
          fromDate: expectedFromDate,
          toDate: expectedToDate,
          displayCurrency: expectedCurrency,
          priority: RequestPriority.high,
          forceRefresh: forceRefresh,
        )
        .listen(
          (state) {
            if (!mounted ||
                reqSeq != _requestSeq ||
                !_matchesCurrentScope(
                  expectedUserScope: currentUserScope,
                  expectedAccountId: expectedAccountId,
                  expectedType: expectedType,
                  expectedCategoryId: expectedCategoryId,
                  expectedSearchQuery: expectedSearchQuery,
                  expectedFromDate: expectedFromDate,
                  expectedToDate: expectedToDate,
                  expectedCurrency: expectedCurrency,
                )) {
              if (!completer.isCompleted) completer.complete();
              return;
            }

            if (state.hasData) {
              final response = state.data!;
              final hasServerTotals =
                  response.totalSpent != null && response.totalReceived != null;
              setState(() {
                _transactions = response.transactions;
                _applySearchFilter();
                _currentPage = response.page;
                _totalPages = response.totalPages;
                _serverTotalSpent = response.totalSpent;
                _serverTotalReceived = response.totalReceived;
                _unconvertedCurrencies = response.unconvertedCurrencies;
                _hasSummaryTotals = hasServerTotals;
                _isOffline = state.isOffline;
                _isPartialData =
                    state.isPartial ||
                    !hasServerTotals ||
                    response.unconvertedCurrencies.isNotEmpty;
                _lastUpdatedAt = state.updatedAt;
                _isLoading = false;
                _errorMessage = null;
              });
            } else if (state.isRefreshing) {
              if (_transactions.isEmpty) {
                setState(() {
                  _isLoading = true;
                  _errorMessage = null;
                });
              }
            } else {
              final errText = state.error?.toString() ?? '';
              setState(() {
                _isLoading = false;
                _isOffline = state.isOffline;
                if (_transactions.isEmpty) {
                  _errorMessage = context.l10n.failedToLoadTransactions(errText);
                }
              });
            }

            if (!state.isRefreshing && !completer.isCompleted) {
              completer.complete();
            }
          },
          onError: (Object error) {
            if (!mounted || reqSeq != _requestSeq) {
              if (!completer.isCompleted) completer.complete();
              return;
            }
            if (_transactions.isEmpty) {
              setState(() {
                _isLoading = false;
                _errorMessage = context.l10n.failedToLoadTransactions(
                  error.toString(),
                );
              });
            }
            if (!completer.isCompleted) completer.complete();
          },
          onDone: () {
            if (!completer.isCompleted) completer.complete();
          },
        );

    return completer.future;
  }

  Future<void> _fetchFromMockApi({required int reqSeq}) async {
    try {
      final response = await _walletRepository.getTransactions(
        page: 1,
        pageSize: 20,
        type: _selectedType,
        accountId: int.tryParse(_selectedAccountId),
        categoryId: _selectedCategoryId,
        searchQuery: _searchQuery.isEmpty ? null : _searchQuery,
        fromDate: _fromDate,
        toDate: _toDate,
      );
      if (!mounted || reqSeq != _requestSeq) return;
      final hasServerTotals =
          response.totalSpent != null && response.totalReceived != null;
      setState(() {
        _transactions = response.transactions;
        _applySearchFilter();
        _currentPage = response.page;
        _totalPages = response.totalPages;
        _serverTotalSpent = response.totalSpent;
        _serverTotalReceived = response.totalReceived;
        _unconvertedCurrencies = response.unconvertedCurrencies;
        _hasSummaryTotals = hasServerTotals;
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (e) {
      if (mounted && reqSeq == _requestSeq && _transactions.isEmpty) {
        setState(() {
          _errorMessage = context.l10n.failedToLoadTransactions(e.toString());
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _fetchMoreTransactions(int page) async {
    if (_isLoadingMore || _loadingMorePage == page || _isOffline) return;
    final activeSeq = _requestSeq;
    final expectedUserScope = WalletCacheService.resolveCurrentUserScope();
    final expectedAccountId = _selectedAccountId;
    final expectedType = _selectedType;
    final expectedCategoryId = _selectedCategoryId;
    final expectedSearchQuery = _searchQuery;
    final expectedFromDate = _fromDate;
    final expectedToDate = _toDate;
    final expectedCurrency = _displayCurrency;

    setState(() {
      _isLoadingMore = true;
      _loadingMorePage = page;
    });
    try {
      final response = await _walletRepository.getTransactions(
        page: page,
        pageSize: 20,
        type: expectedType,
        accountId: int.tryParse(expectedAccountId),
        categoryId: expectedCategoryId,
        searchQuery: expectedSearchQuery.isEmpty ? null : expectedSearchQuery,
        fromDate: expectedFromDate,
        toDate: expectedToDate,
      );
      if (!mounted ||
          activeSeq != _requestSeq ||
          !_matchesCurrentScope(
            expectedUserScope: expectedUserScope,
            expectedAccountId: expectedAccountId,
            expectedType: expectedType,
            expectedCategoryId: expectedCategoryId,
            expectedSearchQuery: expectedSearchQuery,
            expectedFromDate: expectedFromDate,
            expectedToDate: expectedToDate,
            expectedCurrency: expectedCurrency,
          )) {
        return;
      }
      final existingIds = _transactions.map((t) => t.id).toSet();
      final nextItems = response.transactions
          .where((t) => !existingIds.contains(t.id))
          .toList();
      final hasServerTotals =
          response.totalSpent != null && response.totalReceived != null;
      setState(() {
        _transactions.addAll(nextItems);
        _applySearchFilter();
        _currentPage = response.page;
        _totalPages = response.totalPages;
        if (response.totalSpent != null) {
          _serverTotalSpent = response.totalSpent;
        }
        if (response.totalReceived != null) {
          _serverTotalReceived = response.totalReceived;
        }
        if (hasServerTotals) {
          _hasSummaryTotals = true;
        }
        _unconvertedCurrencies = response.unconvertedCurrencies;
        _isLoadingMore = false;
        _loadingMorePage = null;
      });
    } catch (e) {
      if (mounted && activeSeq == _requestSeq) {
        setState(() {
          _isLoadingMore = false;
          _loadingMorePage = null;
        });
        MessageService.showError(
          context: context,
          message: context.l10n.failedToLoadMore(e.toString()),
        );
      }
    }
  }

  Future<void> _refreshData() async {
    await _loadTransactions(page: 1, forceRefresh: true);
  }

  // ================== Search & Filters ==================

  void _onSearchQueryChanged(String rawValue) {
    if (!mounted) return;
    final trimmed = rawValue.trim();
    if (trimmed == _searchQuery) return;
    setState(() {
      _searchQuery = trimmed;
      _serverTotalSpent = null;
      _serverTotalReceived = null;
      _hasSummaryTotals = false;
      _applySearchFilter();
    });
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 280), () {
      if (mounted) {
        _loadTransactions(page: 1);
      }
    });
  }

  void _onSearchChanged() {
    _onSearchQueryChanged(_searchController.text);
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    _searchFocusNode.unfocus();
    setState(() {
      _searchQuery = '';
      _serverTotalSpent = null;
      _serverTotalReceived = null;
      _hasSummaryTotals = false;
      _applySearchFilter();
    });
    _loadTransactions(page: 1);
  }

  void _applySort() {
    if (_sortBy == 'newest') {
      _filteredTransactions.sort(
        (a, b) => b.transactionDate.compareTo(a.transactionDate),
      );
    } else if (_sortBy == 'oldest') {
      _filteredTransactions.sort(
        (a, b) => a.transactionDate.compareTo(b.transactionDate),
      );
    } else if (_sortBy == 'highest') {
      _filteredTransactions.sort((a, b) => b.amount.compareTo(a.amount));
    }
  }

  void _applySearchFilter() {
    _applyFilters();
  }

  void _applyFilters() {
    List<WalletTransaction> list = List.from(_transactions);

    // 1. Account Filter (by real accountId)
    if (_selectedAccountId != 'all') {
      final targetAccId = int.tryParse(_selectedAccountId);
      if (targetAccId != null) {
        list = list
            .where(
              (t) => t.accountId == targetAccId || t.toAccountId == targetAccId,
            )
            .toList();
      }
    }

    // 2. Category Filter (by real categoryId)
    if (_selectedCategoryId != null) {
      list = list.where((t) => t.categoryId == _selectedCategoryId).toList();
    }

    // 3. Search Query
    if (_searchQuery.isNotEmpty) {
      final query = _searchQuery.toLowerCase();
      list = list.where((t) {
        return t.title.toLowerCase().contains(query) ||
            (t.description?.toLowerCase().contains(query) ?? false) ||
            (t.categoryNameAr?.toLowerCase().contains(query) ?? false) ||
            (t.categoryNameEn?.toLowerCase().contains(query) ?? false);
      }).toList();
    }

    _filteredTransactions = list;
    _applySort();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
            _scrollController.position.maxScrollExtent - 200 &&
        !_isLoadingMore &&
        _currentPage < _totalPages) {
      _fetchMoreTransactions(_currentPage + 1);
    }
  }

  void _showFilterDialog({bool byMonth = false}) {
    if (Platform.isIOS) {
      showGlassModalSheet(
        context: context,
        halfSize: byMonth ? 0.50 : 0.52,
        fullSize: 0.78,
        builder: (context) =>
            _buildFilterSheet(isGlass: true, byMonth: byMonth),
      );
    } else {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) =>
            _buildFilterSheet(isGlass: false, byMonth: byMonth),
      );
    }
  }

  Widget _buildFilterSheet({bool isGlass = false, bool byMonth = false}) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final labelColor = isGlass
        ? resolveIosSystemColor(context, CupertinoColors.label)
        : (isDarkMode ? Colors.white : const Color(0xFF09090B));
    final secondaryColor = isGlass
        ? resolveIosSystemColor(context, CupertinoColors.secondaryLabel)
        : (isDarkMode ? const Color(0xFFA1A1AA) : const Color(0xFF71717A));
    final separatorColor = isGlass
        ? resolveIosSystemColor(context, CupertinoColors.separator)
        : (isDarkMode ? const Color(0xFF27272A) : const Color(0xFFE4E4E7));
    final cardSurfaceColor = isGlass
        ? resolveIosSystemColor(
            context,
            CupertinoColors.secondarySystemGroupedBackground,
          )
        : (isDarkMode ? const Color(0xFF141418) : Colors.white);

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    DateTime tempStart = _fromDate != null
        ? DateTime(_fromDate!.year, _fromDate!.month, _fromDate!.day)
        : DateTime(today.year, today.month, 1);
    if (tempStart.isAfter(today)) tempStart = today;

    DateTime tempEnd = _toDate != null
        ? DateTime(_toDate!.year, _toDate!.month, _toDate!.day)
        : today;
    if (tempEnd.isAfter(today)) tempEnd = today;
    if (tempEnd.isBefore(tempStart)) tempEnd = tempStart;

    int selectedYear = tempStart.year.clamp(2020, now.year).toInt();
    int selectedMonth = tempStart.month.clamp(
      1,
      selectedYear == now.year ? now.month : 12,
    );

    final monthNamesAr = [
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
    ];
    final monthNamesEn = [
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
    final monthNames = isAr ? monthNamesAr : monthNamesEn;
    final years = List.generate(now.year - 2020 + 1, (i) => 2020 + i);
    final GlobalKey fromCardKey = GlobalKey();
    final GlobalKey toCardKey = GlobalKey();

    String formatDatePill(DateTime d) =>
        DateFormat('d MMM yyyy', isAr ? 'ar' : 'en').format(d);

    return StatefulBuilder(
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
          DateTime? picked;
          if (Platform.isIOS) {
            final key = isFrom ? fromCardKey : toCardKey;
            final renderBox =
                key.currentContext?.findRenderObject() as RenderBox?;
            picked = await showCupertinoCalendarPicker(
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
          } else {
            picked = await showDatePicker(
              context: ctx,
              initialDate: isFrom
                  ? tempStart
                  : (tempEnd.isBefore(tempStart) ? tempStart : tempEnd),
              firstDate: isFrom ? DateTime(2020) : tempStart,
              lastDate: today,
            );
          }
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
                  color: isGlass
                      ? resolveIosSystemColor(
                          context,
                          CupertinoColors.tertiarySystemGroupedBackground,
                        )
                      : (isDarkMode
                            ? Colors.white.withValues(alpha: 0.08)
                            : Colors.black.withValues(alpha: 0.05)),
                  borderRadius: BorderRadius.circular(20),
                  border: isGlass
                      ? null
                      : Border.all(color: separatorColor, width: 0.8),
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
                    border: isGlass
                        ? null
                        : Border.all(color: separatorColor, width: 0.9),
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

        final content = Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, isGlass ? 10 : 24, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!isGlass) ...[
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: isDarkMode ? Colors.grey[800] : Colors.grey[300],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      !byMonth
                          ? context.l10n.customRange
                          : context.l10n.selectMonth,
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
                        color: isGlass
                            ? resolveIosSystemColor(
                                context,
                                CupertinoColors.tertiarySystemGroupedBackground,
                              )
                            : (isDarkMode
                                  ? Colors.white.withValues(alpha: 0.08)
                                  : Colors.black.withValues(alpha: 0.04)),
                        borderRadius: BorderRadius.circular(12),
                        border: isGlass
                            ? null
                            : Border.all(color: separatorColor, width: 0.8),
                      ),
                      child: Text(
                        !byMonth
                            ? context.l10n.daysCount(dayCount)
                            : '${monthNames[selectedMonth - 1]} $selectedYear',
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
                      border: isGlass
                          ? null
                          : Border.all(color: separatorColor, width: 0.8),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: Builder(
                            builder: (context) {
                              final availableMonthsCount =
                                  selectedYear == now.year ? now.month : 12;
                              final clampedIndex = (selectedMonth - 1).clamp(
                                0,
                                availableMonthsCount - 1,
                              );
                              return CupertinoPicker(
                                key: ValueKey(
                                  'tx-month-$selectedYear-$availableMonthsCount',
                                ),
                                scrollController: FixedExtentScrollController(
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
                                    color: (isDarkMode
                                            ? Colors.white
                                            : Colors.black)
                                        .withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(12),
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
                              initialItem: years.indexOf(selectedYear),
                            ),
                            itemExtent: 44,
                            diameterRatio: 1.25,
                            useMagnifier: true,
                            magnification: 1.10,
                            selectionOverlay: Container(
                              margin: const EdgeInsets.symmetric(horizontal: 8),
                              decoration: BoxDecoration(
                                color: (isDarkMode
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
                          setState(() {
                            _fromDate = null;
                            _toDate = null;
                          });
                          _loadTransactions(page: 1, forceRefresh: true);
                          Navigator.pop(ctx);
                        },
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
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
                          setState(() {
                            if (!byMonth) {
                              _fromDate = tempStart;
                              _toDate = DateTime(
                                tempEnd.year,
                                tempEnd.month,
                                tempEnd.day,
                                23,
                                59,
                                59,
                              );
                            } else {
                              _fromDate = DateTime(
                                selectedYear,
                                selectedMonth,
                                1,
                              );
                              final lastDay = DateTime(
                                selectedYear,
                                selectedMonth + 1,
                                0,
                              );
                              final clampedEnd = lastDay.isAfter(today)
                                  ? today
                                  : lastDay;
                              _toDate = DateTime(
                                clampedEnd.year,
                                clampedEnd.month,
                                clampedEnd.day,
                                23,
                                59,
                                59,
                              );
                            }
                          });
                          _loadTransactions(page: 1, forceRefresh: true);
                          Navigator.pop(ctx);
                        },
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          backgroundColor: isDarkMode
                              ? Colors.white
                              : Colors.black,
                          foregroundColor: isDarkMode
                              ? Colors.black
                              : Colors.white,
                        ),
                        child: Text(
                          context.l10n.apply,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );

        if (isGlass) {
          return SafeArea(
            top: false,
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: content,
            ),
          );
        }

        return Container(
          decoration: BoxDecoration(
            color: isDarkMode ? const Color(0xFF18181B) : Colors.white,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(24),
              topRight: Radius.circular(24),
            ),
          ),
          child: SafeArea(child: content),
        );
      },
    );
  }

  // ================== Build UI ==================

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final isIOS =
        Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    final bgColor = isIOS
        ? resolveIosSystemColor(
            context,
            CupertinoColors.systemGroupedBackground,
          )
        : (isDarkMode ? const Color(0xFF09090B) : const Color(0xFFF8F8FA));
    final hasActiveDateFilter = _fromDate != null || _toDate != null;

    return Scaffold(
      backgroundColor: bgColor,
      resizeToAvoidBottomInset: !isIOS,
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
            final isAr = Localizations.localeOf(context).languageCode == 'ar';
            final progress = ((offset - 16.0) / 38.0).clamp(0.0, 1.0);
            if (progress <= 0.0) return const SizedBox.shrink();
            final curve = Curves.easeOutCubic.transform(progress);

            // Travels in from the left along the continuous diagonal trajectory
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
                    context.l10n.transactions,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                      color: isIOS
                          ? resolveIosSystemColor(context, CupertinoColors.label)
                          : (isDarkMode
                                ? Colors.white
                                : const Color(0xFF09090B)),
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
                  color: bgColor.withValues(alpha: 0.82 * progress),
                ),
              ),
            );
          },
        ),
        actions: [
          isIOS
              ? _buildIosTopActions(isDarkMode)
              : _buildAndroidTopActions(isDarkMode, hasActiveDateFilter),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: ResponsiveWrapper(
          child: Stack(
            children: [
              isIOS
                  ? _buildIosList(isDarkMode, hasActiveDateFilter)
                  : _buildAndroidList(isDarkMode, hasActiveDateFilter),

              // Floating bottom search field on iOS.
              // Automatically hides when modal sheet opens to prevent show-through
              if (isIOS)
                ValueListenableBuilder<bool>(
                  valueListenable: NavigationService.isModalOpenNotifier,
                  builder: (context, isModalOpen, child) {
                    final bottomPadding = math.max(
                      MediaQuery.of(context).viewPadding.bottom > 0
                          ? MediaQuery.of(context).viewPadding.bottom - 2.0
                          : 14.0,
                      MediaQuery.of(context).viewInsets.bottom + 10.0,
                    );

                    return Positioned(
                      left: 20,
                      right: 20,
                      bottom: isModalOpen ? -120.0 : bottomPadding,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 200),
                        opacity: isModalOpen ? 0.0 : 1.0,
                        child: IgnorePointer(
                          ignoring: isModalOpen,
                          child: child,
                        ),
                      ),
                    );
                  },
                  child: GlassSearchBar(
                    controller: _searchController,
                    focusNode: _searchFocusNode,
                    placeholder: context.l10n.searchTransactions,
                    onCancel: _clearSearch,
                    onChanged: _onSearchQueryChanged,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ================== Scrollable Content Header ==================

  Widget _buildScrollableHeader({
    required bool isDarkMode,
    required bool isIOS,
    required bool hasActiveDateFilter,
  }) {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final titleColor = isIOS
        ? resolveIosSystemColor(context, CupertinoColors.label)
        : (isDarkMode ? Colors.white : const Color(0xFF09090B));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // iOS Authentic Large Title with smooth fade and upward drift on scroll
        AnimatedBuilder(
          animation: _scrollController,
          builder: (context, child) {
            final offset = _scrollController.hasClients
                ? _scrollController.offset
                : 0.0;
            final t = (offset / 55.0).clamp(0.0, 1.0);
            final curve = Curves.easeOutCubic.transform(t);
            final deltaX = isAr ? -curve * 90.0 : curve * 90.0;
            final deltaY = offset > 0 ? -offset * 0.35 : 0.0;
            final scale = 1.0 - curve * 0.35;
            final opacity = (1.0 - (offset - 15.0) / 40.0).clamp(0.0, 1.0);

            return Transform.translate(
              offset: Offset(deltaX, deltaY),
              child: Transform.scale(
                scale: scale,
                alignment: isAr ? Alignment.centerRight : Alignment.centerLeft,
                child: Opacity(opacity: opacity, child: child),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
            child: Text(
              context.l10n.transactions,
              style: TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.8,
                height: 1.15,
                color: titleColor,
              ),
            ),
          ),
        ),

        // 1. Account Selector ("All Accounts ⌵") & Date (soft/light color)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: _buildAccountSelector(isDarkMode, isAr)),
              const SizedBox(width: 8),
              _buildDateSelector(isDarkMode, isAr),
            ],
          ),
        ),

        // Top Search Bar (Android only)
        if (!isIOS)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
            child: _buildAndroidSearchBar(),
          ),

        // 2. Categories Horizontal Scroll List (replaces old TypeFilter tabs)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _buildCategoriesFilterList(isDarkMode, isAr),
        ),

        // 3. Spent & Received Summary Cards
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: _buildSpentReceivedSummary(isDarkMode, isAr),
        ),

        if (_transactions.isNotEmpty && (_isOffline || _isPartialData))
          _buildOfflineStatusNotice(isDarkMode),

        const SizedBox(height: 2),
      ],
    );
  }

  // ================== Account & Category Header Widgets ==================

  DateTime get _monthNavigationAnchor =>
      _fromDate ?? _toDate ?? DateTime.now();

  bool get _canNavigateToNextMonth {
    final anchor = _monthNavigationAnchor;
    final now = DateTime.now();
    return anchor.year < now.year ||
        (anchor.year == now.year && anchor.month < now.month);
  }

  void _navigateMonth(int offset) {
    final anchor = _monthNavigationAnchor;
    final month = DateTime(anchor.year, anchor.month + offset, 1);
    final now = DateTime.now();
    if (month.isAfter(DateTime(now.year, now.month, 1))) return;
    setState(() {
      _fromDate = month;
      _toDate = DateTime(month.year, month.month + 1, 0, 23, 59, 59, 999);
    });
    _loadTransactions(page: 1, forceRefresh: true);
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

  IconData _getAccountIconData(String accountId) {
    if (accountId == 'all') return CupertinoIcons.creditcard;
    final acc = _accounts
        .where((a) => a.id.toString() == accountId)
        .firstOrNull;
    switch (acc?.type.toLowerCase()) {
      case 'bank':
        return CupertinoIcons.building_2_fill;
      case 'cash':
        return CupertinoIcons.money_dollar;
      case 'e_wallet':
      case 'ewallet':
        return CupertinoIcons.device_phone_portrait;
      case 'credit_card':
        return CupertinoIcons.creditcard_fill;
      default:
        return CupertinoIcons.creditcard;
    }
  }

  String _sfSymbolForAccountType(String type) {
    switch (type.toLowerCase()) {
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

  List<_AccountMenuSection> _accountMenuSections(bool isAr) {
    final grouped = <HeroAccountMenuGroup?, List<AccountItem>>{};
    for (final account in _accounts) {
      if (account.isAll || account.isCertificate || account.isMetal) continue;
      final group = classifyHeroAccountGroup(account);
      (grouped[group] ??= []).add(account);
    }

    final sections = <_AccountMenuSection>[];
    void addSection(
      HeroAccountMenuGroup? group,
      String title,
      String iconSystemName,
      IconData icon,
    ) {
      final accounts = grouped[group];
      if (accounts == null || accounts.isEmpty) return;
      sections.add((
        title: title,
        iconSystemName: iconSystemName,
        icon: icon,
        accounts: accounts,
      ));
    }

    final l10n = context.l10n;
    addSection(HeroAccountMenuGroup.spendable,
        l10n.spendableLabel, 'banknote',
        CupertinoIcons.money_dollar_circle);
    addSection(HeroAccountMenuGroup.invested,
        l10n.investedLabel, 'chart.line.uptrend.xyaxis',
        CupertinoIcons.chart_bar_alt_fill);
    addSection(HeroAccountMenuGroup.debt,
        l10n.debt, 'creditcard', CupertinoIcons.creditcard);
    addSection(null, l10n.otherAccounts,
        'square.grid.2x2', CupertinoIcons.square_grid_2x2);
    return sections;
  }

  Widget _buildAccountSelector(bool isDarkMode, bool isAr) {
    final sections = _accountMenuSections(isAr);
    final accountActions = <IosContextMenuItem>[
      IosContextMenuAction(
        id: 'acc_all',
        title: context.l10n.allAccounts2,
        iconSystemName: 'creditcard',
        icon: CupertinoIcons.creditcard,
        showTrailingCheckmark: _selectedAccountId == 'all',
      ),
      for (final section in sections)
        IosContextMenuSubmenu(
          title: section.title,
          iconSystemName: section.iconSystemName,
          children: [
            for (final acc in section.accounts)
              IosContextMenuAction(
                id: 'acc_${acc.id}',
                title: acc.name,
                iconSystemName: _sfSymbolForAccountType(acc.type),
                icon: acc.icon,
                showTrailingCheckmark: _selectedAccountId == acc.id.toString(),
              ),
          ],
        ),
    ];

    final displayName = _selectedAccountName.isNotEmpty
        ? _selectedAccountName
        : (context.l10n.allAccounts2);
    final isIOS =
        Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    final accountTextColor = isIOS
        ? resolveIosSystemColor(context, CupertinoColors.label)
        : (isDarkMode ? Colors.white : const Color(0xFF09090B));
    final accountSecondaryColor = isIOS
        ? resolveIosSystemColor(context, CupertinoColors.secondaryLabel)
        : (isDarkMode
              ? Colors.white.withValues(alpha: 0.7)
              : const Color(0xFF71717A));

    final chip = isIOS
        ? Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: resolveIosSystemColor(
                      context,
                      CupertinoColors.tertiarySystemFill,
                    ),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _getAccountIconData(_selectedAccountId),
                    size: 14,
                    color: accountTextColor,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: accountTextColor,
                    ),
                  ),
                ),
                const SizedBox(width: 5),
                Icon(
                  CupertinoIcons.chevron_down,
                  size: 10,
                  color: accountSecondaryColor,
                ),
              ],
            ),
          )
        : Container(
            constraints: const BoxConstraints(minHeight: 34),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: isDarkMode
                  ? Colors.white.withValues(alpha: 0.07)
                  : Colors.black.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isDarkMode
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.05),
                width: 0.8,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _getAccountIconData(_selectedAccountId),
                  size: 14,
                  color: accountSecondaryColor,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.2,
                      color: accountTextColor,
                    ),
                  ),
                ),
                const SizedBox(width: 5),
                Icon(
                  CupertinoIcons.chevron_down,
                  size: 11,
                  color: accountSecondaryColor,
                ),
              ],
            ),
          );

    if (!Platform.isIOS) {
      return GestureDetector(
        onTap: () => _showAndroidAccountSheet(isDarkMode, isAr),
        child: chip,
      );
    }

    return IosSingleTapContextMenu(
      actions: accountActions,
      onSelected: (id) => _handleAccountSelection(id, isAr),
      child: chip,
    );
  }

  void _showAndroidAccountSheet(bool isDarkMode, bool isAr) {
    final sections = _accountMenuSections(isAr);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: isDarkMode ? const Color(0xFF18181B) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: Icon(
                    Icons.account_balance_wallet_outlined,
                    color: isDarkMode ? Colors.white70 : Colors.black87,
                  ),
                  title: Text(context.l10n.allAccounts2),
                  trailing: _selectedAccountId == 'all'
                      ? const Icon(Icons.check, color: Color(0xFF34C759))
                      : null,
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _handleAccountSelection('acc_all', isAr);
                  },
                ),
                for (final section in sections)
                  ExpansionTile(
                    title: Text(section.title),
                    leading: Icon(
                      section.icon,
                      color: isDarkMode ? Colors.white70 : Colors.black87,
                    ),
                    initiallyExpanded: section.accounts.any(
                      (account) => account.id == _selectedAccountId,
                    ),
                    children: [
                      for (final acc in section.accounts)
                        ListTile(
                          contentPadding: const EdgeInsetsDirectional.only(
                            start: 32,
                            end: 20,
                          ),
                          leading: Icon(
                            acc.icon,
                            color: isDarkMode ? Colors.white70 : Colors.black87,
                          ),
                          title: Text(acc.name),
                          trailing: _selectedAccountId == acc.id.toString()
                              ? const Icon(Icons.check, color: Color(0xFF34C759))
                              : null,
                          onTap: () {
                            Navigator.pop(sheetContext);
                            _handleAccountSelection('acc_${acc.id}', isAr);
                          },
                        ),
                    ],
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _handleAccountSelection(String id, bool isAr) {
    setState(() {
      if (id == 'acc_all') {
        _selectedAccountId = 'all';
        _selectedAccountName = context.l10n.allAccounts2;
      } else if (id.startsWith('acc_')) {
        final rawId = id.substring(4);
        final acc = _accounts
            .where((a) => a.id.toString() == rawId)
            .firstOrNull;
        _selectedAccountId = rawId;
        _selectedAccountName = acc?.name ?? context.l10n.allAccounts2;
      }
    });
    _loadTransactions(page: 1);
  }

  Widget _buildDateSelector(
    bool isDarkMode,
    bool isAr,
  ) {
    final isIOS =
        Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    final secondaryColor = isIOS
        ? resolveIosSystemColor(context, CupertinoColors.secondaryLabel)
        : (isDarkMode ? Colors.white.withValues(alpha: 0.5) : const Color(0xFF71717A));
    final locale = isAr ? 'ar' : context.l10n.enUs;
    String dateText;
    if (_fromDate != null && _toDate != null) {
      if (_isTodayActive) {
        dateText = context.l10n.today;
      } else if (_isThisWeekActive) {
        dateText = context.l10n.thisWeek;
      } else if (_fromDate!.day == 1 &&
          _toDate!.year == _fromDate!.year &&
          _toDate!.month == _fromDate!.month &&
          _toDate!.day == DateTime(_fromDate!.year, _fromDate!.month + 1, 0).day) {
        dateText = DateFormat('MMMM yyyy', locale).format(_fromDate!);
      } else {
        dateText =
            '${DateFormat('d MMM', locale).format(_fromDate!)} - ${DateFormat('d MMM', locale).format(_toDate!)}';
      }
    } else {
      if (_fromDate != null) {
        dateText = '${context.l10n.from} ${DateFormat('d MMM', locale).format(_fromDate!)}';
      } else if (_toDate != null) {
        dateText = '${context.l10n.to} ${DateFormat('d MMM', locale).format(_toDate!)}';
      } else {
        dateText = context.l10n.allTimeLabel;
      }
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  CupertinoIcons.calendar,
                  size: 13,
                  color: secondaryColor,
                ),
                const SizedBox(width: 5),
                Text(
                  dateText,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    letterSpacing: -0.2,
                    color: secondaryColor,
                  ),
                ),
              ],
            ),
        ),
      ],
    );
  }

  IconData _getCategoryIcon(String? nameEn, String? nameAr, int? categoryId) {
    final lower = (nameEn ?? nameAr ?? '').toLowerCase();
    if (lower.contains('grocer') ||
        lower.contains('سوبرماركت') ||
        lower.contains('بقالة') ||
        lower.contains('مستلزمات')) {
      return CupertinoIcons.cart_fill;
    }
    if (lower.contains('food') ||
        lower.contains('dining') ||
        lower.contains('مطاعم') ||
        lower.contains('كافيه') ||
        lower.contains('طعام')) {
      return Icons.restaurant_rounded;
    }
    if (lower.contains('salary') ||
        lower.contains('راتب') ||
        lower.contains('دخل')) {
      return CupertinoIcons.money_dollar_circle_fill;
    }
    if (lower.contains('freelance') ||
        lower.contains('عمل حر') ||
        lower.contains('استشارات')) {
      return CupertinoIcons.briefcase_fill;
    }
    if (lower.contains('bill') ||
        lower.contains('فواتير') ||
        lower.contains('إنترنت') ||
        lower.contains('كهرباء') ||
        lower.contains('خدمات')) {
      return CupertinoIcons.doc_text_fill;
    }
    if (lower.contains('shop') ||
        lower.contains('تسوق') ||
        lower.contains('ملابس')) {
      return CupertinoIcons.bag_fill;
    }
    if (lower.contains('entertain') ||
        lower.contains('ترفيه') ||
        lower.contains('سينما') ||
        lower.contains('خروج')) {
      return Icons.movie_rounded;
    }
    if (lower.contains('education') ||
        lower.contains('learning') ||
        lower.contains('تعليم') ||
        lower.contains('دراسة') ||
        lower.contains('كتب')) {
      return CupertinoIcons.book_fill;
    }
    if (lower.contains('bonus') ||
        lower.contains('reward') ||
        lower.contains('gift') ||
        lower.contains('مكافآت') ||
        lower.contains('حوافز') ||
        lower.contains('هدايا')) {
      return CupertinoIcons.gift_fill;
    }
    if (lower.contains('health') ||
        lower.contains('fitness') ||
        lower.contains('صحة') ||
        lower.contains('رياضة') ||
        lower.contains('طبي')) {
      return Icons.fitness_center_rounded;
    }
    if (lower.contains('trans') ||
        lower.contains('مواصلات') ||
        lower.contains('بنزين') ||
        lower.contains('سيارة')) {
      return CupertinoIcons.car_detailed;
    }
    if (lower.contains('invest') ||
        lower.contains('استثمار') ||
        lower.contains('أرباح')) {
      return Icons.trending_up_rounded;
    }
    if (lower.contains('subscript') || lower.contains('اشتراك')) {
      return CupertinoIcons.repeat;
    }
    return CupertinoIcons.tag_fill;
  }

  List<_CategoryFilterItem> _getDistinctCategories() {
    final Map<int, _CategoryFilterItem> map = {};
    for (final c in _categories) {
      if (c.transactionCount <= 0) continue;
      map[c.id] = _CategoryFilterItem(
        id: c.id,
        nameEn: c.nameEn,
        nameAr: c.nameAr,
        icon: _getCategoryIcon(c.nameEn, c.nameAr, c.id),
        transactionCount: c.transactionCount,
      );
    }
    final visibleCounts = <int, int>{};
    for (final t in _transactions) {
      final catId = t.categoryId;
      if (catId == null) continue;
      visibleCounts[catId] = (visibleCounts[catId] ?? 0) + 1;
      if (!map.containsKey(catId)) {
        final en = t.categoryNameEn;
        final ar = t.categoryNameAr;
        final fallback = en ?? ar ?? '#$catId';
        map[catId] = _CategoryFilterItem(
          id: catId,
          nameEn: en ?? fallback,
          nameAr: ar ?? fallback,
          icon: _getCategoryIcon(en, ar, catId),
          transactionCount: 0,
        );
      }
    }
    final items = map.values.toList()
      ..sort((a, b) {
        final aCount = a.transactionCount > 0
            ? a.transactionCount
            : (visibleCounts[a.id] ?? 0);
        final bCount = b.transactionCount > 0
            ? b.transactionCount
            : (visibleCounts[b.id] ?? 0);
        final byCount = bCount.compareTo(aCount);
        return byCount != 0 ? byCount : a.id!.compareTo(b.id!);
      });
    return items;
  }

  Widget _buildCategoriesFilterList(bool isDarkMode, bool isAr) {
    final categories = _getDistinctCategories();

    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: categories.length + 1,
        separatorBuilder: (context, index) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          if (index == 0) {
            final isSelected = _selectedCategoryId == null;
            return _buildCategoryChip(
              title: context.l10n.all,
              icon: Icons.grid_view_rounded,
              isSelected: isSelected,
              isDarkMode: isDarkMode,
              onTap: () {
                setState(() {
                  _selectedCategoryId = null;
                  _applyFilters();
                });
                _loadTransactions(page: 1);
              },
            );
          }

          final cat = categories[index - 1];
          final title = isAr ? cat.nameAr : cat.nameEn;
          final isSelected = _selectedCategoryId == cat.id;

          return _buildCategoryChip(
            title: title,
            icon: cat.icon,
            isSelected: isSelected,
            isDarkMode: isDarkMode,
            onTap: () {
              setState(() {
                _selectedCategoryId = isSelected ? null : cat.id;
                _applyFilters();
              });
              _loadTransactions(page: 1);
            },
          );
        },
      ),
    );
  }

  Widget _buildCategoryChip({
    required String title,
    required IconData icon,
    required bool isSelected,
    required bool isDarkMode,
    required VoidCallback onTap,
  }) {
    final isIOS =
        Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    final selectedBg = isIOS
        ? resolveIosSystemColor(context, CupertinoColors.label)
        : (isDarkMode ? Colors.white : const Color(0xFF09090B));
    final selectedFg = isIOS
        ? resolveIosSystemColor(context, CupertinoColors.systemBackground)
        : (isDarkMode ? const Color(0xFF09090B) : Colors.white);
    final unselectedBg = isIOS
        ? resolveIosSystemColor(
            context,
            CupertinoColors.secondarySystemGroupedBackground,
          )
        : (isDarkMode
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.04));
    final unselectedFg = isIOS
        ? resolveIosSystemColor(context, CupertinoColors.label)
        : (isDarkMode
              ? Colors.white.withValues(alpha: 0.85)
              : const Color(0xFF27272A));
    final unselectedIconColor = isIOS
        ? resolveIosSystemColor(context, CupertinoColors.secondaryLabel)
        : (isDarkMode
              ? Colors.white.withValues(alpha: 0.75)
              : const Color(0xFF52525B));
    final unselectedBorder = isIOS
        ? (MediaQuery.highContrastOf(context)
              ? resolveIosSystemColor(context, CupertinoColors.separator)
              : Colors.transparent)
        : (isDarkMode
              ? Colors.white.withValues(alpha: 0.10)
              : Colors.black.withValues(alpha: 0.06));

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? selectedBg : unselectedBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? Colors.transparent : unselectedBorder,
            width: 0.8,
          ),
          boxShadow: isSelected && !isIOS
              ? [
                  BoxShadow(
                    color: (isDarkMode ? Colors.white : Colors.black)
                        .withValues(alpha: 0.12),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Smoothly animated icon: 0 width + 0 opacity + 0.3 scale when unselected,
            // expanding gracefully with a bouncy spring curve when selected
            ClipRect(
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                alignment: AlignmentDirectional.centerStart,
                widthFactor: isSelected ? 1.0 : 0.0,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOut,
                  opacity: isSelected ? 1.0 : 0.0,
                  child: AnimatedScale(
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutBack,
                    scale: isSelected ? 1.0 : 0.3,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: Icon(
                        icon,
                        size: 14.5,
                        color: isSelected ? selectedFg : unselectedIconColor,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Text(
              title,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                letterSpacing: -0.2,
                color: isSelected ? selectedFg : unselectedFg,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static const _excludedSummaryTags = <String>[
    'asset_purchase',
    'asset_capital',
    'asset_transfer',
    'asset_sale',
    'asset_liquidation',
    'balance_adjustment',
    'opening_balance',
  ];

  bool _isExcludedFromCashflowSummary(WalletTransaction tx) {
    return _excludedSummaryTags.any((tag) => hasExactTag(tx.tags, tag));
  }

  Widget _buildOfflineStatusNotice(bool isDarkMode) {
    final l10n = context.l10n;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final updatedAt = _lastUpdatedAt?.toLocal();
    final formattedTime = updatedAt != null
        ? DateFormat('d MMM, h:mm a', isAr ? 'ar' : 'en').format(updatedAt)
        : l10n.unknownLabel;

    final parts = <String>[
      if (_isOffline) l10n.offlineLastUpdated(formattedTime),
      if (_isPartialData)
        _unconvertedCurrencies.isNotEmpty
            ? l10n.partialDataWithCurrencies(
                _unconvertedCurrencies.join(', '),
              )
            : l10n.partialDataLabel,
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      child: Container(
        key: const ValueKey('transactions_offline_status_notice'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isDarkMode
              ? const Color(0xFF1F2026)
              : const Color(0xFFF3F4F6),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDarkMode
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: 0.06),
          ),
        ),
        child: Row(
          children: [
            Icon(
              _isOffline
                  ? Icons.cloud_off_rounded
                  : Icons.info_outline_rounded,
              size: 16,
              color: isDarkMode ? Colors.amber[300] : Colors.amber[800],
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                parts.join(' · '),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: isDarkMode ? Colors.grey[300] : Colors.grey[800],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSpentReceivedSummary(bool isDarkMode, bool isAr) {
    final isIOS =
        Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    final cardColor = isIOS
        ? resolveIosSystemColor(
            context,
            CupertinoColors.secondarySystemGroupedBackground,
          )
        : (isDarkMode ? Colors.white.withValues(alpha: 0.05) : Colors.white);
    final borderColor = isIOS
        ? resolveIosSystemColor(context, CupertinoColors.separator)
        : (isDarkMode
              ? Colors.white.withValues(alpha: 0.08)
              : const Color(0xFFE4E4E7));
    final secondaryColor = isIOS
        ? resolveIosSystemColor(context, CupertinoColors.secondaryLabel)
        : (isDarkMode ? const Color(0xFFA1A1AA) : const Color(0xFF71717A));
    final labelColor = isIOS
        ? resolveIosSystemColor(context, CupertinoColors.label)
        : (isDarkMode ? Colors.white : const Color(0xFF09090B));
    final hasServerTotals =
        _hasSummaryTotals &&
        _serverTotalSpent != null &&
        _serverTotalReceived != null;
    final isSummaryUnavailable =
        !hasServerTotals && widget.initialTransactions == null;
    double totalSpent = _serverTotalSpent ?? 0.0;
    double totalReceived = _serverTotalReceived ?? 0.0;

    final shouldFallbackOnZeroSinglePage =
        hasServerTotals &&
        totalSpent == 0.0 &&
        totalReceived == 0.0 &&
        _totalPages <= 1 &&
        _filteredTransactions.isNotEmpty;

    if ((widget.initialTransactions != null && !hasServerTotals) ||
        shouldFallbackOnZeroSinglePage) {
      totalSpent = 0.0;
      totalReceived = 0.0;
      final selectedAccId = int.tryParse(_selectedAccountId);

      for (final tx in _filteredTransactions) {
        if (_isExcludedFromCashflowSummary(tx)) continue;

        final curr = tx.currency.trim().toUpperCase();
        final rate = (curr.isEmpty || curr == 'EGP')
            ? 1.0
            : ((tx.exchangeRate != null && tx.exchangeRate! > 0)
                ? tx.exchangeRate!
                : 0.0);
        if (rate <= 0) continue;

        final t = tx.type.toLowerCase();
        if (t == 'transfer') {
          if (tx.transferFee > 0 &&
              (selectedAccId == null || tx.accountId == selectedAccId)) {
            totalSpent += tx.transferFee * rate;
          }
          continue;
        }

        if (t == 'withdrawal' || t == 'expense') {
          totalSpent +=
              (tx.amount + (tx.transferFee > 0 ? tx.transferFee : 0.0)) * rate;
        } else if (t == 'deposit' || t == 'income') {
          if (hasExactTag(tx.tags, 'refund')) {
            totalSpent -= tx.amount * rate;
          } else {
            totalReceived += tx.amount * rate;
          }
        }
      }
      if (totalSpent < 0) totalSpent = 0.0;
    }

    Widget iosSummaryTile({
      required String title,
      required IconData icon,
      required String amount,
      required Color amountColor,
    }) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 14, color: amountColor),
                const SizedBox(width: 6),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: secondaryColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 7),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                amount,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                  color: isSummaryUnavailable ? labelColor : amountColor,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isIOS)
          Container(
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(16),
              border: MediaQuery.highContrastOf(context)
                  ? Border.all(color: borderColor)
                  : null,
            ),
            child: Row(
              children: [
                Expanded(
                  child: iosSummaryTile(
                    title: context.l10n.spent2,
                    icon: CupertinoIcons.arrow_up_right,
                    amount: isSummaryUnavailable
                        ? '—'
                        : '-${_formatAmount(totalSpent)}',
                    amountColor: isDarkMode
                        ? const Color(0xFFEF4444)
                        : const Color(0xFFDC2626),
                  ),
                ),
                Container(width: 1, height: 46, color: borderColor),
                Expanded(
                  child: iosSummaryTile(
                    title: context.l10n.received,
                    icon: CupertinoIcons.arrow_down_left,
                    amount: isSummaryUnavailable
                        ? '—'
                        : '+${_formatAmount(totalReceived)}',
                    amountColor: isDarkMode
                        ? const Color(0xFF10B981)
                        : const Color(0xFF059669),
                  ),
                ),
              ],
            ),
          )
        else
        Row(
      children: [
        // Spent Card
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: borderColor,
                width: 0.8,
              ),
              boxShadow: isDarkMode || isIOS
                  ? null
                  : [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.02),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      CupertinoIcons.arrow_up_right,
                      size: 13,
                      color: isDarkMode
                          ? const Color(0xFFEF4444)
                          : const Color(0xFFDC2626),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      context.l10n.spent2,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: secondaryColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  isSummaryUnavailable ? '—' : '-${_formatAmount(totalSpent)}',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                    color: isSummaryUnavailable
                        ? labelColor
                        : (isDarkMode
                            ? const Color(0xFFEF4444)
                            : const Color(0xFFDC2626)),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        // Received Card (Green money as requested!)
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: borderColor,
                width: 0.8,
              ),
              boxShadow: isDarkMode || isIOS
                  ? null
                  : [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.02),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      CupertinoIcons.arrow_down_left,
                      size: 13,
                      color: isDarkMode
                          ? const Color(0xFF10B981)
                          : const Color(0xFF059669),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      context.l10n.received,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: secondaryColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  isSummaryUnavailable ? '—' : '+${_formatAmount(totalReceived)}',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                    // Same emerald as the Home "Recent Transactions" rows.
                    color: isSummaryUnavailable
                        ? labelColor
                        : (isDarkMode
                              ? const Color(0xFF10B981)
                              : const Color(0xFF059669)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
        if (_unconvertedCurrencies.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            isAr
                ? 'الإجمالي غير مكتمل · سعر صرف غير متاح: ${_unconvertedCurrencies.join('، ')}'
                : 'Totals are incomplete · missing exchange rate: ${_unconvertedCurrencies.join(', ')}',
            style: TextStyle(
              fontSize: 11,
              color: isDarkMode ? const Color(0xFFFBBF24) : const Color(0xFF92400E),
            ),
          ),
        ],
      ],
    );
  }

  bool get _isTodayActive {
    if (_fromDate == null || _toDate == null) return false;
    final now = DateTime.now();
    return _fromDate!.year == now.year &&
        _fromDate!.month == now.month &&
        _fromDate!.day == now.day &&
        _toDate!.year == now.year &&
        _toDate!.month == now.month &&
        _toDate!.day == now.day;
  }

  bool get _isThisWeekActive {
    if (_fromDate == null || _toDate == null) return false;
    final now = DateTime.now();
    final startOfWeek = DateTime(
      now.year,
      now.month,
      now.day - (now.weekday - 1),
    );
    return _fromDate!.year == startOfWeek.year &&
        _fromDate!.month == startOfWeek.month &&
        _fromDate!.day == startOfWeek.day;
  }

  // ================== Top Actions (iOS & Android) ==================

  IconData _getTransactionCupertinoIcon(
    WalletTransaction transaction,
    bool isIOS,
  ) {
    if (transaction.isBalanceAdjustment) {
      return isIOS ? CupertinoIcons.ellipsis : Icons.more_horiz_rounded;
    }
    if (transaction.isTransfer) {
      return isIOS
          ? CupertinoIcons.arrow_right_arrow_left
          : Icons.swap_horiz_rounded;
    }
    if (!isIOS) return transaction.icon;

    final cat = (transaction.categoryNameEn ?? '').toLowerCase();
    final catAr = (transaction.categoryNameAr ?? '');
    final title = transaction.title.toLowerCase();
    final isIncome = transaction.isDeposit;

    if (cat.contains('food') ||
        cat.contains('dining') ||
        cat.contains('restaurant') ||
        catAr.contains('مطاعم') ||
        catAr.contains('كافيه') ||
        title.contains('starbucks') ||
        title.contains('ستاربكس')) {
      return CupertinoIcons.bag_fill;
    }
    if (cat.contains('grocer') ||
        cat.contains('supermarket') ||
        catAr.contains('سوبرماركت') ||
        catAr.contains('بقالة') ||
        title.contains('كارفور') ||
        title.contains('carrefour')) {
      return CupertinoIcons.cart_fill;
    }
    if (cat.contains('salary') ||
        cat.contains('income') ||
        catAr.contains('راتب') ||
        catAr.contains('دخل')) {
      return CupertinoIcons.money_dollar_circle_fill;
    }
    if (cat.contains('freelance') ||
        cat.contains('consult') ||
        catAr.contains('حر') ||
        catAr.contains('مشروع')) {
      return CupertinoIcons.briefcase_fill;
    }
    if (cat.contains('shop') ||
        cat.contains('retail') ||
        cat.contains('cloth') ||
        catAr.contains('تسوق') ||
        catAr.contains('ملابس') ||
        title.contains('zara')) {
      return CupertinoIcons.bag_fill;
    }
    if (cat.contains('transport') ||
        cat.contains('car') ||
        cat.contains('fuel') ||
        cat.contains('gas') ||
        catAr.contains('مواصلات') ||
        catAr.contains('سيار') ||
        catAr.contains('بنزين')) {
      return CupertinoIcons.car_detailed;
    }
    if (cat.contains('bill') ||
        cat.contains('utilit') ||
        cat.contains('internet') ||
        catAr.contains('فواتير') ||
        catAr.contains('إنترنت')) {
      return CupertinoIcons.doc_text_fill;
    }
    if (cat.contains('entertain') ||
        cat.contains('subscript') ||
        cat.contains('stream') ||
        catAr.contains('ترفيه') ||
        catAr.contains('اشتراك') ||
        title.contains('netflix')) {
      return CupertinoIcons.film_fill;
    }
    if (cat.contains('health') ||
        cat.contains('medic') ||
        cat.contains('pharm') ||
        catAr.contains('صحة') ||
        catAr.contains('صيدلية')) {
      return CupertinoIcons.heart_fill;
    }
    if (cat.contains('educat') ||
        cat.contains('school') ||
        cat.contains('course') ||
        catAr.contains('تعليم') ||
        catAr.contains('دراسة')) {
      return CupertinoIcons.book_fill;
    }

    return isIncome
        ? CupertinoIcons.arrow_down_left
        : CupertinoIcons.arrow_up_right;
  }

  Widget _buildIosTopActions(bool isDarkMode) {
    final iconColor = resolveIosSystemColor(context, CupertinoColors.label);

    final dateActions = _getDateActions();

    final moreActions = <IosContextMenuItem>[
      // Transaction Type Filters
      IosContextMenuAction(
        id: 'filter_all',
        title: context.l10n.all,
        iconSystemName: 'tray.2',
        icon: CupertinoIcons.tray_2,
        showTrailingCheckmark: _selectedType == null,
      ),
      IosContextMenuAction(
        id: 'filter_income',
        title: context.l10n.income,
        iconSystemName: 'arrow.down.left',
        icon: CupertinoIcons.arrow_down_left,
        showTrailingCheckmark: _selectedType == 'Deposit',
      ),
      IosContextMenuAction(
        id: 'filter_expense',
        title: context.l10n.expense,
        iconSystemName: 'arrow.up.right',
        icon: CupertinoIcons.arrow_up_right,
        showTrailingCheckmark: _selectedType == 'Withdrawal',
      ),
      const IosContextMenuDivider(),

      // Sort Options
      IosContextMenuAction(
        id: 'sort_newest',
        title: context.l10n.newestFirst,
        iconSystemName: 'arrow.down',
        icon: CupertinoIcons.arrow_down,
        showTrailingCheckmark: _sortBy == 'newest',
      ),
      IosContextMenuAction(
        id: 'sort_oldest',
        title: context.l10n.oldestFirst,
        iconSystemName: 'arrow.up',
        icon: CupertinoIcons.arrow_up,
        showTrailingCheckmark: _sortBy == 'oldest',
      ),
      IosContextMenuAction(
        id: 'sort_highest',
        title: context.l10n.highestAmount,
        iconSystemName: 'chart.line.uptrend.xyaxis',
        icon: CupertinoIcons.graph_square,
        showTrailingCheckmark: _sortBy == 'highest',
      ),
      const IosContextMenuDivider(),

      // Refresh
      IosContextMenuAction(
        id: 'refresh',
        title: context.l10n.refresh,
        iconSystemName: 'arrow.clockwise',
        icon: CupertinoIcons.arrow_clockwise,
      ),
    ];

    return Center(
      child: Padding(
        padding: const EdgeInsetsDirectional.only(end: 14),
        child: GlassButton.custom(
          height: 44,
          shape: const LiquidRoundedRectangle(borderRadius: 22),
          useOwnLayer: true,
          quality: GlassQuality.premium,
          canRequestFocus: false,
          excludeFromSemantics: true,
          stretch: 0.35,
          settings: isDarkMode
              ? LiquidGlassSettings.ios27Dark
              : LiquidGlassSettings.ios27Light,
          onTap: () {},
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Date Button with Context Menu (Icon only)
              IosSingleTapContextMenu(
                actions: dateActions,
                onSelected: _handleMenuAction,
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.only(left: 16, right: 12),
                  color: Colors.transparent,
                  child: Center(
                    child: Icon(
                      CupertinoIcons.calendar,
                      size: 22,
                      color: iconColor,
                    ),
                  ),
                ),
              ),

              // 3-dots with iOS Native Menu (ellipsis_circle matching reference)
              IosSingleTapContextMenu(
                actions: moreActions,
                onSelected: _handleMenuAction,
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.only(left: 12, right: 16),
                  color: Colors.transparent,
                  child: Center(
                    child: Icon(
                      CupertinoIcons.ellipsis_circle,
                      size: 22,
                      color: iconColor,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAndroidTopActions(bool isDarkMode, bool hasActiveDateFilter) {
    final borderColor = AppSurfaces.border(isDarkMode);
    final cardBg = isDarkMode ? const Color(0xFF141418) : Colors.white;
    final iconColor = isDarkMode ? Colors.white : const Color(0xFF09090B);

    return Center(
      child: Padding(
        padding: const EdgeInsetsDirectional.only(end: 14),
        child: Container(
          height: 44,
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: borderColor, width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Date button with popup menu (icon only)
              PopupMenuButton<String>(
                padding: const EdgeInsets.only(left: 14, right: 10),
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                tooltip: context.l10n.filterByDate,
                icon: Stack(
                  children: [
                    Icon(
                      Icons.calendar_today_rounded,
                      size: 20,
                      color: hasActiveDateFilter
                          ? const Color(0xFF3B82F6)
                          : iconColor,
                    ),
                    if (hasActiveDateFilter)
                      Positioned(
                        top: 0,
                        right: 0,
                        child: Container(
                          width: 6.5,
                          height: 6.5,
                          decoration: const BoxDecoration(
                            color: Color(0xFF3B82F6),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                color: cardBg,
                onSelected: _handleMenuAction,
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'date_today',
                    child: Text(context.l10n.today),
                  ),
                  PopupMenuItem(
                    value: 'date_this_week',
                    child: Text(context.l10n.thisWeek),
                  ),
                  PopupMenuItem(
                    value: 'date_this_month',
                    child: Text(context.l10n.thisMonth),
                  ),
                  PopupMenuItem(
                    value: 'date_last_month',
                    child: Text(context.l10n.lastMonth),
                  ),
                  const PopupMenuDivider(),
                  PopupMenuItem(
                    value: 'date_by_month',
                    child: Text(context.l10n.byMonth),
                  ),
                  PopupMenuItem(
                    value: 'date_picker',
                    child: Text(context.l10n.customRangeDots),
                  ),
                  if (hasActiveDateFilter) ...[
                    const PopupMenuDivider(),
                    PopupMenuItem(
                      value: 'date_reset',
                      child: Text(
                        context.l10n.reset,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                  ],
                ],
              ),
              // 3-dots popup menu
              PopupMenuButton<String>(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                constraints: const BoxConstraints(minWidth: 36, minHeight: 40),
                icon: Icon(
                  Icons.more_horiz_rounded,
                  size: 20,
                  color: iconColor,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                color: cardBg,
                onSelected: _handleMenuAction,
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'filter_all',
                    child: Text(context.l10n.all),
                  ),
                  PopupMenuItem(
                    value: 'filter_income',
                    child: Text(context.l10n.income),
                  ),
                  PopupMenuItem(
                    value: 'filter_expense',
                    child: Text(context.l10n.expense),
                  ),
                  const PopupMenuDivider(),
                  PopupMenuItem(
                    value: 'sort_newest',
                    child: Text(context.l10n.newestFirst),
                  ),
                  PopupMenuItem(
                    value: 'sort_oldest',
                    child: Text(context.l10n.oldestFirst),
                  ),
                  PopupMenuItem(
                    value: 'sort_highest',
                    child: Text(context.l10n.highestAmount),
                  ),
                  const PopupMenuDivider(),
                  PopupMenuItem(
                    value: 'refresh',
                    child: Text(context.l10n.refresh),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _handleMenuAction(String id) {
    HapticFeedback.selectionClick();
    final now = DateTime.now();
    switch (id) {
      case 'date_previous_month':
        _navigateMonth(-1);
        break;
      case 'date_next_month':
        _navigateMonth(1);
        break;
      case 'filter_all':
        _setType(null);
        break;
      case 'filter_income':
        _setType('Deposit');
        break;
      case 'filter_expense':
        _setType('Withdrawal');
        break;
      case 'date_today':
        setState(() {
          _fromDate = DateTime(now.year, now.month, now.day);
          _toDate = DateTime(now.year, now.month, now.day, 23, 59, 59);
        });
        _loadTransactions(page: 1, forceRefresh: true);
        break;
      case 'date_this_week':
        final startOfWeek = DateTime(
          now.year,
          now.month,
          now.day - (now.weekday - 1),
        );
        setState(() {
          _fromDate = startOfWeek;
          _toDate = DateTime(now.year, now.month, now.day, 23, 59, 59);
        });
        _loadTransactions(page: 1, forceRefresh: true);
        break;
      case 'date_this_month':
        setState(() {
          _fromDate = DateTime(now.year, now.month, 1);
          _toDate = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
        });
        _loadTransactions(page: 1, forceRefresh: true);
        break;
      case 'date_last_month':
        setState(() {
          _fromDate = DateTime(now.year, now.month - 1, 1);
          _toDate = DateTime(now.year, now.month, 0, 23, 59, 59);
        });
        _loadTransactions(page: 1, forceRefresh: true);
        break;
      case 'date_by_month':
        _showFilterDialog(byMonth: true);
        break;
      case 'date_picker':
        _showFilterDialog();
        break;
      case 'date_all_time':
      case 'date_reset':
        setState(() {
          _fromDate = null;
          _toDate = null;
        });
        _loadTransactions(page: 1, forceRefresh: true);
        break;
      case 'sort_newest':
        setState(() {
          _sortBy = 'newest';
          _applySort();
        });
        break;
      case 'sort_oldest':
        setState(() {
          _sortBy = 'oldest';
          _applySort();
        });
        break;
      case 'sort_highest':
        setState(() {
          _sortBy = 'highest';
          _applySort();
        });
        break;
      case 'refresh':
        _refreshData();
        break;
    }
  }

  // ================== Search Bar (Android) ==================

  Widget _buildAndroidSearchBar() {
    return AppAdaptiveSearchField(
      controller: _searchController,
      focusNode: _searchFocusNode,
      placeholder: context.l10n.searchTransactions,
      onChanged: _onSearchQueryChanged,
    );
  }

  // ================== Type Filter Helpers ==================

  void _setType(String? value) {
    if (_selectedType == value) return;
    setState(() {
      _selectedType = value;
      _currentPage = 1;
    });
    _loadTransactions(page: 1, forceRefresh: true);
  }

  // ================== Lists (iOS vs Android) ==================

  String _getDateGroupTitle(DateTime txDate, DateTime now, bool isAr) {
    final today = DateTime(now.year, now.month, now.day);
    final txMidnight = DateTime(txDate.year, txDate.month, txDate.day);
    final diffDays = today.difference(txMidnight).inDays;

    if (diffDays < 0) {
      return context.l10n.upcoming;
    } else if (diffDays == 0) {
      return context.l10n.today;
    } else if (diffDays == 1) {
      return context.l10n.yesterday;
    } else if (diffDays > 1 && diffDays < 7) {
      return context.l10n.thisWeek;
    } else if (diffDays >= 7 && diffDays < 14) {
      return context.l10n.lastWeek;
    } else if (txDate.year == now.year && txDate.month == now.month) {
      return context.l10n.earlierThisMonth;
    } else if (txDate.year == now.year) {
      return DateFormat('MMMM', context.l10n.enUs).format(txDate);
    } else {
      return DateFormat('MMMM yyyy', context.l10n.enUs).format(txDate);
    }
  }

  /// Same grouping rules as [_buildGroupedItems], but keeps each date bucket
  /// together so iOS can render it as one inset-grouped card.
  List<_DateSection> _buildSections(bool isAr) {
    if (_filteredTransactions.isEmpty) return const [];

    final now = DateTime.now();
    final sorted = List<WalletTransaction>.from(_filteredTransactions);
    if (_sortBy == 'highest') {
      sorted.sort((a, b) => b.amount.compareTo(a.amount));
      return [_DateSection(context.l10n.highestAmount, sorted)];
    }
    sorted.sort(
      _sortBy == 'oldest'
          ? (a, b) => a.transactionDate.compareTo(b.transactionDate)
          : (a, b) => b.transactionDate.compareTo(a.transactionDate),
    );

    final sections = <_DateSection>[];
    for (final tx in sorted) {
      final title = _getDateGroupTitle(tx.transactionDate, now, isAr);
      if (sections.isEmpty || sections.last.title != title) {
        sections.add(_DateSection(title, [tx]));
      } else {
        sections.last.transactions.add(tx);
      }
    }
    return sections;
  }

  Widget _buildSectionBlock(
    _DateSection section,
    bool isDarkMode, {
    required bool isFirst,
  }) {
    final isIOS =
        Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    final borderColor = isIOS
        ? resolveIosSystemColor(context, CupertinoColors.separator)
        : (isDarkMode ? const Color(0xFF27272A) : const Color(0xFFE4E4E7));
    final cardDecoration = isIOS
        ? BoxDecoration(
            color: resolveIosSystemColor(
              context,
              CupertinoColors.secondarySystemGroupedBackground,
            ),
            borderRadius: BorderRadius.circular(16),
            border: MediaQuery.highContrastOf(context)
                ? Border.all(color: borderColor, width: 1)
                : null,
          )
        : AppSurfaces.cardDecoration(isDarkMode: isDarkMode, radius: 20);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildDateSectionHeader(
          section.title,
          section.transactions.length,
          isDarkMode,
          isFirst: isFirst,
        ),
        Container(
          decoration: cardDecoration,
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < section.transactions.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    thickness: 1,
                    indent: 72,
                    endIndent: 16,
                    color: borderColor,
                  ),
                _buildTransactionCard(
                  section.transactions[i],
                  isDarkMode,
                  isGlass: true,
                  grouped: true,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  List<_GroupedListItem> _buildGroupedItems(bool isAr) {
    if (_filteredTransactions.isEmpty) return const [];

    final now = DateTime.now();
    // Sort descending by date to ensure proper chronological order of groups
    final sortedList = List<WalletTransaction>.from(_filteredTransactions)
      ..sort((a, b) => b.transactionDate.compareTo(a.transactionDate));

    final map = <String, List<WalletTransaction>>{};
    for (final tx in sortedList) {
      final group = _getDateGroupTitle(tx.transactionDate, now, isAr);
      (map[group] ??= []).add(tx);
    }

    final items = <_GroupedListItem>[];
    map.forEach((title, txList) {
      items.add(
        _GroupedListItem.header(headerTitle: title, count: txList.length),
      );
      for (final tx in txList) {
        items.add(_GroupedListItem.transaction(tx));
      }
    });

    return items;
  }

  Widget _buildDateSectionHeader(
    String title,
    int count,
    bool isDarkMode, {
    bool isFirst = false,
  }) {
    final isIOS =
        Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    final titleColor = isIOS
        ? resolveIosSystemColor(context, CupertinoColors.label)
        : (isDarkMode
              ? Colors.white.withValues(alpha: 0.85)
              : const Color(0xFF27272A));
    final countColor = isIOS
        ? resolveIosSystemColor(context, CupertinoColors.secondaryLabel)
        : (isDarkMode
              ? Colors.white.withValues(alpha: 0.5)
              : Colors.black.withValues(alpha: 0.45));
    final countBackground = isIOS
        ? resolveIosSystemColor(context, CupertinoColors.tertiarySystemFill)
        : (isDarkMode
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.05));
    return Padding(
      padding: EdgeInsets.fromLTRB(4, isFirst ? 6 : 20, 4, 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                  color: titleColor,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: countBackground,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: countColor,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildIosList(bool isDarkMode, bool hasActiveDateFilter) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final bottomPadding = MediaQuery.of(context).viewPadding.bottom;
    final listBottom =
        (bottomPadding > 0 ? bottomPadding + 70 : 80) + bottomInset;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    // iOS renders each date bucket as one grouped card.
    final sections = _buildSections(isAr);

    return SlidableAutoCloseBehavior(
      closeWhenOpened: true,
      closeWhenTapped: true,
      child: CustomScrollView(
        controller: _scrollController,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          CupertinoSliverRefreshControl(onRefresh: _refreshData),
          SliverToBoxAdapter(
            child: _buildScrollableHeader(
              isDarkMode: isDarkMode,
              isIOS: true,
              hasActiveDateFilter: hasActiveDateFilter,
            ),
          ),
          if (_isLoading)
            SliverToBoxAdapter(child: _buildShimmerLoading())
          else if (_errorMessage != null)
            SliverFillRemaining(hasScrollBody: false, child: _buildErrorState())
          else if (_filteredTransactions.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: _searchQuery.isNotEmpty
                  ? Center(
                      child: GlassContentUnavailableView.search(
                        query: _searchQuery,
                        onClear: _clearSearch,
                      ),
                    )
                  : _buildEmptyState(isDarkMode),
            )
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(20, 4, 20, listBottom),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate((context, index) {
                  if (index < sections.length) {
                    return _buildSectionBlock(
                      sections[index],
                      isDarkMode,
                      isFirst: index == 0,
                    );
                  } else {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CupertinoActivityIndicator()),
                    );
                  }
                }, childCount: sections.length + (_isLoadingMore ? 1 : 0)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAndroidList(bool isDarkMode, bool hasActiveDateFilter) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final bottomPadding = MediaQuery.of(context).viewPadding.bottom;
    final listBottom =
        (bottomPadding > 0 ? bottomPadding + 24 : 32) + bottomInset;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final groupedItems = _buildGroupedItems(isAr);

    return SlidableAutoCloseBehavior(
      closeWhenOpened: true,
      closeWhenTapped: true,
      child: RefreshIndicator(
        onRefresh: _refreshData,
        color: isDarkMode ? Colors.white : Colors.black,
        child: CustomScrollView(
          controller: _scrollController,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: _buildScrollableHeader(
                isDarkMode: isDarkMode,
                isIOS: false,
                hasActiveDateFilter: hasActiveDateFilter,
              ),
            ),
            if (_isLoading)
              SliverToBoxAdapter(child: _buildShimmerLoading())
            else if (_errorMessage != null)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _buildErrorState(),
              )
            else if (_filteredTransactions.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _searchQuery.isNotEmpty
                    ? Center(
                        child: GlassContentUnavailableView.search(
                          query: _searchQuery,
                          onClear: _clearSearch,
                        ),
                      )
                    : _buildEmptyState(isDarkMode),
              )
            else
              SliverPadding(
                padding: EdgeInsets.fromLTRB(20, 4, 20, listBottom),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      if (index < groupedItems.length) {
                        final item = groupedItems[index];
                        if (item.isHeader) {
                          return _buildDateSectionHeader(
                            item.headerTitle ?? '',
                            item.count,
                            isDarkMode,
                            isFirst: index == 0,
                          );
                        }
                        return _buildTransactionCard(
                          item.transaction!,
                          isDarkMode,
                          isGlass: false,
                        );
                      } else {
                        return const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(child: AppProgressIndicator()),
                        );
                      }
                    },
                    childCount: groupedItems.length + (_isLoadingMore ? 1 : 0),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ================== Transaction Card ==================

  Future<void> _openLinkedAssetDetails(String assetId) async {
    try {
      final allAccounts = await AccountRepository().getAccounts(
        includeArchived: true,
      );
      final target = allAccounts.where((a) => a.id == assetId).firstOrNull;
      if (target == null || !mounted) return;
      final financialAccounts = allAccounts
          .where((a) => a.isLiquidPaymentAccount)
          .toList();
      await AssetAccountDetailsModal.show(
        context,
        account: target,
        availableFinancialAccounts: financialAccounts,
        onAccountUpdated: _refreshData,
        onAccountDeleted: _refreshData,
      );
    } catch (_) {}
  }

  Widget _buildTransactionCard(
    WalletTransaction transaction,
    bool isDarkMode, {
    required bool isGlass,
    bool grouped = false,
  }) {
    final isIOS = Platform.isIOS;
    final isIncome = transaction.isDeposit;
    final isTransfer = transaction.isTransfer;
    final isAdjustment = transaction.isBalanceAdjustment;
    final selectedAccountId = int.tryParse(_selectedAccountId);
    final transferIncoming =
        isTransfer &&
        selectedAccountId != null &&
        transaction.toAccountId == selectedAccountId &&
        transaction.accountId != selectedAccountId;
    final transferOutgoing =
        isTransfer && selectedAccountId != null && transaction.accountId == selectedAccountId;
    final amountPrefix = isTransfer
        ? (transferIncoming ? '+' : transferOutgoing ? '−' : '↔ ')
        : (isIncome ? '+' : '−');
    final amountColor = isAdjustment
        ? (isDarkMode ? const Color(0xFFB794F6) : const Color(0xFF7C3AED))
        : transferIncoming
        ? (isDarkMode ? const Color(0xFF10B981) : const Color(0xFF059669))
        : transferOutgoing
        ? (isDarkMode ? const Color(0xFFEF4444) : const Color(0xFFDC2626))
        : isTransfer
        ? (isDarkMode ? const Color(0xFF60A5FA) : const Color(0xFF2563EB))
        : isIncome
        ? (isDarkMode ? const Color(0xFF10B981) : const Color(0xFF059669))
        : (isDarkMode ? const Color(0xFFEF4444) : const Color(0xFFDC2626));
    final locale = Localizations.localeOf(context).languageCode;
    final isAr = locale == 'ar';
    final l10n = context.l10n;
    final categoryName = transaction.localizedCategoryName(l10n, locale);
    final displayTitle = transaction.localizedDisplayTitle(
      l10n,
      locale,
      preferDescription: true,
    );
    final showCategorySubtitle = transaction.shouldShowCategorySubtitle(
      l10n,
      locale,
      preferDescription: true,
      requireDescriptionForSubtitle: true,
    );
    AccountItem? transactionAccount;
    for (final account in _accounts) {
      if (account.id == transaction.accountId?.toString()) {
        transactionAccount = account;
        break;
      }
    }
    AccountItem? destinationAccount;
    if (isTransfer) {
      for (final account in _accounts) {
        if (account.id == transaction.toAccountId?.toString()) {
          destinationAccount = account;
          break;
        }
      }
    }
    final sourceName = transactionAccount?.name ?? transaction.accountName;
    final destinationName = destinationAccount?.name ?? transaction.toAccountName;
    final hasDestinationAmount =
        transferIncoming &&
        destinationAccount != null &&
        transaction.destinationAmount != null;
    final displayAmount = hasDestinationAmount
        ? transaction.destinationAmount!
        : transaction.amount;
    final displayCurrency = hasDestinationAmount
        ? destinationAccount.currency
        : null;
    final showAccountLabel =
        _selectedAccountId == 'all' &&
        (sourceName?.trim().isNotEmpty == true ||
            destinationName?.trim().isNotEmpty == true);
    final showTransferFee =
        transaction.transferFee > 0 &&
        (!isTransfer || _selectedAccountId == 'all' || transferOutgoing);

    Widget accountLabel() {
      if (isTransfer &&
          sourceName?.trim().isNotEmpty == true &&
          destinationName?.trim().isNotEmpty == true) {
        final color = isDarkMode ? const Color(0xFFA1A1AA) : const Color(0xFF71717A);
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(transactionAccount?.icon ?? Icons.account_balance_wallet_outlined,
                size: 11.5, color: color),
            const SizedBox(width: 4),
            Flexible(
              child: Text(sourceName!.trim(), maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: color)),
            ),
            Text(isAr ? ' ← ' : ' → ', style: TextStyle(fontSize: 11, color: color)),
            Icon(destinationAccount?.icon ?? Icons.account_balance_wallet_outlined,
                size: 11.5, color: color),
            const SizedBox(width: 4),
            Flexible(
              child: Text(destinationName!.trim(), maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: color)),
            ),
          ],
        );
      }
      return InferredWalletLabel(
        transaction: transaction,
        isDarkMode: isDarkMode,
        accountName: sourceName ?? destinationName,
        accountIcon: transactionAccount?.icon ?? destinationAccount?.icon,
      );
    }
    final assetIdMatch = RegExp(
      r'asset_id:(\d+)',
    ).firstMatch(transaction.tags ?? '');
    final linkedAssetId = assetIdMatch?.group(1);
    final isAssetSaleTx = linkedAssetId != null &&
        ((transaction.tags?.contains('asset_sale') ?? false) ||
            (transaction.tags?.contains('asset_liquidation') ?? false));
    final isGoalTransaction = (transaction.tags ?? '')
        .split(';')
        .any((tag) => tag.trim().toLowerCase().startsWith('goal:'));

    Future<void> handlePrimaryTap() async {
      HapticFeedback.selectionClick();
      if (isAssetSaleTx) {
        await _openLinkedAssetDetails(linkedAssetId);
        return;
      }
      if (isGoalTransaction) return;
      if (_isOffline) {
        _showOfflineMutationBlockedMessage();
        return;
      }
      final edit = widget.onEditTransaction;
      if (edit == null) return;
      await edit(transaction);
      if (!mounted) return;
      await _refreshData();
    }

    return Padding(
      // Grouped rows sit flush inside the shared card.
      padding: EdgeInsets.only(bottom: grouped ? 0 : 10),
      child: Slidable(
        key: Key('trans_page_${transaction.id}'),
        groupTag: 'trans_page_list',
        // Keep the physical gestures consistent in Arabic and English.
        useTextDirection: false,
        startActionPane: isGoalTransaction || widget.onEditTransaction == null
            ? null
            : ActionPane(
                motion: const StretchMotion(),
                extentRatio: 0.20,
                dismissible: DismissiblePane(
                  dismissThreshold: 0.55,
                  closeOnCancel: true,
                  confirmDismiss: () async {
                    HapticFeedback.lightImpact();
                    if (_isOffline) {
                      _showOfflineMutationBlockedMessage();
                      return false;
                    }
                    final edit = widget.onEditTransaction;
                    if (edit != null) {
                      unawaited(
                        edit(transaction).then((_) {
                          if (mounted) unawaited(_refreshData());
                        }),
                      );
                    }
                    return false;
                  },
                  onDismissed: () {},
                ),
                children: [
                  CustomSlidableAction(
                    key: Key('trans_page_edit_${transaction.id}'),
                    onPressed: (actionContext) async {
                      Slidable.of(actionContext)?.close();
                      HapticFeedback.selectionClick();
                      if (_isOffline) {
                        _showOfflineMutationBlockedMessage();
                        return;
                      }
                      final edit = widget.onEditTransaction;
                      if (edit != null) {
                        await edit(transaction);
                        if (mounted) await _refreshData();
                      }
                    },
                    backgroundColor: Colors.transparent,
                    padding: EdgeInsets.zero,
                    child: Container(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 3,
                        vertical: 4,
                      ),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isDarkMode
                            ? const Color(0xFF3B82F6)
                            : const Color(0xFF2563EB),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        CupertinoIcons.pencil,
                        color: Colors.white,
                        size: 21,
                        semanticLabel: context.l10n.edit,
                      ),
                    ),
                  ),
                ],
              ),
        endActionPane: isGoalTransaction
            ? null
            : ActionPane(
                motion: const StretchMotion(),
                extentRatio: 0.20,
                dismissible: DismissiblePane(
                  dismissThreshold: 0.55,
                  closeOnCancel: true,
                  confirmDismiss: () async {
                    HapticFeedback.lightImpact();
                    _showDeleteDialog(transaction);
                    return false;
                  },
                  onDismissed: () {},
                ),
                children: [
                  CustomSlidableAction(
                    key: Key('trans_page_delete_${transaction.id}'),
                    onPressed: (actionContext) {
                      Slidable.of(actionContext)?.close();
                      HapticFeedback.mediumImpact();
                      _showDeleteDialog(transaction);
                    },
                    backgroundColor: Colors.transparent,
                    padding: EdgeInsets.zero,
                    child: Container(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 3,
                        vertical: 4,
                      ),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF3F34),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        CupertinoIcons.trash_fill,
                        color: Colors.white,
                        size: 20,
                        semanticLabel: context.l10n.delete,
                      ),
                    ),
                  ),
                ],
              ),
        child: Container(
          // Grouped rows inherit the shared card from the date section.
          decoration: grouped
              ? null
              : isGlass
              ? BoxDecoration(
                  color: isDarkMode
                      ? Colors.white.withValues(alpha: 0.07)
                      : Colors.white.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isDarkMode
                        ? Colors.white.withValues(alpha: 0.12)
                        : Colors.white.withValues(alpha: 0.85),
                    width: 0.8,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDarkMode ? 0.25 : 0.04,
                      ),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                )
              : AppSurfaces.cardDecoration(isDarkMode: isDarkMode, radius: 18),
          child: isIOS
              ? IosHoldContextMenu(
                  borderRadius: grouped
                      ? BorderRadius.zero
                      : BorderRadius.circular(18),
                  onTap: handlePrimaryTap,
                  actions: [
                    if (isAssetSaleTx)
                      IosContextMenuAction(
                        id: 'view_asset',
                        title: context.l10n.viewAssetDetailsLabel,
                        iconSystemName: 'building.columns',
                      ),
                    if (!isGoalTransaction) IosContextMenuAction(
                      id: 'edit',
                      title: context.l10n.editTransaction,
                      iconSystemName: 'pencil',
                    ),
                    IosContextMenuAction(
                      id: 'copy',
                      title: context.l10n.copyAmount,
                      iconSystemName: 'doc.on.doc',
                    ),
                    if (!isGoalTransaction) IosContextMenuAction(
                      id: 'delete',
                      title: context.l10n.deleteTransaction,
                      iconSystemName: 'trash',
                      destructive: true,
                    ),
                  ],
                  onSelected: (actionId) async {
                    switch (actionId) {
                      case 'view_asset':
                        if (linkedAssetId != null) {
                          await _openLinkedAssetDetails(linkedAssetId);
                        }
                        break;
                      case 'edit':
                        if (_isOffline) {
                          _showOfflineMutationBlockedMessage();
                          break;
                        }
                        final edit = widget.onEditTransaction;
                        if (edit == null) return;
                        await edit(transaction);
                        if (!mounted) return;
                        await _refreshData();
                        break;
                      case 'copy':
                        HapticFeedback.selectionClick();
                        final amountStr = transaction.amount % 1 == 0
                            ? transaction.amount.toInt().toString()
                            : transaction.amount.toStringAsFixed(2);
                        Clipboard.setData(ClipboardData(text: amountStr));
                        break;
                      case 'delete':
                        _showDeleteDialog(transaction);
                        break;
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        // Category Mono Icon Container
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: resolveIosSystemColor(
                              context,
                              CupertinoColors.systemGrey5,
                            ),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            _getTransactionCupertinoIcon(transaction, isIOS),
                            color: isAdjustment
                                ? amountColor
                                : resolveIosSystemColor(
                                    context,
                                    CupertinoColors.label,
                                  ),
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 14),

                        // Title & Category/Date info
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                displayTitle,
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.2,
                                  color: resolveIosSystemColor(
                                    context,
                                    CupertinoColors.label,
                                  ),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (showCategorySubtitle) ...[
                                const SizedBox(height: 4),
                                Text(
                                  categoryName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: resolveIosSystemColor(
                                      context,
                                      CupertinoColors.secondaryLabel,
                                    ),
                                  ),
                                ),
                              ],
                              if (showAccountLabel) ...[
                                const SizedBox(height: 3),
                                accountLabel(),
                              ],
                            ],
                          ),
                        ),

                        const SizedBox(width: 10),

                        // Amount · Date (date sits under the price)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '$amountPrefix${_formatTransactionAmount(transaction, displayAmount, currencyCode: displayCurrency)}',
                              textDirection: ui.TextDirection.ltr,
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                                color: amountColor,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _formatDate(transaction.transactionDate, context),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: resolveIosSystemColor(
                                  context,
                                  CupertinoColors.secondaryLabel,
                                ),
                              ),
                            ),
                            if (showTransferFee) ...[
                              const SizedBox(height: 3),
                              Text(
                                '${context.l10n.feeLabel} −${_formatTransactionAmount(transaction, transaction.transferFee)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isDarkMode
                                      ? const Color(0xFFEF4444)
                                      : const Color(0xFFDC2626),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                )
              : Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: grouped
                        ? BorderRadius.zero
                        : BorderRadius.circular(18),
                    onTap: handlePrimaryTap,
                    onLongPress: isGoalTransaction ? null : () {
                      _showDeleteDialog(transaction);
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          // Category Mono Icon Container
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: isDarkMode
                                  ? const Color(0xFF27272A)
                                  : const Color(0xFFE4E4E7),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              _getTransactionCupertinoIcon(transaction, isIOS),
                              color: isAdjustment
                                  ? amountColor
                                  : (isDarkMode ? Colors.white : Colors.black),
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 14),

                          // Title & Category/Date info
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  displayTitle,
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.2,
                                    color: isDarkMode
                                        ? Colors.white
                                        : Colors.black,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (showCategorySubtitle) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    categoryName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: isDarkMode
                                          ? Colors.grey[400]
                                          : Colors.grey[600],
                                    ),
                                  ),
                                ],
                                if (showAccountLabel) ...[
                                  const SizedBox(height: 3),
                                  accountLabel(),
                                ],
                              ],
                            ),
                          ),

                          const SizedBox(width: 10),

                          // Amount · Date (date sits under the price)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '$amountPrefix${_formatTransactionAmount(transaction, displayAmount, currencyCode: displayCurrency)}',
                                textDirection: ui.TextDirection.ltr,
                                style: TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.4,
                                    color: amountColor,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                _formatDate(
                                  transaction.transactionDate,
                                  context,
                                ),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: isDarkMode
                                      ? Colors.white.withValues(alpha: 0.5)
                                      : Colors.black.withValues(alpha: 0.5),
                                ),
                              ),
                              if (showTransferFee) ...[
                                const SizedBox(height: 3),
                                Text(
                                  '${context.l10n.feeLabel} −${_formatTransactionAmount(transaction, transaction.transferFee)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: isDarkMode
                                        ? const Color(0xFFEF4444)
                                        : const Color(0xFFDC2626),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  // ================== States & Dialogs ==================

  Widget _buildErrorState() {
    return AppErrorState(
      message: _errorMessage ?? 'Failed to load transactions',
      onRetry: _refreshData,
    );
  }

  Widget _buildEmptyState(bool isDarkMode) {
    if (_searchQuery.isNotEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                CupertinoIcons.search,
                size: 48,
                color: isDarkMode ? Colors.white38 : Colors.black38,
              ),
              const SizedBox(height: 16),
              Text(
                'No results for "$_searchQuery"',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: isDarkMode ? Colors.white70 : Colors.black87,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              CupertinoButton(
                onPressed: _clearSearch,
                child: const Text('Clear search'),
              ),
            ],
          ),
        ),
      );
    }

    return AppEmptyState(message: context.l10n.noTransactions);
  }

  void _showOfflineMutationBlockedMessage() {
    MessageService.showError(
      context: context,
      message: context.l10n.offlineCannotModifyTransactions,
    );
  }

  void _showDeleteDialog(WalletTransaction transaction) {
    if (_isOffline) {
      _showOfflineMutationBlockedMessage();
      return;
    }
    final isAssetSaleTx = (transaction.tags?.contains('asset_sale') ?? false) ||
        (transaction.tags?.contains('asset_liquidation') ?? false);
    final confirmMsg = transaction.isBalanceAdjustment
        ? (transaction.isTransfer
              ? context.l10n.deleteAdjustmentWithSourceConfirm
              : context.l10n.deleteAdjustmentConfirm)
        : isAssetSaleTx
            ? context.l10n.confirmUndoAssetSaleTransaction(transaction.title)
            : context.l10n.confirmDeleteTransaction(transaction.title);
    if (Platform.isIOS) {
      NeoAlertDialog.show(
        context: context,
        title: context.l10n.deleteTransaction,
        message: confirmMsg,
        actions: [
          NeoDialogAction(
            title: context.l10n.cancel,
            role: NeoDialogActionRole.cancel,
            onPressed: () {},
          ),
          NeoDialogAction(
            title: context.l10n.delete,
            role: NeoDialogActionRole.destructive,
            onPressed: () async {
              HapticFeedback.mediumImpact();
              try {
                await _walletRepository.deleteTransaction(transaction.id);
                if (mounted) {
                  MessageService.showSuccess(
                    context: context,
                    message: context.l10n.transactionDeletedSuccess,
                  );
                }
              } catch (e) {
                if (mounted) {
                  MessageService.showError(
                    context: context,
                    message: context.l10n.failedToDeleteWithError(e.toString()),
                  );
                }
              }
            },
          ),
        ],
      );
      return;
    }

    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: isDarkMode ? const Color(0xFF18181B) : Colors.white,
        title: Text(
          context.l10n.deleteTransaction,
          style: TextStyle(color: isDarkMode ? Colors.white : Colors.black),
        ),
        content: Text(
          confirmMsg,
          style: TextStyle(
            color: isDarkMode ? Colors.grey[300] : Colors.grey[700],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              context.l10n.cancel,
              style: TextStyle(
                color: isDarkMode ? Colors.grey[300] : Colors.grey[700],
              ),
            ),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              try {
                await _walletRepository.deleteTransaction(transaction.id);
                if (context.mounted) {
                  MessageService.showSuccess(
                    context: context,
                    message: context.l10n.transactionDeletedSuccess,
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  MessageService.showError(
                    context: context,
                    message: context.l10n.failedToDeleteWithError(e.toString()),
                  );
                }
              }
            },
            child: Text(
              context.l10n.delete,
              style: const TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date, BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final transactionDate = DateTime(date.year, date.month, date.day);
    final locale = context.l10n.enUs;

    final isToday = transactionDate == today;
    final isYesterday =
        transactionDate == today.subtract(const Duration(days: 1));

    // Rows under the "Today" / "Yesterday" section headers only need the time.
    if (isToday || isYesterday) {
      return DateFormat('h:mm a', locale).format(date);
    }

    // Older: "Tue 3:40 AM"
    return DateFormat('EEE, h:mm a', locale).format(date);
  }

  // ================== Shimmer Loading ==================

  Widget _buildShimmerLoading() {
    return AppShimmer(
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Column(
          children: const [
            _ShimmerTransactionCard(),
            _ShimmerTransactionCard(),
            _ShimmerTransactionCard(),
            _ShimmerTransactionCard(),
            _ShimmerTransactionCard(),
            _ShimmerTransactionCard(),
            _ShimmerTransactionCard(),
          ],
        ),
      ),
    );
  }
}

class _ShimmerTransactionCard extends StatelessWidget {
  const _ShimmerTransactionCard();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SkeletonBox(width: 44, height: 44, borderRadius: 14),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: 130, height: 16, borderRadius: 6),
                SizedBox(height: 8),
                SkeletonBox(width: 80, height: 12, borderRadius: 4),
              ],
            ),
          ),
          SkeletonBox(width: 65, height: 18, borderRadius: 6),
        ],
      ),
    );
  }
}
