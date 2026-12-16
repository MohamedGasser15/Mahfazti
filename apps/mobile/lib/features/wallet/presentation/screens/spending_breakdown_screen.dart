import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:my_wallet/core/extensions/context_extensions.dart';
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
import 'package:neo_cupertino/neo_cupertino.dart';
import 'package:my_wallet/features/wallet/data/repositories/account_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';
import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';
import 'package:my_wallet/features/wallet/data/models/category_group_model.dart';
import 'package:my_wallet/features/wallet/data/repositories/category_group_service.dart';
import 'package:my_wallet/features/settings/presentation/screens/categories_management_screen.dart';
import 'package:my_wallet/features/wallet/presentation/utils/category_icon_helper.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';

//#region Models
class CategoryTransactionItem {
  final String title;
  final String subtitle;
  final double amount;
  final DateTime date;
  final WalletTransaction? transaction;
  final bool isRefund;

  const CategoryTransactionItem({
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.date,
    this.transaction,
    this.isRefund = false,
  });
}

class SpendingCategoryItem {
  final String id;
  final int? categoryId;
  final String nameAr;
  final String nameEn;
  final String emoji;
  final IconData icon;
  final Color color;
  final double amount;
  final double? grossAmount;
  final double? refundAmount;
  final int transactionCount;
  final double percentage;
  final List<CategoryTransactionItem> transactions;
  final List<SpendingCategoryItem> childCategories;

  const SpendingCategoryItem({
    required this.id,
    this.categoryId,
    required this.nameAr,
    required this.nameEn,
    this.emoji = '',
    required this.icon,
    required this.color,
    required this.amount,
    this.grossAmount,
    this.refundAmount,
    required this.transactionCount,
    required this.percentage,
    this.transactions = const [],
    this.childCategories = const [],
  });

  bool get isGroup => id.startsWith('group_') && childCategories.isNotEmpty;

  SpendingCategoryItem copyWith({
    String? id,
    int? categoryId,
    String? nameAr,
    String? nameEn,
    String? emoji,
    IconData? icon,
    Color? color,
    double? amount,
    double? grossAmount,
    double? refundAmount,
    int? transactionCount,
    double? percentage,
    List<CategoryTransactionItem>? transactions,
    List<SpendingCategoryItem>? childCategories,
  }) {
    return SpendingCategoryItem(
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      nameAr: nameAr ?? this.nameAr,
      nameEn: nameEn ?? this.nameEn,
      emoji: emoji ?? this.emoji,
      icon: icon ?? this.icon,
      color: color ?? this.color,
      amount: amount ?? this.amount,
      grossAmount: grossAmount ?? this.grossAmount,
      refundAmount: refundAmount ?? this.refundAmount,
      transactionCount: transactionCount ?? this.transactionCount,
      percentage: percentage ?? this.percentage,
      transactions: transactions ?? this.transactions,
      childCategories: childCategories ?? this.childCategories,
    );
  }

  String localizedName(bool isAr) => isAr ? nameAr : nameEn;
}
//#endregion

//#region Seed Data
class SpendingBreakdownSeed {
  static List<SpendingCategoryItem> getCategories(String currency) {
    return [
      SpendingCategoryItem(
        id: 'shopping',
        categoryId: 2,
        nameAr: 'تسوق ومستلزمات',
        nameEn: 'Shopping',
        emoji: '🛒',
        icon: Icons.shopping_bag_rounded,
        color: const Color(0xFFF59E0B), // Warm Amber
        amount: 6395.0,
        transactionCount: 21,
        percentage: 34.0,
        transactions: [
          CategoryTransactionItem(
            title: 'Untitled',
            subtitle: 'Oct 27 · Microbus',
            amount: 50.0,
            date: DateTime(2026, 10, 27),
          ),
          CategoryTransactionItem(
            title: 'برجر',
            subtitle: 'Oct 25 · Microbus',
            amount: 200.0,
            date: DateTime(2026, 10, 25),
          ),
          CategoryTransactionItem(
            title: 'مخبز',
            subtitle: 'Oct 23 · Microbus',
            amount: 100.0,
            date: DateTime(2026, 10, 23),
          ),
          CategoryTransactionItem(
            title: 'حاجات افريكانو لجيسي',
            subtitle: 'Oct 20 · Microbus',
            amount: 110.0,
            date: DateTime(2026, 10, 20),
          ),
          CategoryTransactionItem(
            title: 'حاجه حلوه',
            subtitle: 'Oct 18 · Microbus',
            amount: 200.0,
            date: DateTime(2026, 10, 18),
          ),
          CategoryTransactionItem(
            title: 'عيش و جبن',
            subtitle: 'Oct 17 · Microbus',
            amount: 300.0,
            date: DateTime(2026, 10, 17),
          ),
          CategoryTransactionItem(
            title: 'حاجه حلوه',
            subtitle: 'Oct 17 · Microbus',
            amount: 50.0,
            date: DateTime(2026, 10, 17),
          ),
          CategoryTransactionItem(
            title: 'لبن',
            subtitle: 'Oct 16 · Microbus',
            amount: 55.0,
            date: DateTime(2026, 10, 16),
          ),
          CategoryTransactionItem(
            title: 'Untitled',
            subtitle: 'Oct 13 · Microbus',
            amount: 800.0,
            date: DateTime(2026, 10, 13),
          ),
          CategoryTransactionItem(
            title: 'مشتريات كارفور',
            subtitle: 'Oct 10 · Microbus',
            amount: 1250.0,
            date: DateTime(2026, 10, 10),
          ),
          CategoryTransactionItem(
            title: 'ملابس شتوية',
            subtitle: 'Oct 08 · Microbus',
            amount: 1850.0,
            date: DateTime(2026, 10, 8),
          ),
          CategoryTransactionItem(
            title: 'مستلزمات منزلية',
            subtitle: 'Oct 05 · Microbus',
            amount: 430.0,
            date: DateTime(2026, 10, 5),
          ),
          CategoryTransactionItem(
            title: 'صيدلية العزبي',
            subtitle: 'Oct 03 · Microbus',
            amount: 250.0,
            date: DateTime(2026, 10, 3),
          ),
          CategoryTransactionItem(
            title: 'مشتريات سوبرماركت',
            subtitle: 'Oct 02 · Microbus',
            amount: 380.0,
            date: DateTime(2026, 10, 2),
          ),
          CategoryTransactionItem(
            title: 'إكسسوارات موبايل',
            subtitle: 'Oct 01 · Microbus',
            amount: 320.0,
            date: DateTime(2026, 10, 1),
          ),
        ],
      ),
      SpendingCategoryItem(
        id: 'food',
        categoryId: 1,
        nameAr: 'طعام ومطاعم',
        nameEn: 'Food',
        emoji: '🍔',
        icon: Icons.restaurant_rounded,
        color: const Color(0xFFEA580C), // Deep Coral / Red-Orange
        amount: 3140.0,
        transactionCount: 13,
        percentage: 17.0,
        transactions: [
          CategoryTransactionItem(
            title: 'وجبة غداء عمل',
            subtitle: 'Oct 26 · Microbus',
            amount: 420.0,
            date: DateTime(2026, 10, 26),
          ),
          CategoryTransactionItem(
            title: 'مطعم كرم الشام',
            subtitle: 'Oct 22 · Microbus',
            amount: 650.0,
            date: DateTime(2026, 10, 22),
          ),
          CategoryTransactionItem(
            title: 'قهوة ستاربكس',
            subtitle: 'Oct 19 · Microbus',
            amount: 180.0,
            date: DateTime(2026, 10, 19),
          ),
          CategoryTransactionItem(
            title: 'بيتزا هت',
            subtitle: 'Oct 15 · Microbus',
            amount: 540.0,
            date: DateTime(2026, 10, 15),
          ),
          CategoryTransactionItem(
            title: 'مشروبات وعصائر',
            subtitle: 'Oct 12 · Microbus',
            amount: 150.0,
            date: DateTime(2026, 10, 12),
          ),
          CategoryTransactionItem(
            title: 'إفطار صباحي',
            subtitle: 'Oct 09 · Microbus',
            amount: 220.0,
            date: DateTime(2026, 10, 9),
          ),
        ],
      ),
      SpendingCategoryItem(
        id: 'education',
        categoryId: 6,
        nameAr: 'تعليم وتطوير',
        nameEn: 'Education',
        emoji: '🎓',
        icon: Icons.school_rounded,
        color: const Color(0xFF00B074), // Emerald Green
        amount: 3100.0,
        transactionCount: 11,
        percentage: 16.0,
        transactions: [
          CategoryTransactionItem(
            title: 'دورة برمجة متقدمة',
            subtitle: 'Oct 24 · Banque Misr',
            amount: 1500.0,
            date: DateTime(2026, 10, 24),
          ),
          CategoryTransactionItem(
            title: 'اشتراك منصة تعليمية',
            subtitle: 'Oct 18 · Banque Misr',
            amount: 600.0,
            date: DateTime(2026, 10, 18),
          ),
          CategoryTransactionItem(
            title: 'كتب ومراجع هندسية',
            subtitle: 'Oct 11 · Banque Misr',
            amount: 700.0,
            date: DateTime(2026, 10, 11),
          ),
          CategoryTransactionItem(
            title: 'أدوات دراسية',
            subtitle: 'Oct 04 · Banque Misr',
            amount: 300.0,
            date: DateTime(2026, 10, 4),
          ),
        ],
      ),
      SpendingCategoryItem(
        id: 'car',
        categoryId: 4,
        nameAr: 'مصاريف سيارة',
        nameEn: 'Car Things',
        emoji: '🚗',
        icon: Icons.directions_car_rounded,
        color: const Color(0xFF00C5C8), // Turquoise Cyan
        amount: 2000.0,
        transactionCount: 3,
        percentage: 11.0,
        transactions: [
          CategoryTransactionItem(
            title: 'صيانة وتغيير زيت',
            subtitle: 'Oct 21 · Cash Wallet',
            amount: 1400.0,
            date: DateTime(2026, 10, 21),
          ),
          CategoryTransactionItem(
            title: 'غسيل وتلميع سيارة',
            subtitle: 'Oct 14 · Cash Wallet',
            amount: 250.0,
            date: DateTime(2026, 10, 14),
          ),
          CategoryTransactionItem(
            title: 'مستلزمات سيارة',
            subtitle: 'Oct 07 · Cash Wallet',
            amount: 350.0,
            date: DateTime(2026, 10, 7),
          ),
        ],
      ),
      SpendingCategoryItem(
        id: 'electricity',
        categoryId: 5,
        nameAr: 'كهرباء وفواتير',
        nameEn: 'Electricity',
        emoji: '⚡',
        icon: Icons.bolt_rounded,
        color: const Color(0xFFFB923C), // Bright Amber
        amount: 1050.0,
        transactionCount: 2,
        percentage: 6.0,
        transactions: [
          CategoryTransactionItem(
            title: 'فاتورة كهرباء شهر أكتوبر',
            subtitle: 'Oct 20 · Banque Misr',
            amount: 850.0,
            date: DateTime(2026, 10, 20),
          ),
          CategoryTransactionItem(
            title: 'شحن كارت مسبق الدفع',
            subtitle: 'Oct 05 · Banque Misr',
            amount: 200.0,
            date: DateTime(2026, 10, 5),
          ),
        ],
      ),
      SpendingCategoryItem(
        id: 'transport',
        categoryId: 7,
        nameAr: 'مواصلات',
        nameEn: 'Transportation',
        emoji: '🚙',
        icon: Icons.commute_rounded,
        color: const Color(0xFF3B82F6), // Royal Blue
        amount: 720.0,
        transactionCount: 8,
        percentage: 4.0,
        transactions: [
          CategoryTransactionItem(
            title: 'مشوار أوبر',
            subtitle: 'Oct 26 · Microbus',
            amount: 140.0,
            date: DateTime(2026, 10, 26),
          ),
          CategoryTransactionItem(
            title: 'تذكرة قطار',
            subtitle: 'Oct 22 · Microbus',
            amount: 180.0,
            date: DateTime(2026, 10, 22),
          ),
          CategoryTransactionItem(
            title: 'مشوار تاكسي',
            subtitle: 'Oct 16 · Microbus',
            amount: 90.0,
            date: DateTime(2026, 10, 16),
          ),
        ],
      ),
      SpendingCategoryItem(
        id: 'fuel',
        categoryId: 8,
        nameAr: 'بنزين ووقود',
        nameEn: 'Fuel',
        emoji: '⛽',
        icon: Icons.local_gas_station_rounded,
        color: const Color(0xFF8B4513), // Saddle Brown
        amount: 650.0,
        transactionCount: 1,
        percentage: 3.0,
        transactions: [
          CategoryTransactionItem(
            title: 'تفويلة بنزين 95',
            subtitle: 'Oct 19 · Cash Wallet',
            amount: 650.0,
            date: DateTime(2026, 10, 19),
          ),
        ],
      ),
      SpendingCategoryItem(
        id: 'entertainment',
        categoryId: 9,
        nameAr: 'ترفيه واشتراكات',
        nameEn: 'Entertainment',
        emoji: '🎬',
        icon: Icons.sports_esports_rounded,
        color: const Color(0xFF8B5CF6), // Purple
        amount: 545.0,
        transactionCount: 3,
        percentage: 3.0,
        transactions: [
          CategoryTransactionItem(
            title: 'تذاكر سينما',
            subtitle: 'Oct 24 · Microbus',
            amount: 280.0,
            date: DateTime(2026, 10, 24),
          ),
          CategoryTransactionItem(
            title: 'اشتراك منصة ترفيهية',
            subtitle: 'Oct 15 · Microbus',
            amount: 265.0,
            date: DateTime(2026, 10, 15),
          ),
        ],
      ),
      SpendingCategoryItem(
        id: 'health',
        categoryId: 10,
        nameAr: 'صحة وعناية',
        nameEn: 'Health & Medical',
        emoji: '🏥',
        icon: Icons.medical_services_rounded,
        color: const Color(0xFFEC4899), // Pink
        amount: 350.0,
        transactionCount: 2,
        percentage: 2.0,
        transactions: [
          CategoryTransactionItem(
            title: 'أدوية وفيتامينات',
            subtitle: 'Oct 17 · Microbus',
            amount: 220.0,
            date: DateTime(2026, 10, 17),
          ),
          CategoryTransactionItem(
            title: 'فحص دوري',
            subtitle: 'Oct 06 · Microbus',
            amount: 130.0,
            date: DateTime(2026, 10, 6),
          ),
        ],
      ),
      SpendingCategoryItem(
        id: 'others',
        categoryId: 11,
        nameAr: 'أخرى ومتنوعات',
        nameEn: 'Other',
        emoji: '📦',
        icon: Icons.category_rounded,
        color: const Color(0xFF6B7280), // Neutral Grey
        amount: 500.0,
        transactionCount: 2,
        percentage: 2.0,
        transactions: [
          CategoryTransactionItem(
            title: 'مشتريات متنوعة',
            subtitle: 'Oct 12 · Cash Wallet',
            amount: 300.0,
            date: DateTime(2026, 10, 12),
          ),
          CategoryTransactionItem(
            title: 'مستلزمات مكتبية',
            subtitle: 'Oct 08 · Cash Wallet',
            amount: 200.0,
            date: DateTime(2026, 10, 8),
          ),
        ],
      ),
      SpendingCategoryItem(
        id: 'tech',
        categoryId: 12,
        nameAr: 'خدمات إلكترونية',
        nameEn: 'Digital Services',
        emoji: '💻',
        icon: Icons.devices_rounded,
        color: const Color(0xFF0EA5E9), // Sky Blue
        amount: 400.0,
        transactionCount: 2,
        percentage: 2.0,
        transactions: [
          CategoryTransactionItem(
            title: 'خدمات سحابية',
            subtitle: 'Oct 16 · Banque Misr',
            amount: 250.0,
            date: DateTime(2026, 10, 16),
          ),
          CategoryTransactionItem(
            title: 'تطبيقات وبرامج',
            subtitle: 'Oct 03 · Banque Misr',
            amount: 150.0,
            date: DateTime(2026, 10, 3),
          ),
        ],
      ),
    ];
  }
}
//#endregion

//#region Main Screen
class _MonthBreakdownSnapshot {
  final List<SpendingCategoryItem> categories;
  final String baseCurrency;
  final bool hasUnconverted;
  final List<String> unconvertedCurrencies;

  const _MonthBreakdownSnapshot({
    required this.categories,
    required this.baseCurrency,
    required this.hasUnconverted,
    required this.unconvertedCurrencies,
  });
}

class SpendingBreakdownScreen extends StatefulWidget {
  final String currency;
  final ValueChanged<WalletTransaction>? onEditTransaction;
  final WalletRepository? walletRepository;
  final AccountRepository? accountRepository;
  final Future<List<CategoryGroup>> Function()? groupsLoader;
  final Future<Map<int, String>> Function()? groupMappingsLoader;
  final DateTime? initialDate;
  final DateTime? nowOverride;
  final int? initialAccountId;
  final bool useAllAccountsWhenNull;
  static ScrollController? debugScrollController;

  const SpendingBreakdownScreen({
    super.key,
    this.currency = 'EGP',
    this.onEditTransaction,
    this.walletRepository,
    this.accountRepository,
    this.groupsLoader,
    this.groupMappingsLoader,
    this.initialDate,
    this.nowOverride,
    this.initialAccountId,
    this.useAllAccountsWhenNull = false,
  });

  /// Opens the Glass Modal Sheet on iOS matching the edit category logic
  /// (starts half-expanded, draggable to full screen).
  static void openCategorySheet({
    required BuildContext context,
    required SpendingCategoryItem category,
    required DateTime date,
    String currency = 'EGP',
    String? accountLabel,
    ValueChanged<WalletTransaction>? onEditTransaction,
    Future<SpendingCategoryItem> Function()? reloadItem,
  }) {
    final sheetController = GlassModalSheetController();
    GlassModalSheet.present(
      context: context,
      controller: sheetController,
      halfSize: 0.62,
      fullSize: 0.88,
      initialState: GlassSheetState.half,
      showDragIndicator: true,
      builder: (sheetContext) => Material(
        type: MaterialType.transparency,
        child: _CategoryTransactionsContent(
          category: category,
          currency: currency,
          date: date,
          accountLabel: accountLabel,
          isModal: true,
          onEditTransaction: onEditTransaction,
          reloadItem: reloadItem,
        ),
      ),
    );
  }

  @override
  State<SpendingBreakdownScreen> createState() =>
      _SpendingBreakdownScreenState();
}

class _SpendingBreakdownScreenState extends State<SpendingBreakdownScreen> {
  static const _excludedTags = <String>[
    'asset_purchase',
    'asset_capital',
    'asset_transfer',
    'balance_adjustment',
  ];

  late final WalletRepository _walletRepository =
      widget.walletRepository ?? WalletRepository();
  late final AccountRepository _accountRepository =
      widget.accountRepository ?? AccountRepository();
  StreamSubscription<void>? _syncSubscription;
  StreamSubscription<void>? _groupsSubscription;
  late DateTime _selectedDate;
  List<AccountItem> _accounts = [];
  int? _selectedAccountId;
  String? _selectedAccountName;
  List<SpendingCategoryItem> _categories = [];
  List<CategoryGroup> _groups = [];
  Map<int, String> _categoryGroupMap = {};
  bool _groupsLoaded = false;
  final Set<String> _expandedGroupIds = {};
  bool _isLoading = true;
  String? _errorMessage;
  int _requestSeq = 0;
  StreamSubscription<ResourceState<WalletSummary>>? _summarySub;
  bool _isOffline = false;
  DateTime? _lastUpdatedAt;
  String _activeUserScope = 'guest';
  late String _displayCurrency = widget.currency.trim().isEmpty
      ? (SharedPrefs.currency ?? 'EGP')
      : widget.currency.trim().toUpperCase();
  late String _requestedCurrency = _displayCurrency;
  bool _hasUnconvertedCurrencies = false;
  List<String> _unconvertedCurrencies = const [];
  final Map<String, _MonthBreakdownSnapshot> _monthCache = {};
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _activeUserScope = WalletCacheService.resolveCurrentUserScope();
    SharedPrefs.currencyNotifier.addListener(_onCurrencyChanged);
    SpendingBreakdownScreen.debugScrollController = _scrollController;
    final now = widget.nowOverride ?? DateTime.now();
    _selectedDate = widget.initialDate != null
        ? DateTime(widget.initialDate!.year, widget.initialDate!.month, 1)
        : DateTime(now.year, now.month, 1);
    _selectedAccountId = widget.initialAccountId;
    if (widget.useAllAccountsWhenNull || widget.initialAccountId != null) {
      // The Home card supplied the account scope; show its cached summary
      // without waiting for the account list request.
      unawaited(_loadData());
      unawaited(_loadAccounts(selectDefaultMain: false));
    } else {
      _initializeData();
    }
    _loadGroups();
    _syncSubscription = WalletDataSyncService.onDataChanged.listen((_) {
      if (mounted) {
        _monthCache.clear();
        _loadAccounts(selectDefaultMain: false);
        _loadData(forceRefresh: true);
        _loadGroups();
      }
    });
    _groupsSubscription = CategoryGroupService.onGroupsChanged.listen((_) {
      if (mounted) {
        _loadGroups();
      }
    });
  }

  void _onCurrencyChanged() {
    if (!mounted) return;
    final next = SharedPrefs.currencyNotifier.value.trim().toUpperCase();
    final normalized = next.isEmpty ? 'EGP' : next;
    if (normalized == _requestedCurrency) return;
    setState(() {
      _requestedCurrency = normalized;
      _displayCurrency = normalized;
      _categories = [];
      _monthCache.clear();
      _isOffline = false;
      _lastUpdatedAt = null;
      _errorMessage = null;
    });
    _loadData();
  }

  Future<void> _initializeData() async {
    await _loadAccounts(
      selectDefaultMain:
          widget.initialAccountId == null && !widget.useAllAccountsWhenNull,
    );
    if (mounted) {
      await _loadData();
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
        _accounts = active;
        _selectedAccountId = nextId;
        _selectedAccountName = nextName;
      });
    } catch (_) {}
  }

  String _monthKey(DateTime d) =>
      '${_selectedAccountId ?? 'all'}_${d.year}_${d.month}';

  Future<void> _loadGroups() async {
    try {
      final groupsFuture =
          (widget.groupsLoader ?? CategoryGroupService.getGroups)();
      final mappingsFuture =
          (widget.groupMappingsLoader ?? CategoryGroupService.getCategoryGroupMappings)();
      final groups = await groupsFuture;
      final mappings = await mappingsFuture;
      if (mounted) {
        setState(() {
          _groups = groups;
          _categoryGroupMap = mappings;
          _groupsLoaded = true;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _groupsLoaded = true);
    }
  }

  Future<void> _loadData({bool forceRefresh = false}) async {
    final userScope = WalletCacheService.resolveCurrentUserScope();
    if (userScope != _activeUserScope) {
      _activeUserScope = userScope;
      _monthCache.clear();
      _categories = [];
      _isOffline = false;
      _lastUpdatedAt = null;
    }
    final reqSeq = ++_requestSeq;
    final targetDate = _selectedDate;
    final reqAccount = _selectedAccountId;
    final reqCurrency = _requestedCurrency;
    final key = '${userScope}_${reqCurrency}_${_monthKey(targetDate)}';
    final cached = !forceRefresh ? _monthCache[key] : null;

    if (cached != null) {
      setState(() {
        _categories = cached.categories;
        _displayCurrency = cached.baseCurrency;
        _hasUnconvertedCurrencies = cached.hasUnconverted;
        _unconvertedCurrencies = cached.unconvertedCurrencies;
        _isLoading = false;
        _errorMessage = null;
      });
    } else {
      setState(() {
        _categories = [];
        _isLoading = true;
        _errorMessage = null;
        _hasUnconvertedCurrencies = false;
        _unconvertedCurrencies = const [];
      });
    }

    unawaited(_summarySub?.cancel());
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
                reqAccount != _selectedAccountId ||
                reqCurrency != _requestedCurrency ||
                userScope != WalletCacheService.resolveCurrentUserScope()) {
              if (!completer.isCompleted) completer.complete();
              return;
            }

            final summary = state.data;
            if (summary != null) {
              final total = summary.totalExpenses;
              final items = <SpendingCategoryItem>[];
              for (final cat in summary.expensesByCategory) {
                if (cat.categoryId == 0) {
                  try {
                    final placeholder = SpendingCategoryItem(
                      id: '0',
                      categoryId: 0,
                      nameAr: cat.categoryNameAr,
                      nameEn: cat.categoryNameEn,
                      icon: Icons.receipt_long_rounded,
                      color: const Color(0xFF64748B),
                      amount: cat.total,
                      grossAmount: cat.grossTotal,
                      refundAmount: cat.refundTotal,
                      transactionCount: cat.count,
                      percentage: total > 0 ? (cat.total / total) * 100 : 0.0,
                    );
                    final loaded = !state.isOffline && !state.isCached
                        ? await _loadTransactionsForItem(
                            placeholder,
                            targetDate,
                          )
                        : placeholder;
                    if (!mounted || reqSeq != _requestSeq) {
                      if (!completer.isCompleted) completer.complete();
                      return;
                    }
                    final txRows = loaded.transactions
                        .where((tx) => !tx.isRefund && tx.amount > 0)
                        .toList();
                    if (txRows.isNotEmpty) {
                      for (int i = 0; i < txRows.length; i++) {
                        final tx = txRows[i];
                        final meta = CategoryIconHelper.getMeta(0, tx.title);
                        final pct = total > 0 ? (tx.amount / total) * 100 : 0.0;
                        items.add(
                          SpendingCategoryItem(
                            id: 'tx_${tx.transaction?.id ?? i}',
                            categoryId: 0,
                            nameAr: tx.title,
                            nameEn: tx.title,
                            emoji: '',
                            icon: meta.icon,
                            color: meta.color,
                            amount: tx.amount,
                            transactionCount: 1,
                            percentage: pct,
                            transactions: [tx],
                          ),
                        );
                      }
                      continue;
                    }
                  } catch (_) {}
                }

                final meta = CategoryIconHelper.getMeta(
                  cat.categoryId,
                  cat.categoryNameEn,
                );
                final pct = total > 0 ? (cat.total / total) * 100 : 0.0;

                items.add(
                  SpendingCategoryItem(
                    id: cat.categoryId.toString(),
                    categoryId: cat.categoryId,
                    nameAr: cat.categoryNameAr,
                    nameEn: cat.categoryNameEn,
                    emoji: '',
                    icon: meta.icon,
                    color: meta.color,
                    amount: cat.total,
                    grossAmount: cat.grossTotal,
                    refundAmount: cat.refundTotal,
                    transactionCount: cat.count,
                    percentage: pct,
                  ),
                );
              }

              _monthCache[key] = _MonthBreakdownSnapshot(
                categories: items,
                baseCurrency: summary.baseCurrency,
                hasUnconverted: summary.hasUnconvertedCurrencies,
                unconvertedCurrencies: summary.unconvertedCurrencies,
              );

              setState(() {
                _categories = items;
                _displayCurrency = summary.baseCurrency;
                _hasUnconvertedCurrencies = summary.hasUnconvertedCurrencies;
                _unconvertedCurrencies = summary.unconvertedCurrencies;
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
                if (cached == null && _categories.isEmpty) {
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
              if (cached == null && _categories.isEmpty) {
                _errorMessage = e.toString();
              }
            });
            if (!completer.isCompleted) completer.complete();
          },
          onDone: () {
            if (!completer.isCompleted) completer.complete();
          },
        );
    return completer.future;
  }

  @override
  void dispose() {
    SharedPrefs.currencyNotifier.removeListener(_onCurrencyChanged);
    _syncSubscription?.cancel();
    _groupsSubscription?.cancel();
    _summarySub?.cancel();
    SpendingBreakdownScreen.debugScrollController = null;
    _scrollController.dispose();
    super.dispose();
  }

  List<SpendingCategoryItem> get _displayItems {
    if (_groups.isEmpty) {
      final sorted = List<SpendingCategoryItem>.from(_categories)
        ..sort((a, b) => b.amount.compareTo(a.amount));
      return sorted;
    }

    final total = _totalSpent;
    final validGroupIds = _groups.map((g) => g.id).toSet();
    final result = <SpendingCategoryItem>[];

    for (final g in _groups) {
      final gCats = _categories.where((c) {
        if (c.categoryId == null || c.id.startsWith('tx_')) return false;
        return _categoryGroupMap[c.categoryId] == g.id;
      }).toList()
        ..sort((a, b) => b.amount.compareTo(a.amount));

      if (gCats.isEmpty) continue;

      final gAmount = gCats.fold<double>(0.0, (s, c) => s + c.amount);
      final gGross = gCats.fold<double>(
        0.0,
        (s, c) => s + (c.grossAmount ?? c.amount),
      );
      final gRefund = gCats.fold<double>(
        0.0,
        (s, c) => s + (c.refundAmount ?? 0.0),
      );
      final gTxCount = gCats.fold<int>(0, (s, c) => s + c.transactionCount);
      final gPct = total > 0 ? (gAmount / total) * 100 : 0.0;
      final icons = CategoriesManagementScreen.availableCategoryIcons;
      final gIcon = (g.iconIndex >= 0 && g.iconIndex < icons.length)
          ? icons[g.iconIndex]
          : Icons.folder_rounded;
      final gTx = gCats.expand((c) => c.transactions).toList();

      result.add(
        SpendingCategoryItem(
          id: 'group_${g.id}',
          nameAr: g.name,
          nameEn: g.name,
          emoji: '',
          icon: gIcon,
          color: Color(g.colorValue),
          amount: gAmount,
          grossAmount: gGross,
          refundAmount: gRefund > 0 ? gRefund : null,
          transactionCount: gTxCount,
          percentage: gPct,
          transactions: gTx,
          childCategories: gCats,
        ),
      );
    }

    // Standalone ungrouped categories and uncategorized individual transactions
    final ungroupedCats = _categories.where((c) {
      if (c.categoryId == null || c.id.startsWith('tx_')) return true;
      final mappedGroupId = _categoryGroupMap[c.categoryId];
      return mappedGroupId == null || !validGroupIds.contains(mappedGroupId);
    }).toList();

    result.addAll(ungroupedCats);
    result.sort((a, b) => b.amount.compareTo(a.amount));
    return result;
  }

  double get _totalSpent => _categories.fold(0.0, (s, c) => s + c.amount);

  bool get _canGoNext {
    final now = widget.nowOverride ?? DateTime.now();
    final maxDate = DateTime(now.year, now.month, 1);
    return _selectedDate.isBefore(maxDate);
  }

  bool get _canGoPrevious {
    final minDate = DateTime(2020, 1, 1);
    return _selectedDate.isAfter(minDate);
  }

  void _previousMonth() {
    if (!_canGoPrevious) return;
    HapticFeedback.selectionClick();
    setState(() {
      _selectedDate = DateTime(_selectedDate.year, _selectedDate.month - 1, 1);
    });
    _loadData();
  }

  void _nextMonth() {
    if (!_canGoNext) return;
    HapticFeedback.selectionClick();
    setState(() {
      _selectedDate = DateTime(_selectedDate.year, _selectedDate.month + 1, 1);
    });
    _loadData();
  }

  bool _isExcludedTag(String? tags) {
    if (tags == null || tags.isEmpty) return false;
    final lower = tags.toLowerCase();
    return _excludedTags.any(lower.contains);
  }

  Future<SpendingCategoryItem> _loadTransactionsForItem(
    SpendingCategoryItem item,
    DateTime targetDate,
  ) async {
    if (item.transactions.isNotEmpty) return item;

    final fromDate = DateTime(targetDate.year, targetDate.month, 1);
    final toDate = DateTime(
      targetDate.year,
      targetDate.month + 1,
      1,
    ).subtract(const Duration(milliseconds: 1));

    final isGroup = item.id.startsWith('group_');
    final singleCatId = !isGroup && item.categoryId != null && item.categoryId! > 0
        ? item.categoryId
        : null;

    final Set<int?> allowedCatIds;
    bool includeTransferFees = false;
    if (isGroup) {
      final groupId = item.id.substring('group_'.length);
      if (groupId == 'ungrouped') {
        final validGroupIds = _groups.map((g) => g.id).toSet();
        final ungrouped = _categories.where((c) {
          if (c.categoryId == null) return true;
          final mapped = _categoryGroupMap[c.categoryId];
          return mapped == null || !validGroupIds.contains(mapped);
        });
        allowedCatIds = ungrouped.map((c) => c.categoryId).toSet();
        includeTransferFees = allowedCatIds.contains(-1);
      } else {
        allowedCatIds = _categories
            .where((c) => c.categoryId != null && _categoryGroupMap[c.categoryId] == groupId)
            .map((c) => c.categoryId)
            .toSet();
      }
    } else if (item.categoryId == -1) {
      allowedCatIds = const {};
      includeTransferFees = true;
    } else if (item.categoryId == 0) {
      allowedCatIds = {null, 0};
    } else {
      allowedCatIds = {item.categoryId};
    }

    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final collected = <WalletTransaction>[];
    int page = 1;
    int totalPages = 1;
    do {
      final res = await _walletRepository.getTransactions(
        page: page,
        pageSize: 50,
        categoryId: singleCatId,
        accountId: _selectedAccountId,
        fromDate: fromDate,
        toDate: toDate,
      );
      collected.addAll(res.transactions);
      totalPages = res.totalPages;
      page++;
    } while (page <= totalPages);

    double round2(double v) => (v * 100).roundToDouble() / 100;

    final mappedTx = <CategoryTransactionItem>[];
    double grossSum = 0.0;
    double refundSum = 0.0;

    for (final t in collected) {
      if (_isExcludedTag(t.tags)) continue;
      final typeLower = t.type.toLowerCase();
      final isTransfer = typeLower == 'transfer';
      final isExpense = typeLower == 'withdrawal' || typeLower == 'expense';
      final isDeposit = typeLower == 'deposit' || typeLower == 'income';

      bool matchesCategory(WalletTransaction tx) {
        if (!isGroup && singleCatId != null) return tx.categoryId == singleCatId;
        if (isGroup) {
          return allowedCatIds.contains(tx.categoryId) ||
              (tx.categoryId == null && allowedCatIds.contains(0));
        }
        if (item.categoryId == 0) {
          return tx.categoryId == null || tx.categoryId == 0;
        }
        return false;
      }

      if (isTransfer) {
        final fee = t.transferFee;
        if (!includeTransferFees || fee <= 0) continue;
        if (_selectedAccountId != null && t.accountId != _selectedAccountId) {
          continue;
        }
        final rawRate = t.exchangeRate ?? 0.0;
        final isForeign = t.currency.toUpperCase() != 'EGP';
        if (isForeign && rawRate <= 0) continue;
        final feeRate = isForeign ? rawRate : 1.0;
        final feeInBase = round2(fee * feeRate);
        grossSum = round2(grossSum + feeInBase);
        final dateStr = DateFormat('MMM dd').format(t.transactionDate);
        mappedTx.add(
          CategoryTransactionItem(
            title: t.title,
            subtitle: dateStr,
            amount: feeInBase,
            date: t.transactionDate,
            transaction: t,
          ),
        );
        continue;
      }

      final isRefundDeposit = isDeposit && hasExactTag(t.tags, 'refund');
      if (!isExpense && !isRefundDeposit) continue;
      if (!matchesCategory(t)) continue;

      final rawRate = t.exchangeRate ?? 0.0;
      final isForeign = t.currency.toUpperCase() != 'EGP';
      if (isForeign && rawRate <= 0) continue;
      final rate = isForeign ? rawRate : 1.0;

      final dateStr = DateFormat('MMM dd').format(t.transactionDate);
      final accountPart = (t.accountName != null && t.accountName!.isNotEmpty)
          ? ' · ${t.accountName}'
          : '';
      final desc = (t.description != null && t.description!.isNotEmpty)
          ? ' · ${t.description}'
          : '';

      if (isRefundDeposit) {
        final refundInBase = round2(t.amount * rate);
        refundSum = round2(refundSum + refundInBase);
        final refundPrefix = isAr ? 'مرتجع' : 'Refund';
        mappedTx.add(
          CategoryTransactionItem(
            title: t.title,
            subtitle: '$refundPrefix · $dateStr$accountPart$desc',
            amount: -refundInBase,
            date: t.transactionDate,
            transaction: t,
            isRefund: true,
          ),
        );
      } else {
        final baseAmount = round2((t.amount + math.max(0.0, t.transferFee)) * rate);
        grossSum = round2(grossSum + baseAmount);
        mappedTx.add(
          CategoryTransactionItem(
            title: t.title,
            subtitle: '$dateStr$accountPart$desc',
            amount: baseAmount,
            date: t.transactionDate,
            transaction: t,
          ),
        );
      }
    }

    final netSum = math.max(0.0, round2(grossSum - refundSum));
    return item.copyWith(
      transactions: mappedTx,
      grossAmount: grossSum > 0 ? grossSum : item.grossAmount,
      refundAmount: refundSum > 0 ? refundSum : item.refundAmount,
      amount: mappedTx.isNotEmpty ? netSum : item.amount,
      transactionCount: mappedTx.isNotEmpty ? mappedTx.length : item.transactionCount,
    );
  }

  Future<void> _openCategoryDetail(SpendingCategoryItem category) async {
    HapticFeedback.selectionClick();
    final targetDate = _selectedDate;
    SpendingCategoryItem itemWithTx = category;
    try {
      itemWithTx = await _loadTransactionsForItem(category, targetDate);
    } catch (_) {}

    if (!mounted) return;

    Future<SpendingCategoryItem> reloadItem() async {
      await _loadData(forceRefresh: true);
      final freshMatch = _displayItems
          .where((i) => i.id == category.id)
          .firstOrNull ??
          category;
      return _loadTransactionsForItem(
        freshMatch.copyWith(transactions: const []),
        targetDate,
      );
    }

    final accountLabel = _selectedAccountId == null
        ? context.l10n.allAccounts4
        : (_selectedAccountName ?? context.l10n.allAccounts4);

    if (Platform.isAndroid) {
      // Android: full page route without modal sheet
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => CategoryTransactionsScreen(
            category: itemWithTx,
            currency: _displayCurrency,
            date: targetDate,
            accountLabel: accountLabel,
            onEditTransaction: widget.onEditTransaction,
            reloadItem: reloadItem,
          ),
        ),
      );
    } else {
      // iOS: GlassModalSheet matching edit category logic (opens half first, draggable to full)
      SpendingBreakdownScreen.openCategorySheet(
        context: context,
        category: itemWithTx,
        date: targetDate,
        currency: _displayCurrency,
        accountLabel: accountLabel,
        onEditTransaction: widget.onEditTransaction,
        reloadItem: reloadItem,
      );
    }
  }

  String _formatAmount(double amount) {
    return '$_displayCurrency ${MoneyFormatter.format(amount)}';
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isIOS = Platform.isIOS;
    final monthFormat = DateFormat('MMMM yyyy', context.l10n.enUs);
    final monthStr = monthFormat.format(_selectedDate);

    // Warm Apple System Grouped Background in Light Mode (#F2F2F7), True Obsidian in Dark Mode
    final bgScaffold = isDarkMode
        ? const Color(0xFF000000)
        : const Color(0xFFF2F2F7);
    final cardBg = isDarkMode ? const Color(0xFF141418) : Colors.white;
    final textPrimary = isDarkMode ? Colors.white : const Color(0xFF111827);
    final textSecondary = isDarkMode
        ? Colors.grey[400]
        : const Color(0xFF6B7280);

    return Scaffold(
      backgroundColor: bgScaffold,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            // Unified Full-Page Scroll View (Whole page scrolls together with the Pie Chart)
            CustomScrollView(
              controller: _scrollController,
              physics: isIOS
                  ? const BouncingScrollPhysics(
                      parent: AlwaysScrollableScrollPhysics(),
                    )
                  : const ClampingScrollPhysics(),
              slivers: [
                // 1. Pinned Sliver App Bar (Header stays cleanly pinned so back button is always accessible)
                SliverAppBar(
                  pinned: true,
                  floating: false,
                  elevation: 0,
                  scrolledUnderElevation: 0,
                  backgroundColor: bgScaffold,
                  leadingWidth: 70,
                  leading: Center(
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(start: 16),
                      child: _buildCircleGlassButton(
                        context: context,
                        icon: appBackIcon(isIOS: isIOS, isRtl: isAr),
                        onPressed: () => Navigator.maybePop(context),
                        isDarkMode: isDarkMode,
                        isIOS: isIOS,
                      ),
                    ),
                  ),
                  title: Text(
                    context.l10n.spendingBreakdown,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                      color: textPrimary,
                    ),
                  ),
                  centerTitle: true,
                  actions: [
                    Center(
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(end: 16),
                        child: _buildAccountMenuAction(
                          context: context,
                          isDarkMode: isDarkMode,
                          isIOS: isIOS,
                        ),
                      ),
                    ),
                  ],
                ),

                // 2. Account Selector Subheader
                SliverToBoxAdapter(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 2, bottom: 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _selectedAccountId == null
                                ? context.l10n.allAccounts4
                                : (_selectedAccountName ?? context.l10n.allAccounts4),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: textSecondary,
                            ),
                          ),
                          Text(
                            isAr ? 'الشهر كاملًا' : 'Full month',
                            style: TextStyle(fontSize: 11, color: textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                if (_isOffline)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: Container(
                        key: const ValueKey('spending_breakdown_offline_banner'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.amber.withValues(
                            alpha: isDarkMode ? 0.14 : 0.12,
                          ),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Colors.amber.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Text(
                          OfflineSessionService.formatOfflineBanner(
                            isAr: isAr,
                            lastUpdatedAt: _lastUpdatedAt,
                            isPartial: _hasUnconvertedCurrencies,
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

                if (_hasUnconvertedCurrencies)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.info_outline_rounded,
                              size: 18,
                              color: Color(0xFFD97706),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                isAr
                                    ? 'تعذّر تحويل عملات (${_unconvertedCurrencies.join('، ')}) لغياب سعر الصرف؛ مستبعدة من الإجمالي.'
                                    : 'Expenses in ${_unconvertedCurrencies.join(', ')} lack exchange rates and are excluded from totals.',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: isDarkMode
                                      ? const Color(0xFFFCD34D)
                                      : const Color(0xFF92400E),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                // 3. Main Donut Chart (Scrolls naturally with the rest of the page!)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Center(
                      child: SizedBox(
                        width: 220,
                        height: 220,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 280),
                              switchInCurve: Curves.easeOutCubic,
                              switchOutCurve: Curves.easeInCubic,
                              transitionBuilder: (child, animation) {
                                return FadeTransition(
                                  opacity: animation,
                                  child: ScaleTransition(
                                    scale: Tween<double>(
                                      begin: 0.94,
                                      end: 1.0,
                                    ).animate(animation),
                                    child: child,
                                  ),
                                );
                              },
                              child: !_groupsLoaded && _categories.isNotEmpty
                                  ? const SizedBox(
                                      width: 220,
                                      height: 220,
                                      child: Center(
                                        child: CircularProgressIndicator.adaptive(),
                                      ),
                                    )
                                  : CustomPaint(
                                      key: ValueKey<int>(_displayItems.length),
                                      size: const Size(220, 220),
                                      painter: _SpendingDonutChartPainter(
                                        categories: _displayItems,
                                        strokeWidth: 32,
                                        isDarkMode: isDarkMode,
                                      ),
                                    ),
                            ),
                            Container(
                              width: 140,
                              height: 140,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: cardBg,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(
                                      alpha: isDarkMode ? 0.3 : 0.04,
                                    ),
                                    blurRadius: 10,
                                  ),
                                ],
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    _formatAmount(_totalSpent),
                                    style: TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -0.5,
                                      color: textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    context.l10n.totalSpent,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                const SliverToBoxAdapter(child: SizedBox(height: 16)),

                // 4. Individual Rounded Cards per Group / Category / Transaction
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
                  sliver: SliverToBoxAdapter(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 280),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, animation) {
                        return FadeTransition(opacity: animation, child: child);
                      },
                      child: KeyedSubtree(
                        key: const ValueKey('breakdown-content'),
                        child: (_isLoading && _categories.isEmpty) ||
                                (!_groupsLoaded && _categories.isNotEmpty)
                            ? Container(
                                decoration: BoxDecoration(
                                  color: cardBg,
                                  borderRadius: BorderRadius.circular(24),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 48,
                                ),
                                child: const Center(
                                  child: CircularProgressIndicator.adaptive(),
                                ),
                              )
                            : (_errorMessage != null && _categories.isEmpty)
                            ? Container(
                                decoration: BoxDecoration(
                                  color: cardBg,
                                  borderRadius: BorderRadius.circular(24),
                                ),
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  36,
                                  20,
                                  44,
                                ),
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
                                          ? 'تعذّر تحميل توزيع المصروفات'
                                          : 'Failed to load spending breakdown',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    TextButton(
                                      onPressed: () =>
                                          _loadData(forceRefresh: true),
                                      child: Text(
                                        isAr ? 'إعادة المحاولة' : 'Retry',
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : _displayItems.isEmpty
                            ? Container(
                                key: const ValueKey('spending_breakdown_empty_state'),
                                decoration: BoxDecoration(
                                  color: cardBg,
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(
                                    color: isDarkMode
                                        ? Colors.white.withValues(alpha: 0.08)
                                        : const Color(0xFFE5E7EB),
                                  ),
                                ),
                                padding: const EdgeInsets.fromLTRB(
                                  24,
                                  36,
                                  24,
                                  42,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 64,
                                      height: 64,
                                      decoration: BoxDecoration(
                                        color: isDarkMode
                                            ? Colors.white.withValues(alpha: 0.07)
                                            : const Color(0xFFF3F4F6),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        Icons.receipt_long_outlined,
                                        size: 28,
                                        color: textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 18),
                                    Text(
                                      isAr
                                          ? 'لا توجد مصروفات مسجلة'
                                          : 'No expenses recorded',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                        color: textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 7),
                                    Text(
                                      isAr
                                          ? 'جرّب اختيار شهر أو حساب آخر لعرض توزيع المصروفات.'
                                          : 'Choose another month or account to see spending here.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 13,
                                        height: 1.45,
                                        color: textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : Column(
                                children: [
                                  for (final item in _displayItems)
                                    _buildHybridItemCard(
                                      item: item,
                                      cardBg: cardBg,
                                      textPrimary: textPrimary,
                                      textSecondary: textSecondary,
                                      isDarkMode: isDarkMode,
                                      isAr: isAr,
                                    ),
                                  const SizedBox(height: 6),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                    child: Text(
                                      isAr
                                          ? 'اضغط على المجموعة لفتحها. اضغط على الفئة لعرض معاملاتها.'
                                          : 'Tap a group to open it. Tap a category to see its transactions.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w500,
                                        color: textSecondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ),
                ),

                // Space for floating month selector when scrolled to bottom
                SliverToBoxAdapter(
                  child: SizedBox(
                    height:
                        (MediaQuery.of(context).padding.bottom > 0
                            ? MediaQuery.of(context).padding.bottom + 16
                            : 32) +
                        64,
                  ),
                ),
              ],
            ),

            // 5. Floating Bottom Month Selector (Buttons spaced out across width: [<] [October 2026] [>])
            Positioned(
              left: 29,
              right: 29,
              bottom:
                  (MediaQuery.of(context).padding.bottom > 0
                      ? MediaQuery.of(context).padding.bottom
                      : 24) -
                  4,
              child: _buildMonthSelector(
                context: context,
                isDarkMode: isDarkMode,
                isAr: isAr,
                isIOS: isIOS,
                monthStr: monthStr,
                textPrimary: textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHybridItemCard({
    required SpendingCategoryItem item,
    required Color cardBg,
    required Color textPrimary,
    required Color? textSecondary,
    required bool isDarkMode,
    required bool isAr,
  }) {
    final isGroup = item.isGroup;
    final isExpanded = isGroup && _expandedGroupIds.contains(item.id);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDarkMode ? 0.30 : 0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
        border: Border.all(
          color: isDarkMode ? const Color(0xFF27272A) : const Color(0xFFE2E8F0),
          width: 0.8,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  if (isGroup) {
                    HapticFeedback.selectionClick();
                    setState(() {
                      if (isExpanded) {
                        _expandedGroupIds.remove(item.id);
                      } else {
                        _expandedGroupIds.add(item.id);
                      }
                    });
                  } else if (item.id.startsWith('tx_') &&
                      item.transactions.isNotEmpty &&
                      item.transactions.first.transaction != null &&
                      widget.onEditTransaction != null) {
                    HapticFeedback.selectionClick();
                    widget.onEditTransaction!(
                      item.transactions.first.transaction!,
                    );
                  } else {
                    _openCategoryDetail(item);
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: item.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Icon(
                        item.icon,
                        size: 20,
                        color: isDarkMode
                            ? const Color(0xFFD4D4D8)
                            : const Color(0xFF3F3F46),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.localizedName(isAr),
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isGroup
                                  ? (isAr
                                        ? '${item.childCategories.length} تصنيفات · ${item.percentage.toInt()}%'
                                        : '${item.childCategories.length} categories · ${item.percentage.toInt()}%')
                                  : (isAr
                                        ? '${item.transactionCount} معاملة · ${item.percentage.toInt()}%'
                                        : '${item.transactionCount} transactions · ${item.percentage.toInt()}%'),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        _formatAmount(item.amount),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                          color: textPrimary,
                        ),
                      ),
                      if (isGroup) ...[
                        const SizedBox(width: 8),
                        Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isDarkMode
                                ? Colors.white.withValues(alpha: 0.08)
                                : const Color(0xFFF3F4F6),
                          ),
                          child: AnimatedRotation(
                            turns: isExpanded ? 0.5 : 0.0,
                            duration: const Duration(milliseconds: 220),
                            child: Icon(
                              CupertinoIcons.chevron_down,
                              size: 13,
                              color: isDarkMode
                                  ? Colors.white70
                                  : const Color(0xFF374151),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            if (isExpanded)
              Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: 38,
                  end: 16,
                  bottom: 10,
                ),
                child: Column(
                  children: [
                    for (final child in item.childCategories)
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => _openCategoryDetail(child),
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 9,
                              horizontal: 6,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  child.icon,
                                  size: 18,
                                  color: isDarkMode
                                      ? const Color(0xFFA1A1AA)
                                      : const Color(0xFF52525B),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        child.localizedName(isAr),
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: textPrimary,
                                        ),
                                      ),
                                      Text(
                                        isAr
                                            ? '${child.transactionCount} معاملة · ${child.percentage.toInt()}%'
                                            : '${child.transactionCount} transactions · ${child.percentage.toInt()}%',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  _formatAmount(child.amount),
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: textPrimary,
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
          ],
        ),
      ),
    );
  }

  void _selectAccount(int? accountId, String? accountName) {
    if (_selectedAccountId == accountId) return;
    HapticFeedback.selectionClick();
    setState(() {
      _selectedAccountId = accountId;
      _selectedAccountName = accountName;
      _expandedGroupIds.clear();
    });
    _loadData();
  }

  Widget _buildAccountMenuAction({
    required BuildContext context,
    required bool isDarkMode,
    required bool isIOS,
  }) {
    if (!isIOS) {
      return _buildCircleGlassButton(
        context: context,
        icon: Icons.more_horiz_rounded,
        onPressed: () {
          HapticFeedback.selectionClick();
          _showAndroidAccountPickerSheet(isDarkMode);
        },
        isDarkMode: isDarkMode,
        isIOS: isIOS,
      );
    }

    final actions = <IosContextMenuItem>[
      IosContextMenuAction(
        id: 'acc_all',
        title: context.l10n.allAccounts4,
        iconSystemName: 'creditcard',
        icon: CupertinoIcons.creditcard,
        showTrailingCheckmark: _selectedAccountId == null,
      ),
      for (final acc in _accounts)
        IosContextMenuAction(
          id: 'acc_${acc.id}',
          title: acc.name,
          iconSystemName: 'wallet.pass',
          icon: CupertinoIcons.creditcard,
          showTrailingCheckmark: _selectedAccountId == int.tryParse(acc.id),
        ),
    ];

    return IosSingleTapContextMenu(
      actions: actions,
      onSelected: (id) {
        if (id == 'acc_all') {
          _selectAccount(null, null);
        } else if (id.startsWith('acc_')) {
          final rawId = id.substring(4);
          final parsed = int.tryParse(rawId);
          final acc = _accounts.where((a) => a.id == rawId).firstOrNull;
          _selectAccount(parsed, acc?.name);
        }
      },
      child: _buildCircleGlassButton(
        context: context,
        icon: CupertinoIcons.ellipsis,
        onPressed: () {},
        isDarkMode: isDarkMode,
        isIOS: isIOS,
      ),
    );
  }

  void _showAndroidAccountPickerSheet(bool isDarkMode) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: isDarkMode ? const Color(0xFF18181B) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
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
                  title: Text(context.l10n.allAccounts4),
                  trailing: _selectedAccountId == null
                      ? const Icon(Icons.check, color: Color(0xFF34C759))
                      : null,
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    _selectAccount(null, null);
                  },
                ),
                for (final acc in _accounts)
                  ListTile(
                    leading: Icon(
                      Icons.credit_card_rounded,
                      color: isDarkMode ? Colors.white70 : Colors.black87,
                    ),
                    title: Text(acc.name),
                    trailing: _selectedAccountId == int.tryParse(acc.id)
                        ? const Icon(Icons.check, color: Color(0xFF34C759))
                        : null,
                    onTap: () {
                      Navigator.pop(sheetCtx);
                      _selectAccount(int.tryParse(acc.id), acc.name);
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  // Liquid Glass Button Builder for Circular Controls
  Widget _buildCircleGlassButton({
    required BuildContext context,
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
        onTap: () {
          HapticFeedback.selectionClick();
          onPressed();
        },
        icon: Icon(
          icon,
          size: 20,
          color: isDarkMode ? Colors.white : const Color(0xFF18181B),
        ),
      );
    }

    // Android Material 3 Button
    return Material(
      color: isDarkMode ? const Color(0xFF1E1E24) : Colors.white,
      shape: const CircleBorder(),
      elevation: 2,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onPressed();
        },
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(
            icon,
            size: 22,
            color: isDarkMode ? Colors.white : const Color(0xFF18181B),
          ),
        ),
      ),
    );
  }

  // Floating Month Selector with 3 Spaced Elements: [<] at left, [October 2026] in center, [>] at right
  // Uses authentic neo_cupertino iOS 26 AdaptiveLiquidGlassLayer (Glass Union)
  Widget _buildMonthSelector({
    required BuildContext context,
    required bool isDarkMode,
    required bool isAr,
    required bool isIOS,
    required String monthStr,
    required Color textPrimary,
  }) {
    final canPrev = _canGoPrevious;
    final canNext = _canGoNext;

    final leftIcon = appStepperIcon(isIOS: isIOS, isRtl: isAr, forward: false);
    final rightIcon = appStepperIcon(isIOS: isIOS, isRtl: isAr, forward: true);

    final activeColor = isDarkMode ? Colors.white : const Color(0xFF000000);
    final disabledColor = isDarkMode
        ? const Color(0xFF636366)
        : const Color(0xFF8E8E93);

    final leftColor = canPrev ? activeColor : disabledColor;
    final rightColor = canNext ? activeColor : disabledColor;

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

      // Authentic neo_cupertino iOS 26 Glass Union via AdaptiveLiquidGlassLayer
      return AdaptiveLiquidGlassLayer(
        clipExpansion: const EdgeInsets.all(12),
        settings: glassSettings,
        quality: GlassQuality.premium,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Left Circle Glass Button (<) - 52x52 with large bold iOS chevron
            GlassButton(
              width: 52,
              height: 52,
              shape: const LiquidOval(),
              enabled: canPrev,
              onTap: canPrev ? _previousMonth : () {},
              iconSize: 26,
              iconColor: leftColor,
              icon: Icon(leftIcon, size: 26, color: leftColor),
            ),

            // Center Capsule Glass Button for Dates (October 2026) - Wider comfortable capsule
            Flexible(
              child: GlassButton.custom(
                height: 52,
                shape: const LiquidRoundedRectangle(borderRadius: 26),
                onTap: () {
                  HapticFeedback.selectionClick();
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 42),
                  child: Text(
                    monthStr,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                      color: activeColor,
                    ),
                  ),
                ),
              ),
            ),

            // Right Circle Glass Button (>) - 52x52 with large bold iOS chevron
            GlassButton(
              width: 52,
              height: 52,
              shape: const LiquidOval(),
              enabled: canNext,
              onTap: canNext ? _nextMonth : () {},
              iconSize: 26,
              iconColor: rightColor,
              icon: Icon(rightIcon, size: 26, color: rightColor),
            ),
          ],
        ),
      );
    }

    // Android Material 3 Surface Pill Row
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Material(
          color: isDarkMode ? const Color(0xFF222228) : Colors.white,
          shape: const CircleBorder(),
          elevation: 4,
          child: SizedBox(
            width: 52,
            height: 52,
            child: IconButton(
              icon: Icon(leftIcon, size: 26, color: leftColor),
              onPressed: canPrev ? _previousMonth : null,
              splashRadius: 26,
            ),
          ),
        ),
        Flexible(
          child: Material(
            color: isDarkMode ? const Color(0xFF222228) : Colors.white,
            borderRadius: BorderRadius.circular(26),
            elevation: 4,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
              child: Text(
                monthStr,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: activeColor,
                ),
              ),
            ),
          ),
        ),
        Material(
          color: isDarkMode ? const Color(0xFF222228) : Colors.white,
          shape: const CircleBorder(),
          elevation: 4,
          child: SizedBox(
            width: 52,
            height: 52,
            child: IconButton(
              icon: Icon(rightIcon, size: 26, color: rightColor),
              onPressed: canNext ? _nextMonth : null,
              splashRadius: 26,
            ),
          ),
        ),
      ],
    );
  }
}
//#endregion

//#region Custom Donut Chart Painter
class _SpendingDonutChartPainter extends CustomPainter {
  final List<SpendingCategoryItem> categories;
  final double strokeWidth;
  final bool isDarkMode;

  _SpendingDonutChartPainter({
    required this.categories,
    required this.strokeWidth,
    required this.isDarkMode,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;
    final total = categories.fold<double>(0.0, (s, c) => s + c.amount);

    if (total <= 0 || categories.isEmpty) {
      final trackPaint = Paint()
        ..color = (isDarkMode
            ? const Color(0xFF27272A)
            : const Color(0xFFE2E8F0))
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth;
      canvas.drawCircle(center, radius, trackPaint);
      return;
    }

    const startAngleBase = -math.pi / 2;
    double currentAngle = startAngleBase;

    for (int i = 0; i < categories.length; i++) {
      final item = categories[i];
      if (item.amount <= 0) continue;
      final sweepAngle = (item.amount / total) * 2 * math.pi;
      final actualSweep = sweepAngle;
      final actualStart = currentAngle;

      final paint = Paint()
        ..color = item.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        actualStart,
        actualSweep,
        false,
        paint,
      );

      currentAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(covariant _SpendingDonutChartPainter oldDelegate) {
    return oldDelegate.categories != categories ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.isDarkMode != isDarkMode;
  }
}
//#endregion

//#region Category Transactions Screen (Android Full Page Route)
class CategoryTransactionsScreen extends StatelessWidget {
  final SpendingCategoryItem category;
  final String currency;
  final DateTime date;
  final String? accountLabel;
  final ValueChanged<WalletTransaction>? onEditTransaction;
  final Future<SpendingCategoryItem> Function()? reloadItem;

  const CategoryTransactionsScreen({
    super.key,
    required this.category,
    this.currency = 'EGP',
    required this.date,
    this.accountLabel,
    this.onEditTransaction,
    this.reloadItem,
  });

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final bgScaffold = isDarkMode
        ? const Color(0xFF0F0F12)
        : const Color(0xFFF8FAFC);

    return Scaffold(
      backgroundColor: bgScaffold,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: AppGlassBackButton(
          onPressed: () => Navigator.maybePop(context),
        ),
      ),
      body: SafeArea(
        child: _CategoryTransactionsContent(
          category: category,
          currency: currency,
          date: date,
          accountLabel: accountLabel,
          isModal: false,
          onEditTransaction: onEditTransaction,
          reloadItem: reloadItem,
        ),
      ),
    );
  }
}
//#endregion

//#region Reusable Category Transactions Content
class _CategoryTransactionsContent extends StatefulWidget {
  final SpendingCategoryItem category;
  final String currency;
  final DateTime date;
  final String? accountLabel;
  final bool isModal;
  final ValueChanged<WalletTransaction>? onEditTransaction;
  final Future<SpendingCategoryItem> Function()? reloadItem;

  const _CategoryTransactionsContent({
    required this.category,
    required this.currency,
    required this.date,
    this.accountLabel,
    required this.isModal,
    this.onEditTransaction,
    this.reloadItem,
  });

  @override
  State<_CategoryTransactionsContent> createState() =>
      _CategoryTransactionsContentState();
}

class _CategoryTransactionsContentState
    extends State<_CategoryTransactionsContent> {
  late SpendingCategoryItem _category = widget.category;
  StreamSubscription<void>? _syncSubscription;

  @override
  void initState() {
    super.initState();
    _syncSubscription = WalletDataSyncService.onDataChanged.listen((_) {
      _refreshCategory();
    });
  }

  Future<void> _refreshCategory() async {
    if (widget.reloadItem == null || !mounted) return;
    try {
      final updated = await widget.reloadItem!();
      if (mounted) {
        setState(() => _category = updated);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _syncSubscription?.cancel();
    super.dispose();
  }

  String _formatAmount(double amount) {
    return '${widget.currency} ${MoneyFormatter.format(amount)}';
  }

  @override
  Widget build(BuildContext context) {
    final category = _category;
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isIOS = Platform.isIOS;
    final monthFormat = DateFormat('MMMM yyyy', context.l10n.enUs);
    final monthStr = monthFormat.format(widget.date);

    final textPrimary = isDarkMode ? Colors.white : const Color(0xFF111827);
    final textSecondary = isDarkMode
        ? Colors.grey[400]
        : const Color(0xFF6B7280);

    return CustomScrollView(
      physics: isIOS
          ? const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics())
          : const ClampingScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            children: [
              SizedBox(height: widget.isModal ? 12 : 8),

              // Subheader: 🕒 December 2026 · Microbus
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.access_time_rounded,
                    size: 13,
                    color: textSecondary,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    (widget.accountLabel != null &&
                            widget.accountLabel!.isNotEmpty)
                        ? '$monthStr · ${widget.accountLabel}'
                        : monthStr,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: textSecondary,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // Category Icon Badge (soft pastel rounded square matching reference)
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: category.color.withValues(
                    alpha: isDarkMode ? 0.18 : 0.12,
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Center(
                  child: Icon(category.icon, size: 26, color: category.color),
                ),
              ),

              const SizedBox(height: 10),

              // Category Name
              Text(
                category.localizedName(isAr),
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: textSecondary,
                ),
              ),

              const SizedBox(height: 4),

              // Large Bold Amount
              Text(
                _formatAmount(category.amount),
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.6,
                  color: textPrimary,
                ),
              ),

              const SizedBox(height: 4),

              // Transaction Count Subtitle
              Text(
                isAr
                    ? '${category.transactionCount} معاملة'
                    : '${category.transactionCount} transactions',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: textSecondary,
                ),
              ),

              if ((category.refundAmount ?? 0) > 0) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    isAr
                        ? 'مصروفات ${_formatAmount(category.grossAmount ?? (category.amount + category.refundAmount!))} − مرتجعات ${_formatAmount(category.refundAmount!)} = الصافي ${_formatAmount(category.amount)}'
                        : 'Expenses ${_formatAmount(category.grossAmount ?? (category.amount + category.refundAmount!))} − Refunds ${_formatAmount(category.refundAmount!)} = Net ${_formatAmount(category.amount)}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF059669),
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 20),
            ],
          ),
        ),

        // Rounded Transaction List Inset Card
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverToBoxAdapter(
            child: Container(
              decoration: BoxDecoration(
                color: isDarkMode ? const Color(0xFF1C1C22) : Colors.white,
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: isDarkMode ? 0.30 : 0.04,
                    ),
                    blurRadius: 14,
                    offset: const Offset(0, 3),
                  ),
                ],
                border: Border.all(
                  color: isDarkMode
                      ? const Color(0xFF2C2C34)
                      : const Color(0xFFF1F5F9),
                  width: 1,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: EdgeInsets.zero,
                  itemCount: category.transactions.length,
                  separatorBuilder: (context, index) => Divider(
                    height: 1,
                    thickness: 0.5,
                    color: (isDarkMode ? Colors.white : Colors.black)
                        .withValues(alpha: 0.06),
                  ),
                  itemBuilder: (context, index) {
                    final tx = category.transactions[index];
                    return Material(
                      color: Colors.transparent,
                      child: InkWell(
                        splashFactory: isIOS ? NoSplash.splashFactory : null,
                        splashColor: isIOS ? Colors.transparent : null,
                        highlightColor: isIOS
                            ? (isDarkMode ? Colors.white : Colors.black)
                                  .withValues(alpha: 0.05)
                            : null,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          final transaction = tx.transaction;
                          if (transaction != null) {
                            widget.onEditTransaction?.call(transaction);
                          }
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      tx.title,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      tx.subtitle,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                        color: textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    tx.isRefund || tx.amount < 0
                                        ? '-${_formatAmount(tx.amount.abs())}'
                                        : _formatAmount(tx.amount),
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.2,
                                      color: (tx.isRefund || tx.amount < 0)
                                          ? const Color(0xFF10B981)
                                          : textPrimary,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Icon(
                                    appForwardIcon(isIOS: isIOS, isRtl: isAr),
                                    size: 16,
                                    color: textSecondary?.withValues(
                                      alpha: 0.7,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),

        const SliverToBoxAdapter(child: SizedBox(height: 40)),
      ],
    );
  }
}
//#endregion
