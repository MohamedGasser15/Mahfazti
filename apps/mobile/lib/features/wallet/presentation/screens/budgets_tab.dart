import 'dart:async';
import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:my_wallet/core/widgets/app_adaptive_text_field.dart';
import 'package:flutter/services.dart';
import 'package:neo_cupertino/neo_cupertino.dart';
import 'package:my_wallet/core/constants/currency_constants.dart';
import 'package:my_wallet/core/data/offline_session_service.dart';
import 'package:my_wallet/core/data/request_coordinator.dart';
import 'package:my_wallet/core/data/resource_state.dart';
import 'package:my_wallet/core/extensions/context_extensions.dart';
import 'package:my_wallet/core/services/message_service.dart';
import 'package:my_wallet/core/services/wallet_cache_service.dart';
import 'package:my_wallet/core/services/wallet_data_sync_service.dart';
import 'package:my_wallet/core/utils/app_responsive.dart';
import 'package:my_wallet/core/utils/money_formatter.dart';
import 'package:my_wallet/core/themes/ios_system_colors.dart';
import 'package:my_wallet/core/widgets/app_back_button.dart';
import 'package:my_wallet/core/widgets/app_progress_indicator.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/data/models/budget_models.dart';
import 'package:my_wallet/features/wallet/data/models/category_group_model.dart';
import 'package:my_wallet/features/wallet/data/repositories/category_group_service.dart';
import 'package:my_wallet/features/wallet/data/repositories/category_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';
import 'package:my_wallet/features/wallet/presentation/utils/category_icon_helper.dart';
import 'package:my_wallet/features/settings/presentation/screens/categories_management_screen.dart';

enum _BudgetCategoryFilter { all, noBudget }

enum _GroupConflictResolution { raiseGroup, keepGroup, cancel }

class BudgetsTab extends StatefulWidget {
  final ValueListenable<int>? openMonthlyBudgetTrigger;
  final WalletRepository? repository;
  final CategoryRepository? categoryRepository;

  const BudgetsTab({
    super.key,
    this.openMonthlyBudgetTrigger,
    this.repository,
    this.categoryRepository,
  });

  @override
  State<BudgetsTab> createState() => _BudgetsTabState();
}

class _BudgetsTabState extends State<BudgetsTab>
    with AutomaticKeepAliveClientMixin<BudgetsTab> {
  @override
  bool get wantKeepAlive => true;

  late final WalletRepository _repository =
      widget.repository ?? WalletRepository();
  late final CategoryRepository _categoryRepository =
      widget.categoryRepository ?? CategoryRepository();
  _BudgetCategoryFilter _categoryFilter = _BudgetCategoryFilter.all;
  StreamSubscription<void>? _syncSubscription;
  StreamSubscription<void>? _groupsSubscription;
  StreamSubscription<ResourceState<BudgetDto>>? _budgetSwrSub;
  bool _isLoading = true;
  bool _isBackgroundRefreshing = false;
  bool _isBudgetOffline = false;
  DateTime? _budgetLastUpdatedAt;
  bool _isSaving = false;
  String? _loadError;
  String _currencyCode = 'EGP';
  String get _budgetCurrencyCode => _budgetData?.baseCurrency ?? 'EGP';
  String _activeUserScope = 'guest';
  late int _selectedMonth = DateTime.now().month;
  late int _selectedYear = DateTime.now().year;
  int _budgetRequestId = 0;
  BudgetDto? _budgetData;
  List<CategoryGroup> _groups = [];
  Map<int, String> _categoryGroupMap = {};
  final Set<String> _collapsedGroupIds = {};
  bool _hasInitializedCollapseState = false;

  void _applyInitialCollapseState(List<CategoryGroup> groups) {
    if (_hasInitializedCollapseState || groups.isEmpty) return;
    _hasInitializedCollapseState = true;
    for (final g in groups.skip(1)) {
      _collapsedGroupIds.add(g.id);
    }
    _collapsedGroupIds.add('ungrouped');
  }

  @override
  void initState() {
    super.initState();
    SharedPrefs.currencyNotifier.addListener(_onCurrencyPreferenceChanged);
    widget.openMonthlyBudgetTrigger?.addListener(_onOpenMonthlyBudgetTriggered);
    _loadInitialData();
    _syncSubscription = WalletDataSyncService.onDataChanged.listen((_) {
      if (mounted) {
        WalletCacheService.invalidateScopedBudget(userScope: _activeUserScope);
        _loadBudget(forceRefresh: true);
        _loadGroups();
      }
    });
    _groupsSubscription = CategoryGroupService.onGroupsChanged.listen((_) {
      if (mounted) {
        _loadGroups();
      }
    });
  }

  @override
  void didUpdateWidget(covariant BudgetsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.openMonthlyBudgetTrigger != widget.openMonthlyBudgetTrigger) {
      oldWidget.openMonthlyBudgetTrigger?.removeListener(
        _onOpenMonthlyBudgetTriggered,
      );
      widget.openMonthlyBudgetTrigger?.addListener(
        _onOpenMonthlyBudgetTriggered,
      );
    }
  }

  void _onOpenMonthlyBudgetTriggered() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final isDarkMode = Theme.of(context).brightness == Brightness.dark;
      _showSetMonthlyBudgetDialog(isDarkMode);
    });
  }

  @override
  void dispose() {
    widget.openMonthlyBudgetTrigger?.removeListener(
      _onOpenMonthlyBudgetTriggered,
    );
    SharedPrefs.currencyNotifier.removeListener(_onCurrencyPreferenceChanged);
    _syncSubscription?.cancel();
    _groupsSubscription?.cancel();
    _budgetSwrSub?.cancel();
    super.dispose();
  }

  void _onCurrencyPreferenceChanged() {
    if (!mounted) return;
    final nextCode = SharedPrefs.currencyNotifier.value.trim().toUpperCase();
    final normalized = nextCode.isEmpty ? 'EGP' : nextCode;
    if (normalized == _currencyCode) return;
    setState(() {
      _currencyCode = normalized;
      _budgetData = null;
      _isBudgetOffline = false;
      _budgetLastUpdatedAt = null;
      _loadError = null;
    });
    unawaited(_loadBudget());
  }

  Future<void> _loadInitialData() async {
    final code = await SharedPrefs.getCurrency();
    if (mounted) {
      setState(() => _currencyCode = code ?? 'EGP');
      await Future.wait([_loadBudget(), _loadGroups()]);
    }
  }

  Future<void> _loadGroups() async {
    try {
      final localGroups = await CategoryGroupService.getLocalGroups();
      final localMappings =
          await CategoryGroupService.getCategoryGroupMappings();
      if (mounted && localGroups.isNotEmpty) {
        setState(() {
          _groups = localGroups;
          _categoryGroupMap = localMappings;
          _applyInitialCollapseState(localGroups);
        });
      }

      final groups = await CategoryGroupService.getGroups();
      final mappings = await CategoryGroupService.getCategoryGroupMappings();
      if (mounted) {
        setState(() {
          _groups = groups;
          _categoryGroupMap = mappings;
          _applyInitialCollapseState(groups);
        });
      }
    } catch (_) {}
  }

  Future<void> _changeMonth(int delta) async {
    final nextDate = DateTime(_selectedYear, _selectedMonth + delta, 1);
    setState(() {
      _selectedMonth = nextDate.month;
      _selectedYear = nextDate.year;
      _loadError = null;
      // Never show another month's budget while switching months
      if (_budgetData != null &&
          (_budgetData!.month != _selectedMonth ||
              _budgetData!.year != _selectedYear)) {
        _budgetData = null;
      }
    });
    await _loadBudget();
  }

  Future<void> _loadBudget({bool forceRefresh = false}) async {
    final userScope = WalletCacheService.resolveCurrentUserScope();
    final reqMonth = _selectedMonth;
    final reqYear = _selectedYear;
    final reqCurrency = _currencyCode;
    if (userScope != _activeUserScope) {
      _activeUserScope = userScope;
      if (mounted) {
        setState(() {
          _budgetData = null;
          _isBudgetOffline = false;
          _budgetLastUpdatedAt = null;
          _loadError = null;
        });
      }
    }

    final reqId = ++_budgetRequestId;
    await _budgetSwrSub?.cancel();
    if (!mounted) return;

    final completer = Completer<void>();
    _budgetSwrSub = _repository
        .loadBudgetSwr(
          month: reqMonth,
          year: reqYear,
          displayCurrency: reqCurrency,
          priority: RequestPriority.high,
          forceRefresh: forceRefresh,
        )
        .listen(
          (state) {
            if (!mounted ||
                reqId != _budgetRequestId ||
                reqMonth != _selectedMonth ||
                reqYear != _selectedYear ||
                reqCurrency != _currencyCode ||
                userScope != WalletCacheService.resolveCurrentUserScope()) {
              if (!completer.isCompleted) completer.complete();
              return;
            }

            final budget = state.data;
            if (budget != null &&
                budget.month == reqMonth &&
                budget.year == reqYear) {
              final mergedMap = Map<int, String>.from(_categoryGroupMap);
              for (final cat in budget.categoryBudgets) {
                if (cat.groupId != null && cat.groupId!.isNotEmpty) {
                  mergedMap[cat.categoryId] = cat.groupId!;
                } else {
                  mergedMap.remove(cat.categoryId);
                }
              }
              var nextGroups = _groups;
              if (budget.groupBudgets.isNotEmpty) {
                final existingIds = _groups.map((g) => g.id).toSet();
                final extraGroups = budget.groupBudgets
                    .where((gb) => !existingIds.contains(gb.groupId))
                    .map(
                      (gb) => CategoryGroup(
                        id: gb.groupId,
                        name: gb.groupName,
                        colorValue: gb.colorValue,
                        iconIndex: gb.iconIndex,
                        createdAt: DateTime.now(),
                      ),
                    )
                    .toList();
                if (extraGroups.isNotEmpty) {
                  nextGroups = [..._groups, ...extraGroups];
                }
              }

              setState(() {
                _budgetData = budget;
                _categoryGroupMap = mergedMap;
                _groups = nextGroups;
                _isLoading = false;
                _isBackgroundRefreshing = state.isRefreshing;
                _isBudgetOffline = state.isOffline;
                _budgetLastUpdatedAt = state.updatedAt;
                _loadError = state.error != null && !state.isOffline
                    ? state.error.toString()
                    : null;
              });

              if (!state.isCached && !state.isOffline) {
                unawaited(
                  WalletCacheService.saveScopedBudget(
                    userScope: userScope,
                    year: reqYear,
                    month: reqMonth,
                    startDay: budget.billingCycleStartDay,
                    currency: reqCurrency,
                    data: budget.toJson(),
                  ).catchError((_) {}),
                );
              }
            } else {
              setState(() {
                _isLoading = state.isRefreshing && !state.hasData;
                _isBackgroundRefreshing = state.isRefreshing;
                _isBudgetOffline = state.isOffline;
                _budgetLastUpdatedAt = state.updatedAt;
                _loadError = state.error != null
                    ? (state.isOffline
                          ? OfflineSessionService.formatOfflineMutationError(
                              Localizations.localeOf(context).languageCode ==
                                  'ar',
                            )
                          : state.error.toString())
                    : null;
              });
            }

            if (!state.isRefreshing && !completer.isCompleted) {
              completer.complete();
            }
          },
          onError: (Object e) {
            if (!mounted ||
                reqId != _budgetRequestId ||
                reqMonth != _selectedMonth ||
                reqYear != _selectedYear) {
              if (!completer.isCompleted) completer.complete();
              return;
            }
            setState(() {
              _isLoading = false;
              _isBackgroundRefreshing = false;
              _loadError = e.toString().replaceFirst('Exception: ', '');
            });
            if (!completer.isCompleted) completer.complete();
          },
          onDone: () {
            if (!completer.isCompleted) completer.complete();
          },
        );
    return completer.future;
  }

  Future<void> _fetchBudgetFromApi({bool silent = false}) =>
      _loadBudget(forceRefresh: true);

  Widget _buildUnifiedSheetHeader({
    required BuildContext sheetContext,
    required String title,
    required bool isDarkMode,
  }) {
    final isIOS =
        Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
              color: isDarkMode ? Colors.white : const Color(0xFF09090B),
            ),
          ),
        ),
        const SizedBox(width: 12),
        if (isIOS)
          GlassButton(
            width: 40,
            height: 40,
            shape: const LiquidOval(),
            useOwnLayer: true,
            quality: GlassQuality.premium,
            settings: isDarkMode
                ? LiquidGlassSettings.ios27Dark.copyWith(
                    glassColor: const Color(0x18FFFFFF),
                    frostOpacity: 0.65,
                  )
                : LiquidGlassSettings.ios27Light.copyWith(
                    glassColor: const Color(0x80F8F8F8),
                    frostOpacity: 0.65,
                  ),
            onTap: () {
              HapticFeedback.selectionClick();
              Navigator.pop(sheetContext);
            },
            icon: Icon(
              CupertinoIcons.xmark,
              size: 18,
              color: isDarkMode ? Colors.white : const Color(0xFF18181B),
            ),
          )
        else
          InkWell(
            onTap: () => Navigator.pop(sheetContext),
            borderRadius: BorderRadius.circular(999),
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: isDarkMode
                    ? const Color(0xFF22222A)
                    : const Color(0xFFF4F4F5),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.close_rounded,
                size: 18,
                color: isDarkMode ? Colors.grey[300] : Colors.grey[700],
              ),
            ),
          ),
      ],
    );
  }

  Future<T?> _presentBudgetGlassSheet<T>({
    required WidgetBuilder builder,
    double halfSize = 0.56,
    double fullSize = 0.82,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GlassModalSheet.show<T>(
      context: context,
      useRootNavigator: true,
      platformViewBackdrop: false,
      halfSize: halfSize,
      fullSize: fullSize,
      initialState: GlassSheetState.half,
      topBorderRadius: 38,
      fullTopBorderRadius: 38,
      horizontalMargin: 0,
      bottomMargin: 0,
      bottomBorderRadius: 0,
      fullBottomBorderRadius: 0,
      showDragIndicator: true,
      dragIndicatorColor: isDark
          ? Colors.white.withValues(alpha: 0.35)
          : const Color(0x33000000),
      barrierColor: isDark ? const Color(0x80000000) : const Color(0x33000000),
      interactionScale: 1.0,
      stretch: 0,
      enableInteractionGlow: false,
      enableSaturationGlow: false,
      fillThreshold: 1.0,
      expandedColor: const Color(0xFFF7F8F8),
      expandedDarkColor: const Color(0xFF16161A),
      quality: GlassQuality.minimal,
      settings: LiquidGlassSettings(
        thickness: 0,
        blur: 0,
        glassColor: isDark ? const Color(0xFF16161A) : const Color(0xFFF7F8F8),
        chromaticAberration: 0,
        lightIntensity: 0,
        ambientStrength: 0,
        fresnelStrength: 0,
        refractiveIndex: 1,
        saturation: 1,
        glowIntensity: 0,
        shadowElevation: 0,
        whitenStrength: 0,
        bodyMode: GlassBodyMode.clear,
      ),
      builder: (sheetCtx) => Material(
        type: MaterialType.transparency,
        child: DefaultTextStyle(
          style: Theme.of(
            sheetCtx,
          ).textTheme.bodyMedium!.copyWith(decoration: TextDecoration.none),
          child: builder(sheetCtx),
        ),
      ),
    );
  }

  Widget _buildBudgetAmountField({
    required TextEditingController controller,
    required bool isDarkMode,
    String? hint,
  }) {
    final field = AppAdaptiveTextField(
      controller: controller,
      keyboardAppearance: isDarkMode ? Brightness.dark : Brightness.light,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: const [MoneyInputFormatter()],
      autofocus: !Platform.isIOS,
      style: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w800,
        color: isDarkMode ? Colors.white : Colors.black,
      ),
      decoration: InputDecoration(
        border: InputBorder.none,
        hintText: hint ?? '0',
        prefixIcon: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(
            _budgetCurrencyCode,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
            ),
          ),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: 0),
      ),
    );

    if (Platform.isIOS) {
      return GlassContainer(
        height: 64,
        shape: const LiquidRoundedSuperellipse(borderRadius: 16),
        useOwnLayer: true,
        quality: GlassQuality.premium,
        settings: isDarkMode
            ? LiquidGlassSettings.ios27Dark.copyWith(
                glassColor: const Color(0x18FFFFFF),
                frostOpacity: 0.55,
              )
            : LiquidGlassSettings.ios27Light.copyWith(
                glassColor: const Color(0x80FFFFFF),
                frostOpacity: 0.55,
              ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: field,
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF09090B) : const Color(0xFFF4F4F5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDarkMode ? const Color(0xFF27272A) : const Color(0xFFE4E4E7),
        ),
      ),
      child: field,
    );
  }

  Future<double?> _askIosBudgetAmount({
    required String title,
    required String message,
    required bool isDarkMode,
    required double currentAmount,
    String? removeLabel,
  }) async {
    var inputValue = currentAmount > 0
        ? MoneyFormatter.formatForInput(currentAmount)
        : '';
    var prompt = message;

    while (mounted) {
      var action = 'cancel';
      final value = await NeoAlertDialog.inputShow(
        context: context,
        title: title,
        message: prompt,
        isDark: isDarkMode,
        input: NeoAlertDialogInput(
          placeholder: _budgetCurrencyCode,
          initialValue: inputValue,
          keyboardType: TextInputType.number,
        ),
        actions: [
          DialogAction(
            title: context.l10n.cancel,
            role: DialogActionRole.cancel,
            onPressed: () => action = 'cancel',
          ),
          DialogAction(
            title: context.l10n.save,
            role: DialogActionRole.standard,
            onPressed: () => action = 'save',
          ),
          if (currentAmount > 0 && removeLabel != null)
            DialogAction(
              title: removeLabel,
              role: DialogActionRole.destructive,
              onPressed: () => action = 'remove',
            ),
        ],
      );
      if (!mounted || action == 'cancel') return null;
      if (action == 'remove') return 0;

      final amount = MoneyFormatter.parse(value);
      if (amount != null && amount.isFinite && amount >= 0) return amount;
      inputValue = value ?? '';
      prompt = '${context.l10n.pleaseEnterValidAmount}\n$message';
    }
    return null;
  }

  Future<T?> _showUnifiedBudgetSheet<T>({
    required bool isDarkMode,
    required Widget Function(BuildContext sheetContext) builder,
    Widget Function(BuildContext sheetContext)? header,
    Widget Function(BuildContext sheetContext)? footer,
    double halfSize = 0.56,
    double fullSize = 0.85,
  }) {
    if (Platform.isIOS) {
      return _presentBudgetGlassSheet<T>(
        halfSize: halfSize,
        fullSize: fullSize,
        builder: (ctx) => Material(
          type: MaterialType.transparency,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                12,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: footer == null
                  ? SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: builder(ctx),
                    )
                  : Column(
                      children: [
                        if (header != null) ...[
                          header(ctx),
                          const SizedBox(height: 18),
                        ],
                        Expanded(
                          child: SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            child: builder(ctx),
                          ),
                        ),
                        const SizedBox(height: 12),
                        footer(ctx),
                      ],
                    ),
            ),
          ),
        ),
      );
    }

    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        decoration: BoxDecoration(
          color: isDarkMode ? const Color(0xFF141418) : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(
            color: isDarkMode
                ? const Color(0xFF27272A)
                : const Color(0xFFE4E4E7),
            width: 1,
          ),
        ),
        child: SafeArea(
          top: false,
          child: footer == null
              ? SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDarkMode
                          ? const Color(0xFF2E2E36)
                          : const Color(0xFFD4D4D8),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                builder(ctx),
              ],
            ),
          )
              : SizedBox(
                  height: MediaQuery.sizeOf(ctx).height * halfSize,
                  child: Column(
                    children: [
                      Center(
                        child: Container(
                          width: 38,
                          height: 4,
                          decoration: BoxDecoration(
                            color: isDarkMode
                                ? const Color(0xFF2E2E36)
                                : const Color(0xFFD4D4D8),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (header != null) ...[
                        header(ctx),
                        const SizedBox(height: 18),
                      ],
                      Expanded(
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          child: builder(ctx),
                        ),
                      ),
                      const SizedBox(height: 12),
                      footer(ctx),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Future<BudgetApplyScope?> _askApplyScope({
    required bool isDarkMode,
    required bool isAr,
  }) async {
    if (Platform.isIOS) {
      BudgetApplyScope? selectedScope;
      await NeoAlertDialog.show(
        context: context,
        title: context.l10n.applyToWhichMonths,
        message: context.l10n.chooseWhetherThisLimitApplies,
        isDark: isDarkMode,
        actions: [
          DialogAction(
            title: context.l10n.thisMonthOnly,
            role: DialogActionRole.standard,
            onPressed: () => selectedScope = BudgetApplyScope.thisMonth,
          ),
          DialogAction(
            title: context.l10n.fromNowOn,
            role: DialogActionRole.standard,
            onPressed: () => selectedScope = BudgetApplyScope.fromNowOn,
          ),
          DialogAction(
            title: context.l10n.cancel,
            role: DialogActionRole.cancel,
            onPressed: () {},
          ),
        ],
      );
      return selectedScope;
    }

    final monthName = DateFormat(
      'MMMM yyyy',
      isAr ? 'ar' : 'en',
    ).format(DateTime(_selectedYear, _selectedMonth, 1));
    final borderColor = isDarkMode
        ? const Color(0xFF27272A)
        : const Color(0xFFE4E4E7);

    Widget buildScopeCard({
      required Key key,
      required String badge,
      required String title,
      required String subtitle,
      required bool highlighted,
      required VoidCallback onTap,
    }) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          key: key,
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: highlighted
                  ? (isDarkMode
                        ? const Color(0xFF202028)
                        : const Color(0xFFF4F4F5))
                  : (isDarkMode
                        ? const Color(0xFF1A1A20)
                        : const Color(0xFFFAFAFC)),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: highlighted
                    ? (isDarkMode ? Colors.white : const Color(0xFF09090B))
                    : borderColor,
                width: highlighted ? 1.3 : 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: highlighted
                        ? (isDarkMode ? Colors.white : const Color(0xFF09090B))
                        : (isDarkMode
                              ? const Color(0xFF272730)
                              : const Color(0xFFE4E4E7)),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      badge,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: highlighted
                            ? (isDarkMode ? Colors.black : Colors.white)
                            : (isDarkMode ? Colors.white : Colors.black),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: isDarkMode ? Colors.white : Colors.black,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.35,
                          color: isDarkMode
                              ? Colors.grey[400]
                              : Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  appForwardIconOf(context),
                  size: 14,
                  color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                ),
              ],
            ),
          ),
        ),
      );
    }

    return _showUnifiedBudgetSheet<BudgetApplyScope>(
      isDarkMode: isDarkMode,
      halfSize: 0.44,
      fullSize: 0.64,
      builder: (dlgCtx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildUnifiedSheetHeader(
            sheetContext: dlgCtx,
            title: context.l10n.applyToWhichMonths,
            isDarkMode: isDarkMode,
          ),
          const SizedBox(height: 6),
          Text(
            context.l10n.chooseWhetherThisChangeIs,
            style: TextStyle(
              fontSize: 12.5,
              color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
            ),
          ),
          const SizedBox(height: 16),
          buildScopeCard(
            key: const ValueKey('budget_scope_this_month'),
            badge: '1',
            title: context.l10n.thisMonthOnly,
            subtitle: isAr
                ? 'يعدّل $monthName فقط دون تغيير الشهور القادمة'
                : 'Updates $monthName only without changing future months',
            highlighted: false,
            onTap: () => Navigator.pop(dlgCtx, BudgetApplyScope.thisMonth),
          ),
          const SizedBox(height: 10),
          buildScopeCard(
            key: const ValueKey('budget_scope_from_now_on'),
            badge: '∞',
            title: context.l10n.fromNowOn,
            subtitle: context.l10n.appliesThisLimitToThis,
            highlighted: true,
            onTap: () => Navigator.pop(dlgCtx, BudgetApplyScope.fromNowOn),
          ),
          const SizedBox(height: 12),
          TextButton(
            key: const ValueKey('budget_scope_cancel'),
            onPressed: () => Navigator.pop(dlgCtx, null),
            child: Text(
              context.l10n.cancel,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<bool> _saveMonthlyBudgetFlow(
    double amount, {
    required bool isDarkMode,
    required bool isAr,
    BudgetApplyScope? explicitScope,
  }) async {
    if (_isSaving) return false;
    final scope =
        explicitScope ??
        await _askApplyScope(isDarkMode: isDarkMode, isAr: isAr);
    if (scope == null) return false;
    if (_isBudgetOffline) {
      if (mounted) {
        MessageService.showError(
          context: context,
          message: OfflineSessionService.formatOfflineMutationError(
            Localizations.localeOf(context).languageCode == 'ar',
          ),
        );
      }
      return false;
    }

    final targetMonth = _selectedMonth;
    final targetYear = _selectedYear;
    setState(() => _isSaving = true);
    try {
      await _repository.updateMonthlyBudget(
        amount,
        month: targetMonth,
        year: targetYear,
        scope: scope,
      );
      await WalletCacheService.invalidateScopedBudget(
        userScope: _activeUserScope,
      );
      await _fetchBudgetFromApi(silent: true);
      WalletDataSyncService.notifyDataChanged();
      if (mounted) {
        MessageService.showSuccess(
          context: context,
          message: amount > 0
              ? context.l10n.budgetUpdatedSuccessfully
              : context.l10n.monthlyBudgetRemoved,
        );
      }
      return true;
    } catch (e) {
      if (mounted) {
        MessageService.showError(
          context: context,
          message: e.toString().replaceFirst('Exception: ', ''),
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  double _childrenBudgetSumForGroup(
    String groupId, {
    int? overrideCategoryId,
    double? overrideCategoryBudget,
  }) {
    final cats = _budgetData?.categoryBudgets ?? const <CategoryBudgetDto>[];
    double sum = 0.0;
    bool seenOverride = false;
    for (final c in cats) {
      final inGroup = _categoryGroupMap[c.categoryId] == groupId;
      if (overrideCategoryId != null && c.categoryId == overrideCategoryId) {
        seenOverride = true;
        sum += overrideCategoryBudget ?? c.budget;
      } else if (inGroup && c.budget > 0) {
        sum += c.budget;
      }
    }
    if (overrideCategoryId != null &&
        !seenOverride &&
        (overrideCategoryBudget ?? 0) > 0) {
      sum += overrideCategoryBudget!;
    }
    return sum;
  }

  double _groupBudgetCapFor(String groupId) {
    final g = (_budgetData?.groupBudgets ?? const <GroupBudgetDto>[])
        .where((gb) => gb.groupId == groupId)
        .firstOrNull;
    return g?.budgetAmount ?? 0.0;
  }

  Future<_GroupConflictResolution> _confirmGroupBudgetConflict({
    required String groupName,
    required double groupLimit,
    required double childrenTotal,
    required bool isDarkMode,
    required bool isAr,
  }) async {
    final title = context.l10n.exceedsGroupBudget;
    final message = isAr
        ? 'مجموع حدود الفئات داخل "$groupName" (${_formatAmount(childrenTotal)}) أصبح أعلى من حد المجموعة (${_formatAmount(groupLimit)}).'
        : 'Category limits in "$groupName" (${_formatAmount(childrenTotal)}) exceed the group limit (${_formatAmount(groupLimit)}).';
    final raiseLabel = isAr
        ? 'رفع حد المجموعة إلى ${_formatAmount(childrenTotal)}'
        : 'Raise group limit to ${_formatAmount(childrenTotal)}';
    final keepLabel = isAr
        ? 'الاحتفاظ بحد المجموعة (${_formatAmount(groupLimit)})'
        : 'Keep group limit (${_formatAmount(groupLimit)})';

    if (Platform.isIOS) {
      var resolution = _GroupConflictResolution.cancel;
      await NeoAlertDialog.show(
        context: context,
        title: title,
        message: message,
        isDark: isDarkMode,
        actions: [
          NeoDialogAction(
            title: raiseLabel,
            role: NeoDialogActionRole.standard,
            onPressed: () {
              resolution = _GroupConflictResolution.raiseGroup;
            },
          ),
          NeoDialogAction(
            title: keepLabel,
            role: NeoDialogActionRole.standard,
            onPressed: () {
              resolution = _GroupConflictResolution.keepGroup;
            },
          ),
          NeoDialogAction(
            title: context.l10n.cancel,
            role: NeoDialogActionRole.cancel,
            onPressed: () {
              resolution = _GroupConflictResolution.cancel;
            },
          ),
        ],
      );
      return resolution;
    }

    final result = await showDialog<_GroupConflictResolution>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        backgroundColor: isDarkMode ? const Color(0xFF18181D) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: isDarkMode ? Colors.white : Colors.black,
          ),
        ),
        content: Text(
          message,
          style: TextStyle(
            fontSize: 13.5,
            color: isDarkMode ? Colors.grey[300] : Colors.grey[700],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(dlgCtx, _GroupConflictResolution.cancel),
            child: Text(context.l10n.cancel),
          ),
          TextButton(
            onPressed: () =>
                Navigator.pop(dlgCtx, _GroupConflictResolution.keepGroup),
            child: Text(keepLabel),
          ),
          ElevatedButton(
            onPressed: () =>
                Navigator.pop(dlgCtx, _GroupConflictResolution.raiseGroup),
            style: ElevatedButton.styleFrom(
              backgroundColor: isDarkMode
                  ? Colors.white
                  : const Color(0xFF09090B),
              foregroundColor: isDarkMode ? Colors.black : Colors.white,
            ),
            child: Text(raiseLabel),
          ),
        ],
      ),
    );
    return result ?? _GroupConflictResolution.cancel;
  }

  Future<bool> _saveCategoryBudgetFlow(
    int categoryId,
    double amount, {
    required bool isDarkMode,
    required bool isAr,
    BudgetApplyScope? explicitScope,
  }) async {
    if (_isSaving) return false;

    final groupId = _categoryGroupMap[categoryId];
    double? raiseGroupTo;

    if (amount > 0 && groupId != null) {
      final groupCap = _groupBudgetCapFor(groupId);
      if (groupCap > 0) {
        final projectedSum = _childrenBudgetSumForGroup(
          groupId,
          overrideCategoryId: categoryId,
          overrideCategoryBudget: amount,
        );
        if (projectedSum > groupCap) {
          final groupName =
              _groups.where((g) => g.id == groupId).firstOrNull?.localizedName(isAr) ??
              (context.l10n.group);
          final res = await _confirmGroupBudgetConflict(
            groupName: groupName,
            groupLimit: groupCap,
            childrenTotal: projectedSum,
            isDarkMode: isDarkMode,
            isAr: isAr,
          );
          if (res == _GroupConflictResolution.cancel) return false;
          if (res == _GroupConflictResolution.raiseGroup) {
            raiseGroupTo = projectedSum;
          }
        }
      }
    }

    final scope =
        explicitScope ??
        await _askApplyScope(isDarkMode: isDarkMode, isAr: isAr);
    if (scope == null) return false;
    if (_isBudgetOffline) {
      if (mounted) {
        MessageService.showError(
          context: context,
          message: OfflineSessionService.formatOfflineMutationError(isAr),
        );
      }
      return false;
    }

    final targetMonth = _selectedMonth;
    final targetYear = _selectedYear;
    setState(() => _isSaving = true);
    try {
      if (raiseGroupTo != null && groupId != null) {
        await _repository.applyBudgetCategoryMutation(
          categoryId: categoryId,
          categoryBudget: amount,
          groupBudgetGroupId: groupId,
          groupBudget: raiseGroupTo,
          month: targetMonth,
          year: targetYear,
          scope: scope,
        );
      } else {
        await _repository.updateCategoryBudget(
          categoryId,
          amount,
          month: targetMonth,
          year: targetYear,
          scope: scope,
        );
      }
      await WalletCacheService.invalidateScopedBudget(
        userScope: _activeUserScope,
      );
      await _fetchBudgetFromApi(silent: true);
      WalletDataSyncService.notifyDataChanged();
      if (mounted) {
        MessageService.showSuccess(
          context: context,
          message: amount <= 0
              ? (context.l10n.budgetRemoved2)
              : context.l10n.categoryBudgetUpdated,
        );
      }
      return true;
    } catch (e) {
      if (mounted) {
        MessageService.showError(
          context: context,
          message: e.toString().replaceFirst('Exception: ', ''),
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<bool> _saveGroupBudgetFlow(
    String groupId,
    double amount, {
    required bool isDarkMode,
    required bool isAr,
    BudgetApplyScope? explicitScope,
  }) async {
    if (_isSaving) return false;

    var effectiveAmount = amount;
    if (effectiveAmount > 0) {
      final childrenTotal = _childrenBudgetSumForGroup(groupId);
      if (childrenTotal > effectiveAmount) {
        final groupName =
            _groups.where((g) => g.id == groupId).firstOrNull?.localizedName(isAr) ??
            (context.l10n.group);
        final res = await _confirmGroupBudgetConflict(
          groupName: groupName,
          groupLimit: effectiveAmount,
          childrenTotal: childrenTotal,
          isDarkMode: isDarkMode,
          isAr: isAr,
        );
        if (res == _GroupConflictResolution.cancel) return false;
        if (res == _GroupConflictResolution.raiseGroup) {
          effectiveAmount = childrenTotal;
        }
      }
    }

    final scope =
        explicitScope ??
        await _askApplyScope(isDarkMode: isDarkMode, isAr: isAr);
    if (scope == null) return false;
    if (_isBudgetOffline) {
      if (mounted) {
        MessageService.showError(
          context: context,
          message: OfflineSessionService.formatOfflineMutationError(
            Localizations.localeOf(context).languageCode == 'ar',
          ),
        );
      }
      return false;
    }

    final targetMonth = _selectedMonth;
    final targetYear = _selectedYear;
    setState(() => _isSaving = true);
    try {
      await _repository.updateGroupBudget(
        groupId,
        effectiveAmount,
        month: targetMonth,
        year: targetYear,
        scope: scope,
      );
      await WalletCacheService.invalidateScopedBudget(
        userScope: _activeUserScope,
      );
      await _fetchBudgetFromApi(silent: true);
      WalletDataSyncService.notifyDataChanged();
      if (mounted) {
        MessageService.showSuccess(
          context: context,
          message: isAr
              ? (effectiveAmount > 0
                    ? 'تم حفظ حد المجموعة'
                    : 'تمت إزالة حد المجموعة')
              : (effectiveAmount > 0
                    ? 'Group budget saved'
                    : 'Group budget removed'),
        );
      }
      return true;
    } catch (e) {
      if (mounted) {
        MessageService.showError(
          context: context,
          message: e.toString().replaceFirst('Exception: ', ''),
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<bool> _createCategoryFromBudgetFlow({
    required String name,
    int? iconIndex,
    required String? groupId,
    required double budgetAmount,
    required bool isDarkMode,
    required bool isAr,
  }) async {
    if (_isSaving) return false;

    double? raiseGroupTo;
    BudgetApplyScope? scope;

    if (budgetAmount > 0 && groupId != null) {
      final groupCap = _groupBudgetCapFor(groupId);
      if (groupCap > 0) {
        final projectedSum = _childrenBudgetSumForGroup(groupId) + budgetAmount;
        if (projectedSum > groupCap) {
          final groupName =
              _groups.where((g) => g.id == groupId).firstOrNull?.localizedName(isAr) ??
              (context.l10n.group);
          final res = await _confirmGroupBudgetConflict(
            groupName: groupName,
            groupLimit: groupCap,
            childrenTotal: projectedSum,
            isDarkMode: isDarkMode,
            isAr: isAr,
          );
          if (res == _GroupConflictResolution.cancel) return false;
          if (res == _GroupConflictResolution.raiseGroup) {
            raiseGroupTo = projectedSum;
          }
        }
      }
    }

    if (budgetAmount > 0) {
      scope = await _askApplyScope(isDarkMode: isDarkMode, isAr: isAr);
      if (scope == null) return false;
    }

    setState(() => _isSaving = true);
    try {
      final createdCategoryId = await _repository.applyBudgetCategoryMutation(
        nameAr: name,
        nameEn: name,
        changeGroup: true,
        groupId: groupId,
        categoryBudget: budgetAmount > 0 ? budgetAmount : null,
        groupBudgetGroupId: raiseGroupTo != null ? groupId : null,
        groupBudget: raiseGroupTo,
        month: _selectedMonth,
        year: _selectedYear,
        scope: scope ?? BudgetApplyScope.thisMonth,
      );
      if (iconIndex != null &&
          iconIndex >= 0 &&
          iconIndex <
              CategoriesManagementScreen.availableCategoryIcons.length) {
        CategoryIconHelper.setCustomIcon(
          createdCategoryId,
          CategoriesManagementScreen.availableCategoryIcons[iconIndex],
        );
      }
      await WalletCacheService.invalidateScopedBudget(
        userScope: _activeUserScope,
      );
      await _fetchBudgetFromApi(silent: true);
      await _loadGroups();
      WalletDataSyncService.notifyDataChanged();
      if (mounted) {
        MessageService.showSuccess(
          context: context,
          message: context.l10n.categoryAddedSuccess,
        );
      }
      return true;
    } catch (e) {
      if (mounted) {
        MessageService.showError(
          context: context,
          message: e.toString().replaceFirst('Exception: ', ''),
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<bool> _deleteCategoryFromBudgetFlow(CategoryBudgetDto cat) async {
    if (_isSaving) return false;
    setState(() => _isSaving = true);
    try {
      await _categoryRepository.deleteCategory(cat.categoryId);
      await WalletCacheService.invalidateScopedBudget(
        userScope: _activeUserScope,
      );
      await _fetchBudgetFromApi(silent: true);
      await _loadGroups();
      WalletDataSyncService.notifyDataChanged();
      if (mounted) {
        MessageService.showSuccess(
          context: context,
          message: context.l10n.categoryDeletedSuccess,
        );
      }
      return true;
    } catch (e) {
      if (mounted) {
        MessageService.showError(
          context: context,
          message: e.toString().replaceFirst('Exception: ', ''),
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<bool> _moveCategoryToGroupFlow(
    CategoryBudgetDto cat,
    String? newGroupId, {
    required bool isDarkMode,
    required bool isAr,
  }) async {
    if (_isSaving) return false;
    final oldGroupId = _categoryGroupMap[cat.categoryId];
    if (oldGroupId == newGroupId) return true;

    double? raiseGroupTo;
    if (newGroupId != null && cat.budget > 0) {
      final groupCap = _groupBudgetCapFor(newGroupId);
      if (groupCap > 0) {
        final projectedSum =
            _childrenBudgetSumForGroup(newGroupId) + cat.budget;
        if (projectedSum > groupCap) {
          final groupName =
              _groups.where((g) => g.id == newGroupId).firstOrNull?.localizedName(isAr) ??
              (context.l10n.group);
          final res = await _confirmGroupBudgetConflict(
            groupName: groupName,
            groupLimit: groupCap,
            childrenTotal: projectedSum,
            isDarkMode: isDarkMode,
            isAr: isAr,
          );
          if (res == _GroupConflictResolution.cancel) return false;
          if (res == _GroupConflictResolution.raiseGroup) {
            raiseGroupTo = projectedSum;
          }
        }
      }
    }

    setState(() => _isSaving = true);
    try {
      await _repository.applyBudgetCategoryMutation(
        categoryId: cat.categoryId,
        changeGroup: true,
        groupId: newGroupId,
        groupBudgetGroupId: raiseGroupTo != null ? newGroupId : null,
        groupBudget: raiseGroupTo,
        month: _selectedMonth,
        year: _selectedYear,
      );
      await WalletCacheService.invalidateScopedBudget(
        userScope: _activeUserScope,
      );
      await _fetchBudgetFromApi(silent: true);
      await _loadGroups();
      WalletDataSyncService.notifyDataChanged();
      if (mounted) {
        MessageService.showSuccess(
          context: context,
          message: newGroupId == null
              ? (context.l10n.categoryRemovedFromGroup)
              : (context.l10n.categoryMovedToGroup),
        );
      }
      return true;
    } catch (e) {
      if (mounted) {
        MessageService.showError(
          context: context,
          message: e.toString().replaceFirst('Exception: ', ''),
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _showMoveCategoryToGroupSheet(
    CategoryBudgetDto cat,
    bool isDarkMode,
    bool isAr,
  ) async {
    final currentGroupId = _categoryGroupMap[cat.categoryId];
    final isIOS =
        Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    final categoryName = isAr ? cat.categoryNameAr : cat.categoryNameEn;

    Widget groupChoice({
      required String title,
      required IconData icon,
      required bool selected,
      required VoidCallback onTap,
      Color? groupColor,
      bool showChevron = false,
    }) {
      final labelColor = isIOS
          ? resolveIosSystemColor(context, CupertinoColors.label)
          : (isDarkMode ? Colors.white : const Color(0xFF09090B));
      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 64,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: isIOS
                          ? resolveIosSystemColor(
                              context,
                              CupertinoColors.tertiarySystemFill,
                            )
                          : (isDarkMode
                                ? const Color(0xFF27272A)
                                : const Color(0xFFF1F1F4)),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(icon, size: 18, color: labelColor),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                              color: labelColor,
                            ),
                          ),
                        ),
                        if (groupColor != null) ...[
                          const SizedBox(width: 7),
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: groupColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (selected) ...[
                    const SizedBox(width: 12),
                    Icon(CupertinoIcons.checkmark, size: 17, color: labelColor),
                  ] else if (showChevron) ...[
                    const SizedBox(width: 12),
                    Icon(
                      CupertinoIcons.chevron_forward,
                      size: 15,
                      color: isIOS
                          ? resolveIosSystemColor(
                              context,
                              CupertinoColors.secondaryLabel,
                            )
                          : (isDarkMode ? Colors.grey[400] : Colors.grey[600]),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    await _showUnifiedBudgetSheet<void>(
      isDarkMode: isDarkMode,
      halfSize: 0.68,
      fullSize: isIOS ? 0.9 : 0.72,
      header: (ctx) => _buildUnifiedSheetHeader(
        sheetContext: ctx,
        title: context.l10n.moveToGroup,
        isDarkMode: isDarkMode,
      ),
      footer: (ctx) => isIOS
          ? SizedBox(
              width: double.infinity,
              height: 56,
              child: CupertinoButton(
                padding: EdgeInsets.zero,
                color: resolveIosSystemColor(
                  context,
                  CupertinoColors.secondarySystemGroupedBackground,
                ),
                borderRadius: BorderRadius.circular(16),
                onPressed: () {
                  Navigator.pop(ctx);
                  _showAddGroupDialog(isDarkMode);
                },
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      CupertinoIcons.add,
                      size: 18,
                      color: resolveIosSystemColor(
                        context,
                        CupertinoColors.label,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      context.l10n.newGroup,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: resolveIosSystemColor(
                          context,
                          CupertinoColors.label,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Material(
                color: isIOS
                    ? resolveIosSystemColor(
                        context,
                        CupertinoColors.secondarySystemGroupedBackground,
                      )
                    : (isDarkMode
                          ? const Color(0xFF222228)
                          : const Color(0xFFF4F4F5)),
                child: groupChoice(
                  title: context.l10n.newGroup,
                  icon: isIOS ? CupertinoIcons.add : Icons.add_rounded,
                  selected: false,
                  showChevron: true,
                  onTap: () {
                    Navigator.pop(ctx);
                    _showAddGroupDialog(isDarkMode);
                  },
                ),
              ),
            ),
      builder: (ctx) => isIOS
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  context.l10n.category.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: resolveIosSystemColor(
                      context,
                      CupertinoColors.secondaryLabel,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  decoration: BoxDecoration(
                    color: resolveIosSystemColor(
                      context,
                      CupertinoColors.secondarySystemGroupedBackground,
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: resolveIosSystemColor(
                            context,
                            CupertinoColors.tertiarySystemFill,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          _getCategoryIcon(cat.categoryId, categoryName),
                          size: 19,
                          color: resolveIosSystemColor(
                            context,
                            CupertinoColors.label,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          categoryName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: resolveIosSystemColor(
                              context,
                              CupertinoColors.label,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  context.l10n.groups.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: resolveIosSystemColor(
                      context,
                      CupertinoColors.secondaryLabel,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Material(
                    color: resolveIosSystemColor(
                      context,
                      CupertinoColors.secondarySystemGroupedBackground,
                    ),
                    child: Column(
                      children: [
                        for (final group in _groups) ...[
                          if (group != _groups.first)
                            Container(
                              height: 1 / MediaQuery.devicePixelRatioOf(context),
                              margin: const EdgeInsetsDirectional.only(
                                start: 64,
                                end: 14,
                              ),
                              color: isDarkMode
                                  ? Color.alphaBlend(
                                      Colors.white.withValues(alpha: 0.075),
                                      resolveIosSystemColor(
                                        context,
                                        CupertinoColors.secondarySystemGroupedBackground,
                                      ),
                                    )
                                  : resolveIosSystemColor(
                                      context,
                                      CupertinoColors.label,
                                    ).withValues(alpha: 0.10),
                            ),
                          groupChoice(
                            title: group.localizedName(isAr),
                            icon: _getGroupIcon(group),
                            groupColor: group.color,
                            selected: currentGroupId == group.id,
                            onTap: () {
                              Navigator.pop(ctx);
                              _moveCategoryToGroupFlow(
                                cat,
                                group.id,
                                isDarkMode: isDarkMode,
                                isAr: isAr,
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Material(
                    color: resolveIosSystemColor(
                      context,
                      CupertinoColors.secondarySystemGroupedBackground,
                    ),
                    child: groupChoice(
                      title: context.l10n.noGroup,
                      icon: CupertinoIcons.square_stack_3d_down_dottedline,
                      selected: currentGroupId == null,
                      onTap: () {
                        Navigator.pop(ctx);
                        _moveCategoryToGroupFlow(
                          cat,
                          null,
                          isDarkMode: isDarkMode,
                          isAr: isAr,
                        );
                      },
                    ),
                  ),
                ),
              ],
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  context.l10n.category.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  decoration: BoxDecoration(
                    color: isDarkMode
                        ? const Color(0xFF222228)
                        : const Color(0xFFF4F4F5),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: isDarkMode
                              ? const Color(0xFF34343A)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          _getCategoryIcon(cat.categoryId, categoryName),
                          size: 19,
                          color: isDarkMode ? Colors.white : Colors.black,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          categoryName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: isDarkMode ? Colors.white : Colors.black,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  context.l10n.groups.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                  ),
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Material(
                    color: isDarkMode
                        ? const Color(0xFF222228)
                        : const Color(0xFFF4F4F5),
                    child: Column(
                      children: [
                        for (final group in _groups) ...[
                          if (group != _groups.first)
                            Divider(
                              height: 1,
                              indent: 64,
                              color: isDarkMode
                                  ? const Color(0xFF3F3F46)
                                  : const Color(0xFFE4E4E7),
                            ),
                          groupChoice(
                            title: group.localizedName(isAr),
                            icon: _getGroupIcon(group),
                            groupColor: group.color,
                            selected: currentGroupId == group.id,
                            onTap: () {
                              Navigator.pop(ctx);
                              _moveCategoryToGroupFlow(
                                cat,
                                group.id,
                                isDarkMode: isDarkMode,
                                isAr: isAr,
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Material(
                    color: isDarkMode
                        ? const Color(0xFF222228)
                        : const Color(0xFFF4F4F5),
                    child: groupChoice(
                      title: context.l10n.noGroup,
                      icon: Icons.layers_clear_outlined,
                      selected: currentGroupId == null,
                      onTap: () {
                        Navigator.pop(ctx);
                        _moveCategoryToGroupFlow(
                          cat,
                          null,
                          isDarkMode: isDarkMode,
                          isAr: isAr,
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  String _formatAmount(double amount) {
    final currency = _budgetData?.baseCurrency ?? 'EGP';
    final symbol = currencySymbols[currency] ?? currency;
    return '$symbol ${MoneyFormatter.format(amount)}';
  }

  IconData _getCategoryIcon(int catId, String name) {
    return CategoryIconHelper.getMeta(catId, name).icon;
  }

  IconData _getGroupIcon(CategoryGroup group) {
    final icons = CategoriesManagementScreen.availableCategoryIcons;
    if (group.iconIndex >= 0 && group.iconIndex < icons.length) {
      return icons[group.iconIndex];
    }
    return Icons.folder_rounded;
  }

  void _showSetMonthlyBudgetDialog(bool isDarkMode) {
    if (Platform.isIOS) {
      _showIosSetMonthlyBudgetDialog(isDarkMode);
    } else {
      _showAndroidSetMonthlyBudgetDialog(isDarkMode);
    }
  }

  Future<void> _showIosSetMonthlyBudgetDialog(bool isDarkMode) async {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final amount = await _askIosBudgetAmount(
      title: context.l10n.setMonthlyBudget,
      message: context.l10n.setMonthlyBudgetSpending,
      isDarkMode: isDarkMode,
      currentAmount: _budgetData?.monthlyBudget ?? 0,
      removeLabel: context.l10n.removeMonthlyBudget,
    );
    if (!mounted || amount == null) return;
    HapticFeedback.mediumImpact();
    await _saveMonthlyBudgetFlow(amount, isDarkMode: isDarkMode, isAr: isAr);
  }

  void _showAndroidSetMonthlyBudgetDialog(bool isDarkMode) {
    final hasExistingBudget = (_budgetData?.monthlyBudget ?? 0) > 0;
    final controller = TextEditingController(
      text: hasExistingBudget
          ? MoneyFormatter.formatForInput(_budgetData!.monthlyBudget)
          : '',
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
        return Container(
          padding: EdgeInsets.only(
            left: 22,
            right: 22,
            top: 20,
            bottom: bottomInset > 0 ? bottomInset + 16 : 32,
          ),
          decoration: BoxDecoration(
            color: isDarkMode ? const Color(0xFF141418) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(
              color: isDarkMode
                  ? const Color(0xFF27272A)
                  : const Color(0xFFE4E4E7),
              width: 1,
            ),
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
                        ? const Color(0xFF2E2E36)
                        : const Color(0xFFD4D4D8),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                context.l10n.setMonthlyBudget,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: isDarkMode ? Colors.white : Colors.black,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                context.l10n.setMonthlyBudgetSpending,
                style: TextStyle(
                  fontSize: 13,
                  color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                ),
              ),
              const SizedBox(height: 20),
              Container(
                decoration: BoxDecoration(
                  color: isDarkMode
                      ? const Color(0xFF09090B)
                      : const Color(0xFFF4F4F5),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDarkMode
                        ? const Color(0xFF27272A)
                        : const Color(0xFFE4E4E7),
                  ),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                child: AppAdaptiveTextField(
                  controller: controller,
                  keyboardAppearance: isDarkMode
                      ? Brightness.dark
                      : Brightness.light,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: const [MoneyInputFormatter()],
                  autofocus: true,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: isDarkMode ? Colors.white : Colors.black,
                  ),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: '0',
                    hintStyle: TextStyle(
                      color: isDarkMode ? Colors.grey[600] : Colors.grey[400],
                    ),
                    prefixIcon: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        _budgetCurrencyCode,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: isDarkMode
                              ? Colors.grey[400]
                              : Colors.grey[600],
                        ),
                      ),
                    ),
                    prefixIconConstraints: const BoxConstraints(
                      minWidth: 44,
                      minHeight: 0,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: () async {
                    final amount = MoneyFormatter.parse(controller.text);
                    if (amount == null || amount < 0) {
                      MessageService.showError(
                        context: context,
                        message: context.l10n.pleaseEnterValidAmount,
                      );
                      return;
                    }
                    final isAr =
                        Localizations.localeOf(context).languageCode == 'ar';
                    Navigator.pop(ctx);
                    HapticFeedback.mediumImpact();
                    await _saveMonthlyBudgetFlow(
                      amount,
                      isDarkMode: isDarkMode,
                      isAr: isAr,
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isDarkMode ? Colors.white : Colors.black,
                    foregroundColor: isDarkMode ? Colors.black : Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 0,
                  ),
                  child: Text(
                    context.l10n.saveBudget,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              if (hasExistingBudget) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: TextButton.icon(
                    onPressed: () async {
                      final isAr =
                          Localizations.localeOf(context).languageCode == 'ar';
                      Navigator.pop(ctx);
                      HapticFeedback.mediumImpact();
                      await _saveMonthlyBudgetFlow(
                        0.0,
                        isDarkMode: isDarkMode,
                        isAr: isAr,
                      );
                    },
                    icon: const Icon(
                      Icons.money_off_rounded,
                      size: 17,
                      color: Colors.redAccent,
                    ),
                    label: Text(
                      context.l10n.removeMonthlyBudget,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Colors.redAccent,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  void _showSetCategoryBudgetDialog(CategoryBudgetDto cat, bool isDarkMode) {
    if (Platform.isIOS) {
      _showIosSetCategoryBudgetDialog(cat, isDarkMode);
    } else {
      _showAndroidSetCategoryBudgetDialog(cat, isDarkMode);
    }
  }

  Future<void> _showIosSetCategoryBudgetDialog(
    CategoryBudgetDto cat,
    bool isDarkMode,
  ) async {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final name = isAr ? cat.categoryNameAr : cat.categoryNameEn;
    final amount = await _askIosBudgetAmount(
      title: name,
      message: context.l10n.setCategorySpendingLimit,
      isDarkMode: isDarkMode,
      currentAmount: cat.budget,
      removeLabel: context.l10n.removeLimit,
    );
    if (!mounted || amount == null) return;
    HapticFeedback.mediumImpact();
    await _saveCategoryBudgetFlow(
      cat.categoryId,
      amount,
      isDarkMode: isDarkMode,
      isAr: isAr,
    );
  }

  void _showAndroidSetCategoryBudgetDialog(
    CategoryBudgetDto cat,
    bool isDarkMode,
  ) {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final name = isAr ? cat.categoryNameAr : cat.categoryNameEn;
    final controller = TextEditingController(
      text: cat.budget > 0 ? MoneyFormatter.formatForInput(cat.budget) : '',
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
        return Container(
          padding: EdgeInsets.only(
            left: 22,
            right: 22,
            top: 20,
            bottom: bottomInset > 0 ? bottomInset + 16 : 32,
          ),
          decoration: BoxDecoration(
            color: isDarkMode ? const Color(0xFF141418) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(
              color: isDarkMode
                  ? const Color(0xFF27272A)
                  : const Color(0xFFE4E4E7),
              width: 1,
            ),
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
                        ? const Color(0xFF2E2E36)
                        : const Color(0xFFD4D4D8),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                context.l10n.budgetForCategory(name),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: isDarkMode ? Colors.white : Colors.black,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                context.l10n.setCategorySpendingLimit,
                style: TextStyle(
                  fontSize: 13,
                  color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                ),
              ),
              const SizedBox(height: 20),
              Container(
                decoration: BoxDecoration(
                  color: isDarkMode
                      ? const Color(0xFF09090B)
                      : const Color(0xFFF4F4F5),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDarkMode
                        ? const Color(0xFF27272A)
                        : const Color(0xFFE4E4E7),
                  ),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                child: AppAdaptiveTextField(
                  controller: controller,
                  keyboardAppearance: isDarkMode
                      ? Brightness.dark
                      : Brightness.light,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: const [MoneyInputFormatter()],
                  autofocus: true,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: isDarkMode ? Colors.white : Colors.black,
                  ),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: '0',
                    hintStyle: TextStyle(
                      color: isDarkMode ? Colors.grey[600] : Colors.grey[400],
                    ),
                    prefixIcon: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        _budgetCurrencyCode,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: isDarkMode
                              ? Colors.grey[400]
                              : Colors.grey[600],
                        ),
                      ),
                    ),
                    prefixIconConstraints: const BoxConstraints(
                      minWidth: 44,
                      minHeight: 0,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: () async {
                    final amount = MoneyFormatter.parse(controller.text);
                    if (amount == null || amount < 0) {
                      MessageService.showError(
                        context: context,
                        message: context.l10n.pleaseEnterValidAmount,
                      );
                      return;
                    }
                    final isAr =
                        Localizations.localeOf(context).languageCode == 'ar';
                    Navigator.pop(ctx);
                    HapticFeedback.mediumImpact();
                    await _saveCategoryBudgetFlow(
                      cat.categoryId,
                      amount,
                      isDarkMode: isDarkMode,
                      isAr: isAr,
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isDarkMode ? Colors.white : Colors.black,
                    foregroundColor: isDarkMode ? Colors.black : Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 0,
                  ),
                  child: Text(
                    context.l10n.save,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showAddMenuAndroid(bool isDarkMode, bool isAr) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          decoration: BoxDecoration(
            color: isDarkMode ? const Color(0xFF141418) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(
              color: isDarkMode
                  ? const Color(0xFF27272A)
                  : const Color(0xFFE4E4E7),
              width: 1,
            ),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: isDarkMode
                            ? const Color(0xFF2E2E36)
                            : const Color(0xFFD4D4D8),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: (isDarkMode ? Colors.white : Colors.black)
                            .withValues(alpha: 0.07),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.add_circle_outline_rounded,
                        size: 20,
                        color: isDarkMode ? Colors.white : Colors.black,
                      ),
                    ),
                    title: Text(
                      context.l10n.newCategory,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: isDarkMode ? Colors.white : Colors.black,
                      ),
                    ),
                    subtitle: Text(
                      context.l10n.addNewCategorySubtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                      ),
                    ),
                    trailing: Icon(
                      appForwardIconOf(context),
                      size: 14,
                      color: isDarkMode ? Colors.grey[600] : Colors.grey[400],
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      _showAddCategoryDialog(isDarkMode);
                    },
                  ),
                  Divider(
                    height: 16,
                    color: isDarkMode
                        ? const Color(0xFF27272A)
                        : const Color(0xFFE4E4E7),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: (isDarkMode ? Colors.white : Colors.black)
                            .withValues(alpha: 0.07),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.create_new_folder_outlined,
                        size: 20,
                        color: isDarkMode ? Colors.white : Colors.black,
                      ),
                    ),
                    title: Text(
                      context.l10n.newGroup,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: isDarkMode ? Colors.white : Colors.black,
                      ),
                    ),
                    subtitle: Text(
                      context.l10n.createAGroupToOrganizeMultiple,
                      style: TextStyle(
                        fontSize: 12,
                        color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                      ),
                    ),
                    trailing: Icon(
                      appForwardIconOf(context),
                      size: 14,
                      color: isDarkMode ? Colors.grey[600] : Colors.grey[400],
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      _showAddGroupDialog(isDarkMode);
                    },
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _showAddGroupDialog(bool isDarkMode) async {
    await CategoriesManagementScreen.showAddGroupModal(
      context: context,
      isDarkMode: isDarkMode,
      onSave: (name, colorValue, iconIndex, sheetContext) async {
        final trimmed = name.trim();
        if (trimmed.isEmpty) return;
        final newGroup = CategoryGroup(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          name: trimmed,
          colorValue: colorValue,
          iconIndex: iconIndex,
          createdAt: DateTime.now(),
        );
        try {
          await CategoryGroupService.saveGroup(newGroup);
        } catch (error) {
          if (mounted) {
            MessageService.showError(
              context: context,
              message: error.toString(),
            );
          }
          return;
        }
        if (sheetContext.mounted) Navigator.pop(sheetContext);
        await _loadGroups();
        WalletDataSyncService.notifyDataChanged();
        if (mounted) {
          MessageService.showSuccess(
            context: context,
            message: context.l10n.groupCreatedSuccessfully,
          );
        }
      },
    );
  }

  Future<void> _showEditGroupDialog(
    CategoryGroup group,
    bool isDarkMode,
  ) async {
    await CategoriesManagementScreen.showEditGroupModal(
      context: context,
      isDarkMode: isDarkMode,
      groupToEdit: group,
      onSave: (name, colorValue, iconIndex, sheetContext) async {
        final trimmed = name.trim();
        if (trimmed.isEmpty) return;
        final updated = group.copyWith(
          name: trimmed,
          colorValue: colorValue,
          iconIndex: iconIndex,
        );
        try {
          await CategoryGroupService.saveGroup(updated);
        } catch (error) {
          if (mounted) {
            MessageService.showError(
              context: context,
              message: error.toString(),
            );
          }
          return;
        }
        if (sheetContext.mounted) Navigator.pop(sheetContext);
        await _loadGroups();
        WalletDataSyncService.notifyDataChanged();
        if (mounted) {
          MessageService.showSuccess(
            context: context,
            message: context.l10n.groupUpdatedSuccessfully,
          );
        }
      },
      onDelete: (sheetContext) {
        Navigator.pop(sheetContext);
        _confirmDeleteGroup(group, isDarkMode);
      },
    );
  }

  void _confirmDeleteGroup(CategoryGroup group, bool isDarkMode) {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    if (Platform.isIOS) {
      NeoAlertDialog.show(
        context: context,
        title: context.l10n.deleteGroup,
        message: isAr
            ? 'هل أنت متأكد من حذف "${group.name}"؟ لن يتم حذف الفئات بل ستصبح غير مصنفة.'
            : 'Are you sure you want to delete "${group.name}"? Categories will not be deleted.',
        isDark: isDarkMode,
        actions: [
          DialogAction(
            title: context.l10n.cancel,
            role: DialogActionRole.cancel,
            onPressed: () {},
          ),
          DialogAction(
            title: context.l10n.delete,
            role: DialogActionRole.destructive,
            onPressed: () async {
              try {
                await CategoryGroupService.deleteGroup(group.id);
              } catch (error) {
                if (mounted) {
                  MessageService.showError(
                    context: context,
                    message: error.toString(),
                  );
                }
                return;
              }
              if (mounted) {
                MessageService.showSuccess(
                  context: context,
                  message: context.l10n.groupDeleted,
                );
              }
            },
          ),
        ],
      );
    } else {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: isDarkMode ? const Color(0xFF141418) : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(context.l10n.deleteGroup),
          content: Text(
            isAr
                ? 'هل أنت متأكد من حذف "${group.name}"؟ لن يتم حذف الفئات بل ستصبح غير مصنفة.'
                : 'Are you sure you want to delete "${group.name}"? Categories will not be deleted.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(context.l10n.cancel),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                Navigator.pop(ctx);
                try {
                  await CategoryGroupService.deleteGroup(group.id);
                } catch (error) {
                  if (mounted) {
                    MessageService.showError(
                      context: context,
                      message: error.toString(),
                    );
                  }
                  return;
                }
                if (mounted) {
                  MessageService.showSuccess(
                    context: context,
                    message: context.l10n.groupDeleted,
                  );
                }
              },
              child: Text(context.l10n.delete),
            ),
          ],
        ),
      );
    }
  }

  void _showGroupOptionsMenu(CategoryGroup group, bool isDarkMode, bool isAr) {
    final currentCap =
        (_budgetData?.groupBudgets ?? const [])
            .where((g) => g.groupId == group.id)
            .firstOrNull
            ?.budgetAmount ??
        0.0;
    final hasBudget = currentCap > 0;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: BoxDecoration(
            color: isDarkMode ? const Color(0xFF141418) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: isDarkMode ? Colors.grey[700] : Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.account_balance_wallet_outlined),
                title: Text(
                  hasBudget
                      ? (context.l10n.editBudget)
                      : (context.l10n.setBudget3),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _showSetGroupBudgetDialog(
                    group,
                    currentCap,
                    isDarkMode,
                    isAr,
                  );
                },
              ),
              if (hasBudget)
                ListTile(
                  leading: const Icon(
                    Icons.remove_circle_outline_rounded,
                    color: Colors.redAccent,
                  ),
                  title: Text(
                    context.l10n.removeBudget,
                    style: const TextStyle(color: Colors.redAccent),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _saveGroupBudgetFlow(
                      group.id,
                      0,
                      isDarkMode: isDarkMode,
                      isAr: isAr,
                    );
                  },
                ),
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: Text(context.l10n.editGroup),
                onTap: () {
                  Navigator.pop(ctx);
                  _showEditGroupDialog(group, isDarkMode);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showAddCategoryDialog(
    bool isDarkMode, {
    String? initialGroupId,
  }) async {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    await CategoriesManagementScreen.showAddCategoryModal(
      context: context,
      isDarkMode: isDarkMode,
      initialGroupId: initialGroupId,
      onSaveWithGroup: (name, iconIndex, groupId, sheetContext) async {
        final trimmed = name.trim();
        if (trimmed.isEmpty) {
          MessageService.showWarning(
            context: context,
            message: context.l10n.pleaseEnterCategoryName,
          );
          return;
        }
        final ok = await _createCategoryFromBudgetFlow(
          name: trimmed,
          iconIndex: iconIndex,
          groupId: groupId,
          budgetAmount: 0,
          isDarkMode: isDarkMode,
          isAr: isAr,
        );
        if (ok && sheetContext.mounted) {
          Navigator.pop(sheetContext);
        }
      },
    );
  }

  void _confirmDeleteCategory(CategoryBudgetDto cat, bool isDarkMode) {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final name = isAr ? cat.categoryNameAr : cat.categoryNameEn;
    final isIOS =
        Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;

    if (isIOS) {
      NeoAlertDialog.show(
        context: context,
        title: context.l10n.deleteCategory,
        message: context.l10n.confirmDeleteCategory(name),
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
              await _deleteCategoryFromBudgetFlow(cat);
            },
          ),
        ],
      );
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDarkMode ? const Color(0xFF18181B) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          context.l10n.deleteCategory,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 18,
            color: isDarkMode ? Colors.white : Colors.black,
          ),
        ),
        content: Text(
          context.l10n.confirmDeleteCategory(name),
          style: TextStyle(
            color: isDarkMode ? Colors.grey[400] : Colors.grey[700],
            fontSize: 14,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              context.l10n.cancel,
              style: TextStyle(
                color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              HapticFeedback.mediumImpact();
              await _deleteCategoryFromBudgetFlow(cat);
            },
            child: Text(
              context.l10n.delete,
              style: const TextStyle(
                color: Colors.redAccent,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showCategoryOptions(CategoryBudgetDto cat, bool isDarkMode, bool isAr) {
    if (Platform.isIOS) {
      _showIosCategoryOptions(cat, isDarkMode, isAr);
    } else {
      _showAndroidCategoryOptions(cat, isDarkMode, isAr);
    }
  }

  void _showIosCategoryOptions(
    CategoryBudgetDto cat,
    bool isDarkMode,
    bool isAr,
  ) {
    final name = isAr ? cat.categoryNameAr : cat.categoryNameEn;
    final icon = _getCategoryIcon(cat.categoryId, name);
    final hasBudget = cat.budget > 0;
    final currentGroupId = _categoryGroupMap[cat.categoryId];

    _presentBudgetGlassSheet(
      halfSize: 0.38,
      fullSize: 0.50,
      builder: (ctx) {
        return Material(
          type: MaterialType.transparency,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: (isDarkMode ? Colors.white : Colors.black)
                              .withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          icon,
                          size: 20,
                          color: isDarkMode ? Colors.white : Colors.black,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: isDarkMode ? Colors.white : Colors.black,
                              ),
                            ),
                            Text(
                              hasBudget
                                  ? context.l10n.currentLimitAmount(
                                      _formatAmount(cat.budget),
                                    )
                                  : context.l10n.noLimitSet,
                              style: TextStyle(
                                fontSize: 12,
                                color: isDarkMode
                                    ? Colors.grey[400]
                                    : Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  CupertinoListTile(
                    leading: Icon(
                      CupertinoIcons.pencil,
                      size: 20,
                      color: isDarkMode ? Colors.white : Colors.black,
                    ),
                    title: Text(
                      hasBudget
                          ? (isAr
                                ? 'تعديل الميزانية (${_formatAmount(cat.budget)})'
                                : 'Edit budget (${_formatAmount(cat.budget)})')
                          : context.l10n.setBudget,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: isDarkMode ? Colors.white : Colors.black,
                      ),
                    ),
                    trailing: const CupertinoListTileChevron(),
                    onTap: () {
                      Navigator.pop(ctx);
                      _showSetCategoryBudgetDialog(cat, isDarkMode);
                    },
                  ),
                  if (hasBudget)
                    CupertinoListTile(
                      leading: const Icon(
                        CupertinoIcons.minus_circle,
                        size: 20,
                        color: CupertinoColors.destructiveRed,
                      ),
                      title: Text(
                        context.l10n.removeBudget,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: CupertinoColors.destructiveRed,
                        ),
                      ),
                      trailing: const CupertinoListTileChevron(),
                      onTap: () {
                        Navigator.pop(ctx);
                        _saveCategoryBudgetFlow(
                          cat.categoryId,
                          0,
                          isDarkMode: isDarkMode,
                          isAr: isAr,
                        );
                      },
                    ),
                  if (_groups.isNotEmpty)
                    CupertinoListTile(
                      leading: Icon(
                        CupertinoIcons.folder,
                        size: 20,
                        color: isDarkMode ? Colors.white : Colors.black,
                      ),
                      title: Text(
                        context.l10n.changeGroup,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: isDarkMode ? Colors.white : Colors.black,
                        ),
                      ),
                      trailing: const CupertinoListTileChevron(),
                      onTap: () {
                        Navigator.pop(ctx);
                        _showMoveCategoryToGroupSheet(cat, isDarkMode, isAr);
                      },
                    ),
                  if (currentGroupId != null)
                    CupertinoListTile(
                      leading: Icon(
                        CupertinoIcons.folder_badge_minus,
                        size: 20,
                        color: isDarkMode ? Colors.white : Colors.black,
                      ),
                      title: Text(
                        context.l10n.removeFromGroup,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: isDarkMode ? Colors.white : Colors.black,
                        ),
                      ),
                      trailing: const CupertinoListTileChevron(),
                      onTap: () {
                        Navigator.pop(ctx);
                        _moveCategoryToGroupFlow(
                          cat,
                          null,
                          isDarkMode: isDarkMode,
                          isAr: isAr,
                        );
                      },
                    ),
                  CupertinoListTile(
                    leading: const Icon(
                      CupertinoIcons.trash,
                      size: 20,
                      color: CupertinoColors.destructiveRed,
                    ),
                    title: Text(
                      context.l10n.deleteCategory,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: CupertinoColors.destructiveRed,
                      ),
                    ),
                    trailing: const CupertinoListTileChevron(),
                    onTap: () {
                      Navigator.pop(ctx);
                      _confirmDeleteCategory(cat, isDarkMode);
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showAndroidCategoryOptions(
    CategoryBudgetDto cat,
    bool isDarkMode,
    bool isAr,
  ) {
    final name = isAr ? cat.categoryNameAr : cat.categoryNameEn;
    final icon = _getCategoryIcon(cat.categoryId, name);
    final hasBudget = cat.budget > 0;
    final currentGroupId = _categoryGroupMap[cat.categoryId];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          decoration: BoxDecoration(
            color: isDarkMode ? const Color(0xFF141418) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(
              color: isDarkMode
                  ? const Color(0xFF27272A)
                  : const Color(0xFFE4E4E7),
              width: 1,
            ),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: isDarkMode
                            ? const Color(0xFF2E2E36)
                            : const Color(0xFFD4D4D8),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: (isDarkMode ? Colors.white : Colors.black)
                              .withValues(alpha: 0.07),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          icon,
                          size: 20,
                          color: isDarkMode ? Colors.white : Colors.black,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: isDarkMode ? Colors.white : Colors.black,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              hasBudget
                                  ? context.l10n.currentLimitAmount(
                                      _formatAmount(cat.budget),
                                    )
                                  : context.l10n.noLimitSet,
                              style: TextStyle(
                                fontSize: 12,
                                color: isDarkMode
                                    ? Colors.grey[400]
                                    : Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Divider(
                    height: 1,
                    color: isDarkMode
                        ? const Color(0xFF27272A)
                        : const Color(0xFFE4E4E7),
                  ),
                  const SizedBox(height: 10),
                  // 1. تحديد أو تعديل الميزانية
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: (isDarkMode ? Colors.white : Colors.black)
                            .withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.edit_outlined,
                        size: 18,
                        color: isDarkMode ? Colors.white : Colors.black,
                      ),
                    ),
                    title: Text(
                      hasBudget
                          ? (isAr
                                ? 'تعديل الميزانية (${_formatAmount(cat.budget)})'
                                : 'Edit budget (${_formatAmount(cat.budget)})')
                          : context.l10n.setBudget,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: isDarkMode ? Colors.white : Colors.black,
                      ),
                    ),
                    trailing: Icon(
                      appForwardIconOf(context),
                      size: 14,
                      color: isDarkMode ? Colors.grey[600] : Colors.grey[400],
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      _showSetCategoryBudgetDialog(cat, isDarkMode);
                    },
                  ),
                  if (hasBudget)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Colors.red.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.remove_circle_outline_rounded,
                          size: 18,
                          color: Colors.redAccent,
                        ),
                      ),
                      title: Text(
                        context.l10n.removeBudget,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Colors.redAccent,
                        ),
                      ),
                      trailing: Icon(
                        appForwardIconOf(context),
                        size: 14,
                        color: Colors.redAccent,
                      ),
                      onTap: () {
                        Navigator.pop(ctx);
                        _saveCategoryBudgetFlow(
                          cat.categoryId,
                          0,
                          isDarkMode: isDarkMode,
                          isAr: isAr,
                        );
                      },
                    ),
                  if (_groups.isNotEmpty)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: (isDarkMode ? Colors.white : Colors.black)
                              .withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.folder_outlined,
                          size: 18,
                          color: isDarkMode ? Colors.white : Colors.black,
                        ),
                      ),
                      title: Text(
                        context.l10n.changeGroup,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: isDarkMode ? Colors.white : Colors.black,
                        ),
                      ),
                      trailing: Icon(
                        appForwardIconOf(context),
                        size: 14,
                        color: isDarkMode ? Colors.grey[600] : Colors.grey[400],
                      ),
                      onTap: () {
                        Navigator.pop(ctx);
                        _showMoveCategoryToGroupSheet(cat, isDarkMode, isAr);
                      },
                    ),
                  if (currentGroupId != null)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: (isDarkMode ? Colors.white : Colors.black)
                              .withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.drive_file_move_rtl_outlined,
                          size: 18,
                          color: isDarkMode ? Colors.white : Colors.black,
                        ),
                      ),
                      title: Text(
                        context.l10n.removeFromGroup,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: isDarkMode ? Colors.white : Colors.black,
                        ),
                      ),
                      trailing: Icon(
                        appForwardIconOf(context),
                        size: 14,
                        color: isDarkMode ? Colors.grey[600] : Colors.grey[400],
                      ),
                      onTap: () {
                        Navigator.pop(ctx);
                        _moveCategoryToGroupFlow(
                          cat,
                          null,
                          isDarkMode: isDarkMode,
                          isAr: isAr,
                        );
                      },
                    ),
                  // 2. حذف الفئة
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.delete_outline_rounded,
                        size: 18,
                        color: Colors.redAccent,
                      ),
                    ),
                    title: Text(
                      context.l10n.deleteCategory,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Colors.redAccent,
                      ),
                    ),
                    trailing: Icon(
                      appForwardIconOf(context),
                      size: 14,
                      color: Colors.redAccent,
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      _confirmDeleteCategory(cat, isDarkMode);
                    },
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isIOS =
        Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    final bgColor = isIOS
        ? resolveIosSystemColor(context, CupertinoColors.systemGroupedBackground)
        : (isDarkMode ? const Color(0xFF09090B) : const Color(0xFFF8F8FA));
    final borderColor = isIOS
        ? resolveIosSystemColor(context, CupertinoColors.separator)
        : (isDarkMode ? const Color(0xFF27272A) : const Color(0xFFE4E4E7));

    return Scaffold(
      backgroundColor: bgColor,
      resizeToAvoidBottomInset: !isIOS,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        titleSpacing: 16,
        title: Text(
          context.l10n.budgets,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            color: isIOS
                ? resolveIosSystemColor(context, CupertinoColors.label)
                : (isDarkMode ? Colors.white : const Color(0xFF09090B)),
          ),
        ),
        centerTitle: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        actions: [
          Center(child: _buildHeaderMonthPill(isDarkMode, isAr, borderColor)),
          const SizedBox(width: 8),
          Center(
            child: isIOS
                ? GlassContainer(
                    width: 38,
                    height: 38,
                    shape: const LiquidOval(),
                    useOwnLayer: true,
                    quality: GlassQuality.premium,
                    settings: isDarkMode
                        ? LiquidGlassSettings.ios27Dark
                        : LiquidGlassSettings.ios27Light,
                    child: Center(
                      child: IosSingleTapContextMenu(
                        actions: [
                          IosContextMenuAction(
                            id: 'new_group',
                            title: context.l10n.newGroup,
                            iconSystemName: 'folder.badge.plus',
                          ),
                          IosContextMenuAction(
                            id: 'new_category',
                            title: context.l10n.newCategory,
                            iconSystemName: 'plus.circle',
                          ),
                        ],
                        onSelected: (id) {
                          if (id == 'new_category') {
                            _showAddCategoryDialog(isDarkMode);
                          } else if (id == 'new_group') {
                            _showAddGroupDialog(isDarkMode);
                          }
                        },
                        child: SizedBox(
                          width: 38,
                          height: 38,
                          child: Center(
                            child: Icon(
                              CupertinoIcons.add,
                              size: 19,
                              color: isDarkMode
                                  ? Colors.white
                                  : const Color(0xFF09090B),
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                : Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => _showAddMenuAndroid(isDarkMode, isAr),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: isDarkMode
                              ? const Color(0xFF141418)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: borderColor, width: 1),
                        ),
                        child: Icon(
                          Icons.add_rounded,
                          size: 16,
                          color: isDarkMode ? Colors.white : Colors.black,
                        ),
                      ),
                    ),
                  ),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: Platform.isIOS
          ? CustomScrollView(
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              slivers: [
                CupertinoSliverRefreshControl(
                  onRefresh: () => _loadBudget(forceRefresh: true),
                ),
                SliverToBoxAdapter(
                  child: (_isLoading && _budgetData == null)
                      ? const SizedBox(
                          height: 300,
                          child: Center(child: AppProgressIndicator()),
                        )
                      : _buildContent(
                          isDarkMode,
                          isAr,
                          borderColor,
                          scrollable: false,
                        ),
                ),
              ],
            )
          : RefreshIndicator(
              onRefresh: () => _loadBudget(forceRefresh: true),
              color: isDarkMode ? Colors.white : Colors.black,
              backgroundColor: isDarkMode
                  ? const Color(0xFF141418)
                  : Colors.white,
              child: (_isLoading && _budgetData == null)
                  ? const Center(child: AppProgressIndicator())
                  : _buildContent(
                      isDarkMode,
                      isAr,
                      borderColor,
                      scrollable: true,
                    ),
            ),
    );
  }

  Widget _buildContent(
    bool isDarkMode,
    bool isAr,
    Color borderColor, {
    bool scrollable = true,
  }) {
    final isIOS =
        Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    final cardColor = isIOS
        ? resolveIosSystemColor(
            context,
            CupertinoColors.secondarySystemGroupedBackground,
          )
        : (isDarkMode ? const Color(0xFF141418) : Colors.white);
    final insetCardColor = isIOS
        ? resolveIosSystemColor(
            context,
            CupertinoColors.tertiarySystemGroupedBackground,
          )
        : (isDarkMode ? const Color(0xFF1B1B22) : const Color(0xFFF8F9FA));
    if (_budgetData == null && _loadError != null) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: _buildErrorBanner(isDarkMode, isAr, borderColor),
      );
    }
    final data = _budgetData ?? BudgetDto.defaultSeed();
    final monthlyBudget = data.monthlyBudget;
    final hasMonthlyBudget = data.isMonthlyBudgetSet && monthlyBudget > 0;
    final currentSpending = data.currentSpending;
    final rawRemaining = monthlyBudget - currentSpending;
    final remaining = rawRemaining.clamp(0.0, double.infinity);
    final overAmount = rawRemaining < 0 ? rawRemaining.abs() : 0.0;
    final ratio = monthlyBudget > 0
        ? (currentSpending / monthlyBudget).clamp(0.0, 1.0)
        : 0.0;
    final percentage = (ratio * 100).toInt();
    final isOverBudget = hasMonthlyBudget && currentSpending > monthlyBudget;

    // Period days left using server periodEnd when available
    final now = DateTime.now();
    final periodEndLocal = data.periodEnd?.toLocal();
    final daysLeft = periodEndLocal != null
        ? (periodEndLocal
                      .difference(DateTime(now.year, now.month, now.day))
                      .inDays +
                  1)
              .clamp(1, 31)
        : (DateTime(_selectedYear, _selectedMonth + 1, 0).day - now.day + 1)
              .clamp(1, 31);
    final dailySafeSpend = remaining / daysLeft;

    final categories = data.categoryBudgets;
    final unbudgetedCount = categories.where((c) => c.budget <= 0).length;
    final cappedGroupIds = data.groupBudgets
        .where((group) => group.budgetAmount > 0)
        .map((group) => group.groupId)
        .toSet();
    final totalCategoryAllocated = categories
        .where(
          (category) =>
              category.groupId == null ||
              !cappedGroupIds.contains(category.groupId),
        )
        .fold<double>(0.0, (sum, c) => sum + (c.budget > 0 ? c.budget : 0.0));
    final totalGroupAllocated = data.groupBudgets.fold<double>(
      0.0,
      (sum, g) => sum + (g.budgetAmount > 0 ? g.budgetAmount : 0.0),
    );
    final unassignedAmount = hasMonthlyBudget
        ? (monthlyBudget - (totalCategoryAllocated + totalGroupAllocated))
        : 0.0;

    final content = Padding(
      padding: const EdgeInsets.only(left: 12, right: 12, top: 8, bottom: 120),
      child: ResponsiveWrapper(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ================= 0. CYCLE / ERROR STATUS (IF ANY) =================
            if (data.billingCycleStartDay > 1 &&
                data.periodStart != null &&
                data.periodEnd != null) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 8, left: 4, right: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isAr
                          ? 'الدورة: ${_formatShortDate(data.periodStart!.toLocal(), isAr)} – ${_formatShortDate(data.periodEnd!.toLocal(), isAr)}'
                          : 'Cycle: ${_formatShortDate(data.periodStart!.toLocal(), isAr)} – ${_formatShortDate(data.periodEnd!.toLocal(), isAr)}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                      ),
                    ),
                    if (_isBackgroundRefreshing)
                      const SizedBox(
                        width: 11,
                        height: 11,
                        child: CircularProgressIndicator(strokeWidth: 1.8),
                      ),
                  ],
                ),
              ),
            ],
            if (_isBudgetOffline && _budgetData != null) ...[
              Container(
                key: const ValueKey('budget_offline_banner'),
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: isDarkMode ? 0.14 : 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.amber.withValues(alpha: 0.35),
                  ),
                ),
                child: Text(
                  OfflineSessionService.formatOfflineBanner(
                    isAr: isAr,
                    lastUpdatedAt: _budgetLastUpdatedAt,
                  ),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isDarkMode ? Colors.amber.shade200 : Colors.amber.shade900,
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
            if (_loadError != null) ...[
              _buildErrorBanner(isDarkMode, isAr, borderColor),
              const SizedBox(height: 10),
            ],
            // ================= 1. HERO MONTHLY BUDGET CARD =================
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(22),
                border: isIOS ? null : Border.all(color: borderColor, width: 1),
                boxShadow: isIOS ? null : [
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: isDarkMode ? 0.30 : 0.04,
                    ),
                    blurRadius: 16,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: hasMonthlyBudget
                  ? Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(22),
                      child: InkWell(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          _showSetMonthlyBudgetDialog(isDarkMode);
                        },
                        borderRadius: BorderRadius.circular(22),
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        width: 32,
                                        height: 32,
                                        decoration: BoxDecoration(
                                          color: isIOS
                                              ? resolveIosSystemColor(
                                                  context,
                                                  CupertinoColors.tertiarySystemFill,
                                                )
                                              : (isDarkMode
                                                        ? Colors.white
                                                        : Colors.black)
                                                    .withValues(alpha: 0.07),
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        child: Icon(
                                          Icons.account_balance_wallet_rounded,
                                          size: 16,
                                          color: isIOS
                                              ? resolveIosSystemColor(context, CupertinoColors.label)
                                              : (isDarkMode ? Colors.white : Colors.black),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        isAr
                                            ? (isOverBudget
                                                  ? 'تجاوزت الميزانية بـ'
                                                  : 'المتبقي للصرف')
                                            : (isOverBudget
                                                  ? 'Over budget by'
                                                  : 'Left to spend'),
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: -0.2,
                                          color: isDarkMode
                                              ? Colors.grey[300]
                                              : const Color(0xFF3F3F46),
                                        ),
                                      ),
                                    ],
                                  ),
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8.5,
                                          vertical: 3.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isOverBudget
                                              ? Colors.red.withValues(
                                                  alpha: 0.15,
                                                )
                                              : (isDarkMode
                                                    ? const Color(0xFF222228)
                                                    : const Color(0xFFF4F4F5)),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          border: Border.all(
                                            color: isOverBudget
                                                ? Colors.redAccent.withValues(
                                                    alpha: 0.3,
                                                  )
                                                : borderColor,
                                            width: 0.8,
                                          ),
                                        ),
                                        child: Text(
                                          '$percentage%',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w800,
                                            color: isOverBudget
                                                ? Colors.redAccent
                                                : (isDarkMode
                                                      ? Colors.white
                                                      : Colors.black),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Icon(
                                        CupertinoIcons.pencil,
                                        size: 15,
                                        color: isDarkMode
                                            ? Colors.grey[500]
                                            : Colors.grey[400],
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(
                                    isOverBudget
                                        ? '-${_formatAmount(overAmount)}'
                                        : _formatAmount(remaining),
                                    style: TextStyle(
                                      fontSize: 27,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -0.6,
                                      color: isOverBudget
                                          ? Colors.redAccent
                                          : (isDarkMode
                                                ? Colors.white
                                                : Colors.black),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      isAr
                                          ? 'صرفت ${_formatAmount(currentSpending)} من ${_formatAmount(monthlyBudget)}'
                                          : 'Spent ${_formatAmount(currentSpending)} of ${_formatAmount(monthlyBudget)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: isDarkMode
                                            ? Colors.grey[400]
                                            : Colors.grey[600],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    context.l10n.acrossAllYourAccounts,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                      color: isIOS
                                          ? resolveIosSystemColor(
                                              context,
                                              CupertinoColors.secondaryLabel,
                                            )
                                          : (isDarkMode
                                                ? Colors.grey[500]
                                                : Colors.grey[600]),
                                    ),
                                  ),
                                  if (unbudgetedCount > 0)
                                    Text(
                                      isAr
                                          ? '• $unbudgetedCount فئات بلا حد'
                                          : '• $unbudgetedCount unbudgeted',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: isDarkMode
                                            ? Colors.grey[400]
                                            : Colors.grey[600],
                                      ),
                                    ),
                                  if (unassignedAmount.abs() >= 1)
                                    Text(
                                      isAr
                                          ? (unassignedAmount >= 0
                                                ? '• غير مخصص: ${_formatAmount(unassignedAmount)}'
                                                : '• مخصص بزيادة: ${_formatAmount(unassignedAmount.abs())}')
                                          : (unassignedAmount >= 0
                                                ? '• Unassigned: ${_formatAmount(unassignedAmount)}'
                                                : '• Over-allocated: ${_formatAmount(unassignedAmount.abs())}'),
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: unassignedAmount < 0
                                            ? Colors.amber[600]
                                            : (isDarkMode
                                                  ? Colors.grey[400]
                                                  : Colors.grey[600]),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              // Sleek Progress bar
                              ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: SizedBox(
                                  height: 5.5,
                                  child: LinearProgressIndicator(
                                    value: ratio,
                                    backgroundColor: isDarkMode
                                        ? const Color(0xFF27272A)
                                        : const Color(0xFFE4E4E7),
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      isOverBudget
                                          ? Colors.redAccent
                                          : ratio > 0.85
                                          ? Colors.amber
                                          : (isDarkMode
                                                ? Colors.white
                                                : const Color(0xFF09090B)),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                              // Stats Grid (2 Clean boxes)
                              Row(
                                children: [
                                  Expanded(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 9,
                                      ),
                                      decoration: BoxDecoration(
                                        color: insetCardColor,
                                        borderRadius: BorderRadius.circular(12),
                                        border: isIOS
                                            ? null
                                            : Border.all(
                                                color: borderColor,
                                                width: 0.8,
                                              ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            context.l10n.remainingBudget,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: isDarkMode
                                                  ? Colors.grey[400]
                                                  : Colors.grey[600],
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            isOverBudget
                                                ? context
                                                      .l10n
                                                      .overBudgetExclamation
                                                : _formatAmount(remaining),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w800,
                                              color: isOverBudget
                                                  ? Colors.redAccent
                                                  : (isDarkMode
                                                        ? Colors.white
                                                        : Colors.black),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 9,
                                      ),
                                      decoration: BoxDecoration(
                                        color: insetCardColor,
                                        borderRadius: BorderRadius.circular(12),
                                        border: isIOS
                                            ? null
                                            : Border.all(
                                                color: borderColor,
                                                width: 0.8,
                                              ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            context.l10n.dailySafeSpend,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: isDarkMode
                                                  ? Colors.grey[400]
                                                  : Colors.grey[600],
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '~${_formatAmount(dailySafeSpend)} / ${context.l10n.day}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w800,
                                              color: isDarkMode
                                                  ? Colors.white
                                                  : Colors.black,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  : Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(22),
                      child: InkWell(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          _showSetMonthlyBudgetDialog(isDarkMode);
                        },
                        borderRadius: BorderRadius.circular(22),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                18,
                                18,
                                18,
                                16,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          isAr
                                              ? 'مصروف ${DateFormat('MMMM', 'ar').format(DateTime(_selectedYear, _selectedMonth, 1))}'
                                              : '${DateFormat('MMMM', 'en').format(DateTime(_selectedYear, _selectedMonth, 1))} spending',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: isDarkMode
                                                ? Colors.grey[400]
                                                : Colors.grey[600],
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          _formatAmount(currentSpending),
                                          style: TextStyle(
                                            fontSize: 27,
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: -0.7,
                                            color: isDarkMode
                                                ? Colors.white
                                                : Colors.black,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  SizedBox(
                                    width: 60,
                                    height: 60,
                                    child: CustomPaint(
                                      painter: _DashedRingPainter(
                                        color: isDarkMode
                                            ? const Color(0xFF2E2E36)
                                            : const Color(0xFFD4D4D8),
                                      ),
                                      child: Center(
                                        child: Text(
                                          context.l10n.noCap,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                            color: isDarkMode
                                                ? Colors.grey[400]
                                                : Colors.grey[600],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Divider(
                              height: 1,
                              thickness: 1,
                              color: isIOS
                                  ? resolveIosSystemColor(
                                      context,
                                      CupertinoColors.label,
                                    ).withValues(alpha: isDarkMode ? 0.08 : 0.10)
                                  : (isDarkMode
                                        ? const Color(0xFF222228)
                                        : const Color(0xFFF1F1F4)),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                18,
                                12,
                                18,
                                13,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      context.l10n.setAMonthlyLimitTo,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: isDarkMode
                                            ? Colors.grey[200]
                                            : const Color(0xFF27272A),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    context.l10n.setAction,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: isDarkMode
                                          ? Colors.white
                                          : const Color(0xFF09090B),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    appForwardIconOf(context),
                                    size: 13,
                                    color: isDarkMode
                                        ? Colors.grey[400]
                                        : Colors.grey[600],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
            ),

            if (data.hasUnconvertedCurrencies) ...[
              const SizedBox(height: 12),
              Container(
                key: const Key('budget_unconverted_warning'),
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDarkMode
                      ? const Color(0xFF2B2419)
                      : const Color(0xFFFFF5DF),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDarkMode
                        ? const Color(0xFF6A5124)
                        : const Color(0xFFE8C987),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      size: 19,
                      color: Color(0xFFD69B29),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        context.l10n.someForeignCurrencyTransactionsAre,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          color: isDarkMode
                              ? const Color(0xFFF3E2B8)
                              : const Color(0xFF634A19),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (data.otherSpending > 0) ...[
              const SizedBox(height: 12),
              Container(
                key: const Key('budget_other_spending'),
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 13,
                ),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(16),
                  border: isIOS ? null : Border.all(color: borderColor),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.l10n.otherSpending,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: isDarkMode ? Colors.white : Colors.black,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            context.l10n.uncategorizedHiddenCategoriesTransferFees,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: isDarkMode
                                  ? Colors.grey[400]
                                  : Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _formatAmount(data.otherSpending),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: isDarkMode ? Colors.white : Colors.black,
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 22),

            // ================= 2. CATEGORY BUDGETS HEADER + FILTERS =================
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Text(
                      _groups.isNotEmpty
                          ? (context.l10n.groupsCategories)
                          : context.l10n.categoryBudgets,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                        color: isDarkMode ? Colors.white : Colors.black,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: isDarkMode
                            ? const Color(0xFF222228)
                            : const Color(0xFFF4F4F5),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${_categoryFilter == _BudgetCategoryFilter.noBudget ? unbudgetedCount : categories.length}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: isDarkMode
                              ? Colors.grey[400]
                              : Colors.grey[600],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 10),

            _buildCategoryFilterTabs(
              allLabel: isAr
                  ? 'الكل (${categories.length})'
                  : 'All (${categories.length})',
              noBudgetLabel: isAr
                  ? 'بلا حد ($unbudgetedCount)'
                  : 'No Budget ($unbudgetedCount)',
              isDarkMode: isDarkMode,
              borderColor: borderColor,
            ),

            const SizedBox(height: 12),

            // ================= 3. CATEGORIES / GROUPS LIST =================
            Builder(
              builder: (context) {
                final filteredCategories =
                    _categoryFilter == _BudgetCategoryFilter.noBudget
                    ? categories.where((c) => c.budget <= 0).toList()
                    : categories;

                if (filteredCategories.isEmpty) {
                  return Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(20),
                      border: isIOS ? null : Border.all(color: borderColor, width: 1),
                    ),
                    child: Text(
                      context.l10n.allCategoriesHaveABudget,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                      ),
                    ),
                  );
                }

                return _groups.isEmpty
                    ? Container(
                        decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius: BorderRadius.circular(20),
                            border: isIOS ? null : Border.all(color: borderColor, width: 1),
                            boxShadow: isIOS ? null : [
                              BoxShadow(
                                color: Colors.black.withValues(
                                  alpha: isDarkMode ? 0.25 : 0.03,
                                ),
                                blurRadius: 14,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: ListView.separated(
                            shrinkWrap: true,
                            padding: EdgeInsets.zero,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: filteredCategories.length,
                            separatorBuilder: (context, index) => Divider(
                              height: 1,
                              thickness: 1,
                              color: isIOS
                                  ? borderColor
                                  : (isDarkMode
                                        ? const Color(0xFF222228)
                                        : const Color(0xFFF4F4F5)),
                            ),
                            itemBuilder: (context, index) =>
                                _buildCategoryBudgetRow(
                                  cat: filteredCategories[index],
                                  isDarkMode: isDarkMode,
                                  isAr: isAr,
                                  isFirst: index == 0,
                                  isLast:
                                      index == filteredCategories.length - 1,
                                ),
                          ),
                        )
                      : Column(
                          children: [
                              for (final group in _groups) ...[
                                Builder(
                                  builder: (context) {
                                    final groupCats = filteredCategories
                                        .where(
                                          (c) =>
                                              _categoryGroupMap[c.categoryId] ==
                                              group.id,
                                        )
                                        .toList();
                                    // In No Budget filter, hide groups that have no unbudgeted categories
                                    if (_categoryFilter ==
                                            _BudgetCategoryFilter.noBudget &&
                                        groupCats.isEmpty) {
                                      return const SizedBox.shrink();
                                    }
                                    return _buildGroupBudgetCard(
                                      group: group,
                                      groupCats: groupCats,
                                      isDarkMode: isDarkMode,
                                      isAr: isAr,
                                      borderColor: borderColor,
                                    );
                                  },
                                ),
                              ],
                              Builder(
                                builder: (context) {
                                  final ungroupedCats = filteredCategories
                                      .where(
                                        (c) =>
                                            _categoryGroupMap[c.categoryId] ==
                                            null,
                                      )
                                      .toList();
                                  if (ungroupedCats.isEmpty) {
                                    return const SizedBox.shrink();
                                  }
                                  return _buildUngroupedBudgetCard(
                                    ungroupedCats: ungroupedCats,
                                    isDarkMode: isDarkMode,
                                    isAr: isAr,
                                    borderColor: borderColor,
                                  );
                                },
                              ),
                            ],
                          );
              },
            ),
          ],
        ),
      ),
    );

    if (scrollable) {
      return SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: content,
      );
    }
    return content;
  }

  Widget _buildGroupBudgetCard({
    required CategoryGroup group,
    required List<CategoryBudgetDto> groupCats,
    required bool isDarkMode,
    required bool isAr,
    required Color borderColor,
  }) {
    final groupDto = (_budgetData?.groupBudgets ?? const [])
        .where((g) => g.groupId == group.id)
        .firstOrNull;
    final groupBudget = (groupDto != null && groupDto.budgetAmount > 0)
        ? groupDto.budgetAmount
        : 0.0;
    final groupSpent =
        groupDto?.spent ?? groupCats.fold<double>(0.0, (s, c) => s + c.spent);
    final hasBudget = groupBudget > 0;
    final groupRatio = hasBudget
        ? (groupSpent / groupBudget).clamp(0.0, 1.0)
        : 0.0;
    final groupPercent = (groupRatio * 100).toInt();
    final isGroupOver = hasBudget && groupSpent > groupBudget;
    final isCollapsed = _collapsedGroupIds.contains(group.id);
    final groupIcon = _getGroupIcon(group);
    final isIOS =
        Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isIOS
            ? resolveIosSystemColor(
                context,
                CupertinoColors.secondarySystemGroupedBackground,
              )
            : (isDarkMode ? const Color(0xFF141418) : Colors.white),
        borderRadius: BorderRadius.circular(20),
        border: isIOS ? null : Border.all(color: borderColor, width: 1),
        boxShadow: isIOS ? null : [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDarkMode ? 0.25 : 0.03),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Group Header Row
          InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() {
                if (isCollapsed) {
                  _collapsedGroupIds.remove(group.id);
                } else {
                  _collapsedGroupIds.add(group.id);
                }
              });
            },
            borderRadius: BorderRadius.vertical(
              top: const Radius.circular(20),
              bottom: isCollapsed ? const Radius.circular(20) : Radius.zero,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  // Group Icon Squircle
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: isIOS
                          ? resolveIosSystemColor(
                              context,
                              CupertinoColors.tertiarySystemFill,
                            )
                          : group.color.withValues(
                              alpha: isDarkMode ? 0.22 : 0.12,
                            ),
                      borderRadius: BorderRadius.circular(12),
                      border: isIOS
                          ? null
                          : Border.all(
                              color: group.color.withValues(
                                alpha: isDarkMode ? 0.40 : 0.25,
                              ),
                              width: 1,
                            ),
                    ),
                    child: Center(
                      child: Icon(
                        groupIcon,
                        size: 18,
                        color: isIOS
                            ? resolveIosSystemColor(context, CupertinoColors.label)
                            : group.color,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),

                  // Group Name & Info
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                group.localizedName(isAr),
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                  color: isDarkMode
                                      ? Colors.white
                                      : const Color(0xFF09090B),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (isIOS) ...[
                              const SizedBox(width: 7),
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: group.color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (hasBudget &&
                            _childrenBudgetSumForGroup(group.id) >
                                groupBudget) ...[
                          const SizedBox(height: 2),
                          Text(
                            isAr
                                ? 'مجموع الفئات (${_formatAmount(_childrenBudgetSumForGroup(group.id))}) يتجاوز حد المجموعة'
                                : 'Category limits (${_formatAmount(_childrenBudgetSumForGroup(group.id))}) exceed group limit',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.amber,
                            ),
                          ),
                        ],
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Text(
                              '${groupCats.length} ${context.l10n.categories2}',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: isDarkMode
                                    ? Colors.grey[400]
                                    : Colors.grey[600],
                              ),
                            ),
                            Text(
                              '  ·  ',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: isDarkMode
                                    ? Colors.grey[600]
                                    : Colors.grey[400],
                              ),
                            ),
                            Flexible(
                              child: Text(
                                hasBudget
                                    ? '${_formatAmount(groupSpent)} / ${_formatAmount(groupBudget)}'
                                    : _formatAmount(groupSpent),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: isGroupOver
                                      ? Colors.redAccent
                                      : (isDarkMode
                                            ? Colors.grey[300]
                                            : Colors.grey[700]),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Group Budget Pill (if has budget)
                  if (hasBudget)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7.5,
                        vertical: 3.5,
                      ),
                      decoration: BoxDecoration(
                        color: isGroupOver
                            ? Colors.red.withValues(alpha: 0.15)
                            : (isDarkMode
                                  ? const Color(0xFF222228)
                                  : const Color(0xFFF4F4F5)),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isGroupOver
                              ? Colors.redAccent.withValues(alpha: 0.3)
                              : borderColor,
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        '$groupPercent%',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: isGroupOver
                              ? Colors.redAccent
                              : (isDarkMode ? Colors.white : Colors.black),
                        ),
                      ),
                    ),
                  const SizedBox(width: 6),

                  // Group 3-dots Menu
                  Container(
                    width: 30,
                    height: 28,
                    decoration: BoxDecoration(
                      color: isDarkMode
                          ? const Color(0xFF222228)
                          : const Color(0xFFF4F4F5),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: isIOS
                        ? Center(
                            child: IosSingleTapContextMenu(
                              actions: [
                                IosContextMenuAction(
                                  id: 'set_group_budget',
                                  title: hasBudget
                                      ? (context.l10n.editBudget)
                                      : (context.l10n.setBudget3),
                                  iconSystemName: 'slider.horizontal.3',
                                ),
                                if (hasBudget)
                                  IosContextMenuAction(
                                    id: 'remove_group_budget',
                                    title: context.l10n.removeBudget,
                                    iconSystemName: 'minus.circle',
                                    destructive: true,
                                  ),
                                IosContextMenuAction(
                                  id: 'edit_group',
                                  title: context.l10n.editGroup,
                                  iconSystemName: 'pencil',
                                ),
                              ],
                              onSelected: (id) {
                                if (id == 'set_group_budget') {
                                  _showSetGroupBudgetDialog(
                                    group,
                                    groupBudget,
                                    isDarkMode,
                                    isAr,
                                  );
                                } else if (id == 'remove_group_budget') {
                                  _saveGroupBudgetFlow(
                                    group.id,
                                    0,
                                    isDarkMode: isDarkMode,
                                    isAr: isAr,
                                  );
                                } else if (id == 'edit_group') {
                                  _showEditGroupDialog(group, isDarkMode);
                                }
                              },
                              child: SizedBox(
                                width: 28,
                                height: 28,
                                child: Center(
                                  child: Icon(
                                    CupertinoIcons.ellipsis,
                                    size: 15.0,
                                    color: isDarkMode
                                        ? Colors.grey[300]
                                        : Colors.grey[700],
                                  ),
                                ),
                              ),
                            ),
                          )
                        : InkWell(
                            onTap: () =>
                                _showGroupOptionsMenu(group, isDarkMode, isAr),
                            borderRadius: BorderRadius.circular(8),
                            child: Icon(
                              Icons.more_horiz_rounded,
                              size: 16,
                              color: isDarkMode
                                  ? Colors.grey[300]
                                  : Colors.grey[700],
                            ),
                          ),
                  ),
                  const SizedBox(width: 10),

                  // Rotating Chevron
                  AnimatedRotation(
                    turns: isCollapsed ? (isAr ? 0.25 : -0.25) : 0.0,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeInOut,
                    child: Icon(
                      CupertinoIcons.chevron_down,
                      size: 13,
                      color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Group Progress Bar (if budget exists for this group)
          if (hasBudget)
            Padding(
              padding: const EdgeInsets.only(left: 14, right: 14, bottom: 10),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: SizedBox(
                  height: 4,
                  child: LinearProgressIndicator(
                    value: groupRatio,
                    backgroundColor: isDarkMode
                        ? const Color(0xFF27272A)
                        : const Color(0xFFE4E4E7),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      isGroupOver ? Colors.redAccent : group.color,
                    ),
                  ),
                ),
              ),
            ),

          // Collapsible Categories inside group
          AnimatedCrossFade(
            firstChild: const SizedBox(width: double.infinity, height: 0),
            secondChild: Column(
              children: [
                Divider(
                  height: 1,
                  thickness: 1,
                  color: isDarkMode
                      ? const Color(0xFF222228)
                      : const Color(0xFFF4F4F5),
                ),
                if (groupCats.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Text(
                        context.l10n.noCategoriesInThisGroupYet,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: isDarkMode
                              ? Colors.grey[500]
                              : Colors.grey[600],
                        ),
                      ),
                    ),
                  )
                else
                  ListView.separated(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: groupCats.length,
                    separatorBuilder: (context, index) => Divider(
                      height: 1,
                      thickness: 1,
                      color: isDarkMode
                          ? const Color(0xFF222228)
                          : const Color(0xFFF4F4F5),
                    ),
                    itemBuilder: (context, index) => _buildCategoryBudgetRow(
                      cat: groupCats[index],
                      isDarkMode: isDarkMode,
                      isAr: isAr,
                      isFirst: false,
                      isLast: false,
                    ),
                  ),
                Divider(
                  height: 1,
                  thickness: 1,
                  color: isDarkMode
                      ? const Color(0xFF222228)
                      : const Color(0xFFF4F4F5),
                ),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      _showAddCategoryDialog(
                        isDarkMode,
                        initialGroupId: group.id,
                      );
                    },
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(20),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            isIOS
                                ? CupertinoIcons.add_circled
                                : Icons.add_circle_outline_rounded,
                            size: 16,
                            color: isDarkMode
                                ? Colors.grey[300]
                                : Colors.grey[700],
                          ),
                          const SizedBox(width: 6),
                          Text(
                            context.l10n.addCategory3,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: isDarkMode
                                  ? Colors.grey[300]
                                  : Colors.grey[700],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            crossFadeState: isCollapsed
                ? CrossFadeState.showFirst
                : CrossFadeState.showSecond,
            duration: const Duration(milliseconds: 220),
            sizeCurve: Curves.easeInOutCubic,
          ),
        ],
      ),
    );
  }

  Widget _buildUngroupedBudgetCard({
    required List<CategoryBudgetDto> ungroupedCats,
    required bool isDarkMode,
    required bool isAr,
    required Color borderColor,
  }) {
    if (ungroupedCats.isEmpty) return const SizedBox.shrink();
    final isCollapsed = _collapsedGroupIds.contains('ungrouped');
    final totalSpent = ungroupedCats.fold<double>(0.0, (s, c) => s + c.spent);
    final isIOS =
        Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isIOS
            ? resolveIosSystemColor(
                context,
                CupertinoColors.secondarySystemGroupedBackground,
              )
            : (isDarkMode ? const Color(0xFF141418) : Colors.white),
        borderRadius: BorderRadius.circular(20),
        border: isIOS ? null : Border.all(color: borderColor, width: 1),
        boxShadow: isIOS ? null : [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDarkMode ? 0.25 : 0.03),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() {
                if (isCollapsed) {
                  _collapsedGroupIds.remove('ungrouped');
                } else {
                  _collapsedGroupIds.add('ungrouped');
                }
              });
            },
            borderRadius: BorderRadius.vertical(
              top: const Radius.circular(20),
              bottom: isCollapsed ? const Radius.circular(20) : Radius.zero,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: isIOS
                          ? resolveIosSystemColor(
                              context,
                              CupertinoColors.tertiarySystemFill,
                            )
                          : (isDarkMode ? Colors.white : Colors.black)
                              .withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Icon(
                        CupertinoIcons.square_stack_3d_down_dottedline,
                        size: 18,
                        color: isIOS
                            ? resolveIosSystemColor(context, CupertinoColors.label)
                            : (isDarkMode ? Colors.grey[400] : Colors.grey[600]),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.l10n.ungrouped2,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                            color: isDarkMode
                                ? Colors.white
                                : const Color(0xFF09090B),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Text(
                              '${ungroupedCats.length} ${context.l10n.categories2}',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: isDarkMode
                                    ? Colors.grey[400]
                                    : Colors.grey[600],
                              ),
                            ),
                            Text(
                              '  ·  ',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: isDarkMode
                                    ? Colors.grey[600]
                                    : Colors.grey[400],
                              ),
                            ),
                            Text(
                              _formatAmount(totalSpent),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: isDarkMode
                                    ? Colors.grey[300]
                                    : Colors.grey[700],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  AnimatedRotation(
                    turns: isCollapsed ? (isAr ? 0.25 : -0.25) : 0.0,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeInOut,
                    child: Icon(
                      CupertinoIcons.chevron_down,
                      size: 13,
                      color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            firstChild: const SizedBox(width: double.infinity, height: 0),
            secondChild: Column(
              children: [
                Divider(
                  height: 1,
                  thickness: 1,
                  color: isIOS
                      ? borderColor
                      : (isDarkMode
                            ? const Color(0xFF222228)
                            : const Color(0xFFF4F4F5)),
                ),
                ListView.separated(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: ungroupedCats.length,
                  separatorBuilder: (context, index) => Divider(
                    height: 1,
                    thickness: 1,
                    color: isIOS
                        ? borderColor
                        : (isDarkMode
                              ? const Color(0xFF222228)
                              : const Color(0xFFF4F4F5)),
                  ),
                  itemBuilder: (context, index) => _buildCategoryBudgetRow(
                    cat: ungroupedCats[index],
                    isDarkMode: isDarkMode,
                    isAr: isAr,
                    isFirst: false,
                    isLast: index == ungroupedCats.length - 1,
                  ),
                ),
              ],
            ),
            crossFadeState: isCollapsed
                ? CrossFadeState.showFirst
                : CrossFadeState.showSecond,
            duration: const Duration(milliseconds: 220),
            sizeCurve: Curves.easeInOutCubic,
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryBudgetRow({
    required CategoryBudgetDto cat,
    required bool isDarkMode,
    required bool isAr,
    required bool isFirst,
    required bool isLast,
  }) {
    final name = isAr ? cat.categoryNameAr : cat.categoryNameEn;
    final catBudget = cat.budget;
    final spent = cat.spent;
    final catRatio = catBudget > 0 ? (spent / catBudget).clamp(0.0, 1.0) : 0.0;
    final catPercent = (catRatio * 100).toInt();
    final isCatOver = catBudget > 0 && spent > catBudget;
    final hasBudget = catBudget > 0;
    final isIOS =
        Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    final icon = _getCategoryIcon(cat.categoryId, name);
    final isDuplicateName = _isDuplicateCategoryName(cat, isAr);

    Color progressColor;
    if (isCatOver) {
      progressColor = Colors.redAccent;
    } else if (catRatio > 0.85) {
      progressColor = Colors.amber;
    } else {
      progressColor = isDarkMode ? Colors.white : const Color(0xFF09090B);
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          _showSetCategoryBudgetDialog(cat, isDarkMode);
        },
        borderRadius: isFirst
            ? const BorderRadius.vertical(top: Radius.circular(20))
            : isLast
            ? const BorderRadius.vertical(bottom: Radius.circular(20))
            : BorderRadius.zero,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Category Icon
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: isIOS
                      ? resolveIosSystemColor(
                          context,
                          CupertinoColors.tertiarySystemFill,
                        )
                      : (isDarkMode ? Colors.white : Colors.black).withValues(
                          alpha: 0.07,
                        ),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  icon,
                  size: 18,
                  color: isIOS
                      ? resolveIosSystemColor(context, CupertinoColors.label)
                      : (isDarkMode ? Colors.white : Colors.black),
                ),
              ),
              const SizedBox(width: 12),

              // Title + Progress + Subtitle
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  name,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: isDarkMode
                                        ? Colors.white
                                        : Colors.black,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (isDuplicateName && cat.isCustomCategory) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isDarkMode
                                        ? const Color(0xFF222228)
                                        : const Color(0xFFF4F4F5),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    context.l10n.custom,
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      color: isDarkMode
                                          ? Colors.grey[400]
                                          : Colors.grey[600],
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (hasBudget) ...[
                          const SizedBox(width: 6),
                          Text(
                            _formatAmount(spent),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: isCatOver
                                  ? Colors.redAccent
                                  : (isDarkMode ? Colors.white : Colors.black),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (hasBudget) ...[
                      const SizedBox(height: 6),
                      // Micro progress bar
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: SizedBox(
                          height: 3.5,
                          child: LinearProgressIndicator(
                            value: catRatio,
                            backgroundColor: isDarkMode
                                ? const Color(0xFF27272A)
                                : const Color(0xFFE4E4E7),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              progressColor,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              isCatOver
                                  ? context.l10n.overBudgetExclamation
                                  : '${context.l10n.limitAmount(_formatAmount(catBudget))}  ·  $catPercent%',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: isCatOver
                                    ? Colors.redAccent
                                    : (isDarkMode
                                          ? Colors.grey[400]
                                          : Colors.grey[600]),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            isCatOver
                                ? '+${_formatAmount(spent - catBudget)}'
                                : '${context.l10n.remainingBudget} ${_formatAmount(catBudget - spent)}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: isCatOver
                                  ? Colors.redAccent
                                  : (isDarkMode
                                        ? Colors.grey[400]
                                        : Colors.grey[600]),
                            ),
                          ),
                        ],
                      ),
                    ] else ...[
                      const SizedBox(height: 2),
                      Text(
                        isAr
                            ? '${_formatAmount(spent)} مصروف · بلا حد'
                            : '${_formatAmount(spent)} spent · No limit',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: spent > 0
                              ? (isDarkMode
                                    ? Colors.grey[300]
                                    : Colors.grey[700])
                              : (isDarkMode
                                    ? Colors.grey[500]
                                    : Colors.grey[500]),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (!hasBudget) ...[
                const SizedBox(width: 8),
                InkWell(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    _showSetCategoryBudgetDialog(cat, isDarkMode);
                  },
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: isDarkMode
                          ? const Color(0xFF1E1E26)
                          : const Color(0xFFF4F4F5),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: isDarkMode
                            ? const Color(0xFF2E2E38)
                            : const Color(0xFFE4E4E7),
                        width: 0.8,
                      ),
                    ),
                    child: Text(
                      context.l10n.setAction,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: isDarkMode
                            ? Colors.white
                            : const Color(0xFF09090B),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 8),

              // Action / 3-dots
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: isDarkMode
                      ? const Color(0xFF222228)
                      : const Color(0xFFF4F4F5),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: isIOS
                    ? Center(
                        child: IosSingleTapContextMenu(
                          actions: [
                            IosContextMenuAction(
                              id: 'budget',
                              title: hasBudget
                                  ? (isAr
                                        ? 'تعديل الميزانية (${_formatAmount(cat.budget)})'
                                        : 'Edit budget (${_formatAmount(cat.budget)})')
                                  : context.l10n.setBudget,
                              iconSystemName: hasBudget
                                  ? 'pencil'
                                  : 'slider.horizontal.3',
                            ),
                            if (hasBudget)
                              IosContextMenuAction(
                                id: 'remove_budget',
                                title: context.l10n.removeBudget,
                                iconSystemName: 'minus.circle',
                                destructive: true,
                              ),
                            if (_groups.isNotEmpty)
                              IosContextMenuAction(
                                id: 'change_group',
                                title: context.l10n.changeGroup,
                                iconSystemName: 'folder',
                              ),
                            if (_categoryGroupMap[cat.categoryId] != null)
                              IosContextMenuAction(
                                id: 'remove_from_group',
                                title: context.l10n.removeFromGroup,
                                iconSystemName: 'folder.badge.minus',
                              ),
                            IosContextMenuAction(
                              id: 'delete',
                              title: context.l10n.deleteCategory,
                              iconSystemName: 'trash',
                              destructive: true,
                            ),
                          ],
                          onSelected: (id) {
                            if (id == 'budget') {
                              _showSetCategoryBudgetDialog(cat, isDarkMode);
                            } else if (id == 'remove_budget') {
                              _saveCategoryBudgetFlow(
                                cat.categoryId,
                                0,
                                isDarkMode: isDarkMode,
                                isAr: isAr,
                              );
                            } else if (id == 'change_group') {
                              _showMoveCategoryToGroupSheet(
                                cat,
                                isDarkMode,
                                isAr,
                              );
                            } else if (id == 'remove_from_group') {
                              _moveCategoryToGroupFlow(
                                cat,
                                null,
                                isDarkMode: isDarkMode,
                                isAr: isAr,
                              );
                            } else if (id == 'delete') {
                              _confirmDeleteCategory(cat, isDarkMode);
                            }
                          },
                          child: SizedBox(
                            width: 28,
                            height: 28,
                            child: Center(
                              child: Icon(
                                CupertinoIcons.ellipsis,
                                size: 14.0,
                                color: isDarkMode
                                    ? Colors.grey[300]
                                    : Colors.grey[700],
                              ),
                            ),
                          ),
                        ),
                      )
                    : InkWell(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          _showCategoryOptions(cat, isDarkMode, isAr);
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: Icon(
                          Icons.more_horiz_rounded,
                          size: 15,
                          color: isDarkMode
                              ? Colors.grey[300]
                              : Colors.grey[700],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool _isDuplicateCategoryName(CategoryBudgetDto cat, bool isAr) {
    final cats = _budgetData?.categoryBudgets ?? const <CategoryBudgetDto>[];
    final target = (isAr ? cat.categoryNameAr : cat.categoryNameEn)
        .trim()
        .toLowerCase();
    int count = 0;
    for (final c in cats) {
      final n = (isAr ? c.categoryNameAr : c.categoryNameEn)
          .trim()
          .toLowerCase();
      if (n == target) {
        count++;
        if (count > 1) return true;
      }
    }
    return false;
  }

  Future<void> _showSetGroupBudgetDialog(
    CategoryGroup group,
    double currentCap,
    bool isDarkMode,
    bool isAr,
  ) async {
    if (Platform.isIOS) {
      final amount = await _askIosBudgetAmount(
        title: group.localizedName(isAr),
        message: context.l10n.howMuchDoYouWant,
        isDarkMode: isDarkMode,
        currentAmount: currentCap,
        removeLabel: context.l10n.removeLimit,
      );
      if (!mounted || amount == null) return;
      HapticFeedback.mediumImpact();
      await _saveGroupBudgetFlow(
        group.id,
        amount,
        isDarkMode: isDarkMode,
        isAr: isAr,
      );
      return;
    }
    final controller = TextEditingController(
      text: currentCap > 0 ? MoneyFormatter.formatForInput(currentCap) : '',
    );
    final groupDto = (_budgetData?.groupBudgets ?? const [])
        .where((g) => g.groupId == group.id)
        .firstOrNull;
    final groupCatsCount = (_budgetData?.categoryBudgets ?? const [])
        .where((c) => _categoryGroupMap[c.categoryId] == group.id)
        .length;
    final groupSpent = groupDto?.spent ?? 0.0;

    _showUnifiedBudgetSheet<void>(
      isDarkMode: isDarkMode,
      halfSize: 0.52,
      fullSize: 0.74,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildUnifiedSheetHeader(
            sheetContext: ctx,
            title: context.l10n.groupBudget,
            isDarkMode: isDarkMode,
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDarkMode
                  ? const Color(0xFF1B1B22)
                  : const Color(0xFFF8F9FA),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDarkMode
                    ? const Color(0xFF27272A)
                    : const Color(0xFFE4E4E7),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: group.color.withValues(
                      alpha: isDarkMode ? 0.22 : 0.14,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    _getGroupIcon(group),
                    color: group.color,
                    size: 19,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        group.localizedName(isAr),
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: isDarkMode ? Colors.white : Colors.black,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isAr
                            ? 'المصروف: ${_formatAmount(groupSpent)} · $groupCatsCount فئات'
                            : 'Spent: ${_formatAmount(groupSpent)} · $groupCatsCount categories',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: isDarkMode
                              ? Colors.grey[400]
                              : Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _buildBudgetAmountField(
            controller: controller,
            isDarkMode: isDarkMode,
            hint: context.l10n.independentGroupLimit,
          ),
          const SizedBox(height: 8),
          Text(
            context.l10n.independentCapForTheGroup,
            style: TextStyle(
              fontSize: 11.5,
              color: isDarkMode ? Colors.grey[500] : Colors.grey[600],
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: () {
                final val = MoneyFormatter.parse(controller.text) ?? -1;
                if (val < 0) return;
                Navigator.pop(ctx);
                _saveGroupBudgetFlow(
                  group.id,
                  val,
                  isDarkMode: isDarkMode,
                  isAr: isAr,
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: isDarkMode
                    ? Colors.white
                    : const Color(0xFF09090B),
                foregroundColor: isDarkMode
                    ? const Color(0xFF09090B)
                    : Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
              child: Text(
                context.l10n.saveGroupBudget,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          if (currentCap > 0) ...[
            const SizedBox(height: 6),
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                _saveGroupBudgetFlow(
                  group.id,
                  0.0,
                  isDarkMode: isDarkMode,
                  isAr: isAr,
                );
              },
              child: Text(
                context.l10n.removeGroupLimit,
                style: const TextStyle(
                  color: Colors.redAccent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCategoryFilterTabs({
    required String allLabel,
    required String noBudgetLabel,
    required bool isDarkMode,
    required Color borderColor,
  }) {
    final isNoBudget = _categoryFilter == _BudgetCategoryFilter.noBudget;
    final isIOS =
        Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';

    if (isIOS) {
      return GlassSegmentedControl(
        selectedIndex: isNoBudget ? 1 : 0,
        onSegmentSelected: (idx) {
          HapticFeedback.selectionClick();
          final next = idx == 1
              ? _BudgetCategoryFilter.noBudget
              : _BudgetCategoryFilter.all;
          if (next != _categoryFilter) {
            setState(() => _categoryFilter = next);
          }
        },
        segments: [
          GlassSegment(label: allLabel),
          GlassSegment(label: noBudgetLabel),
        ],
        height: 42,
        quality: GlassQuality.standard,
        indicatorExpansion: const EdgeInsets.symmetric(horizontal: 8),
        backgroundColor: isDarkMode
            ? resolveIosSystemColor(
                context,
                CupertinoColors.secondarySystemGroupedBackground,
              )
            : Colors.black.withValues(alpha: 0.06),
        indicatorColor: isDarkMode
            ? resolveIosSystemColor(
                context,
                CupertinoColors.tertiarySystemGroupedBackground,
              )
            : Colors.white,
        selectedTextStyle: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: resolveIosSystemColor(context, CupertinoColors.label),
          fontFamily: isAr ? 'Cairo' : null,
        ),
        unselectedTextStyle: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: resolveIosSystemColor(
            context,
            CupertinoColors.secondaryLabel,
          ),
          fontFamily: isAr ? 'Cairo' : null,
        ),
      );
    }

    final trackBg = isDarkMode
        ? const Color(0xFF141418)
        : const Color(0xFFF4F4F5);
    final thumbColor = isDarkMode ? Colors.white : const Color(0xFF09090B);
    final activeTextColor = isDarkMode
        ? const Color(0xFF09090B)
        : Colors.white;
    final inactiveTextColor = isDarkMode
        ? Colors.grey[400]
        : const Color(0xFF52525B);

    Widget buildTab({
      required Key key,
      required String label,
      required bool selected,
      required VoidCallback onTap,
    }) {
      return Expanded(
        child: GestureDetector(
          key: key,
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Center(
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: selected ? activeTextColor : inactiveTextColor,
              ),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: trackBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedAlign(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            alignment: isNoBudget
                ? AlignmentDirectional.centerEnd
                : AlignmentDirectional.centerStart,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 1,
              child: Container(
                decoration: BoxDecoration(
                  color: thumbColor,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDarkMode ? 0.30 : 0.12,
                      ),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Row(
            children: [
              buildTab(
                key: const ValueKey('budget_filter_all'),
                label: allLabel,
                selected: !isNoBudget,
                onTap: () => setState(
                  () => _categoryFilter = _BudgetCategoryFilter.all,
                ),
              ),
              buildTab(
                key: const ValueKey('budget_filter_no_budget'),
                label: noBudgetLabel,
                selected: isNoBudget,
                onTap: () => setState(
                  () => _categoryFilter = _BudgetCategoryFilter.noBudget,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderMonthPill(bool isDarkMode, bool isAr, Color borderColor) {
    final isIOS =
        Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    final now = DateTime.now();
    final isCurrentMonth =
        _selectedYear == now.year && _selectedMonth == now.month;
    final monthDate = DateTime(_selectedYear, _selectedMonth, 1);
    final monthName = DateFormat(
      context.l10n.mmm,
      isAr ? 'ar' : 'en',
    ).format(monthDate);
    final yearLabel = isCurrentMonth
        ? '${monthDate.year}'
        : '${monthDate.year}'.substring(2);
    final monthLabel = '$monthName $yearLabel';

    final innerRow = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          key: const Key('budget_prev_month_btn'),
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            _changeMonth(-1);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Icon(
              // Material chevron_left_rounded has matchTextDirection: true,
              // so it renders '<' in LTR and '>' in RTL automatically.
              Icons.chevron_left_rounded,
              size: 17,
              color: isDarkMode ? Colors.grey[300] : Colors.grey[700],
            ),
          ),
        ),
        Flexible(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: isCurrentMonth
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    setState(() {
                      _selectedMonth = now.month;
                      _selectedYear = now.year;
                      _loadError = null;
                      _budgetData = null;
                    });
                    _loadBudget();
                  },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      monthLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: isDarkMode ? Colors.white : Colors.black,
                      ),
                    ),
                  ),
                  if (_isBackgroundRefreshing) ...[
                    const SizedBox(width: 5),
                    const SizedBox(
                      width: 10,
                      height: 10,
                      child: CupertinoActivityIndicator(radius: 5),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        GestureDetector(
          key: const Key('budget_next_month_btn'),
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            _changeMonth(1);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Icon(
              // Material chevron_right_rounded has matchTextDirection: true,
              // so it renders '>' in LTR and '<' in RTL automatically.
              Icons.chevron_right_rounded,
              size: 17,
              color: isDarkMode ? Colors.grey[300] : Colors.grey[700],
            ),
          ),
        ),
      ],
    );

    if (isIOS) {
      return ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 174),
        child: GlassContainer(
          height: 36,
          shape: const LiquidRoundedSuperellipse(borderRadius: 18),
          useOwnLayer: true,
          quality: GlassQuality.premium,
          settings: isDarkMode
              ? LiquidGlassSettings.ios27Dark
              : LiquidGlassSettings.ios27Light,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Center(child: innerRow),
          ),
        ),
      );
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 168),
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          color: isDarkMode ? const Color(0xFF141418) : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: borderColor, width: 1),
        ),
        child: innerRow,
      ),
    );
  }

  Widget _buildErrorBanner(bool isDarkMode, bool isAr, Color borderColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.redAccent.withValues(alpha: isDarkMode ? 0.16 : 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: Colors.redAccent,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _loadError ??
                  (context.l10n.couldNotRefreshBudget),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isDarkMode ? Colors.white : Colors.black87,
              ),
            ),
          ),
          TextButton(
            onPressed: () => _loadBudget(forceRefresh: true),
            child: Text(context.l10n.retry),
          ),
        ],
      ),
    );
  }

  String _formatShortDate(DateTime date, bool isAr) {
    return DateFormat('d MMM', isAr ? 'ar' : 'en').format(date);
  }

}

class _DashedRingPainter extends CustomPainter {
  final Color color;

  const _DashedRingPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 4.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    const dashCount = 12;
    const twoPi = 6.283185307179586;
    const segment = twoPi / dashCount;
    const sweep = segment * 0.56;
    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: (size.shortestSide - 6) / 2,
    );

    for (int i = 0; i < dashCount; i++) {
      canvas.drawArc(rect, i * segment, sweep, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRingPainter oldDelegate) =>
      oldDelegate.color != color;
}
