import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:my_wallet/core/utils/api_error_handler.dart';
import 'package:my_wallet/core/utils/money_formatter.dart';
import 'package:my_wallet/core/widgets/app_adaptive_search_field.dart';
import 'package:my_wallet/core/widgets/app_adaptive_text_field.dart';
import 'package:my_wallet/core/widgets/app_back_button.dart';
import 'package:my_wallet/core/widgets/app_icon_picker_modal.dart';
import 'package:my_wallet/features/settings/presentation/screens/categories_management_screen.dart';
import 'package:my_wallet/features/wallet/data/models/category_group_model.dart';
import 'package:my_wallet/features/wallet/data/models/category_model.dart';
import 'package:my_wallet/features/wallet/data/models/recurring_income_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/account_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/category_group_service.dart';
import 'package:my_wallet/features/wallet/data/repositories/category_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/recurring_income_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/currency_picker_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/home_tab.dart';
import 'package:my_wallet/features/wallet/presentation/utils/category_icon_helper.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:neo_cupertino/neo_cupertino.dart';

class AddRecurringIncomeScreen extends StatefulWidget {
  final String currency;
  final List<AccountItem> accounts;
  final int? initialAccountId;
  final RecurringIncomeSource? existingSource;
  final RecurringIncomeRepository? repository;
  final CategoryRepository? categoryRepository;
  final Future<double?> Function(String from, String to)? fetchExchangeRate;

  const AddRecurringIncomeScreen({
    super.key,
    this.currency = 'EGP',
    required this.accounts,
    this.initialAccountId,
    this.existingSource,
    this.repository,
    this.categoryRepository,
    this.fetchExchangeRate,
  });

  @override
  State<AddRecurringIncomeScreen> createState() =>
      _AddRecurringIncomeScreenState();
}

class _AddRecurringIncomeScreenState extends State<AddRecurringIncomeScreen> {
  static const List<IconData> _fallbackIcons = [
    Icons.payments_outlined,
    Icons.work_outline_rounded,
    Icons.home_work_outlined,
    Icons.trending_up_rounded,
    Icons.card_giftcard_rounded,
    Icons.storefront_outlined,
    Icons.account_balance_outlined,
    Icons.laptop_mac_rounded,
  ];

  static const List<String> _frequencies = [
    'weekly',
    'monthly',
    'quarterly',
    'yearly',
    'custom',
  ];
  static const List<String> _customUnits = [
    'days',
    'weeks',
    'months',
    'years',
  ];

  late final RecurringIncomeRepository _repo =
      widget.repository ?? RecurringIncomeRepository();
  late final CategoryRepository _catRepo =
      widget.categoryRepository ?? CategoryRepository();

  final _nameController = TextEditingController();
  final _nameFocusNode = FocusNode();
  final _amountController = TextEditingController();
  final _amountFocusNode = FocusNode();
  final _rateController = TextEditingController();
  final _rateFocusNode = FocusNode();
  final _notesController = TextEditingController();
  final _notesFocusNode = FocusNode();
  final _customIntervalController = TextEditingController(text: '2');
  final _customIntervalFocusNode = FocusNode();

  late IconData _selectedIcon;
  late String _selectedCurrency;
  late String _selectedFrequency;
  late String _customUnit;
  late DateTime _nextExpectedDate;
  late String _recordingMode;
  int? _selectedAccountId;
  int? _selectedCategoryId;

  List<Category> _incomeCategories = const [];
  List<CategoryGroup> _categoryGroups = const [];
  Map<int, String> _categoryGroupMap = const {};
  bool _isLoadingCategories = true;
  final ValueNotifier<int> _categoriesVersion = ValueNotifier<int>(0);
  bool _isSaving = false;
  String? _errorText;
  bool _isLoadingFx = false;
  bool _fxFailed = false;
  int _fxRequestId = 0;

  bool get _isEditing => widget.existingSource != null;

  List<AccountItem> get _spendableAccounts =>
      widget.accounts.where((a) => !a.isAll && a.isSpendableAccount).toList();

  AccountItem? get _selectedAccount {
    final list = _spendableAccounts;
    if (list.isEmpty) return null;
    return list.firstWhere(
      (a) => int.tryParse(a.id) == _selectedAccountId,
      orElse: () => list.first,
    );
  }

  Category? get _selectedCategory {
    if (_incomeCategories.isEmpty || _selectedCategoryId == null) return null;
    for (final c in _incomeCategories) {
      if (c.id == _selectedCategoryId) return c;
    }
    return null;
  }

  bool get _needsExchangeRate {
    final acc = _selectedAccount;
    if (acc == null) return false;
    return acc.currency.toUpperCase() != _selectedCurrency.toUpperCase();
  }

  static IconData _resolveIcon(int code) {
    if (code >= 0 && code < _fallbackIcons.length) {
      return _fallbackIcons[code];
    }
    for (final icon in _fallbackIcons) {
      if (icon.codePoint == code) return icon;
    }
    for (final item in kAppIconItems) {
      if (item.icon.codePoint == code) return item.icon;
    }
    return Icons.payments_outlined;
  }

  @override
  void initState() {
    super.initState();
    final existing = widget.existingSource;
    if (existing != null) {
      _nameController.text = existing.name;
      _amountController.text = existing.expectedAmount.toStringAsFixed(
        existing.expectedAmount == existing.expectedAmount.roundToDouble()
            ? 0
            : 2,
      );
      _notesController.text = existing.notes ?? '';
      _selectedIcon = _resolveIcon(existing.iconCode);
      _selectedCurrency = existing.currency;
      _selectedFrequency = existing.frequency;
      _customUnit = existing.customUnit ?? 'months';
      _customIntervalController.text = (existing.customInterval ?? 2)
          .toString();
      _nextExpectedDate = existing.nextExpectedDate;
      _recordingMode = existing.recordingMode;
      _selectedAccountId = existing.depositAccountId;
      _selectedCategoryId = existing.categoryId;
    } else {
      _selectedIcon = Icons.payments_outlined;
      _selectedCurrency = widget.currency;
      _selectedFrequency = 'monthly';
      _customUnit = 'months';
      final now = DateTime.now();
      _nextExpectedDate = DateTime(now.year, now.month, now.day);
      _recordingMode = 'manual';
      final spendable = _spendableAccounts;
      if (widget.initialAccountId != null &&
          spendable.any((a) => int.tryParse(a.id) == widget.initialAccountId)) {
        _selectedAccountId = widget.initialAccountId;
      } else if (spendable.isNotEmpty) {
        _selectedAccountId = int.tryParse(spendable.first.id);
      }
      final acc = _selectedAccount;
      if (acc != null) {
        _selectedCurrency = acc.currency;
      }
    }
    if (widget.categoryRepository == null &&
        CategoryRepository.cachedCategories != null &&
        CategoryRepository.cachedCategories!.isNotEmpty) {
      final cached = CategoryRepository.cachedCategories!;
      _incomeCategories = cached;
      _isLoadingCategories = false;
      if (_selectedCategoryId == null) {
        final incomeCats = cached
            .where((c) => c.type.toLowerCase() == 'income')
            .toList();
        _selectedCategoryId =
            incomeCats.isNotEmpty ? incomeCats.first.id : cached.first.id;
      }
    }
    _loadCategories();
    if (_needsExchangeRate) {
      _syncExchangeRate();
    }
  }

  static String _formatFxRate(double rate) {
    final fixed = rate.toStringAsFixed(rate >= 10 ? 2 : 4);
    return fixed.replaceFirst(RegExp(r'\.?0+$'), '');
  }

  Future<void> _syncExchangeRate() async {
    final acc = _selectedAccount;
    if (acc == null) return;
    final fromCurr = _selectedCurrency.trim().toUpperCase();
    final toCurr = acc.currency.trim().toUpperCase();
    final requestId = ++_fxRequestId;
    if (fromCurr == toCurr) {
      if (mounted) {
        setState(() {
          _isLoadingFx = false;
          _fxFailed = false;
          _rateController.clear();
        });
      }
      return;
    }
    if (mounted) {
      setState(() {
        _isLoadingFx = true;
        _fxFailed = false;
      });
    }
    try {
      final fetcher =
          widget.fetchExchangeRate ?? AccountRepository().getExchangeRate;
      final rate = await fetcher(fromCurr, toCurr);
      if (!mounted ||
          requestId != _fxRequestId ||
          _selectedCurrency.trim().toUpperCase() != fromCurr ||
          _selectedAccount?.currency.trim().toUpperCase() != toCurr) {
        return;
      }
      setState(() {
        _isLoadingFx = false;
        if (rate != null && rate > 0) {
          _rateController.text = _formatFxRate(rate);
          _fxFailed = false;
        } else {
          _fxFailed = true;
        }
      });
    } catch (_) {
      if (!mounted ||
          requestId != _fxRequestId ||
          _selectedCurrency.trim().toUpperCase() != fromCurr ||
          _selectedAccount?.currency.trim().toUpperCase() != toCurr) {
        return;
      }
      setState(() {
        _isLoadingFx = false;
        _fxFailed = true;
      });
    }
  }

  Future<void> _loadCategories() async {
    if (_incomeCategories.isEmpty && mounted) {
      setState(() => _isLoadingCategories = true);
      _categoriesVersion.value++;
    }
    try {
      final catsFuture = _catRepo.getAllCategories();
      final groupsFuture = CategoryGroupService.getGroups()
          .catchError((_) => <CategoryGroup>[]);
      final mapFuture = CategoryGroupService.getCategoryGroupMappings()
          .catchError((_) => <int, String>{});

      final cats = await catsFuture;
      if (!mounted) return;
      final incomeCats = cats
          .where((c) => c.type.toLowerCase() == 'income')
          .toList();
      setState(() {
        _incomeCategories = cats;
        _isLoadingCategories = false;
        if (_selectedCategoryId == null && cats.isNotEmpty) {
          _selectedCategoryId =
              incomeCats.isNotEmpty ? incomeCats.first.id : cats.first.id;
        }
      });
      _categoriesVersion.value++;

      final results = await Future.wait<dynamic>([groupsFuture, mapFuture]);
      if (!mounted) return;
      setState(() {
        _categoryGroups = results[0] as List<CategoryGroup>;
        _categoryGroupMap = results[1] as Map<int, String>;
      });
      _categoriesVersion.value++;
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingCategories = false);
        _categoriesVersion.value++;
      }
    }
  }

  @override
  void dispose() {
    _categoriesVersion.dispose();
    _nameController.dispose();
    _nameFocusNode.dispose();
    _amountController.dispose();
    _amountFocusNode.dispose();
    _rateController.dispose();
    _rateFocusNode.dispose();
    _notesController.dispose();
    _notesFocusNode.dispose();
    _customIntervalController.dispose();
    _customIntervalFocusNode.dispose();
    super.dispose();
  }

  Future<void> _pickDate(
    BuildContext anchorCtx,
    bool isDarkMode,
    bool isAr,
    bool isIOS,
  ) async {
    final picked = isIOS
        ? await HomeTab.showFloatingDatePicker(
            context: anchorCtx,
            initialDate: _nextExpectedDate,
            isDarkMode: isDarkMode,
            isAr: isAr,
            themeColor: isDarkMode ? Colors.white : Colors.black,
            minimumDate: DateTime(2020),
            maximumDate: DateTime(2100),
          )
        : await showDatePicker(
            context: anchorCtx,
            initialDate: _nextExpectedDate,
            firstDate: DateTime(2020, 1, 1),
            lastDate: DateTime(2100, 12, 31),
          );
    if (picked != null && mounted) {
      setState(() {
        _nextExpectedDate = DateTime(picked.year, picked.month, picked.day);
      });
    }
  }

  Future<void> _showOptionSheet<T>({
    required String title,
    String? subtitle,
    required List<({T value, String label, IconData? icon})> options,
    required T? selected,
    required ValueChanged<T> onSelect,
  }) async {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isIOS = Platform.isIOS;
    final sheetColor = isDarkMode ? const Color(0xFF16161A) : Colors.white;
    final groupBg =
        isDarkMode ? const Color(0xFF1D1D20) : const Color(0xFFF5F5F6);
    final textPrimary = isDarkMode ? Colors.white : const Color(0xFF111827);
    final mutedColor =
        isDarkMode ? const Color(0xFF8E8E93) : const Color(0xFF6B7280);
    final sheetHeight = MediaQuery.sizeOf(context).height * 0.58;

    Widget buildBody(BuildContext ctx) {
      Widget optionRow(({T value, String label, IconData? icon}) opt) {
        final isSel = opt.value == selected;
        return InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            Navigator.pop(ctx, opt.value);
          },
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                if (opt.icon != null) ...[
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: isDarkMode
                          ? Colors.white.withValues(alpha: 0.08)
                          : Colors.black.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      opt.icon,
                      size: 19,
                      color: isSel ? textPrimary : mutedColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Text(
                    opt.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: isSel ? FontWeight.w700 : FontWeight.w600,
                      color: textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  width: 23,
                  height: 23,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isSel ? textPrimary : Colors.transparent,
                    border: Border.all(
                      color: isSel
                          ? textPrimary
                          : mutedColor.withValues(alpha: 0.35),
                      width: 1.6,
                    ),
                  ),
                  child: isSel
                      ? Icon(
                          Icons.check_rounded,
                          size: 16,
                          color: isDarkMode
                              ? const Color(0xFF1C1C1E)
                              : Colors.white,
                        )
                      : null,
                ),
              ],
            ),
          ),
        );
      }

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
              isIOS ? 22 : 20,
              16,
              isIOS ? 22 : 20,
              isIOS ? 14 : 12,
            ),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: textPrimary,
                      fontSize: isIOS ? 23 : 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: mutedColor,
                        fontSize: isIOS ? 14 : 12,
                        height: 1.35,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView(
              controller: isIOS ? ScrollControllerProvider.of(ctx)?.controller : null,
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: EdgeInsets.fromLTRB(
                16,
                0,
                16,
                MediaQuery.paddingOf(ctx).bottom + 28,
              ),
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: groupBg,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      for (var i = 0; i < options.length; i++) ...[
                        if (i > 0)
                          Divider(
                            height: 1,
                            indent: options[i].icon != null
                                ? (isAr ? 14 : 64)
                                : 14,
                            endIndent: options[i].icon != null
                                ? (isAr ? 64 : 14)
                                : 14,
                            color: mutedColor.withValues(alpha: 0.14),
                          ),
                        optionRow(options[i]),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ],
      );

      return isIOS
          ? Material(color: sheetColor, child: sheet)
          : SizedBox(height: sheetHeight, child: sheet);
    }

    final picked = isIOS
        ? await GlassModalSheet.present<T>(
            context: context,
            halfSize: 0.58,
            fullSize: 0.85,
            initialState: GlassSheetState.half,
            platformViewBackdrop: false,
            settings: LiquidGlassSettings(
              thickness: 0,
              blur: 0,
              glassColor: sheetColor,
              chromaticAberration: 0,
              lightIntensity: 0,
              ambientStrength: 0,
              fresnelStrength: 0,
              refractiveIndex: 1,
              glowIntensity: 0,
              shadowElevation: 0,
            ),
            builder: buildBody,
          )
        : await showModalBottomSheet<T>(
            context: context,
            isScrollControlled: true,
            backgroundColor: sheetColor,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            clipBehavior: Clip.antiAlias,
            builder: buildBody,
          );
    if (picked != null && mounted) {
      onSelect(picked);
    }
  }

  Future<void> _showCategorySheet() async {
    if (_incomeCategories.isEmpty && !_isLoadingCategories) {
      if (widget.categoryRepository == null &&
        CategoryRepository.cachedCategories != null &&
        CategoryRepository.cachedCategories!.isNotEmpty) {
      final cached = CategoryRepository.cachedCategories!;
      _incomeCategories = cached;
      _isLoadingCategories = false;
      if (_selectedCategoryId == null) {
        final incomeCats = cached
            .where((c) => c.type.toLowerCase() == 'income')
            .toList();
        _selectedCategoryId =
            incomeCats.isNotEmpty ? incomeCats.first.id : cached.first.id;
      }
    }
    _loadCategories();
    }
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isIOS = Platform.isIOS;
    final sheetColor = isDarkMode ? const Color(0xFF16161A) : Colors.white;
    final textPrimary = isDarkMode ? Colors.white : const Color(0xFF09090B);
    final mutedColor =
        isDarkMode ? const Color(0xFFA1A1AA) : const Color(0xFF71717A);
    final sheetHeight = MediaQuery.sizeOf(context).height * 0.72;
    final searchCtrl = TextEditingController();
    final searchFocus = FocusNode();
    String searchQuery = '';

    Widget buildBody(BuildContext ctx) {
      return ValueListenableBuilder<int>(
        valueListenable: _categoriesVersion,
        builder: (ctx, _, _) => StatefulBuilder(
          builder: (ctx, setSheetState) {
          final q = searchQuery.trim().toLowerCase();
          final validGroupIds = _categoryGroups.map((g) => g.id).toSet();
          final ungroupedCats = _incomeCategories.where((c) {
            final gid = _categoryGroupMap[c.id];
            final matchesQuery =
                q.isEmpty ||
                c.nameAr.toLowerCase().contains(q) ||
                c.nameEn.toLowerCase().contains(q);
            return (gid == null || !validGroupIds.contains(gid)) &&
                matchesQuery;
          }).toList();

          final matchingGroups =
              <({CategoryGroup group, List<Category> cats})>[];
          for (final g in _categoryGroups) {
            final groupNameMatches =
                q.isNotEmpty &&
                (g.localizedName(isAr).toLowerCase().contains(q) ||
                    g.name.toLowerCase().contains(q));
            final catsInGroup = _incomeCategories.where((c) {
              if (_categoryGroupMap[c.id] != g.id) return false;
              if (q.isEmpty || groupNameMatches) return true;
              return c.nameAr.toLowerCase().contains(q) ||
                  c.nameEn.toLowerCase().contains(q);
            }).toList();
            if (catsInGroup.isNotEmpty) {
              matchingGroups.add((group: g, cats: catsInGroup));
            }
          }

          Widget buildCategoryGroup(List<Category> categories) {
            if (categories.isEmpty) return const SizedBox.shrink();
            const double cardRadius = 18.0;
            return Container(
              decoration: BoxDecoration(
                color: isDarkMode ? const Color(0xFF1D1D20) : const Color(0xFFF5F5F6),
                borderRadius: BorderRadius.circular(cardRadius),
                border: Border.all(
                  color: isDarkMode
                      ? const Color(0xFF27272A)
                      : const Color(0xFFE4E4E7),
                  width: 1,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: List.generate(categories.length, (index) {
                  final cat = categories[index];
                  final isLast = index == categories.length - 1;
                  final catName = isAr ? cat.nameAr : cat.nameEn;
                  final meta = CategoryIconHelper.getMeta(cat.id, catName);
                  final isSelected = cat.id == _selectedCategoryId;

                  return Column(
                    children: [
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            Navigator.pop(ctx, cat.id);
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: isDarkMode
                                        ? const Color(0xFF27272A)
                                        : const Color(0xFFE4E4E7),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isDarkMode
                                          ? const Color(0xFF3F3F46)
                                          : const Color(0xFFD4D4D8),
                                      width: 0.8,
                                    ),
                                  ),
                                  child: Icon(
                                    meta.icon,
                                    size: 20,
                                    color: isDarkMode
                                        ? Colors.white
                                        : const Color(0xFF09090B),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Text(
                                    catName,
                                    style: TextStyle(
                                      color: isDarkMode
                                          ? const Color(0xFFE4E4E7)
                                          : const Color(0xFF09090B),
                                      fontSize: 15.5,
                                      fontWeight: isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      letterSpacing: -0.1,
                                    ),
                                  ),
                                ),
                                if (isSelected)
                                  Icon(
                                    Icons.check_rounded,
                                    size: 21,
                                    color: isDarkMode
                                        ? Colors.white
                                        : const Color(0xFF09090B),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (!isLast)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                            start: 70,
                            end: 16,
                          ),
                          child: Divider(
                            height: 1,
                            thickness: 1,
                            color: isDarkMode
                                ? const Color(0xFF27272A)
                                : const Color(0xFFEAECEF),
                          ),
                        ),
                    ],
                  );
                }),
              ),
            );
          }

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
                  isIOS ? 22 : 20,
                  16,
                  isIOS ? 22 : 20,
                  12,
                ),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    isAr ? 'اختر التصنيف' : 'Select Category',
                    style: TextStyle(
                      color: textPrimary,
                      fontSize: isIOS ? 22 : 19,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: AppAdaptiveSearchField(
                  controller: searchCtrl,
                  focusNode: searchFocus,
                  placeholder: isAr ? 'ابحث في التصنيفات...' : 'Search categories...',
                  backgroundColor: isDarkMode
                      ? const Color(0xFF1F1F26)
                      : const Color(0xFFF4F4F5),
                  textColor: textPrimary,
                  hintColor: mutedColor,
                  border: Border.all(
                    color: isDarkMode
                        ? Colors.white.withValues(alpha: 0.14)
                        : Colors.black.withValues(alpha: 0.08),
                    width: 1,
                  ),
                  onChanged: (v) => setSheetState(() => searchQuery = v),
                ),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: ListView(
                  controller: isIOS
                      ? ScrollControllerProvider.of(ctx)?.controller
                      : null,
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  padding: EdgeInsets.fromLTRB(
                    16,
                    0,
                    16,
                    MediaQuery.paddingOf(ctx).bottom + 28,
                  ),
                  children: [
                    if (_isLoadingCategories && _incomeCategories.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 48),
                        child: Center(
                          child: isIOS
                              ? const CupertinoActivityIndicator(radius: 12)
                              : const CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                ),
                        ),
                      )
                    else if (matchingGroups.isEmpty && ungroupedCats.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Column(
                          children: [
                            Icon(
                              Icons.category_outlined,
                              size: 44,
                              color: isDarkMode
                                  ? const Color(0xFF3F3F46)
                                  : const Color(0xFFE4E4E7),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              q.isNotEmpty
                                  ? (isAr
                                        ? 'لا توجد تصنيفات مطابقة'
                                        : 'No matching categories found')
                                  : (isAr
                                        ? 'لا توجد تصنيفات متاحة'
                                        : 'No categories available'),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: mutedColor,
                              ),
                            ),
                          ],
                        ),
                      )
                    else ...[
                      for (final entry in matchingGroups) ...[
                        Padding(
                          padding: const EdgeInsets.only(
                            left: 4,
                            right: 4,
                            bottom: 8,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 20,
                                height: 20,
                                decoration: BoxDecoration(
                                  color: entry.group.color.withValues(
                                    alpha: 0.16,
                                  ),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Icon(
                                  CategoriesManagementScreen
                                      .availableCategoryIcons[entry
                                      .group
                                      .iconIndex
                                      .clamp(
                                        0,
                                        CategoriesManagementScreen
                                                .availableCategoryIcons
                                                .length -
                                            1,
                                      )],
                                  size: 12,
                                  color: entry.group.color,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  entry.group.localizedName(isAr),
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: isDarkMode
                                        ? Colors.grey[300]
                                        : Colors.grey[700],
                                    letterSpacing: -0.2,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        buildCategoryGroup(entry.cats),
                        const SizedBox(height: 16),
                      ],
                      if (ungroupedCats.isNotEmpty) ...[
                        if (matchingGroups.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(
                              left: 4,
                              right: 4,
                              bottom: 8,
                            ),
                            child: Text(
                              isAr ? 'غير مصنفة' : 'Uncategorized',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: isDarkMode
                                    ? Colors.grey[300]
                                    : Colors.grey[700],
                              ),
                            ),
                          ),
                        buildCategoryGroup(ungroupedCats),
                        const SizedBox(height: 16),
                      ],
                    ],
                  ],
                ),
              ),
            ],
          );

          return isIOS
              ? Material(color: sheetColor, child: sheet)
              : SizedBox(height: sheetHeight, child: sheet);
          },
        ),
      );
    }

    final picked = isIOS
        ? await GlassModalSheet.present<int>(
            context: context,
            halfSize: 0.72,
            fullSize: 0.90,
            initialState: GlassSheetState.half,
            platformViewBackdrop: false,
            settings: LiquidGlassSettings(
              thickness: 0,
              blur: 0,
              glassColor: sheetColor,
              chromaticAberration: 0,
              lightIntensity: 0,
              ambientStrength: 0,
              fresnelStrength: 0,
              refractiveIndex: 1,
              glowIntensity: 0,
              shadowElevation: 0,
            ),
            builder: buildBody,
          )
        : await showModalBottomSheet<int>(
            context: context,
            isScrollControlled: true,
            backgroundColor: sheetColor,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            clipBehavior: Clip.antiAlias,
            builder: buildBody,
          );
    searchCtrl.dispose();
    searchFocus.dispose();
    if (picked != null && mounted) {
      setState(() => _selectedCategoryId = picked);
    }
  }

  Future<void> _submit({required bool recordTodayPayment}) async {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(
        () => _errorText = isAr
            ? 'أدخل اسم مصدر الدخل'
            : 'Enter income source name',
      );
      return;
    }

    final amount = double.tryParse(
      _amountController.text.replaceAll(',', '').trim(),
    );
    if (amount == null || amount <= 0) {
      setState(
        () => _errorText = isAr
            ? 'أدخل مبلغًا صحيحًا أكبر من صفر'
            : 'Enter a valid amount greater than zero',
      );
      return;
    }

    final accountId = _selectedAccountId;
    if (accountId == null) {
      setState(
        () => _errorText = isAr
            ? 'اختر حساب الاستلام'
            : 'Select a deposit account',
      );
      return;
    }

    int? customInterval;
    String? customUnit;
    if (_selectedFrequency == 'custom') {
      customInterval = int.tryParse(_customIntervalController.text.trim());
      if (customInterval == null || customInterval < 1) {
        setState(
          () => _errorText = isAr
              ? 'أدخل فاصلًا زمنيًا صحيحًا'
              : 'Enter a valid custom interval',
        );
        return;
      }
      customUnit = _customUnit;
    }

    double? exchangeRate;
    if (_needsExchangeRate && recordTodayPayment) {
      exchangeRate = double.tryParse(
        _rateController.text.replaceAll(',', '').trim(),
      );
      if (exchangeRate == null || exchangeRate <= 0) {
        setState(
          () => _errorText = isAr
              ? 'أدخل سعر الصرف لتحويل $_selectedCurrency إلى ${_selectedAccount?.currency}'
              : 'Enter exchange rate from $_selectedCurrency to ${_selectedAccount?.currency}',
        );
        return;
      }
    }

    setState(() {
      _isSaving = true;
      _errorText = null;
    });

    try {
      if (_isEditing) {
        await _repo.updateSource(
          id: widget.existingSource!.id,
          name: name,
          iconCode: _selectedIcon.codePoint,
          expectedAmount: amount,
          currency: _selectedCurrency,
          categoryId: _selectedCategoryId,
          depositAccountId: accountId,
          frequency: _selectedFrequency,
          customInterval: customInterval,
          customUnit: customUnit,
          nextExpectedDate: _nextExpectedDate,
          recordingMode: _recordingMode,
          notes: _notesController.text,
        );
      } else {
        await _repo.createSource(
          name: name,
          iconCode: _selectedIcon.codePoint,
          expectedAmount: amount,
          currency: _selectedCurrency,
          categoryId: _selectedCategoryId,
          depositAccountId: accountId,
          frequency: _selectedFrequency,
          customInterval: customInterval,
          customUnit: customUnit,
          nextExpectedDate: _nextExpectedDate,
          recordingMode: _recordingMode,
          notes: _notesController.text,
          recordTodayPayment: recordTodayPayment,
          todayPaymentAmount: recordTodayPayment ? amount : null,
          todayPaymentDate: recordTodayPayment ? DateTime.now() : null,
          exchangeRate: exchangeRate,
        );
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorText = ApiErrorHandler.getErrorMessage(e, context);
      });
    }
  }

  String _freqLabel(String f, bool isAr) => switch (f) {
    'weekly' => isAr ? 'أسبوعي' : 'Weekly',
    'monthly' => isAr ? 'شهري' : 'Monthly',
    'quarterly' => isAr ? 'ربع سنوي' : '3M',
    'yearly' => isAr ? 'سنوي' : 'Yearly',
    'custom' => isAr ? 'مخصص' : 'Custom',
    _ => f,
  };

  String _unitLabel(String u, bool isAr) => switch (u) {
    'days' => isAr ? 'أيام' : 'Days',
    'weeks' => isAr ? 'أسابيع' : 'Weeks',
    'months' => isAr ? 'أشهر' : 'Months',
    'years' => isAr ? 'سنوات' : 'Years',
    _ => u,
  };

  Widget _buildAdaptiveField({
    required TextEditingController controller,
    required FocusNode focusNode,
    required String placeholder,
    required bool isIOS,
    required bool isDarkMode,
    TextInputType? keyboardType,
    TextInputAction? textInputAction,
    TextStyle? style,
    Widget? suffix,
    int? maxLines = 1,
    List<TextInputFormatter>? inputFormatters,
    ValueChanged<String>? onChanged,
  }) {
    final fieldBg = isDarkMode ? const Color(0xFF141418) : Colors.white;
    final fieldBorder = isDarkMode
        ? Colors.white.withValues(alpha: 0.10)
        : const Color(0xFFE4E4E7);

    if (isIOS) {
      return CupertinoTheme(
        data: CupertinoThemeData(
          brightness: isDarkMode ? Brightness.dark : Brightness.light,
          primaryColor: isDarkMode ? Colors.white : Colors.black,
        ),
        child: AppAdaptiveTextField(
          controller: controller,
          focusNode: focusNode,
          cursorColor: isDarkMode ? Colors.white : const Color(0xFF17181C),
          placeholder: placeholder,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          maxLines: maxLines,
          cupertinoDecoration: BoxDecoration(
            color: fieldBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: fieldBorder, width: 1.0),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          style:
              style ??
              TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w600,
                color: isDarkMode ? Colors.white : Colors.black,
              ),
          suffix: suffix,
          inputFormatters: inputFormatters,
          onChanged: onChanged,
        ),
      );
    }

    return TextField(
      controller: controller,
      focusNode: focusNode,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      maxLines: maxLines,
      inputFormatters: inputFormatters,
      onChanged: onChanged,
      style:
          style ??
          TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w600,
            color: isDarkMode ? Colors.white : Colors.black,
          ),
      decoration: InputDecoration(
        hintText: placeholder,
        hintStyle: TextStyle(
          color: isDarkMode ? const Color(0xFF71717A) : const Color(0xFFA1A1AA),
        ),
        filled: true,
        fillColor: fieldBg,
        suffixIcon: suffix,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: fieldBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: isDarkMode ? Colors.white : Colors.black,
            width: 1.4,
          ),
        ),
      ),
    );
  }

  Widget _buildSuffixPill(
    String text,
    bool isDarkMode, {
    VoidCallback? onTap,
  }) {
    final pill = Padding(
      padding: const EdgeInsetsDirectional.only(end: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isDarkMode ? const Color(0xFF27272A) : const Color(0xFFF4F4F5),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              text,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: isDarkMode ? Colors.white : const Color(0xFF18181B),
              ),
            ),
            if (onTap != null) ...[
              const SizedBox(width: 2),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 14,
                color: isDarkMode ? Colors.grey[400] : const Color(0xFF71717A),
              ),
            ],
          ],
        ),
      ),
    );
    if (onTap == null) return pill;
    return GestureDetector(onTap: onTap, child: pill);
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isIOS = Platform.isIOS;

    final bgScaffold = isDarkMode
        ? const Color(0xFF000000)
        : const Color(0xFFF2F2F7);
    final cardColor = isDarkMode ? const Color(0xFF141418) : Colors.white;
    final cardBorderColor = isDarkMode
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.05);
    final fieldBg = isDarkMode
        ? const Color(0xFF1E1E24)
        : const Color(0xFFF2F2F7);
    final dividerColor = isDarkMode
        ? Colors.white.withValues(alpha: 0.08)
        : const Color(0xFFF1F3F5);
    final labelColor = isDarkMode
        ? const Color(0xFFE4E4E7)
        : const Color(0xFF27272A);
    final textPrimary = isDarkMode ? Colors.white : const Color(0xFF111111);
    final mutedColor = isDarkMode
        ? Colors.grey[400]!
        : const Color(0xFF8E8E93);
    final primaryBtnBg = isDarkMode ? Colors.white : const Color(0xFF111111);
    final primaryBtnFg = isDarkMode ? const Color(0xFF111111) : Colors.white;

    Widget rowTile({
      required IconData icon,
      required String label,
      required String value,
      VoidCallback? onTap,
    }) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onTap();
                },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: fieldBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: Icon(icon, size: 17, color: textPrimary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: mutedColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onTap != null) ...[
                  const SizedBox(width: 6),
                  Icon(appForwardIconOf(context), size: 15, color: mutedColor),
                ],
              ],
            ),
          ),
        ),
      );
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
                  child: _buildBackButton(isDarkMode, isIOS, isAr),
                ),
              ),
              title: Text(
                _isEditing
                    ? (isAr ? 'تعديل مصدر الدخل' : 'Edit income source')
                    : (isAr ? 'إضافة دخل متكرر' : 'Add recurring income'),
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
              centerTitle: true,
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 44),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  // 1. HERO ICON AVATAR (exact Bank Certificate style + showCupertinoIconPicker)
                  Center(
                    child: Builder(
                      builder: (btnCtx) {
                        Future<void> openPicker() async {
                          HapticFeedback.selectionClick();
                          final box =
                              btnCtx.findRenderObject() as RenderBox?;
                          final picked = await showCupertinoIconPicker(
                            context,
                            widgetRenderBox: box,
                            selectedIcon: _selectedIcon,
                            isDarkMode: isDarkMode,
                            isAr: isAr,
                          );
                          if (picked != null && mounted) {
                            setState(() => _selectedIcon = picked);
                          }
                        }

                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            GestureDetector(
                              onTap: openPicker,
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Container(
                                    width: 82,
                                    height: 82,
                                    decoration: BoxDecoration(
                                      color: isDarkMode
                                          ? const Color(0xFF18181C)
                                          : Colors.white,
                                      borderRadius: BorderRadius.circular(24),
                                      border: Border.all(
                                        color: isDarkMode
                                            ? Colors.white.withValues(
                                                alpha: 0.12,
                                              )
                                            : const Color(0xFFE4E4E7),
                                        width: 1.2,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(
                                            alpha: isDarkMode ? 0.35 : 0.06,
                                          ),
                                          blurRadius: 18,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: Center(
                                      child: Icon(
                                        _selectedIcon,
                                        size: 40,
                                        color: textPrimary,
                                      ),
                                    ),
                                  ),
                                  PositionedDirectional(
                                    bottom: -2,
                                    end: -2,
                                    child: Container(
                                      width: 28,
                                      height: 28,
                                      decoration: BoxDecoration(
                                        color: primaryBtnBg,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: bgScaffold,
                                          width: 2.5,
                                        ),
                                      ),
                                      child: Icon(
                                        Icons.edit_rounded,
                                        size: 13,
                                        color: primaryBtnFg,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            GestureDetector(
                              onTap: openPicker,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 4.5,
                                ),
                                decoration: BoxDecoration(
                                  color: (isDarkMode ? Colors.white : Colors.black)
                                      .withValues(alpha: 0.05),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: (isDarkMode ? Colors.white : Colors.black)
                                        .withValues(alpha: 0.06),
                                    width: 0.8,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.touch_app_rounded,
                                      size: 12,
                                      color: isDarkMode
                                          ? const Color(0xFFA1A1AA)
                                          : const Color(0xFF71717A),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      isAr
                                          ? 'اضغط لتغيير الأيقونة'
                                          : 'Tap to change icon',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: isDarkMode
                                            ? const Color(0xFFA1A1AA)
                                            : const Color(0xFF71717A),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 20),

                  if (_errorText != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isDarkMode
                            ? const Color(0xFF3B1D22)
                            : const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        _errorText!,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: isDarkMode
                              ? const Color(0xFFFCA5A5)
                              : const Color(0xFFDC2626),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],

                  // 2. INCOME SOURCE NAME (exact AddAccountScreen field)
                  Text(
                    isAr ? 'مصدر الدخل' : 'Income source',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: labelColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildAdaptiveField(
                    controller: _nameController,
                    focusNode: _nameFocusNode,
                    placeholder: isAr ? 'مثال: الراتب' : 'e.g. Salary',
                    isIOS: isIOS,
                    isDarkMode: isDarkMode,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => setState(() {}),
                    suffix: _nameController.text.isNotEmpty
                        ? GestureDetector(
                            onTap: () {
                              HapticFeedback.lightImpact();
                              _nameController.clear();
                              setState(() {});
                            },
                            child: Padding(
                              padding: const EdgeInsetsDirectional.only(end: 12),
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: textPrimary.withValues(alpha: 0.12),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 14,
                                  color: mutedColor,
                                ),
                              ),
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 4),
                    child: Text(
                      isAr
                          ? 'اسم واضح يميز مصدر الدخل مثل: الراتب الشهري أو دخل عمل حر'
                          : 'A clear name for this income source, e.g. Monthly Salary or Freelance',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.35,
                        color: mutedColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 3. EXPECTED AMOUNT + CURRENCY SUFFIX PILL
                  Text(
                    isAr ? 'المبلغ المتوقع' : 'Expected amount',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: labelColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildAdaptiveField(
                    controller: _amountController,
                    focusNode: _amountFocusNode,
                    placeholder: '0.00',
                    isIOS: isIOS,
                    isDarkMode: isDarkMode,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: const [MoneyInputFormatter()],
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: textPrimary,
                    ),
                    suffix: _buildSuffixPill(
                      _selectedCurrency,
                      isDarkMode,
                      onTap: () async {
                        HapticFeedback.selectionClick();
                        final picked = await CurrencyPickerScreen.open(
                          context,
                          initialCurrency: _selectedCurrency,
                        );
                        if (picked != null &&
                            mounted &&
                            picked != _selectedCurrency) {
                          setState(() => _selectedCurrency = picked);
                          _syncExchangeRate();
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 4),
                    child: Text(
                      isAr
                          ? 'توقع مرجعي فقط؛ لا يضاف للرصيد إلا عند تسجيل الدفعة أو تفعيل الإضافة التلقائية'
                          : 'Reference estimate only; it will not affect your balance until recorded or auto-added',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.35,
                        color: mutedColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 4. SCHEDULE CARD (How often + Next expected)
                  Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: cardBorderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isAr ? 'التكرار' : 'How often',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: mutedColor,
                                ),
                              ),
                              const SizedBox(height: 8),
                              if (isIOS)
                                GlassSegmentedControl(
                                  selectedIndex: _frequencies
                                      .indexOf(_selectedFrequency)
                                      .clamp(0, _frequencies.length - 1),
                                  onSegmentSelected: (idx) {
                                    HapticFeedback.selectionClick();
                                    setState(
                                      () =>
                                          _selectedFrequency = _frequencies[idx],
                                    );
                                  },
                                  segments: _frequencies
                                      .map(
                                        (f) => GlassSegment(
                                          label: _freqLabel(f, isAr),
                                        ),
                                      )
                                      .toList(),
                                  height: 36,
                                  useOwnLayer: true,
                                  backgroundColor: isDarkMode
                                      ? const Color(0xFF1E1E24)
                                      : Colors.black.withValues(alpha: 0.06),
                                  indicatorColor: isDarkMode
                                      ? const Color(0xFF2C2C34)
                                      : Colors.white,
                                  selectedTextStyle: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: isDarkMode
                                        ? Colors.white
                                        : Colors.black,
                                    fontFamily: isAr ? 'Cairo' : null,
                                  ),
                                  unselectedTextStyle: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: isDarkMode
                                        ? Colors.white.withValues(alpha: 0.6)
                                        : Colors.black.withValues(alpha: 0.55),
                                    fontFamily: isAr ? 'Cairo' : null,
                                  ),
                                )
                              else
                                SizedBox(
                                  width: double.infinity,
                                  child: CupertinoSlidingSegmentedControl<String>(
                                    groupValue: _selectedFrequency,
                                    backgroundColor: fieldBg,
                                    thumbColor: cardColor,
                                    children: {
                                      for (final f in _frequencies)
                                        f: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 6,
                                          ),
                                          child: Text(
                                            _freqLabel(f, isAr),
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight:
                                                  _selectedFrequency == f
                                                  ? FontWeight.w800
                                                  : FontWeight.w600,
                                              color: textPrimary,
                                            ),
                                          ),
                                        ),
                                    },
                                    onValueChanged: (v) {
                                      if (v != null) {
                                        HapticFeedback.selectionClick();
                                        setState(() => _selectedFrequency = v);
                                      }
                                    },
                                  ),
                                ),
                              if (_selectedFrequency == 'custom') ...[
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: _buildAdaptiveField(
                                        controller: _customIntervalController,
                                        focusNode: _customIntervalFocusNode,
                                        placeholder: isAr ? 'كل' : 'Every',
                                        isIOS: isIOS,
                                        isDarkMode: isDarkMode,
                                        keyboardType: TextInputType.number,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: InkWell(
                                        onTap: () => _showOptionSheet<String>(
                                          title: isAr ? 'الوحدة' : 'Unit',
                                          selected: _customUnit,
                                          options: _customUnits
                                              .map(
                                                (u) => (
                                                  value: u,
                                                  label: _unitLabel(u, isAr),
                                                  icon: null,
                                                ),
                                              )
                                              .toList(),
                                          onSelect: (v) =>
                                              setState(() => _customUnit = v),
                                        ),
                                        borderRadius: BorderRadius.circular(14),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 14,
                                          ),
                                          decoration: BoxDecoration(
                                            color: fieldBg,
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  _unitLabel(_customUnit, isAr),
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    color: textPrimary,
                                                  ),
                                                ),
                                              ),
                                              Icon(
                                                Icons
                                                    .keyboard_arrow_down_rounded,
                                                size: 18,
                                                color: mutedColor,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                        Divider(height: 1, color: dividerColor),
                        Builder(
                          builder: (anchorCtx) => rowTile(
                            icon: isIOS
                                ? CupertinoIcons.calendar
                                : Icons.calendar_today_outlined,
                            label: isAr
                                ? 'الموعد القادم المتوقع'
                                : 'Next expected',
                            value: DateFormat(
                              'yyyy-MM-dd',
                            ).format(_nextExpectedDate),
                            onTap: () =>
                                _pickDate(anchorCtx, isDarkMode, isAr, isIOS),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 5. CATEGORY & DEPOSIT ACCOUNT CARD
                  Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: cardBorderColor),
                    ),
                    child: Column(
                      children: [
                        rowTile(
                          icon: _selectedCategory != null
                              ? CategoryIconHelper.getMeta(
                                  _selectedCategory!.id,
                                  isAr
                                      ? _selectedCategory!.nameAr
                                      : _selectedCategory!.nameEn,
                                ).icon
                              : Icons.category_outlined,
                          label: isAr ? 'التصنيف' : 'Category',
                          value: _selectedCategory != null
                              ? (isAr
                                    ? _selectedCategory!.nameAr
                                    : _selectedCategory!.nameEn)
                              : (_isLoadingCategories
                                    ? (isAr ? 'جاري التحميل...' : 'Loading...')
                                    : (isAr ? 'اختر التصنيف' : 'Select category')),
                          onTap: _showCategorySheet,
                        ),
                        Divider(height: 1, color: dividerColor),
                        rowTile(
                          icon: Icons.account_balance_wallet_outlined,
                          label: isAr ? 'حساب الاستلام' : 'Deposit account',
                          value: _selectedAccount != null
                              ? '${_selectedAccount!.name} (${_selectedAccount!.currency})'
                              : (isAr ? 'اختر الحساب' : 'Select account'),
                          onTap: _spendableAccounts.isEmpty
                              ? null
                              : () => _showOptionSheet<int>(
                                    title: isAr
                                        ? 'حساب الاستلام'
                                        : 'Deposit account',
                                    selected: _selectedAccountId,
                                    options: _spendableAccounts
                                        .map(
                                          (a) => (
                                            value: int.tryParse(a.id) ?? 0,
                                            label: '${a.name} (${a.currency})',
                                            icon: a.icon,
                                          ),
                                        )
                                        .toList(),
                                    onSelect: (v) {
                                      setState(() => _selectedAccountId = v);
                                      _syncExchangeRate();
                                    },
                                  ),
                        ),
                        if (_needsExchangeRate) ...[
                          Divider(height: 1, color: dividerColor),
                          Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildAdaptiveField(
                                  controller: _rateController,
                                  focusNode: _rateFocusNode,
                                  placeholder: isAr
                                      ? 'سعر الصرف (1 $_selectedCurrency = ? ${_selectedAccount?.currency})'
                                      : 'Exchange rate (1 $_selectedCurrency = ? ${_selectedAccount?.currency})',
                                  isIOS: isIOS,
                                  isDarkMode: isDarkMode,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  onChanged: (_) => setState(() {}),
                                  suffix: Padding(
                                    padding: const EdgeInsetsDirectional.only(
                                      end: 10,
                                    ),
                                    child: _isLoadingFx
                                        ? SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: isIOS
                                                ? const CupertinoActivityIndicator(
                                                    radius: 8,
                                                  )
                                                : const CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                  ),
                                          )
                                        : GestureDetector(
                                            onTap: _syncExchangeRate,
                                            child: Icon(
                                              Icons.refresh_rounded,
                                              size: 18,
                                              color: mutedColor,
                                            ),
                                          ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Builder(
                                  builder: (_) {
                                    final parsedRate = double.tryParse(
                                      _rateController.text
                                          .replaceAll(',', '')
                                          .trim(),
                                    );
                                    final parsedAmount = double.tryParse(
                                      _amountController.text
                                          .replaceAll(',', '')
                                          .trim(),
                                    );
                                    String helperText;
                                    if (_isLoadingFx) {
                                      helperText = isAr
                                          ? 'جاري جلب سعر الصرف من الخادم...'
                                          : 'Fetching live exchange rate...';
                                    } else if (_fxFailed &&
                                        (parsedRate == null ||
                                            parsedRate <= 0)) {
                                      helperText = isAr
                                          ? 'تعذر جلب سعر الصرف تلقائيًا؛ أدخل السعر يدويًا أو اضغط إعادة المحاولة.'
                                          : 'Could not fetch exchange rate; enter it manually or tap refresh.';
                                    } else if (parsedRate != null &&
                                        parsedRate > 0 &&
                                        parsedAmount != null &&
                                        parsedAmount > 0) {
                                      final converted =
                                          parsedAmount * parsedRate;
                                      helperText = isAr
                                          ? '1 $_selectedCurrency = ${_formatFxRate(parsedRate)} ${_selectedAccount?.currency} • يعادل ${MoneyFormatter.format(converted)} ${_selectedAccount?.currency}'
                                          : '1 $_selectedCurrency = ${_formatFxRate(parsedRate)} ${_selectedAccount?.currency} • ≈ ${MoneyFormatter.format(converted)} ${_selectedAccount?.currency}';
                                    } else {
                                      helperText = isAr
                                          ? 'يُستخدم سعر الصرف لتحويل الدفعة إلى عملة حساب الاستلام (${_selectedAccount?.currency}).'
                                          : 'Used to convert the payout into your deposit account currency (${_selectedAccount?.currency}).';
                                    }
                                    return Text(
                                      helperText,
                                      style: TextStyle(
                                        fontSize: 12,
                                        height: 1.35,
                                        color:
                                            _fxFailed &&
                                                (parsedRate == null ||
                                                    parsedRate <= 0)
                                            ? (isDarkMode
                                                  ? const Color(0xFFFCA5A5)
                                                  : const Color(0xFFDC2626))
                                            : mutedColor,
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 6. WHO ADDS IT & NOTES CARD
                  Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: cardBorderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                isAr ? 'طريقة التسجيل' : 'Who adds it',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: mutedColor,
                                ),
                              ),
                              const SizedBox(height: 8),
                              if (isIOS)
                                GlassSegmentedControl(
                                  selectedIndex:
                                      _recordingMode == 'auto' ? 1 : 0,
                                  onSegmentSelected: (idx) {
                                    HapticFeedback.selectionClick();
                                    setState(
                                      () => _recordingMode =
                                          idx == 1 ? 'auto' : 'manual',
                                    );
                                  },
                                  segments: [
                                    GlassSegment(label: isAr ? 'أنا' : 'Me'),
                                    GlassSegment(
                                      label: isAr
                                          ? 'إضافة تلقائية'
                                          : 'Auto-add',
                                    ),
                                  ],
                                  height: 38,
                                  useOwnLayer: true,
                                  backgroundColor: isDarkMode
                                      ? const Color(0xFF1E1E24)
                                      : Colors.black.withValues(alpha: 0.06),
                                  indicatorColor: isDarkMode
                                      ? const Color(0xFF2C2C34)
                                      : Colors.white,
                                  selectedTextStyle: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: isDarkMode
                                        ? Colors.white
                                        : Colors.black,
                                    fontFamily: isAr ? 'Cairo' : null,
                                  ),
                                  unselectedTextStyle: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: isDarkMode
                                        ? Colors.white.withValues(alpha: 0.6)
                                        : Colors.black.withValues(alpha: 0.55),
                                    fontFamily: isAr ? 'Cairo' : null,
                                  ),
                                )
                              else
                                SizedBox(
                                  width: double.infinity,
                                  child: CupertinoSlidingSegmentedControl<String>(
                                    groupValue: _recordingMode,
                                    backgroundColor: fieldBg,
                                    thumbColor: cardColor,
                                    children: {
                                      'manual': Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 8,
                                        ),
                                        child: Text(
                                          isAr ? 'أنا' : 'Me',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight:
                                                _recordingMode == 'manual'
                                                ? FontWeight.w800
                                                : FontWeight.w600,
                                            color: textPrimary,
                                          ),
                                        ),
                                      ),
                                      'auto': Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 8,
                                        ),
                                        child: Text(
                                          isAr ? 'إضافة تلقائية' : 'Auto-add',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight:
                                                _recordingMode == 'auto'
                                                ? FontWeight.w800
                                                : FontWeight.w600,
                                            color: textPrimary,
                                          ),
                                        ),
                                      ),
                                    },
                                    onValueChanged: (v) {
                                      if (v != null) {
                                        HapticFeedback.selectionClick();
                                        setState(() => _recordingMode = v);
                                      }
                                    },
                                  ),
                                ),
                              if (_recordingMode == 'manual') ...[
                                const SizedBox(height: 8),
                                Text(
                                  isAr
                                      ? 'لن يتغير الرصيد تلقائيًا؛ يمكنك تسجيل الدفعة وتعديل المبلغ والتاريخ عند استلامها.'
                                      : 'Your balance stays unchanged until you tap Record payment and confirm the amount & date.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    height: 1.35,
                                    color: mutedColor,
                                  ),
                                ),
                              ],
                              if (_recordingMode == 'auto') ...[
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: isDarkMode
                                        ? const Color(0xFF2D2212)
                                        : const Color(0xFFFEF3C7),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    isAr
                                        ? 'تنبيه: عند تفعيل الإضافة التلقائية، سيتم إنشاء حركة دخل حقيقية وإضافتها لرصيد حساب الاستلام في الموعد المحدد تلقائيًا حتى دون تأكيد يدوي. يمكنك إيقافها لاحقًا دون حذف الحركات السابقة.'
                                        : 'Note: Auto-add automatically creates a real income transaction and credits your deposit account on the scheduled date without manual confirmation. You can pause it anytime without deleting past transactions.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      height: 1.4,
                                      fontWeight: FontWeight.w600,
                                      color: isDarkMode
                                          ? const Color(0xFFFDE68A)
                                          : const Color(0xFF92400E),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        Divider(height: 1, color: dividerColor),
                        Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildAdaptiveField(
                                controller: _notesController,
                                focusNode: _notesFocusNode,
                                placeholder: isAr
                                    ? 'ملاحظات (اختياري)...'
                                    : 'Notes (optional)...',
                                isIOS: isIOS,
                                isDarkMode: isDarkMode,
                                maxLines: 2,
                              ),
                              const SizedBox(height: 6),
                              Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  start: 4,
                                ),
                                child: Text(
                                  isAr
                                      ? 'تفاصيل إضافية اختيارية تساعدك على تذكر شروط الدخل أو مصدره'
                                      : 'Optional extra details to help you track this income source',
                                  style: TextStyle(
                                    fontSize: 12,
                                    height: 1.35,
                                    color: mutedColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 22),

                  // 7. ACTION BUTTONS
                  SizedBox(
                    height: 52,
                    child: ElevatedButton(
                      onPressed: _isSaving
                          ? null
                          : () => _submit(recordTodayPayment: false),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryBtnBg,
                        foregroundColor: primaryBtnFg,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: _isSaving
                          ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: primaryBtnFg,
                              ),
                            )
                          : Text(
                              _isEditing
                                  ? (isAr ? 'حفظ التعديلات' : 'Save changes')
                                  : (isAr ? 'حفظ المصدر' : 'Save source'),
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                    ),
                  ),
                  if (!_isEditing) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 52,
                      child: OutlinedButton(
                        onPressed: _isSaving
                            ? null
                            : () => _submit(recordTodayPayment: true),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: cardColor,
                          foregroundColor: textPrimary,
                          side: BorderSide(color: cardBorderColor),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: Text(
                          isAr
                              ? 'حفظ وتسجيل دفعة اليوم'
                              : "Save & record today's payment",
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBackButton(bool isDarkMode, bool isIOS, bool isAr) {
    final icon = appBackIcon(isIOS: isIOS, isRtl: isAr);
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
        onTap: () => Navigator.maybePop(context),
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
        onTap: () => Navigator.maybePop(context),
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
