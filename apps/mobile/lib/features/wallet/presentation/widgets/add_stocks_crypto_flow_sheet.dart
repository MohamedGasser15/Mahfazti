import 'dart:async';
import 'dart:io' show Platform;
import 'dart:ui' as ui;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:my_wallet/core/widgets/app_adaptive_text_field.dart';
import 'package:my_wallet/core/widgets/app_adaptive_search_field.dart';
import 'package:intl/intl.dart';
import 'package:neo_cupertino/neo_cupertino.dart';
import 'package:my_wallet/core/constants/app_constants.dart';
import 'package:my_wallet/core/services/message_service.dart';
import 'package:my_wallet/core/utils/money_formatter.dart';
import 'package:my_wallet/core/widgets/app_back_button.dart';
import 'package:my_wallet/features/wallet/data/models/portfolio_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/account_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/portfolio_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/home_tab.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';

class AddStocksCryptoFlowSheet extends StatefulWidget {
  final String userCurrency;
  final int? initialPortfolioId;
  final PortfolioPositionModel? initialPosition;
  final bool inGlassSheet;

  const AddStocksCryptoFlowSheet({
    super.key,
    this.userCurrency = 'EGP',
    this.initialPortfolioId,
    this.initialPosition,
    this.inGlassSheet = false,
  });

  @override
  State<AddStocksCryptoFlowSheet> createState() =>
      _AddStocksCryptoFlowSheetState();
}

class _AddStocksCryptoFlowSheetState extends State<AddStocksCryptoFlowSheet> {
  static const _lightPageBg = Color(0xFFF8F8FA);
  static const _darkPageBg = Color(0xFF09090B);
  static const _darkCardBg = Color(0xFF141418);

  final PortfolioRepository _repo = PortfolioRepository();
  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();
  Timer? _debounce;

  int _step = 0; // 0: Search, 1: Add Holding Form, 2: Held At Picker
  bool _searching = false;
  int _searchSeq = 0;
  List<MarketAssetSearchItem> _results = [];
  List<MarketAssetSearchItem> _popularResults = [];
  final Map<String, MarketAssetSearchItem> _knownPool = {};
  MarketAssetSearchItem? _selectedAsset;

  List<PortfolioSummaryModel> _portfolios = [];
  List<AccountItem> _liquidAccounts = [];
  PortfolioSummaryModel? _selectedPortfolio;

  // Entry form state
  String _entryMode = 'current_value'; // current_value | quantity_price
  String _settlementMode = 'already_owned'; // already_owned | liquid_account | portfolio_cash
  AccountItem? _selectedFundingAcc;
  DateTime _txDate = DateTime.now();

  final _worthCtrl = TextEditingController();
  final _worthFocus = FocusNode();
  final _qtyCtrl = TextEditingController();
  final _qtyFocus = FocusNode();
  final _unitPriceCtrl = TextEditingController();
  final _feeCtrl = TextEditingController(text: '0');
  final _upDownCtrl = TextEditingController();
  final _fxCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  bool? _isUp;
  bool _submitting = false;
  bool _loadingFx = false;
  int _fxRequestToken = 0;

  // Step 3: Where do you hold it? (New portfolio inline page)
  String? _newPortBroker;
  String _newPortCurrency = 'EGP';
  final _newPortNameCtrl = TextEditingController();
  final _newPortScrollCtrl = ScrollController();
  bool _creatingPortfolio = false;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
    if (widget.initialPosition != null) {
      final pos = widget.initialPosition!;
      _entryMode = 'quantity_price';
      _selectedAsset = MarketAssetSearchItem(
        symbol: pos.symbol,
        name: pos.name,
        externalId: pos.externalId,
        assetClass: pos.assetClass,
        market: pos.market,
        currency: pos.currency,
        price: pos.activePriceSourceType == 'manual'
            ? pos.manualUnitPrice
            : pos.currentPrice,
        priceStatus: pos.priceStatus,
        priceSource: pos.priceSource,
      );
      if (_selectedAsset!.price != null &&
          _selectedAsset!.priceStatus != 'unavailable') {
        _unitPriceCtrl.text = _selectedAsset!.price!.toString();
      }
      _step = 1;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _step == 1) _qtyFocus.requestFocus();
      });
    } else {
      final cached = PortfolioRepository.getCachedSearchAssets(
        query: '',
        currency: widget.userCurrency,
      );
      if (cached != null && cached.isNotEmpty) {
        _popularResults = cached;
        _results = cached;
        _rememberItems(cached);
      } else {
        unawaited(_restorePopularResults());
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _step == 0) {
          _searchFocus.requestFocus();
        }
      });
    }
  }

  Future<void> _restorePopularResults() async {
    final saved = await PortfolioRepository.loadSavedPopularAssets(
      widget.userCurrency,
    );
    if (!mounted) return;
    if (saved != null) {
      _rememberItems(saved.items);
      setState(() {
        _popularResults = saved.items;
        if (_searchCtrl.text.trim().isEmpty) _results = saved.items;
      });
      if (!saved.isFresh && _searchCtrl.text.trim().isEmpty) {
        unawaited(_runSearch('', refresh: true, showLoading: false));
      }
    } else if (_searchCtrl.text.trim().isEmpty) {
      unawaited(_runSearch(''));
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchFocus.dispose();
    _searchCtrl.dispose();
    _worthFocus.dispose();
    _worthCtrl.dispose();
    _qtyFocus.dispose();
    _qtyCtrl.dispose();
    _unitPriceCtrl.dispose();
    _feeCtrl.dispose();
    _upDownCtrl.dispose();
    _fxCtrl.dispose();
    _noteCtrl.dispose();
    _newPortNameCtrl.dispose();
    _newPortScrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    try {
      final portfolios = await _repo.getPortfolios();
      List<AccountItem> accounts;
      try {
        accounts = await AccountRepository().getAccounts();
      } catch (_) {
        accounts = [];
      }
      final usageCounts = await PortfolioRepository.loadPortfolioUsageCounts();
      if (!mounted) return;
      setState(() {
        final previouslySelectedId = _selectedPortfolio?.accountId;
        _portfolios = PortfolioRepository.rankPortfoliosByUsage(
          portfolios,
          usageCounts,
        );
        _liquidAccounts =
            accounts.where((a) => a.isLiquidPaymentAccount).toList();
        _selectedPortfolio = (widget.initialPortfolioId != null
                ? _portfolios
                    .where((p) =>
                        p.accountId == widget.initialPortfolioId && !p.isReadOnly)
                    .firstOrNull
                : null) ??
            _portfolios
                .where((p) => p.accountId == previouslySelectedId && !p.isReadOnly)
                .firstOrNull ??
            _portfolios.where((p) => !p.isReadOnly).firstOrNull;
        if (previouslySelectedId != _selectedPortfolio?.accountId) {
          _selectDefaultFundingSource();
        }
      });
      _autoFillFxRate();
    } catch (_) {}
  }

  void _rememberItems(List<MarketAssetSearchItem> items) {
    for (final item in items) {
      _knownPool['${item.symbol.toUpperCase()}|${item.market.toUpperCase()}'] = item;
    }
  }

  List<MarketAssetSearchItem> _filterKnownLocal(String q) {
    final lower = q.trim().toLowerCase();
    if (lower.isEmpty) return _popularResults;
    return _knownPool.values.where((item) {
      return item.symbol.toLowerCase().contains(lower) ||
          item.name.toLowerCase().contains(lower) ||
          item.market.toLowerCase().contains(lower);
    }).toList();
  }

  void _onSearchChanged(String q) {
    _debounce?.cancel();
    _searchSeq++;
    final trimmed = q.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _results = _popularResults;
        _searching = false;
      });
      if (_popularResults.isEmpty) {
        _runSearch('');
      }
      return;
    }

    final cached = PortfolioRepository.getCachedSearchAssets(
      query: trimmed,
      currency: widget.userCurrency,
    );
    if (cached != null) {
      _rememberItems(cached);
      setState(() {
        _results = cached;
        _searching = false;
      });
      return;
    }

    // Show instant local matches while typing so the UI never feels sluggish
    final instant = _filterKnownLocal(trimmed);
    setState(() {
      _results = instant;
      _searching = true;
    });

    _debounce = Timer(
      const Duration(milliseconds: 180),
      () => _runSearch(trimmed),
    );
  }

  Future<void> _runSearch(
    String query, {
    bool refresh = false,
    bool showLoading = true,
  }) async {
    final trimmed = query.trim();
    final seq = ++_searchSeq;
    final cached = refresh
        ? null
        : PortfolioRepository.getCachedSearchAssets(
            query: trimmed,
            currency: widget.userCurrency,
          );
    if (cached != null) {
      _rememberItems(cached);
      if (mounted && seq == _searchSeq) {
        setState(() {
          if (trimmed.isEmpty) _popularResults = cached;
          _results = cached;
          _searching = false;
        });
      }
      return;
    }
    if (mounted && showLoading) setState(() => _searching = true);
    try {
      final items = await _repo.searchAssets(
        query: trimmed,
        currency: widget.userCurrency,
        forceRefresh: refresh,
      );
      _rememberItems(items);
      if (!mounted || seq != _searchSeq) return;
      setState(() {
        if (trimmed.isEmpty && (items.isNotEmpty || _popularResults.isEmpty)) {
          _popularResults = items;
        }
        _results = trimmed.isEmpty && items.isEmpty
            ? _popularResults
            : items;
        _searching = false;
      });
    } catch (_) {
      if (mounted && seq == _searchSeq) setState(() => _searching = false);
    }
  }

  Future<void> _autoFillFxRate() async {
    final token = ++_fxRequestToken;
    final asset = _selectedAsset;
    if (asset == null) return;
    if (_settlementMode == 'already_owned') {
      if (_fxCtrl.text.isNotEmpty || _loadingFx) {
        setState(() {
          _fxCtrl.clear();
          _loadingFx = false;
        });
      }
      return;
    }
    final fromCurrency = _settlementMode == 'liquid_account'
        ? (_selectedFundingAcc?.currency.toUpperCase() ?? '')
        : (_selectedPortfolio?.currency.toUpperCase() ?? '');
    final toCurrency = asset.currency.toUpperCase();
    if (fromCurrency.isEmpty ||
        toCurrency.isEmpty ||
        fromCurrency == toCurrency) {
      if (_fxCtrl.text.isNotEmpty || _loadingFx) {
        setState(() {
          _fxCtrl.clear();
          _loadingFx = false;
        });
      }
      return;
    }

    setState(() {
      _fxCtrl.clear();
      _loadingFx = true;
    });
    final rate =
        await AccountRepository().getExchangeRate(fromCurrency, toCurrency);
    if (!mounted || token != _fxRequestToken) return;
    setState(() {
      _loadingFx = false;
      if (rate != null && rate > 0) {
        _fxCtrl.text = rate >= 1
            ? rate.toStringAsFixed(2)
            : rate.toStringAsFixed(4).replaceFirst(RegExp(r'0+$'), '')
                .replaceFirst(RegExp(r'\.$'), '');
      }
    });
  }

  void _selectDefaultFundingSource() {
    final defaultAccount =
        _liquidAccounts.where((account) => account.isMain).firstOrNull ??
            _liquidAccounts.firstOrNull;
    _selectedFundingAcc = defaultAccount;
    _settlementMode = defaultAccount == null ? 'already_owned' : 'liquid_account';
  }

  Future<void> _pickFundingSource(bool isDark, bool isAr) async {
    final selection = await _showLiquidAccountModalSheet(isDark, isAr);
    if (!mounted || selection == null) return;
    setState(() {
      if (selection == 'portfolio') {
        _settlementMode = 'portfolio_cash';
        _selectedFundingAcc = null;
      } else if (selection == 'none') {
        _settlementMode = 'already_owned';
        _selectedFundingAcc = null;
      } else {
        _settlementMode = 'liquid_account';
        _selectedFundingAcc = _liquidAccounts
            .where((account) => account.id == selection)
            .firstOrNull;
      }
    });
    _autoFillFxRate();
  }

  void _selectAsset(MarketAssetSearchItem item) {
    _searchFocus.unfocus();
    setState(() {
      _selectedAsset = item;
      _step = 1;
      _txDate = DateTime.now();
      _worthCtrl.clear();
      _qtyCtrl.clear();
      _feeCtrl.text = '0';
      _upDownCtrl.clear();
      _isUp = null;
      _fxCtrl.clear();
      if (item.price != null && item.priceStatus != 'unavailable') {
        _unitPriceCtrl.text = item.price!.toString();
      } else {
        _unitPriceCtrl.clear();
      }
      _selectedPortfolio =
          _portfolios.where((p) => !p.isReadOnly).firstOrNull;
      _selectDefaultFundingSource();
    });
    _autoFillFxRate();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _step != 1) return;
      if (_entryMode == 'current_value') {
        _worthFocus.requestFocus();
      } else {
        _qtyFocus.requestFocus();
      }
    });
  }

  bool get _isBackdated {
    final now = DateTime.now();
    return _txDate.year != now.year ||
        _txDate.month != now.month ||
        _txDate.day != now.day;
  }

  Future<void> _pickDate(BuildContext anchorCtx) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    DateTime? picked;
    if (Platform.isIOS) {
      picked = await HomeTab.showFloatingDatePicker(
        context: anchorCtx,
        initialDate: _txDate,
        isDarkMode: isDark,
        isAr: isAr,
        themeColor: isDark ? Colors.white : Colors.black,
        minimumDate: DateTime(2000),
        maximumDate: DateTime.now(),
      );
    } else {
      picked = await showDatePicker(
        context: context,
        initialDate: _txDate,
        firstDate: DateTime(2000),
        lastDate: DateTime.now(),
      );
    }
    if (picked == null || !mounted) return;
    final chosen = picked;
    setState(() {
      final wasToday = !_isBackdated;
      _txDate = chosen;
      // Never suggest today's market price when user picks a backdated trade date
      if (wasToday && _isBackdated && _entryMode == 'quantity_price') {
        _unitPriceCtrl.clear();
      }
    });
  }

  Future<String?> _showLiquidAccountModalSheet(
    bool isDark,
    bool isAr,
  ) async {
    final isIOS = Platform.isIOS;
    final sheetColor = isDark ? const Color(0xFF16161A) : Colors.white;
    final cardBg = isDark
        ? (isIOS ? const Color(0xFF242428) : const Color(0xFF1D1D20))
        : const Color(0xFFF5F5F6);
    final mutedColor = isDark ? Colors.grey[400]! : const Color(0xFF8E8E93);
    final textColor = isDark ? Colors.white : Colors.black;
    final portfolio = _selectedPortfolio;

    Widget buildSheet(BuildContext ctx) {
      Widget option({
        required String value,
        required String title,
        required String subtitle,
        required IconData icon,
        required bool selected,
      }) =>
          InkWell(
            onTap: () => Navigator.of(ctx).pop(value),
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isIOS ? 14 : 16,
                vertical: isIOS ? 12 : 14,
              ),
              child: Row(
                children: [
                  Container(
                    width: isIOS ? 40 : 42,
                    height: isIOS ? 40 : 42,
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF2C2C2E) : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, size: 20, color: textColor),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: textColor,
                              fontSize: isIOS ? 15.5 : 15,
                              fontWeight: FontWeight.w600,
                            )),
                        const SizedBox(height: 3),
                        Text(subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: mutedColor, fontSize: 12)),
                      ],
                    ),
                  ),
                  Container(
                    width: 23,
                    height: 23,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected ? textColor : Colors.transparent,
                      border: Border.all(
                        color: selected
                            ? textColor
                            : mutedColor.withValues(alpha: 0.35),
                        width: 1.6,
                      ),
                    ),
                    child: selected
                        ? Icon(Icons.check_rounded,
                            size: 17,
                            color: isDark
                                ? const Color(0xFF1C1C1E)
                                : Colors.white)
                        : null,
                  ),
                ],
              ),
            ),
          );

      Widget group(Widget child) => Container(
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
            ),
            child: child,
          );

      final sheet = Column(
        children: [
          if (!isIOS) ...[
            const SizedBox(height: 10),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: mutedColor.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ],
          Padding(
            padding: EdgeInsets.fromLTRB(
                isIOS ? 22 : 20, 16, isIOS ? 22 : 20, isIOS ? 14 : 15),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(isAr ? 'مصدر الدفع' : 'Paid from',
                      style: TextStyle(
                        color: textColor,
                        fontSize: isIOS ? 23 : 20,
                        fontWeight: FontWeight.w700,
                      )),
                  const SizedBox(height: 10),
                  Text(
                    isAr
                        ? 'اختر المكان اللي اتدفعت منه تكلفة الشراء'
                        : 'Choose where the purchase was paid from',
                    style: TextStyle(
                      color: mutedColor,
                      fontSize: isIOS ? 14 : 12,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView(
              controller:
                  isIOS ? ScrollControllerProvider.of(ctx)?.controller : null,
              physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics()),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                if (portfolio != null) ...[
                  group(option(
                    value: 'portfolio',
                    title: portfolio.name,
                    subtitle: isAr
                        ? 'نقد المحفظة · ${MoneyFormatter.format(portfolio.cashBalance)} ${portfolio.currency}'
                        : 'Portfolio cash · ${MoneyFormatter.format(portfolio.cashBalance)} ${portfolio.currency}',
                    icon: CupertinoIcons.briefcase_fill,
                    selected: _settlementMode == 'portfolio_cash',
                  )),
                  const SizedBox(height: 12),
                ],
                if (_liquidAccounts.isNotEmpty) ...[
                  group(Column(
                    children: [
                      for (var i = 0; i < _liquidAccounts.length; i++) ...[
                        if (i > 0)
                          Divider(
                            height: 1,
                            indent: isAr ? 14 : 64,
                            endIndent: isAr ? 64 : 14,
                            color: mutedColor.withValues(alpha: 0.14),
                          ),
                        option(
                          value: _liquidAccounts[i].id,
                          title: _liquidAccounts[i].name,
                          subtitle:
                              '${MoneyFormatter.format(_liquidAccounts[i].balance)} ${_liquidAccounts[i].currency}',
                          icon: _liquidAccounts[i].icon,
                          selected: _settlementMode == 'liquid_account' &&
                              _selectedFundingAcc?.id == _liquidAccounts[i].id,
                        ),
                      ],
                    ],
                  )),
                  const SizedBox(height: 12),
                ],
                group(option(
                  value: 'none',
                  title: isAr ? 'بدون حساب' : 'None',
                  subtitle: isAr
                      ? 'مش هيتخصم مبلغ من أي حساب'
                      : 'No money will be deducted from an account',
                  icon: Icons.money_off_rounded,
                  selected: _settlementMode == 'already_owned',
                )),
              ],
            ),
          ),
          SizedBox(height: MediaQuery.paddingOf(ctx).bottom + 8),
        ],
      );
      return isIOS
          ? Material(color: sheetColor, child: sheet)
          : SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.69,
              child: sheet,
            );
    }

    if (isIOS) {
      return GlassModalSheet.present<String>(
        context: context,
        halfSize: 0.69,
        fullSize: 0.87,
        initialState: GlassSheetState.half,
        platformViewBackdrop: false,
        settings: LiquidGlassSettings(
          thickness: 0,
          blur: 0,
          glassColor: isDark ? const Color(0xFF16161A) : Colors.white,
          chromaticAberration: 0,
          lightIntensity: 0,
          ambientStrength: 0,
          fresnelStrength: 0,
          refractiveIndex: 1,
          glowIntensity: 0,
          shadowElevation: 0,
        ),
        builder: buildSheet,
      );
    }

    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF1C1C1E) : const Color(0xFFF7F7F8),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      clipBehavior: Clip.antiAlias,
      builder: buildSheet,
    );
  }

  void _openNewPortfolioStep() {
    final defaultCurr = _selectedAsset?.currency ?? 'EGP';
    setState(() {
      _newPortBroker = null;
      _newPortCurrency =
          const ['EGP', 'USD', 'EUR', 'SAR', 'AED'].contains(defaultCurr)
              ? defaultCurr
              : 'EGP';
      _newPortNameCtrl.clear();
      _step = 3;
    });
  }

  Future<void> _submitNewPortfolio() async {
    if (_creatingPortfolio) return;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final broker = _newPortBroker;
    final name = _newPortNameCtrl.text.trim();
    if (broker == null || name.isEmpty) {
      _showError(isAr
          ? 'اختر الوسيط وأدخل اسم المحفظة.'
          : 'Select a broker and enter a portfolio name.');
      return;
    }
    setState(() => _creatingPortfolio = true);
    try {
      final created = await _repo.createPortfolio(
        name: name,
        brokerPlatform: broker,
        currency: _newPortCurrency,
      );
      if (!mounted) return;
      await _loadInitialData();
      if (!mounted) return;
      setState(() {
        _selectedPortfolio = _portfolios
                .where((p) => p.accountId == created.accountId)
                .firstOrNull ??
            created;
        _selectDefaultFundingSource();
        _creatingPortfolio = false;
        _step = 1;
      });
      _autoFillFxRate();
    } catch (e) {
      if (!mounted) return;
      setState(() => _creatingPortfolio = false);
      _showError(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _openCreatePortfolioInline() async {
    _openNewPortfolioStep();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final asset = _selectedAsset;
    if (asset == null) return;
    if (_selectedPortfolio == null) {
      if (_portfolios.isEmpty) {
        await _openCreatePortfolioInline();
      } else {
        setState(() => _step = 2);
      }
      return;
    }

    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    double? totalVal;
    double? qty;
    double? unitPrice;

    if (_entryMode == 'current_value') {
      totalVal = MoneyFormatter.parse(_worthCtrl.text);
      if (totalVal == null || totalVal <= 0) {
        _showError(
            isAr ? 'أدخل القيمة الحالية بشكل صحيح.' : 'Enter a valid value.');
        return;
      }
    } else {
      qty = MoneyFormatter.parse(_qtyCtrl.text);
      unitPrice = MoneyFormatter.parse(_unitPriceCtrl.text);
      if (qty == null || qty <= 0) {
        _showError(isAr ? 'أدخل كمية صحيحة.' : 'Enter a valid quantity.');
        return;
      }
      if (unitPrice == null || unitPrice < 0) {
        _showError(isAr ? 'أدخل سعر الشراء الفعلي.' : 'Enter actual buy price.');
        return;
      }
    }

    final fxRate = MoneyFormatter.parse(_fxCtrl.text);
    final rawChange = MoneyFormatter.parse(_upDownCtrl.text);
    if (rawChange != null && rawChange != 0 && _isUp == null) {
      _showError(isAr ? 'اختر ربح أو خسارة.' : 'Select Up or Down.');
      return;
    }
    final userReportedChange = rawChange == null
        ? null
        : (_isUp == false ? -rawChange.abs() : rawChange.abs());
    final fee = MoneyFormatter.parse(_feeCtrl.text) ?? 0.0;

    setState(() => _submitting = true);
    try {
      await _repo.buyPosition(
        portfolioAccountId: _selectedPortfolio!.accountId,
        symbol: asset.symbol,
        name: asset.name,
        externalId: asset.externalId,
        assetClass: asset.assetClass,
        market: asset.market,
        currency: asset.currency,
        entryMode: _entryMode,
        quantity: qty,
        unitPrice: unitPrice,
        totalValue: totalVal,
        feeAmount: fee,
        settlementMode: _settlementMode,
        fundingAccountId: _settlementMode == 'liquid_account'
            ? int.tryParse(_selectedFundingAcc!.id)
            : null,
        executionExchangeRate: fxRate,
        transactionDate: _txDate,
        note: _noteCtrl.text.trim(),
        userReportedChange: userReportedChange,
        hasHistoricalFxRate: _settlementMode == 'already_owned' &&
                asset.currency.toUpperCase() !=
                    _selectedPortfolio!.currency.toUpperCase()
            ? (fxRate != null && fxRate > 0)
            : true,
      );
      if (!mounted) return;
      await PortfolioRepository.recordPortfolioUsage(
        _selectedPortfolio!.accountId,
      );
      if (!mounted) return;
      Navigator.of(context).pop(_selectedPortfolio!.accountId);
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      _showError(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  void _showError(String msg) {
    if (!mounted) return;
    FocusManager.instance.primaryFocus?.unfocus();
    unawaited(MessageService.showErrorAlert(context: context, message: msg));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isIOS = Platform.isIOS;
    final bg = widget.inGlassSheet
        ? Colors.transparent
        : (isDark ? _darkPageBg : _lightPageBg);

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: Scaffold(
        backgroundColor: bg,
        resizeToAvoidBottomInset: !isIOS || _step != 0,
        body: _step == 3
            ? _buildNewPortfolioStep(isDark, isAr)
            : SafeArea(
                top: !widget.inGlassSheet,
                bottom: false,
                child: Column(
                  children: [
                    _buildHeader(isDark, isAr, isIOS),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        child: _step == 0
                            ? KeyedSubtree(
                                key: const ValueKey('sc_step_0'),
                                child: _buildSearchStep(isDark, isAr),
                              )
                            : (_step == 1
                                ? KeyedSubtree(
                                    key: const ValueKey('sc_step_1'),
                                    child: _buildFormStep(isDark, isAr),
                                  )
                                : KeyedSubtree(
                                    key: const ValueKey('sc_step_2'),
                                    child: _buildHeldAtStep(isDark, isAr),
                                  )),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildPlatformLoader(bool isIOS, bool isDark, {Color? color}) {
    final effectiveColor = color ?? (isDark ? Colors.white : Colors.black);
    if (isIOS) {
      return CupertinoActivityIndicator(color: effectiveColor);
    }
    return SizedBox(
      width: 20,
      height: 20,
      child: CircularProgressIndicator(
        strokeWidth: 2,
        color: effectiveColor,
      ),
    );
  }

  Widget _buildHeader(bool isDark, bool isAr, bool isIOS) {
    final isRootInSheet = widget.inGlassSheet &&
        (_step == 0 || (_step == 1 && widget.initialPosition != null));
    final headerTitle = _step == 1
        ? (widget.initialPosition != null
            ? (isAr
                ? 'شراء ${widget.initialPosition!.symbol}'
                : 'Buy ${widget.initialPosition!.symbol}')
            : (_selectedAsset?.symbol ?? ''))
        : (_step == 2 ? (isAr ? 'مكان الحفظ' : 'Held at') : '');

    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        14,
        widget.inGlassSheet ? 14 : 4,
        14,
        4,
      ),
      child: Row(
        children: [
          AppGlassBackButton(
            isDarkMode: isDark,
            icon: isRootInSheet
                ? (isIOS ? CupertinoIcons.xmark : Icons.close_rounded)
                : null,
            onPressed: () {
              if (isRootInSheet) {
                Navigator.of(context).pop();
                return;
              }
              if (_step > 0) {
                final nextStep = _step == 3
                    ? (_portfolios.isEmpty ? 1 : 2)
                    : (_step == 2 ? 1 : 0);
                setState(() {
                  _step = nextStep;
                  if (nextStep == 0) {
                    _selectedAsset = null;
                    _entryMode = 'current_value';
                    _settlementMode = 'already_owned';
                    _selectedFundingAcc = null;
                    _txDate = DateTime.now();
                    _worthCtrl.clear();
                    _qtyCtrl.clear();
                    _unitPriceCtrl.clear();
                    _feeCtrl.text = '0';
                    _upDownCtrl.clear();
                    _isUp = null;
                    _fxCtrl.clear();
                    _noteCtrl.clear();
                    _loadingFx = false;
                    _fxRequestToken++;
                    _selectedPortfolio = null;
                  }
                });
                if (nextStep == 0) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && _step == 0) _searchFocus.requestFocus();
                  });
                }
              } else {
                Navigator.of(context).pop();
              }
            },
          ),
          if (headerTitle.isNotEmpty)
            Expanded(
              child: Text(
                headerTitle,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
            )
          else
            const Spacer(),
          const SizedBox(width: 44),
        ],
      ),
    );
  }

  Widget _buildSearchStep(bool isDark, bool isAr) {
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final cardColor = isDark ? _darkCardBg : Colors.white;
    final mutedColor = isDark ? Colors.grey[400]! : const Color(0xFF8E8E93);
    final hasQuery = _searchCtrl.text.trim().isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isIOS) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isAr ? 'ما هو الأصل؟' : 'What is it?',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                    color: isDark ? Colors.white : Colors.black,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isAr
                      ? 'سهم أو صندوق مؤشر أو عملة رقمية.'
                      : 'A stock, an ETF or a coin.',
                  style: TextStyle(fontSize: 14, color: mutedColor),
                ),
              ],
            ),
          ),
        ],
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: AppAdaptiveSearchField(
            controller: _searchCtrl,
            focusNode: _searchFocus,
            autofocus: true,
            placeholder: isAr ? 'ابحث بالاسم أو الرمز' : 'Search by name or symbol',
            androidPlaceholder: isAr
                ? 'ابحث بالاسم أو الرمز (مثل CIB, AAPL, BTC)'
                : 'Search by name or symbol',
            onChanged: _onSearchChanged,
            onSubmitted: _runSearch,
          ),
        ),
        Expanded(
          child: (_searching && _results.isEmpty)
              ? Center(child: _buildPlatformLoader(isIOS, isDark))
              : ListView.separated(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    14,
                    16,
                    20 + (isIOS ? MediaQuery.viewInsetsOf(context).bottom : 0),
                  ),
                  itemCount: _results.isEmpty ? 0 : _results.length + 1,
                  separatorBuilder: (_, i) =>
                      SizedBox(height: i == 0 ? 10 : 8),
                  itemBuilder: (_, i) {
                    if (i == 0) {
                      return Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                            4, 0, 4, 0),
                        child: Text(
                          hasQuery
                              ? (isAr ? 'النتائج' : 'RESULTS')
                              : (isAr ? 'الأكثر شيوعاً' : 'POPULAR'),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                            color: mutedColor,
                          ),
                        ),
                      );
                    }
                    final item = _results[i - 1];
              final hasPrice =
                  item.price != null && item.priceStatus != 'unavailable';
              return InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => _selectAsset(item),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      _buildAssetLogo(item.symbol, item.logoUrl, isDark),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: isDark ? Colors.white : Colors.black,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${item.symbol} · ${item.market} · ${item.currency}',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: mutedColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (hasPrice) ...[
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${item.displayCurrency ?? item.currency} ${MoneyFormatter.format(item.displayPrice ?? item.price)}',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: isDark ? Colors.white : Colors.black,
                              ),
                            ),
                            if (item.priceStatus == 'last_close')
                              Text(
                                isAr ? 'آخر إغلاق' : 'last close',
                                style: TextStyle(fontSize: 10.5, color: mutedColor),
                              ),
                          ],
                        ),
                        const SizedBox(width: 6),
                      ] else ...[
                        Text(
                          '--',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: mutedColor,
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Icon(
                        appForwardIconOf(context),
                        size: 16,
                        color: mutedColor,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildBrokerLogo(
    String broker,
    bool isDark, {
    double size = 40,
    bool withBox = true,
  }) {
    final b = broker.trim().toLowerCase();
    final bg = isDark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7);
    final base = AppConstants.baseUrl.replaceAll(RegExp(r'/+$'), '');

    if (b == 'other') {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(size * 0.27),
        ),
        alignment: Alignment.center,
        child: Icon(
          Icons.more_horiz_rounded,
          size: size * 0.5,
          color: isDark ? Colors.grey[400] : const Color(0xFF6B7280),
        ),
      );
    }

    String? url;
    if (b.contains('thndr')) {
      url = '$base/images/banks/thndr.png';
    } else if (b.contains('binance')) {
      url = '$base/images/banks/binance.png';
    } else if (b.contains('bybit')) {
      url = '$base/images/banks/bybit.png';
    } else if (b.contains('okx')) {
      url = '$base/images/banks/okx.png';
    } else if (b.contains('coinbase')) {
      url = '$base/images/banks/coinbase.png';
    } else if (b.contains('kraken')) {
      url = '$base/images/banks/kraken.png';
    } else if (b.contains('kucoin')) {
      url = '$base/images/banks/kucoin.png';
    } else if (b.contains('rain')) {
      url = '$base/images/banks/rain.png';
    } else if (b.contains('bitoasis')) {
      url = '$base/images/banks/bitoasis.png';
    } else if (b.contains('revolut')) {
      url = '$base/images/banks/revolut.png';
    } else if (b.contains('robinhood')) {
      url = '$base/images/banks/robinhood.png';
    } else if (b.contains('telda')) {
      url = '$base/images/banks/telda.png';
    } else if (b.contains('hermes') || b.contains('efg')) {
      url = '$base/images/banks/efg_hermes.png';
    } else if (b.contains('azimut')) {
      url = '$base/images/banks/azimut.png';
    } else if (b.contains('beltone')) {
      url = '$base/images/banks/beltone.png';
    } else if (b.contains('naeem')) {
      url = '$base/images/banks/naeem.png';
    } else if (b.contains('prime')) {
      url = '$base/images/banks/prime.png';
    } else if (b.contains('mubasher')) {
      url = '$base/images/banks/mubasher.png';
    } else if (b.contains('nsave')) {
      url = '$base/images/banks/nsave.png';
    } else if (b.contains('ibkr') || b.contains('interactive')) {
      url = '$base/images/banks/ibkr.png';
    } else if (b.contains('etoro')) {
      url = '$base/images/banks/etoro.png';
    } else if (b.contains('sarwa')) {
      url = '$base/images/banks/sarwa.png';
    } else if (b.contains('trading 212')) {
      url = '$base/images/banks/trading212.png';
    } else if (b.contains('webull')) {
      url = '$base/images/banks/webull.png';
    } else if (b.contains('stake')) {
      url = '$base/images/banks/stake.png';
    } else if (b.contains('freetrade')) {
      url = '$base/images/banks/freetrade.png';
    } else if (b.contains('hc')) {
      url = '$base/images/banks/hc_securities.png';
    } else if (b.contains('arqaam')) {
      url = '$base/images/banks/arqaam.png';
    }

    final fallback = Center(
      child: Text(
        broker.length > 3
            ? broker.substring(0, 3).toUpperCase()
            : broker.toUpperCase(),
        style: TextStyle(
          fontSize: size * 0.28,
          fontWeight: FontWeight.w800,
          color: isDark ? Colors.white : Colors.black,
        ),
      ),
    );

    final isWideWordmark = !withBox &&
        (b.contains('azimut') ||
            b.contains('beltone') ||
            b.contains('hc') ||
            b.contains('mubasher') ||
            b.contains('arqaam'));

    return Container(
      width: isWideWordmark ? size * 1.55 : size,
      height: size,
      decoration: BoxDecoration(
        color: withBox ? bg : Colors.transparent,
        borderRadius: BorderRadius.circular(size * 0.25),
      ),
      clipBehavior: Clip.antiAlias,
      child: url != null
          ? Image.network(
              url,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => fallback,
            )
          : fallback,
    );
  }

  Widget _buildAssetLogo(String symbol, String? logoUrl, bool isDark) {
    final bg = isDark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7);
    final textBadge = Center(
      child: Text(
        symbol.length > 4 ? symbol.substring(0, 4) : symbol,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: isDark ? Colors.white : Colors.black,
        ),
      ),
    );
    final resolvedUrl = (logoUrl != null && logoUrl.isNotEmpty)
        ? (logoUrl.startsWith('/')
            ? '${AppConstants.baseUrl.replaceAll(RegExp(r'/+$'), '')}$logoUrl'
            : logoUrl)
        : null;
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(11),
      ),
      clipBehavior: Clip.antiAlias,
      child: resolvedUrl != null
          ? Image.network(
              resolvedUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => textBadge,
            )
          : textBadge,
    );
  }

  Widget _priceStatusBadge(String status, bool isAr, bool isDark,
      {String? source}) {
    final lower = status.toLowerCase();
    String label;
    Color fg;
    if (lower == 'live') {
      label = isAr ? 'مباشر' : 'Live';
      fg = const Color(0xFF16A34A);
    } else if (lower == 'delayed') {
      label = isAr ? 'متأخر' : 'Delayed';
      fg = Colors.orange[700]!;
    } else if (lower == 'last_close') {
      label = isAr ? 'آخر إغلاق' : 'Last close';
      fg = Colors.blue[700]!;
    } else if (lower == 'cached') {
      label = isAr ? 'محفوظ' : 'Cached';
      fg = Colors.amber[800]!;
    } else if (lower == 'manual') {
      label = isAr ? 'يدوي' : 'Manual';
      fg = Colors.purple[600]!;
    } else {
      label = isAr ? 'غير متاح' : 'Unavailable';
      fg = isDark ? Colors.grey[400]! : Colors.grey[600]!;
    }
    final srcSuffix = (source != null && source.isNotEmpty) ? ' · $source' : '';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: fg.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$label$srcSuffix',
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }

  Widget _buildFormStep(bool isDark, bool isAr) {
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final asset = _selectedAsset!;
    final isCrypto = asset.assetClass.toLowerCase() == 'crypto';
    final cardColor = isDark
        ? (widget.inGlassSheet ? const Color(0xFF1F1F23) : _darkCardBg)
        : Colors.white;
    final cardBorderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.06);
    final fieldFill = isDark ? const Color(0xFF26262B) : const Color(0xFFEDEFF3);
    final fieldBorderColor = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : Colors.black.withValues(alpha: 0.07);
    final mutedColor = isDark ? Colors.grey[400]! : const Color(0xFF8E8E93);
    final hasMarketPrice =
        asset.price != null && asset.priceStatus != 'unavailable';
    final unitSuffix = isCrypto ? asset.symbol : (isAr ? 'سهم' : 'shares');
    final sectionTitleStyle = TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w700,
      color: isDark ? Colors.white : Colors.black,
    );

    Widget sectionCard({required Widget child, EdgeInsetsGeometry? padding}) {
      return Container(
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: cardBorderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: Padding(
            padding:
                padding ?? const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: child,
          ),
        ),
      );
    }

    final cleanInputDecoration = InputDecoration(
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      contentPadding: const EdgeInsets.symmetric(vertical: 12),
    );

    final parsedQty = MoneyFormatter.parse(_qtyCtrl.text);
    final parsedUnit = MoneyFormatter.parse(_unitPriceCtrl.text);
    final paidSubtotal = (parsedQty != null && parsedQty > 0 && parsedUnit != null && parsedUnit > 0)
        ? parsedQty * parsedUnit
        : null;
    final appFont = Theme.of(context).textTheme.bodyMedium?.fontFamily;
    final bigTitleStyle = TextStyle(
      fontSize: 22,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.4,
      color: isDark ? Colors.white : Colors.black,
    );

    Widget buildSayNumberBox({
      required TextEditingController controller,
      FocusNode? focusNode,
      bool autofocus = false,
      String? prefixText,
      String? suffixText,
      String placeholder = '0',
      double fontSize = 17,
    }) {
      final textStyle = TextStyle(
        fontFamily: appFont,
        fontSize: fontSize,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        height: 1.25,
        color: isDark ? Colors.white : Colors.black,
      );
      final placeholderTextStyle = TextStyle(
        fontFamily: appFont,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        letterSpacing: -0.2,
        height: 1.25,
        color: mutedColor,
      );
      final sideStyle = TextStyle(
        fontFamily: appFont,
        fontSize: 14.5,
        fontWeight: FontWeight.w600,
        color: mutedColor,
      );

      if (isIOS) {
        return Container(
          decoration: BoxDecoration(
            color: fieldFill,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: fieldBorderColor),
          ),
          padding: const EdgeInsetsDirectional.fromSTEB(14, 13, 14, 13),
          child: Row(
            children: [
              if (prefixText != null) ...[
                Text(prefixText, style: sideStyle),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: AppAdaptiveTextField(
                  controller: controller,
                  focusNode: focusNode,
                  autofocus: autofocus,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: const [MoneyInputFormatter(maxDecimals: 6)],
                  onChanged: (_) => setState(() {}),
                  cursorColor: isDark ? Colors.white : Colors.black,
                  padding: EdgeInsets.zero,
                  placeholder: placeholder,
                  placeholderStyle: placeholderTextStyle,
                  style: textStyle,
                  decoration: const BoxDecoration(color: Colors.transparent),
                ),
              ),
              if (suffixText != null) ...[
                const SizedBox(width: 8),
                Text(suffixText, style: sideStyle),
              ],
            ],
          ),
        );
      }

      return sectionCard(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 16, 4),
        child: Row(
          children: [
            if (prefixText != null) ...[
              Text(prefixText, style: sideStyle),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: AppAdaptiveTextField(
                controller: controller,
                focusNode: focusNode,
                autofocus: autofocus,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: const [MoneyInputFormatter(maxDecimals: 6)],
                onChanged: (_) => setState(() {}),
                style: textStyle,
                decoration: cleanInputDecoration.copyWith(
                  hintText: placeholder,
                  hintStyle: placeholderTextStyle,
                ),
              ),
            ),
            if (suffixText != null) ...[
              const SizedBox(width: 8),
              Text(suffixText, style: sideStyle),
            ],
          ],
        ),
      );
    }

    return Stack(
      children: [
        SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 108),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                // Asset summary header card (SAY style)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      _buildAssetLogo(asset.symbol, asset.logoUrl, isDark),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              asset.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15.5,
                                color: isDark ? Colors.white : Colors.black,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              hasMarketPrice
                                  ? '${asset.symbol} · ${asset.market} · ${asset.currency} ${MoneyFormatter.format(asset.price)}'
                                  : '${asset.symbol} · ${asset.market} · ${asset.currency}',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: mutedColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (hasMarketPrice)
                        _priceStatusBadge(asset.priceStatus, isAr, isDark,
                            source: asset.priceSource),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Entry mode pill toggle cards (SAY style)
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          setState(() => _entryMode = 'current_value');
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted) _worthFocus.requestFocus();
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                          decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: _entryMode == 'current_value'
                                  ? (isDark ? Colors.white : Colors.black)
                                  : Colors.transparent,
                              width: 1.5,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            isAr ? 'القيمة الحالية' : "What it's worth",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: _entryMode == 'current_value'
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: _entryMode == 'current_value'
                                  ? (isDark ? Colors.white : Colors.black)
                                  : mutedColor,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          setState(() {
                            _entryMode = 'quantity_price';
                            if (_isBackdated) _unitPriceCtrl.clear();
                          });
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted) _qtyFocus.requestFocus();
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                          decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: _entryMode == 'quantity_price'
                                  ? (isDark ? Colors.white : Colors.black)
                                  : Colors.transparent,
                              width: 1.5,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            isCrypto
                                ? (isAr ? 'الكمية وسعر الشراء' : 'Amount & buy price')
                                : (isAr ? 'الأسهم وسعر الشراء' : 'Shares & buy price'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: _entryMode == 'quantity_price'
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: _entryMode == 'quantity_price'
                                  ? (isDark ? Colors.white : Colors.black)
                                  : mutedColor,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),

                if (_entryMode == 'current_value') ...[
                  Text(
                    isAr ? 'ما قيمتها الحالية؟' : 'What is it worth now?',
                    style: bigTitleStyle,
                  ),
                  const SizedBox(height: 10),
                  buildSayNumberBox(
                    controller: _worthCtrl,
                    focusNode: _worthFocus,
                    autofocus: true,
                    prefixText: asset.currency,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isAr
                        ? 'القيمة التي يظهرها تطبيق التداول اليوم.'
                        : 'The value your app shows for it today.',
                    style: TextStyle(fontSize: 13, color: mutedColor),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    isAr ? 'ربح أم خسارة؟ (اختياري)' : 'Up or down? (optional)',
                    style: sectionTitleStyle,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      GestureDetector(
                        onTap: () => setState(
                            () => _isUp = _isUp == true ? null : true),
                        child: Container(
                          height: 52,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: _isUp == true
                                  ? const Color(0xFF16A34A)
                                  : Colors.transparent,
                              width: 1.5,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            isAr ? '▲ ربح' : '▲ Up',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: _isUp == true
                                  ? const Color(0xFF16A34A)
                                  : mutedColor,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () => setState(
                            () => _isUp = _isUp == false ? null : false),
                        child: Container(
                          height: 52,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: _isUp == false
                                  ? const Color(0xFFDC2626)
                                  : Colors.transparent,
                              width: 1.5,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            isAr ? '▼ خسارة' : '▼ Down',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: _isUp == false
                                  ? const Color(0xFFDC2626)
                                  : mutedColor,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: buildSayNumberBox(
                          controller: _upDownCtrl,
                          fontSize: 20,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isAr
                        ? 'الرقم الظاهر أسفلها في التطبيق. اتركه فارغًا إذا اشتريتها للتو.'
                        : 'The number under it in your app. Leave it empty if you just bought it.',
                    style: TextStyle(fontSize: 13, color: mutedColor),
                  ),
                ] else ...[
                  Text(
                    isAr ? 'كم عددها؟' : 'How many?',
                    style: bigTitleStyle,
                  ),
                  const SizedBox(height: 10),
                  buildSayNumberBox(
                    controller: _qtyCtrl,
                    focusNode: _qtyFocus,
                    suffixText: unitSuffix,
                  ),
                  const SizedBox(height: 18),
                  Text(
                    isCrypto
                        ? (isAr
                            ? 'متوسط سعر الشراء لكل ${asset.symbol}'
                            : 'Average buy price per ${asset.symbol}')
                        : (isAr
                            ? 'متوسط سعر الشراء للسهم'
                            : 'Average buy price per share'),
                    style: sectionTitleStyle,
                  ),
                  const SizedBox(height: 8),
                  buildSayNumberBox(
                    controller: _unitPriceCtrl,
                    prefixText: asset.currency,
                    fontSize: 22,
                  ),
                  if (_isBackdated) ...[
                    const SizedBox(height: 6),
                    Text(
                      isAr
                          ? 'تاريخ قديم: أدخل سعر التنفيذ الفعلي يوم الشراء'
                          : 'Backdated: enter actual price paid on that date',
                      style: TextStyle(fontSize: 12.5, color: mutedColor),
                    ),
                  ],
                  if (paidSubtotal != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      isAr
                          ? '= ${asset.currency} ${MoneyFormatter.format(paidSubtotal)} مدفوعة'
                          : '= ${asset.currency} ${MoneyFormatter.format(paidSubtotal)} paid',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white : Colors.black,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        isAr ? 'الرسوم' : 'Fees',
                        style: sectionTitleStyle,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isAr ? '(اختياري)' : '(optional)',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: mutedColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  buildSayNumberBox(
                    controller: _feeCtrl,
                    prefixText: asset.currency,
                    fontSize: 18,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isAr
                        ? 'عمولة المنصة أو السمسرة عند الشراء. اتركها 0 إذا لم توجد رسوم.'
                        : 'Brokerage or platform commission. Leave at 0 if none.',
                    style: TextStyle(fontSize: 13, color: mutedColor),
                  ),
                ],

                const SizedBox(height: 20),
                Text(
                  isAr ? 'متى' : 'When',
                  style: sectionTitleStyle,
                ),
                const SizedBox(height: 2),
                Text(
                  isAr ? 'تاريخ الشراء' : 'When you bought them',
                  style: TextStyle(fontSize: 13, color: mutedColor),
                ),
                const SizedBox(height: 8),
                Builder(
                  builder: (anchorCtx) => InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _pickDate(anchorCtx),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                        decoration: BoxDecoration(
                          color: fieldFill,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Text(
                          DateFormat('d MMM yyyy').format(_txDate),
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: isDark ? Colors.white : Colors.black,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                ),

                const SizedBox(height: 20),
                Text(
                  isAr ? 'محفوظة في' : 'Held at',
                  style: sectionTitleStyle,
                ),
                const SizedBox(height: 8),
                InkWell(
                  key: const Key('sc_held_at_card'),
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    if (_selectedPortfolio == null) {
                      if (_portfolios.isEmpty) {
                        _openNewPortfolioStep();
                      } else {
                        setState(() => _step = 2);
                      }
                    } else {
                      setState(() => _step = 2);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        if (_selectedPortfolio != null)
                          _buildBrokerLogo(
                            _selectedPortfolio!.brokerPlatform,
                            isDark,
                            size: 36,
                          )
                        else
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: fieldFill,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              isIOS ? CupertinoIcons.plus : Icons.add_rounded,
                              size: 18,
                              color: isDark ? Colors.white : Colors.black,
                            ),
                          ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _selectedPortfolio != null
                                ? _selectedPortfolio!.name
                                : (isAr
                                    ? 'اختر مكان الحفظ'
                                    : 'Choose where you hold it'),
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: _selectedPortfolio != null
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: _selectedPortfolio != null
                                  ? (isDark ? Colors.white : Colors.black)
                                  : mutedColor,
                            ),
                          ),
                        ),
                        Icon(
                          appForwardIconOf(context),
                          size: 16,
                          color: mutedColor,
                        ),
                      ],
                    ),
                  ),
                ),

                if (_selectedPortfolio != null) ...[
                  const SizedBox(height: 20),
                  Text(
                    isAr ? 'مصدر الدفع' : 'Paid from',
                    style: sectionTitleStyle,
                  ),
                  const SizedBox(height: 8),
                  Material(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      key: const Key('sc_paid_from_card'),
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => _pickFundingSource(isDark, isAr),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 14),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: fieldFill,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                _settlementMode == 'portfolio_cash'
                                    ? CupertinoIcons.briefcase_fill
                                    : _settlementMode == 'liquid_account'
                                        ? (_selectedFundingAcc?.icon ??
                                            CupertinoIcons.creditcard_fill)
                                        : Icons.money_off_rounded,
                                size: 18,
                                color: isDark ? Colors.white : Colors.black,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _settlementMode == 'portfolio_cash'
                                        ? _selectedPortfolio!.name
                                        : _settlementMode == 'liquid_account'
                                            ? (_selectedFundingAcc?.name ?? '')
                                            : (isAr ? 'بدون حساب' : 'None'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                      color: isDark ? Colors.white : Colors.black,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _settlementMode == 'portfolio_cash'
                                        ? '${NumberFormat('#,##0.##').format(_selectedPortfolio!.cashBalance)} ${_selectedPortfolio!.currency}'
                                        : _settlementMode == 'liquid_account' &&
                                                _selectedFundingAcc != null
                                            ? '${NumberFormat('#,##0.##').format(_selectedFundingAcc!.balance)} ${_selectedFundingAcc!.currency}'
                                            : (isAr
                                                ? 'مملوك مسبقًا'
                                                : 'Already owned'),
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: mutedColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              appForwardIconOf(context),
                              size: 16,
                              color: mutedColor,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _settlementMode == 'portfolio_cash'
                        ? (isAr
                            ? 'تكلفة الشراء هتتخصم من نقد المحفظة.'
                            : 'The purchase cost will be deducted from portfolio cash.')
                        : _settlementMode == 'liquid_account'
                            ? (isAr
                                ? 'تكلفة الشراء هتتخصم من الحساب المختار.'
                                : 'The purchase cost will be deducted from this account.')
                            : (isAr
                                ? 'مش هيتخصم مبلغ من أي حساب.'
                                : 'No money will be deducted from an account.'),
                    style: TextStyle(
                      fontSize: 12.5,
                      color: mutedColor,
                    ),
                  ),
                ],
              ],
            ),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 0,
          child: SafeArea(
            top: false,
            left: false,
            right: false,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SizedBox(
                height: 54,
                child: Material(
                  color: isDark ? Colors.white : Colors.black,
                  borderRadius: BorderRadius.circular(27),
                  elevation: 4,
                  shadowColor: Colors.black.withValues(alpha: 0.20),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(27),
                    onTap: _submitting ? null : _submit,
                    child: Center(
                      child: _submitting
                          ? _buildPlatformLoader(
                              isIOS,
                              isDark,
                              color: isDark ? Colors.black : Colors.white,
                            )
                          : Text(
                              isAr ? 'إضافة للمحفظة' : 'Add holding',
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                                color: isDark ? Colors.black : Colors.white,
                              ),
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeldAtStep(bool isDark, bool isAr) {
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final cardColor = isDark ? _darkCardBg : Colors.white;
    final mutedColor = isDark ? Colors.grey[400]! : const Color(0xFF8E8E93);
    final textColor = isDark ? Colors.white : Colors.black;
    final dividerColor =
        isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFE5E5EA);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isAr ? 'أي محفظة؟' : 'Which portfolio?',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                isAr
                    ? 'التطبيق أو الوسيط الذي تحتفظ فيه بالأصل.'
                    : 'The app or broker where you hold it.',
                style: TextStyle(fontSize: 14.5, color: mutedColor),
              ),
            ],
          ),
        ),
        Material(
          color: cardColor,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < _portfolios.length; i++) ...[
                if (i > 0)
                  Divider(height: 1, indent: 68, color: dividerColor),
                Builder(builder: (_) {
                  final p = _portfolios[i];
                  final selected = _selectedPortfolio?.accountId == p.accountId;
                  final holdingsLabel = isAr
                      ? '${p.positionCount} أصل'
                      : '${p.positionCount} ${p.positionCount == 1 ? 'holding' : 'holdings'}';
                  return InkWell(
                    onTap: () {
                      setState(() {
                        _selectedPortfolio = p;
                        _selectDefaultFundingSource();
                        _step = 1;
                      });
                      _autoFillFxRate();
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          _buildBrokerLogo(p.brokerPlatform, isDark, size: 42),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.name,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15.5,
                                    color: textColor,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  holdingsLabel,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: mutedColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (selected)
                            Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: textColor,
                              ),
                              child: Icon(
                                Icons.check_rounded,
                                size: 15,
                                color: isDark ? Colors.black : Colors.white,
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
              if (_portfolios.isNotEmpty)
                Divider(height: 1, indent: 68, color: dividerColor),
              InkWell(
                onTap: _openCreatePortfolioInline,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF2C2C2E)
                              : const Color(0xFFF2F2F7),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(
                          isIOS ? CupertinoIcons.plus : Icons.add_rounded,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        isAr ? 'محفظة / وسيط جديد' : 'New portfolio / broker',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15.5,
                          color: textColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildNewPortfolioStep(bool isDark, bool isAr) {
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final cardColor = isDark ? _darkCardBg : Colors.white;
    final mutedColor = isDark ? Colors.grey[400]! : const Color(0xFF8E8E93);
    final textColor = isDark ? Colors.white : Colors.black;
    final appFont = Theme.of(context).textTheme.bodyMedium?.fontFamily;

    const egyptBrokers = [
      'Thndr',
      'EFG Hermes',
      'Azimut',
      'Beltone',
      'HC Securities',
      'Naeem',
      'Prime',
      'Mubasher',
      'Telda',
      'Arqaam',
    ];
    const globalBrokers = [
      'nsave',
      'Interactive Brokers',
      'eToro',
      'Sarwa',
      'Revolut',
      'Trading 212',
      'Webull',
      'Robinhood',
      'Stake',
      'Freetrade',
    ];
    const cryptoBrokers = [
      'Binance',
      'Bybit',
      'OKX',
      'Coinbase',
      'Kraken',
      'KuCoin',
      'Rain',
      'BitOasis',
      'Other',
    ];

    Widget brokerGrid(String sectionLabel, List<String> brokers) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(4, 14, 4, 8),
            child: Text(
              sectionLabel,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: mutedColor,
              ),
            ),
          ),
          GridView.builder(
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: brokers.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 1.18,
            ),
            itemBuilder: (_, idx) {
              final b = brokers[idx];
              final selected = _newPortBroker == b;
              return GestureDetector(
                onTap: () {
                  setState(() {
                    _newPortBroker = b;
                    _newPortNameCtrl.text = b == 'Other' ? '' : b;
                    if (const [
                      'nsave',
                      'Interactive Brokers',
                      'eToro',
                      'Sarwa',
                      'Revolut',
                      'Trading 212',
                      'Webull',
                      'Robinhood',
                      'Stake',
                      'Freetrade',
                      'Binance',
                      'Bybit',
                      'OKX',
                      'Coinbase',
                      'Kraken',
                      'KuCoin',
                      'Rain',
                      'BitOasis',
                    ].contains(b)) {
                      _newPortCurrency = 'USD';
                    } else if (egyptBrokers.contains(b)) {
                      _newPortCurrency = 'EGP';
                    }
                  });
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    Future<void>.delayed(const Duration(milliseconds: 50), () {
                      if (mounted && _newPortScrollCtrl.hasClients) {
                        _newPortScrollCtrl.animateTo(
                          _newPortScrollCtrl.position.maxScrollExtent,
                          duration: const Duration(milliseconds: 520),
                          curve: Curves.easeInOutCubic,
                        );
                      }
                    });
                  });
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: selected ? textColor : Colors.transparent,
                      width: 1.5,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildBrokerLogo(b, isDark, size: 46, withBox: false),
                      const SizedBox(height: 5),
                      Text(
                        b,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        textDirection: ui.TextDirection.ltr,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.2,
                          color: textColor,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      );
    }

    final canCreate =
        _newPortBroker != null && _newPortNameCtrl.text.trim().isNotEmpty;
    final floatingBtnBg = canCreate
        ? (isDark ? Colors.white : Colors.black)
        : (isDark ? const Color(0xFF3A3A3C) : const Color(0xFFAEAEB2));
    final floatingBtnFg = canCreate
        ? (isDark ? Colors.black : Colors.white)
        : Colors.white;

    final topInset =
        widget.inGlassSheet ? 10.0 : MediaQuery.paddingOf(context).top;
    final headerHeight = topInset + 56.0;
    final pageBg = isDark ? _darkPageBg : _lightPageBg;

    return Stack(
      children: [
        ListView(
          controller: _newPortScrollCtrl,
          padding: EdgeInsets.fromLTRB(20, headerHeight + 4, 20, 100),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isAr ? 'أين تحتفظ بها؟' : 'Where do you hold it?',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isAr
                        ? 'الوسيط أو التطبيق. كل واحد يمثل محفظة مستقلة بكاش خاص.'
                        : 'Your broker or app. Each one is its own portfolio, with its own cash.',
                    style: TextStyle(fontSize: 14.5, color: mutedColor),
                  ),
                ],
              ),
            ),
            brokerGrid(isAr ? 'مصر' : 'EGYPT', egyptBrokers),
            brokerGrid(isAr ? 'عالمي وأمريكا' : 'US & GLOBAL', globalBrokers),
            brokerGrid(isAr ? 'كريبتو' : 'CRYPTO', cryptoBrokers),
            AnimatedSize(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: _newPortBroker == null
                  ? const SizedBox.shrink()
                  : AnimatedOpacity(
                      opacity: _newPortBroker != null ? 1 : 0,
                      duration: const Duration(milliseconds: 240),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 22),
                          Text(
                            isAr ? 'الاسم' : 'Name',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            decoration: BoxDecoration(
                              color: cardColor,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            padding: const EdgeInsetsDirectional.fromSTEB(
                                14, 13, 14, 13),
                            child: isIOS
                                ? AppAdaptiveTextField(
                                    controller: _newPortNameCtrl,
                                    onChanged: (_) => setState(() {}),
                                    cursorColor: textColor,
                                    padding: EdgeInsets.zero,
                                    placeholder:
                                        isAr ? 'اسم المحفظة' : 'Portfolio name',
                                    placeholderStyle: TextStyle(
                                      fontFamily: appFont,
                                      fontSize: 14,
                                      color: mutedColor,
                                    ),
                                    style: TextStyle(
                                      fontFamily: appFont,
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w600,
                                      color: textColor,
                                    ),
                                    decoration: const BoxDecoration(
                                        color: Colors.transparent),
                                  )
                                : AppAdaptiveTextField(
                                    controller: _newPortNameCtrl,
                                    onChanged: (_) => setState(() {}),
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w600,
                                      color: textColor,
                                    ),
                                    decoration: InputDecoration(
                                      hintText: isAr
                                          ? 'اسم المحفظة'
                                          : 'Portfolio name',
                                      border: InputBorder.none,
                                      isDense: true,
                                      contentPadding: EdgeInsets.zero,
                                    ),
                                  ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            isAr ? 'العملة الأساسية' : 'Counted in',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF1C1C1E)
                                  : const Color(0xFFE5E5EA),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              children: const ['EGP', 'USD'].map((c) {
                                final sel = _newPortCurrency == c;
                                return Expanded(
                                  child: GestureDetector(
                                    onTap: () =>
                                        setState(() => _newPortCurrency = c),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 9),
                                      decoration: BoxDecoration(
                                        color: sel
                                            ? textColor
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(18),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        c,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: sel
                                              ? (isDark
                                                  ? Colors.black
                                                  : Colors.white)
                                              : textColor,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            isAr
                                ? 'يُعرض الكاش والإجمالي بهذه العملة. تُحوّل الأسهم بالعملات الأخرى تلقائيًا.'
                                : 'Its cash and total are shown in this currency. Stocks in another currency are converted.',
                            style: TextStyle(fontSize: 12.5, color: mutedColor),
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: headerHeight,
          child: AnimatedBuilder(
            animation: _newPortScrollCtrl,
            builder: (context, _) {
              final offset = _newPortScrollCtrl.hasClients
                  ? _newPortScrollCtrl.offset
                  : 0.0;
              final titleProgress = ((offset - 16.0) / 38.0).clamp(0.0, 1.0);
              final curve = Curves.easeOutCubic.transform(titleProgress);
              final incomingX =
                  isAr ? (1.0 - curve) * 60.0 : -(1.0 - curve) * 60.0;
              final incomingY = (1.0 - curve) * 12.0;
              final incomingScale = 0.85 + 0.15 * curve;

              return Stack(
                fit: StackFit.expand,
                children: [
                  Container(color: pageBg),
                  Padding(
                    padding: EdgeInsetsDirectional.fromSTEB(
                        12, topInset + 4, 12, 4),
                    child: Row(
                      children: [
                        AppGlassBackButton(
                          isDarkMode: isDark,
                          onPressed: () {
                            setState(() =>
                                _step = _portfolios.isEmpty ? 1 : 2);
                          },
                        ),
                        Expanded(
                          child: Center(
                            child: titleProgress <= 0.0
                                ? const SizedBox.shrink()
                                : Transform.translate(
                                    offset: Offset(incomingX, incomingY),
                                    child: Transform.scale(
                                      scale: incomingScale,
                                      child: Opacity(
                                        opacity: titleProgress,
                                        child: Text(
                                          isAr
                                              ? 'أين تحتفظ بها؟'
                                              : 'Where do you hold it?',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: -0.3,
                                            color: textColor,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(width: 44),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        Positioned(
          left: 28,
          right: 28,
          bottom: 0,
          child: SafeArea(
            top: false,
            left: false,
            right: false,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SizedBox(
                height: 48,
                child: Material(
                  color: floatingBtnBg,
                  borderRadius: BorderRadius.circular(24),
                  elevation: canCreate ? 4 : 0,
                  shadowColor: Colors.black.withValues(alpha: 0.20),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(24),
                    onTap: (_creatingPortfolio || !canCreate)
                        ? null
                        : _submitNewPortfolio,
                    child: Center(
                      child: _creatingPortfolio
                          ? _buildPlatformLoader(
                              isIOS,
                              isDark,
                              color: floatingBtnFg,
                            )
                          : Text(
                              isAr ? 'إنشاء المحفظة' : 'Create Portfolio',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: floatingBtnFg,
                              ),
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
