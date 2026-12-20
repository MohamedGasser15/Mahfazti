import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:my_wallet/core/data/request_coordinator.dart';
import 'package:my_wallet/core/data/resource_state.dart';
import 'package:my_wallet/core/services/wallet_cache_service.dart';
import 'package:my_wallet/core/services/wallet_data_sync_service.dart';
import 'package:my_wallet/core/widgets/app_adaptive_text_field.dart';
import 'package:my_wallet/core/widgets/app_adaptive_search_field.dart';
import 'package:my_wallet/core/extensions/context_extensions.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:neo_cupertino/neo_cupertino.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:my_wallet/core/services/message_service.dart';
import 'package:my_wallet/core/utils/money_formatter.dart';
import 'package:my_wallet/core/constants/currency_constants.dart';
import 'package:my_wallet/core/widgets/app_icon_picker_modal.dart';
import 'package:my_wallet/features/wallet/data/models/metal_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/account_repository.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';

class MetalAccountDetailsModal extends StatefulWidget {
  final AccountItem account;
  final List<AccountItem> availableFinancialAccounts;
  final VoidCallback onAccountUpdated;
  final VoidCallback onAccountDeleted;

  const MetalAccountDetailsModal({
    super.key,
    required this.account,
    required this.availableFinancialAccounts,
    required this.onAccountUpdated,
    required this.onAccountDeleted,
  });

  static Future<void> show(
    BuildContext context, {
    required AccountItem account,
    required List<AccountItem> availableFinancialAccounts,
    required VoidCallback onAccountUpdated,
    required VoidCallback onAccountDeleted,
  }) {
    if (Platform.isIOS) {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      final surface = isDark ? const Color(0xFF16161A) : const Color(0xFFF7F8F8);
      final sheetController = GlassModalSheetController();
      final glassSettings = LiquidGlassSettings(
        thickness: 0,
        blur: 0,
        glassColor: surface,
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
      );

      return GlassModalSheet.show<void>(
        context: context,
        useRootNavigator: true,
        platformViewBackdrop: false,
        controller: sheetController,
        halfSize: 0.62,
        fullSize: 0.92,
        initialState: GlassSheetState.full,
        topBorderRadius: 38,
        fullTopBorderRadius: 38,
        bottomMargin: 0,
        bottomBorderRadius: 0,
        fullBottomBorderRadius: 0,
        showDragIndicator: true,
        dragIndicatorColor: isDark
            ? Colors.white.withValues(alpha: 0.35)
            : const Color(0x33000000),
        barrierColor: isDark
            ? const Color(0x80000000)
            : const Color(0x33000000),
        interactionScale: 1.0,
        stretch: 0,
        enableInteractionGlow: false,
        enableSaturationGlow: false,
        fillThreshold: 1.0,
        expandedColor: const Color(0xFFF7F8F8),
        expandedDarkColor: const Color(0xFF16161A),
        quality: GlassQuality.minimal,
        settings: glassSettings,
        halfSettings: glassSettings,
        fullSettings: glassSettings,
        builder: (sheetContext) => Material(
          type: MaterialType.transparency,
          child: DefaultTextStyle(
            style: Theme.of(
              sheetContext,
            ).textTheme.bodyMedium!.copyWith(decoration: TextDecoration.none),
            child: MetalAccountDetailsModal(
              account: account,
              availableFinancialAccounts: availableFinancialAccounts,
              onAccountUpdated: onAccountUpdated,
              onAccountDeleted: onAccountDeleted,
            ),
          ),
        ),
      );
    }

    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.65),
      builder: (_) => MetalAccountDetailsModal(
        account: account,
        availableFinancialAccounts: availableFinancialAccounts,
        onAccountUpdated: onAccountUpdated,
        onAccountDeleted: onAccountDeleted,
      ),
    );
  }

  @override
  State<MetalAccountDetailsModal> createState() =>
      _MetalAccountDetailsModalState();
}

class _MetalAccountDetailsModalState extends State<MetalAccountDetailsModal> {
  final AccountRepository _accountRepo = AccountRepository();

  MetalAccountDetailsModel? _details;
  MetalQuotesModel? _metalQuotes;
  List<MetalValuationPoint> _history = const [];
  String _historyRange = '1Y';
  bool _historyLoading = true;
  bool _historyError = false;
  int _historyRequestId = 0;
  bool _isLoading = false;
  String? _errorMessage;
  bool _showAllActivity = false;
  bool _isOffline = false;
  DateTime? _lastUpdatedAt;
  int _loadSeq = 0;
  String _activeUserScope = WalletCacheService.resolveCurrentUserScope();
  StreamSubscription<ResourceState<MetalAccountDetailsModel>>? _swrSub;
  StreamSubscription<void>? _syncSub;

  @override
  void initState() {
    super.initState();
    _initData();
    _syncSub = WalletDataSyncService.onDataChanged.listen((_) {
      if (mounted) _loadDetails(silent: true, forceRefresh: true);
    });
  }

  @override
  void dispose() {
    _swrSub?.cancel();
    _syncSub?.cancel();
    super.dispose();
  }

  void _initData() {
    // 1. Instant synchronous initialization from widget.account so UI renders at frame 0 without waiting
    _details = _createInitialDetailsFromAccount();
    _isLoading = false;

    // 2. Load cached details & quotes immediately, then trigger background fetch
    _loadFromCacheAndFetch();
  }

  MetalAccountDetailsModel _createInitialDetailsFromAccount() {
    final weight = widget.account.metalWeightGrams ?? 0.0;
    final isGold = widget.account.type.toLowerCase() == 'gold';
    final karat = widget.account.metalKarat ?? (isGold ? '21' : '925');
    final val = widget.account.balance;
    final unitPrice =
        widget.account.metalCurrentPricePerGram ??
        (weight > 0 ? (val / weight) : null);
    final purchasePricePerGram =
        widget.account.metalPurchasePricePerGram ?? 0.0;
    final costBasis = purchasePricePerGram > 0 && weight > 0
        ? (purchasePricePerGram * weight)
        : val;
    final gainLoss = (costBasis > 0 && val > 0) ? (val - costBasis) : null;
    final gainLossPct = (costBasis > 0 && gainLoss != null)
        ? ((gainLoss / costBasis) * 100)
        : null;

    return MetalAccountDetailsModel(
      accountId: int.tryParse(widget.account.id) ?? 0,
      accountName: widget.account.name,
      iconCode: widget.account.icon.codePoint,
      currency: widget.account.currency,
      metalType: widget.account.type,
      totalWeightGrams: weight,
      currentEstimatedValue: val,
      totalCostBasis: costBasis,
      unrealizedGainLoss: gainLoss,
      unrealizedGainLossPercentage: gainLossPct,
      priceUpdatedAt: DateTime.now(),
      isPriceLive: true,
      priceSource: 'live',
      overallValuationMethod: 'live',
      useManualSellingPrice: widget.account.useManualSellingPrice,
      manualSellingPricePerGram: widget.account.manualSellingPricePerGram,
      excludeFromTotal: widget.account.excludeFromTotal,
      karatBreakdown: weight > 0
          ? [
              KaratBreakdownItem(
                karat: karat,
                weightGrams: weight,
                currentPricePerGram: unitPrice,
                currentValue: val,
                totalCostBasis: costBasis,
                avgCostPerGram: weight > 0 ? (costBasis / weight) : 0.0,
                unrealizedGainLoss: gainLoss,
                unrealizedGainLossPercentage: gainLossPct,
                valuationMethod: 'live',
              ),
            ]
          : const [],
      transactions: const [],
    );
  }

  Future<void> _loadFromCacheAndFetch() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedQuotes = prefs.getString(
        'metal_quotes_${widget.account.currency}',
      );
      if (cachedQuotes != null && cachedQuotes.isNotEmpty && mounted) {
        _metalQuotes = MetalQuotesModel.fromJson(
          jsonDecode(cachedQuotes) as Map<String, dynamic>,
        );
      }
    } catch (_) {}

    if (mounted) {
      await _loadDetails(silent: true);
    }
  }

  Future<void> _loadDetails({
    bool silent = false,
    bool forceRefresh = false,
  }) async {
    final currentScope = WalletCacheService.resolveCurrentUserScope();
    if (currentScope != _activeUserScope) {
      _activeUserScope = currentScope;
      _details = null;
      _lastUpdatedAt = null;
      _isOffline = false;
    }

    unawaited(_swrSub?.cancel());
    final seq = ++_loadSeq;
    final expectedAccountId = widget.account.id;

    if (!silent && _details == null) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    final completer = Completer<void>();
    var quotesStarted = false;
    _swrSub = _accountRepo
        .loadMetalAccountDetailsSwr(
          expectedAccountId,
          displayCurrency: widget.account.currency,
          priority: RequestPriority.high,
          forceRefresh: forceRefresh,
        )
        .listen(
          (state) {
            if (!mounted ||
                seq != _loadSeq ||
                currentScope != WalletCacheService.resolveCurrentUserScope()) {
              if (!completer.isCompleted) completer.complete();
              return;
            }
            if (state.hasData && state.data != null) {
              setState(() {
                _details = state.data!;
                _isLoading = false;
                _errorMessage = null;
                _isOffline = state.isOffline;
                _lastUpdatedAt = state.updatedAt;
              });
              if (!quotesStarted && !state.isOffline) {
                quotesStarted = true;
                unawaited(
                  _accountRepo
                      .getMetalLiveQuotes(currency: widget.account.currency)
                      .then((quotes) {
                        if (mounted && seq == _loadSeq && quotes != null) {
                          setState(() => _metalQuotes = quotes);
                        }
                      })
                      .catchError((_) {}),
                );
                _loadHistory();
              }
            } else if (!state.isRefreshing) {
              setState(() {
                _isOffline = state.isOffline;
                _historyLoading = false;
                _historyError = true;
                if (_details == null) {
                  _errorMessage = (state.error?.toString() ?? '')
                      .replaceFirst('Exception: ', '');
                }
                _isLoading = false;
              });
            }
            if (!state.isRefreshing && !completer.isCompleted) {
              completer.complete();
            }
          },
          onError: (Object e) {
            if (!mounted || seq != _loadSeq) {
              if (!completer.isCompleted) completer.complete();
              return;
            }
            setState(() {
              if (_details == null) {
                _errorMessage = e.toString().replaceFirst('Exception: ', '');
              }
              _isLoading = false;
            });
            if (!completer.isCompleted) completer.complete();
          },
          onDone: () {
            if (!completer.isCompleted) completer.complete();
          },
        );
    return completer.future;
  }

  Future<void> _loadHistory() async {
    final requestId = ++_historyRequestId;
    final range = _historyRange;
    setState(() {
      _historyLoading = true;
      _historyError = false;
      _history = const [];
    });
    try {
      final points = await _accountRepo.getMetalValuationHistory(widget.account.id, range);
      if (!mounted || requestId != _historyRequestId) return;
      setState(() {
        _history = points;
        _historyLoading = false;
      });
    } catch (_) {
      if (!mounted || requestId != _historyRequestId) return;
      setState(() {
        _historyLoading = false;
        _historyError = true;
      });
    }
  }

  double? _getPriceForKarat(String karat, bool isGold) {
    final currency = widget.account.currency.toUpperCase();

    // 1. Try directly or proportionally from _metalQuotes
    if (_metalQuotes != null &&
        _metalQuotes!.currency.toUpperCase() == currency) {
      if (isGold) {
        final direct = _metalQuotes!.goldByKarat[karat];
        if (direct != null && direct > 0) return direct;

        final targetK = double.tryParse(karat);
        // Proportional from 24K quote
        final p24 = _metalQuotes!.goldByKarat['24'];
        if (p24 != null && p24 > 0 && targetK != null && targetK > 0) {
          return p24 * (targetK / 24.0);
        }

        // Proportional from any available gold quote
        if (targetK != null && targetK > 0) {
          for (final entry in _metalQuotes!.goldByKarat.entries) {
            if (entry.value > 0) {
              final entryK = double.tryParse(entry.key);
              if (entryK != null && entryK > 0) {
                return entry.value * (targetK / entryK);
              }
            }
          }
        }
      } else {
        final direct = _metalQuotes!.silverByKarat[karat];
        if (direct != null && direct > 0) return direct;

        final targetK = double.tryParse(karat);
        // Proportional from 999 quote
        final p999 = _metalQuotes!.silverByKarat['999'];
        if (p999 != null && p999 > 0 && targetK != null && targetK > 0) {
          return p999 * (targetK / 999.0);
        }

        // Proportional from any available silver quote
        if (targetK != null && targetK > 0) {
          for (final entry in _metalQuotes!.silverByKarat.entries) {
            if (entry.value > 0) {
              final entryK = double.tryParse(entry.key);
              if (entryK != null && entryK > 0) {
                return entry.value * (targetK / entryK);
              }
            }
          }
        }
      }
    }

    // 2. Fallback to karat breakdown in current account details
    if (_details != null && _details!.karatBreakdown.isNotEmpty) {
      // Direct match on this karat
      for (final kb in _details!.karatBreakdown) {
        if (kb.karat == karat && (kb.currentPricePerGram ?? 0) > 0) {
          return kb.currentPricePerGram!;
        }
      }

      // Proportional calculation from any known karat with market price
      final targetK = double.tryParse(karat);
      if (targetK != null && targetK > 0) {
        for (final kb in _details!.karatBreakdown) {
          final knownPrice = kb.currentPricePerGram ?? 0;
          if (knownPrice > 0) {
            final knownK = double.tryParse(kb.karat);
            if (knownK != null && knownK > 0) {
              return knownPrice * (targetK / knownK);
            }
          }
        }
      }
    }

    return null;
  }

  Future<DateTime?> _showAdaptiveDatePicker(
    BuildContext context, {
    required DateTime initialDate,
    required bool isDark,
    required bool isAr,
    required bool isIOS,
    Color? themeColor,
  }) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final safeInitialDate = initialDate.isAfter(today) ? today : initialDate;

    if (isIOS) {
      HapticFeedback.selectionClick();
      final RenderBox? renderBox = context.findRenderObject() as RenderBox?;
      final selectionColor = isDark
          ? Colors.white
          : (themeColor ?? const Color(0xFF17181C));

      return showCupertinoCalendarPicker(
        context,
        widgetRenderBox: renderBox,
        initialDate: safeInitialDate,
        minimumDate: DateTime(2000, 1, 1),
        maximumDate: today,
        currentDate: today,
        mainColor: selectionColor,
        barrierColor: Colors.transparent,
        dismissBehaviour: CalendarDismissBehavior.onOusideTapOrDateSelect,
        containerDecoration: CalendarContainerDecoration(
          backgroundColor: isDark ? const Color(0xFF242428) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          backgroundType: CalendarBackgroundType.plainColor,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
              blurRadius: 24,
              spreadRadius: 2,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        headerDecoration: CalendarHeaderDecoration(
          mainColor: selectionColor,
          monthDateStyle: TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w700,
            color: isDark ? Colors.white : Colors.black,
            letterSpacing: -0.4,
          ),
          monthDateArrowColor: isDark ? Colors.white : Colors.black,
          forwardButtonColor: isDark ? Colors.white : Colors.black,
          backwardButtonColor: isDark ? Colors.white : Colors.black,
        ),
        weekdayDecoration: CalendarWeekdayDecoration(
          textStyle: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: isDark ? Colors.grey[400] : Colors.grey[500],
          ),
        ),
        monthPickerDecoration: CalendarMonthPickerDecoration(
          defaultDayStyle: CalendarMonthPickerDefaultDayStyle(
            textStyle: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w500,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
          selectedDayStyle: CalendarMonthPickerSelectedDayStyle(
            backgroundCircleColor: selectionColor,
            textStyle: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.black : Colors.white,
            ),
          ),
          currentDayStyle: CalendarMonthPickerCurrentDayStyle(
            textStyle: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: selectionColor,
            ),
          ),
          selectedCurrentDayStyle: CalendarMonthPickerSelectedCurrentDayStyle(
            backgroundCircleColor: selectionColor,
            textStyle: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.black : Colors.white,
            ),
          ),
          disabledDayStyle: CalendarMonthPickerDisabledDayStyle(
            textStyle: TextStyle(
              fontSize: 18,
              color: isDark ? Colors.grey[700] : Colors.grey[300],
            ),
          ),
        ),
      );
    } else {
      return showDatePicker(
        context: context,
        initialDate: safeInitialDate,
        firstDate: DateTime(2000, 1, 1),
        lastDate: today,
        locale: Locale(context.l10n.en),
        builder: (context, child) {
          return Theme(
            data: (isDark ? ThemeData.dark() : ThemeData.light()).copyWith(
              colorScheme: ColorScheme(
                brightness: isDark ? Brightness.dark : Brightness.light,
                primary: isDark ? Colors.white : (themeColor ?? Colors.black),
                onPrimary: isDark ? Colors.black : Colors.white,
                surface: isDark ? const Color(0xFF18181B) : Colors.white,
                onSurface: isDark ? Colors.white : Colors.black,
                secondary: isDark ? Colors.white : (themeColor ?? Colors.black),
                onSecondary: isDark ? Colors.black : Colors.white,
                error: const Color(0xFFEF4444),
                onError: Colors.white,
              ),
              dialogTheme: DialogThemeData(
                backgroundColor: isDark
                    ? const Color(0xFF18181B)
                    : Colors.white,
              ),
            ),
            child: child!,
          );
        },
      );
    }
  }

  Future<int?> _showAdaptiveAccountPicker(
    BuildContext context, {
    required int? currentAccountId,
    required List<AccountItem> availableAccounts,
    required bool isDark,
    required bool isAr,
    required String defaultLabel,
  }) async {
    final validAccounts = availableAccounts
        .where((a) => a.type != 'gold' && a.type != 'silver')
        .toList();

    return showCupertinoModalPopup<int?>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: Text(context.l10n.selectFinancialAccount),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () => Navigator.of(ctx).pop(-1), // -1 represents null
            child: Text(
              defaultLabel,
              style: TextStyle(
                fontWeight: currentAccountId == null
                    ? FontWeight.bold
                    : FontWeight.normal,
              ),
            ),
          ),
          ...validAccounts.map((a) {
            final id = int.tryParse(a.id);
            final isSel = currentAccountId == id;
            return CupertinoActionSheetAction(
              onPressed: () => Navigator.of(ctx).pop(id),
              child: Text(
                '${a.name} (${NumberFormat('#,##0').format(a.balance)} ${a.currency})',
                style: TextStyle(
                  fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            );
          }),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.of(ctx).pop(null),
          child: Text(context.l10n.cancel),
        ),
      ),
    ).then((result) => result == -1 ? null : result);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isIOS =
        Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    final isGlassSheet = Platform.isIOS;
    final submergedBottom = isGlassSheet
        ? GlassModalSheetStateProvider.of(context)?.submergedBottom ?? 0.0
        : 0.0;
    final systemBottomInset = MediaQueryData.fromView(View.of(context)).padding.bottom;
    final isGold = widget.account.type.toLowerCase() == 'gold';

    // Premium dark luxury palette matching user screenshot
    final bgColor = isIOS
        ? (isDark ? const Color(0xFF16161A) : const Color(0xFFF7F8F8))
        : (isDark ? const Color(0xFF16161A) : const Color(0xFFF8F9FA));
    final borderColor = isDark
        ? const Color(0xFF26262E)
        : const Color(0xFFE5E7EB);

    final sheetHeight = MediaQuery.of(context).size.height * 0.92;

    return Container(
      height: isGlassSheet ? null : sheetHeight,
      decoration: isGlassSheet
          ? null
          : BoxDecoration(
              color: bgColor,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(32),
              ),
              border: Border.all(color: borderColor, width: 0.8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.60 : 0.20),
                  blurRadius: 36,
                  offset: const Offset(0, -6),
                ),
              ],
            ),
      child: SafeArea(
        top: false,
        bottom: false,
        child: Stack(
          children: [
            Column(
              children: [
                // Top Drag Handle (Android only; iOS GlassModalSheet renders its own drag indicator)
                if (!isGlassSheet)
                  Container(
                    width: 40,
                    height: 4.5,
                    margin: const EdgeInsets.only(top: 8, bottom: 4),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.25)
                          : Colors.black.withValues(alpha: 0.20),
                      borderRadius: BorderRadius.circular(2.5),
                    ),
                  ),

                // Top Bar: Close (✕) — Title — Edit
                Padding(
                  padding: EdgeInsets.only(
                    left: 16,
                    right: 16,
                    top: isGlassSheet ? 10 : 4,
                    bottom: 0,
                  ),
              child: Row(
                children: [
                  // Close button
                  if (isGlassSheet)
                    GlassButton(
                      width: 44,
                      height: 44,
                      shape: const LiquidOval(),
                      useOwnLayer: true,
                      quality: GlassQuality.premium,
                      settings: isDark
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
                        Navigator.of(context).pop();
                      },
                      icon: Icon(
                        CupertinoIcons.xmark,
                        size: 22,
                        color: isDark ? Colors.white : const Color(0xFF18181B),
                      ),
                    )
                  else
                    GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF25252D)
                              : const Color(0xFFEBECEF),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isIOS ? CupertinoIcons.xmark : Icons.close_rounded,
                          size: 22,
                          color: isDark ? Colors.white : Colors.black,
                        ),
                      ),
                    ),

                  // Center Title
                  Expanded(
                    child: Text(
                      _details?.accountName ?? widget.account.name,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : Colors.black,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),

                  // Edit metal card
                  Semantics(
                    button: true,
                    label: context.l10n.editMetalCard,
                    child: isGlassSheet
                        ? GlassButton(
                            width: 44,
                            height: 44,
                            shape: const LiquidOval(),
                            useOwnLayer: true,
                            quality: GlassQuality.premium,
                            settings: isDark
                                ? LiquidGlassSettings.ios27Dark.copyWith(
                                    glassColor: const Color(0xE6FFFFFF),
                                    frostOpacity: 0.85,
                                  )
                                : LiquidGlassSettings.ios27Light.copyWith(
                                    glassColor: const Color(0xEB111111),
                                    frostOpacity: 0.90,
                                  ),
                            onTap: () {
                              HapticFeedback.selectionClick();
                              _showEditSettingsSheet(
                                context,
                                isDark,
                                isAr,
                                isIOS,
                              );
                            },
                            icon: Icon(
                              CupertinoIcons.pencil,
                              size: 23,
                              color: isDark
                                  ? const Color(0xFF111111)
                                  : Colors.white,
                            ),
                          )
                        : GestureDetector(
                            onTap: () => _showEditSettingsSheet(
                              context,
                              isDark,
                              isAr,
                              isIOS,
                            ),
                            child: Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? Colors.white
                                    : const Color(0xFF111111),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                isIOS
                                    ? CupertinoIcons.pencil
                                    : Icons.edit_rounded,
                                size: 22,
                                color: isDark
                                    ? const Color(0xFF111111)
                                    : Colors.white,
                              ),
                            ),
                          ),
                  ),
                ],
              ),
            ),

            // Body Content
            Expanded(
              child: _isLoading
                  ? const Center(child: CupertinoActivityIndicator(radius: 14))
                  : _errorMessage != null
                  ? _buildErrorView(isDark, isAr)
                  : Builder(
                      builder: (scrollContext) {
                        final scrollProvider = ScrollControllerProvider.of(
                          scrollContext,
                        );
                        return RefreshIndicator(
                          onRefresh: _loadDetails,
                          color: isGold
                              ? const Color(0xFFEAB308)
                              : const Color(0xFF94A3B8),
                          child: ListView(
                            controller: scrollProvider?.controller,
                            physics:
                                scrollProvider?.physics ??
                                (isIOS
                                    ? const BouncingScrollPhysics(
                                        parent:
                                            AlwaysScrollableScrollPhysics(),
                                      )
                                    : const ClampingScrollPhysics(
                                        parent:
                                            AlwaysScrollableScrollPhysics(),
                                      )),
                            padding: EdgeInsets.only(
                              left: 16,
                              right: 16,
                              top: 2,
                              bottom: isIOS
                                  ? systemBottomInset + submergedBottom + 82
                                  : 76,
                            ),
                            children: [
                              if (_isOffline)
                                Container(
                                  key: const ValueKey('metal_offline_status_notice'),
                                  margin: const EdgeInsets.only(bottom: 12),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? const Color(0xFF1F1F23)
                                        : Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isDark
                                          ? Colors.white.withValues(alpha: 0.08)
                                          : Colors.black.withValues(alpha: 0.06),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.cloud_off_rounded,
                                        size: 16,
                                        color: isDark
                                            ? Colors.amber[300]
                                            : Colors.amber[800],
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          () {
                                            final ts = _lastUpdatedAt?.toLocal();
                                            final label = ts != null
                                                ? DateFormat(
                                                    'd MMM, h:mm a',
                                                    context.l10n.en,
                                                  ).format(ts)
                                                : (context.l10n.unknownLabel);
                                            return isAr
                                                ? 'وضع عدم الاتصال · آخر تحديث: $label'
                                                : 'Offline · Last updated: $label';
                                          }(),
                                          style: TextStyle(
                                            color: isDark
                                                ? Colors.grey[300]
                                                : Colors.grey[700],
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              if (isIOS) ...[
                                _buildIosOverview(isDark, isAr, isGold),
                                const SizedBox(height: 20),
                                _buildIosHistoryCard(isDark, isAr, isGold),
                                const SizedBox(height: 22),
                                _buildIosHoldings(isDark, isAr, isGold),
                                const SizedBox(height: 22),
                                _buildActivitySection(isDark, isAr, isGold, isIOS),
                              ] else ...[
                              // 1. Current Value Hero Section with Sparkline
                              _buildCurrentValueHero(isDark, isAr, isGold),
                              const SizedBox(height: 8),

                              // 2. Two Side-by-Side Cards (Market Price / G & You Paid / G)
                              _buildMetricCardsRow(isDark, isAr, isGold),
                              const SizedBox(height: 12),

                              // 3. Your Gold Section (Karats breakdown)
                              _buildYourGoldSection(isDark, isAr, isGold),
                              const SizedBox(height: 12),

                              // 4. Activity Section (Transactions history)
                              _buildActivitySection(
                                isDark,
                                isAr,
                                isGold,
                                isIOS,
                              ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
                ),
              ],
            ),

            // Floating Bottom Action Bar (+ Buy | - Sell/gift)
            if (!_isLoading && _errorMessage == null)
              Positioned(
                left: isIOS ? 0 : 16,
                right: isIOS ? 0 : 16,
                bottom: isIOS ? 0 :
                    (MediaQuery.of(context).viewPadding.bottom > 0
                        ? MediaQuery.of(context).viewPadding.bottom
                        : 14.0) + 4,
                child: isIOS
                    ? Container(
                        color: bgColor,
                        child: Padding(
                          padding: EdgeInsets.only(bottom: submergedBottom),
                          child: SafeArea(
                            top: false,
                            left: false,
                            right: false,
                            minimum: EdgeInsets.only(
                              bottom: systemBottomInset > 12 ? systemBottomInset : 12,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 9, 16, 0),
                              child: _buildBottomActionButtons(isDark, isAr, isGold, isIOS),
                            ),
                          ),
                        ),
                      )
                    : _buildBottomActionButtons(isDark, isAr, isGold, isIOS),
              ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // iOS metal details
  // ==========================================
  Widget _buildIosOverview(bool isDark, bool isAr, bool isGold) {
    final d = _details!;
    final textColor = isDark ? const Color(0xFFF5F6F6) : const Color(0xFF17191B);
    final muted = isDark ? const Color(0xFF9FA9B0) : const Color(0xFF7B858C);
    final accent = isGold
        ? (isDark ? const Color(0xFFD8B86F) : const Color(0xFFA9761A))
        : (isDark ? const Color(0xFFCAD8E2) : const Color(0xFF718A9C));
    final iconBg = isGold
        ? (isDark ? const Color(0xFF443922) : const Color(0xFFF4EBD7))
        : (isDark ? const Color(0xFF2B3440) : const Color(0xFFE8EFF3));
    final number = NumberFormat('#,##0.##', 'en_US');
    final dominant = d.karatBreakdown.isNotEmpty
        ? (List<KaratBreakdownItem>.from(d.karatBreakdown)
              ..sort((a, b) => b.weightGrams.compareTo(a.weightGrams))).first.karat
        : widget.account.metalKarat ?? (isGold ? '21' : '925');
    final weight = number.format(d.totalWeightGrams);
    final valuationUnavailable = d.overallValuationMethod == 'unavailable';
    final costBasis = d.overallValuationMethod == 'cost_basis';
    final canShowGain = d.totalWeightGrams > 0 && !valuationUnavailable &&
        !costBasis && d.unrealizedGainLoss != null &&
        d.unrealizedGainLossPercentage != null;
    final gain = d.unrealizedGainLoss ?? 0;
    final positive = gain >= 0;
    final gainColor = positive
        ? (isDark ? const Color(0xFF86DAB5) : const Color(0xFF237750))
        : (isDark ? const Color(0xFFFF9B9B) : const Color(0xFFB93C3C));
    final gainBg = positive
        ? (isDark ? const Color(0xFF253B35) : const Color(0xFFEAF4EE))
        : (isDark ? const Color(0xFF432C2F) : const Color(0xFFFBECEC));
    final status = d.totalWeightGrams <= 0
        ? (context.l10n.zeroBalance)
        : valuationUnavailable
            ? (context.l10n.priceUnavailable)
            : costBasis
                ? (context.l10n.costBasis)
                : d.isPriceLive
                    ? (context.l10n.livePrice)
                    : (context.l10n.cachedPrice);

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 18, 8, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: iconBg, borderRadius: BorderRadius.circular(12)),
                child: Icon(isGold ? CupertinoIcons.circle_fill : CupertinoIcons.circle,
                    size: 23, color: accent),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(context.l10n.currentValue,
                      style: TextStyle(color: muted, fontSize: 11, fontWeight: FontWeight.w700,
                          letterSpacing: isAr ? 0 : 0.7)),
                  const SizedBox(height: 3),
                  Text(
                      isAr
                          ? context.l10n.metalWeightKaratSummary(
                              weight,
                              dominant,
                            )
                          : context.l10n.metalWeightKaratSummary(
                              weight,
                              isGold ? '${dominant}K' : dominant,
                            ),
                      style: TextStyle(color: textColor, fontSize: 14, fontWeight: FontWeight.w700)),
                ]),
              ),
              Container(
                width: 6, height: 6,
                decoration: BoxDecoration(
                    color: d.isPriceLive && !valuationUnavailable ? const Color(0xFF48B982) : muted,
                    shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Text(status, style: TextStyle(color: muted, fontSize: 11, fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 17),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Row(crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic, children: [
              Text(number.format(d.currentEstimatedValue),
                  style: TextStyle(color: textColor, fontSize: 45,
                      fontWeight: FontWeight.w800, letterSpacing: -2)),
              const SizedBox(width: 5),
              Text(d.currency, style: TextStyle(color: textColor, fontSize: 18,
                  fontWeight: FontWeight.w600)),
            ]),
          ),
          const SizedBox(height: 5),
          Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 9, runSpacing: 4, children: [
            if (canShowGain)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: gainBg, borderRadius: BorderRadius.circular(14)),
                child: Text(
                  '${positive ? '+' : '−'}${number.format(gain.abs())} · ${positive ? '+' : '−'}${d.unrealizedGainLossPercentage!.abs().toStringAsFixed(1)}%',
                  style: TextStyle(color: gainColor, fontSize: 12,
                      fontWeight: FontWeight.w800),
                ),
              ),
            Text(canShowGain
                ? (context.l10n.sincePurchase)
                : status,
                style: TextStyle(color: muted, fontSize: 12)),
          ]),
        ],
      ),
    );
  }

  Widget _buildIosHistoryCard(bool isDark, bool isAr, bool isGold) {
    final cardColor = isDark ? const Color(0xFF242428) : Colors.white;
    final border = isDark ? const Color(0xFF33363D) : const Color(0xFFE9EBEA);
    final textColor = isDark ? const Color(0xFFF5F6F6) : const Color(0xFF17191B);
    final muted = isDark ? const Color(0xFF9FA9B0) : const Color(0xFF7B858C);
    final accent = isGold
        ? (isDark ? const Color(0xFFE0BD77) : const Color(0xFFB98220))
        : (isDark ? const Color(0xFFCAD8E2) : const Color(0xFF718A9C));
    final selectedBg = isGold
        ? (isDark ? const Color(0xFF483B24) : const Color(0xFFF1E6CE))
        : (isDark ? const Color(0xFF364149) : const Color(0xFFE8EFF3));
    final hasHistory = _history.length >= 2;
    final locale = context.l10n.en;

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 15, 18, 14),
      decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(24),
          border: MediaQuery.highContrastOf(context)
              ? Border.all(color: border)
              : null),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(context.l10n.valueOverTime,
              style: TextStyle(color: textColor, fontSize: 12,
                  fontWeight: FontWeight.w800, letterSpacing: isAr ? 0 : 0.6))),
          ...['1M', '3M', '1Y', 'ALL'].map((range) {
            final selected = range == _historyRange;
            return GestureDetector(
              onTap: () {
                if (selected) return;
                HapticFeedback.selectionClick();
                setState(() => _historyRange = range);
                _loadHistory();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
                margin: const EdgeInsetsDirectional.only(start: 2),
                decoration: BoxDecoration(
                    color: selected ? selectedBg : Colors.transparent,
                    borderRadius: BorderRadius.circular(9)),
                child: Text(range, style: TextStyle(
                    color: selected ? accent : muted, fontSize: 10.5,
                    fontWeight: FontWeight.w700)),
              ),
            );
          }),
        ]),
        const SizedBox(height: 12),
        SizedBox(
          height: 116,
          width: double.infinity,
          child: _historyLoading
              ? const Center(child: CupertinoActivityIndicator())
              : !hasHistory
                  ? Center(child: Text(
                      _historyError
                          ? (context.l10n.couldNotLoadValueHistory)
                          : (context.l10n.notEnoughHistoryYet),
                      style: TextStyle(color: muted, fontSize: 12)))
                  : CustomPaint(painter: _MetalSparklinePainter(
                      lineColor: accent, isDark: isDark, points: _history)),
        ),
        if (hasHistory) ...[
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(DateFormat('MMM yyyy', locale).format(_history.first.recordedAt),
                style: TextStyle(color: muted, fontSize: 11)),
            Text(DateFormat('MMM yyyy', locale).format(_history.last.recordedAt),
                style: TextStyle(color: muted, fontSize: 11)),
          ]),
        ],
      ]),
    );
  }

  Widget _buildIosHoldings(bool isDark, bool isAr, bool isGold) {
    final d = _details!;
    final items = d.karatBreakdown.where((item) => item.weightGrams > 0).toList();
    final textColor = isDark ? const Color(0xFFF5F6F6) : const Color(0xFF17191B);
    final muted = isDark ? const Color(0xFF9FA9B0) : const Color(0xFF7B858C);
    final accent = isGold
        ? (isDark ? const Color(0xFFE0BD77) : const Color(0xFFA9761A))
        : (isDark ? const Color(0xFFCAD8E2) : const Color(0xFF718A9C));
    final iconBg = isGold
        ? (isDark ? const Color(0xFF443922) : const Color(0xFFF4EBD7))
        : (isDark ? const Color(0xFF35414C) : const Color(0xFFE8EFF3));
    final cardColor = isDark ? const Color(0xFF242428) : Colors.white;
    final border = isDark ? const Color(0xFF33363D) : const Color(0xFFE9EBEA);
    final number = NumberFormat('#,##0.##', 'en_US');

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Row(children: [
          Expanded(child: Text(context.l10n.yourHolding,
              style: TextStyle(color: textColor, fontSize: 12,
                  fontWeight: FontWeight.w800, letterSpacing: isAr ? 0 : 0.6))),
          Text(context.l10n.marketPrice,
              style: TextStyle(color: muted, fontSize: 11)),
        ]),
      ),
      const SizedBox(height: 8),
      if (items.isEmpty)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(19),
              border: MediaQuery.highContrastOf(context)
                  ? Border.all(color: border)
                  : null),
          child: Text(context.l10n.noHoldingsRecordedYet,
              style: TextStyle(color: muted, fontSize: 13)),
        )
      else
        ...items.map((item) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(19),
                border: MediaQuery.highContrastOf(context)
                    ? Border.all(color: border)
                    : null),
            child: Row(children: [
              Container(
                width: 41, height: 41,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: iconBg,
                    borderRadius: BorderRadius.circular(12)),
                child: Text(isGold ? '${item.karat}K' : item.karat,
                    style: TextStyle(color: accent, fontSize: 12,
                        fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${number.format(item.weightGrams)} ${context.l10n.grams}',
                    style: TextStyle(color: textColor, fontSize: 14,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 3),
                Text(
                    context.l10n.metalPaidTotal(
                      number.format(item.totalCostBasis),
                      d.currency,
                    ),
                    style: TextStyle(color: muted, fontSize: 11),
                    maxLines: 1, overflow: TextOverflow.ellipsis),
              ])),
              const SizedBox(width: 6),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(item.currentPricePerGram != null && item.currentPricePerGram! > 0
                    ? '${number.format(item.currentPricePerGram)} / ${context.l10n.g}'
                    : '—',
                    style: TextStyle(color: textColor, fontSize: 13,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 3),
                Text(d.currency, style: TextStyle(color: muted, fontSize: 11)),
              ]),
            ]),
          ),
        )),
    ]);
  }

  // ==========================================
  // 1. CURRENT VALUE HERO SECTION (Android)
  Widget _buildCurrentValueHero(bool isDark, bool isAr, bool isGold) {
    final d = _details!;
    final numberFormat = NumberFormat('#,##0', 'en_US');
    final formattedValue = numberFormat.format(d.currentEstimatedValue);

    // Dominant karat or primary karat summary
    final String dominantKarat;
    if (d.karatBreakdown.isNotEmpty) {
      final sorted = List<KaratBreakdownItem>.from(d.karatBreakdown)
        ..sort((a, b) => b.weightGrams.compareTo(a.weightGrams));
      dominantKarat = sorted.first.karat;
    } else {
      dominantKarat = widget.account.metalKarat ?? (isGold ? '24' : '999');
    }

    final karatLabel = isGold
        ? context.l10n.metalKaratGold(dominantKarat)
        : context.l10n.metalKaratSilver(dominantKarat);

    // Status badge determination
    final isUnavailable =
        d.priceSource.toLowerCase().contains('unavailable') ||
        d.overallValuationMethod == 'unavailable';
    final isCostBasis = d.overallValuationMethod == 'cost_basis';
    final isZero =
        d.overallValuationMethod == 'zero' || d.totalWeightGrams <= 0;

    final Color statusColor;
    final String statusText;

    if (isZero) {
      statusColor = isDark ? const Color(0xFFA1A1AA) : const Color(0xFF71717A);
      statusText = context.l10n.zeroBalance;
    } else if (d.isPriceLive && !isCostBasis && !isUnavailable) {
      statusColor = const Color(0xFF22C55E);
      statusText = context.l10n.priceLive;
    } else if (isCostBasis) {
      statusColor = const Color(0xFF3B82F6);
      statusText = context.l10n.costBasis;
    } else if (isUnavailable) {
      statusColor = const Color(0xFFF59E0B);
      statusText = context.l10n.unavailable;
    } else {
      statusColor = isDark ? const Color(0xFFA1A1AA) : const Color(0xFF71717A);
      statusText = context.l10n.cached;
    }

    // Since purchase P&L
    final isPnlPositive = (d.unrealizedGainLoss ?? 0) >= 0;
    final pnlColor = isPnlPositive
        ? const Color(0xFF22C55E)
        : const Color(0xFFEF4444);
    final pnlSign = isPnlPositive ? '+' : '';

    final hasValidMarketPrice =
        !isCostBasis &&
        !isUnavailable &&
        !isZero &&
        d.totalWeightGrams > 0 &&
        d.unrealizedGainLoss != null &&
        d.unrealizedGainLossPercentage != null;

    final String? pnlFormatted = hasValidMarketPrice
        ? '$pnlSign${d.currency} ${numberFormat.format(d.unrealizedGainLoss!.abs())} ($pnlSign${d.unrealizedGainLossPercentage!.toStringAsFixed(1)}%)'
        : null;

    // Metallic wave line color
    final lineColor = isGold
        ? (isDark ? const Color(0xFFE6C575) : const Color(0xFFD4AF37))
        : (isDark ? const Color(0xFFCBD5E1) : const Color(0xFF94A3B8));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // "CURRENT VALUE" Label
        Text(
          context.l10n.currentValue,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
            color: isDark ? const Color(0xFF8E8E93) : const Color(0xFF71717A),
          ),
        ),
        const SizedBox(height: 2),

        // Big Main Value: "EGP 31,457"
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              '${d.currency} $formattedValue',
              style: TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.6,
                color: isDark ? Colors.white : Colors.black,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),

        // 1. Subtitle Row: Weight/Karat summary (left) & Live Price Pill (right)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                '${d.totalWeightGrams.toStringAsFixed(2)} ${context.l10n.g} · $karatLabel',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: isDark
                      ? const Color(0xFFD1D5DB)
                      : const Color(0xFF4B5563),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            // Floating Pill Badge - clean & fully responsive without graph collision
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color:
                    (isDark ? const Color(0xFF142E1F) : const Color(0xFFE8F5E9))
                        .withValues(alpha: 0.75),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: statusColor.withValues(alpha: 0.40),
                  width: 0.8,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: statusColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    statusText,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: statusColor,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),

        // Draw only dated market or recorded values; one point cannot describe a trend.
        SizedBox(
          height: 72,
          width: double.infinity,
          child: _historyLoading
              ? const Center(child: CupertinoActivityIndicator())
              : _history.length < 2
                  ? Center(
                      child: Text(
                        _historyError
                            ? (context.l10n.couldNotLoadValueHistory)
                            : (context.l10n.notEnoughHistoryYet),
                        style: TextStyle(fontSize: 12, color: isDark
                            ? const Color(0xFF8E8E93) : const Color(0xFF71717A)),
                      ),
                    )
                  : CustomPaint(
                      painter: _MetalSparklinePainter(
                        lineColor: lineColor,
                        isDark: isDark,
                        points: _history,
                      ),
                    ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: ['1M', '3M', '1Y', 'ALL'].map((range) {
            final selected = _historyRange == range;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: GestureDetector(
                onTap: () {
                  if (selected) return;
                  setState(() => _historyRange = range);
                  _loadHistory();
                },
                child: Container(
                  constraints: const BoxConstraints(minWidth: 44),
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: selected ? lineColor.withValues(alpha: 0.18) : Colors.transparent,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(range, textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700,
                      color: selected ? lineColor : (isDark
                        ? const Color(0xFF8E8E93) : const Color(0xFF71717A))),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 6),

        // "Since purchase" and "-EGP 3,542 (-10.1%)"
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                context.l10n.sincePurchase2,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: isDark
                      ? const Color(0xFF8E8E93)
                      : const Color(0xFF71717A),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            if (pnlFormatted != null)
              Text(
                pnlFormatted,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: pnlColor,
                ),
                textAlign: TextAlign.end,
              )
            else if (isCostBasis)
              Text(
                context.l10n.costBasisValuation,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF3B82F6),
                ),
                textAlign: TextAlign.end,
              )
            else
              Text(
                context.l10n.unavailable2,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFF59E0B),
                ),
                textAlign: TextAlign.end,
              ),
          ],
        ),
      ],
    );
  }

  // ==========================================
  // 2. TWO SIDE-BY-SIDE METRIC CARDS
  // ==========================================
  Widget _buildMetricCardsRow(bool isDark, bool isAr, bool isGold) {
    final d = _details!;
    final isGlass = Platform.isIOS;
    final cardBg = isDark
        ? const Color(0xFF212127).withValues(alpha: isGlass ? 0.62 : 1.0)
        : const Color(0xFFFFFFFF).withValues(alpha: isGlass ? 0.72 : 1.0);
    final borderColor = isDark
        ? const Color(0xFF2C2C36)
        : const Color(0xFFE4E4E7);
    final numberFormat = NumberFormat('#,##0', 'en_US');

    // Calculate Market Price / G for dominant karat
    final KaratBreakdownItem? dominantKb = d.karatBreakdown.isNotEmpty
        ? (List<KaratBreakdownItem>.from(
            d.karatBreakdown,
          )..sort((a, b) => b.weightGrams.compareTo(a.weightGrams))).first
        : null;

    final double? marketPricePerGram = dominantKb?.currentPricePerGram;
    final String marketPriceDisplay =
        (marketPricePerGram != null && marketPricePerGram > 0)
        ? '${d.currency} ${numberFormat.format(marketPricePerGram)}'
        : '—';

    // Calculate Avg Cost (You Paid / G)
    final double avgPaid =
        dominantKb?.avgCostPerGram ??
        (d.totalWeightGrams > 0
            ? (d.totalCostBasis / d.totalWeightGrams)
            : 0.0);
    final String paidDisplay = avgPaid > 0
        ? '${d.currency} ${numberFormat.format(avgPaid)}'
        : '—';

    return Row(
      children: [
        // Market Price / G
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor, width: 0.8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.marketPriceG,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: isDark
                        ? const Color(0xFF8E8E93)
                        : const Color(0xFF71717A),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  marketPriceDisplay,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w900,
                    color: isDark ? Colors.white : Colors.black,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),

        // You Paid / G
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor, width: 0.8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.youPaidG,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: isDark
                        ? const Color(0xFF8E8E93)
                        : const Color(0xFF71717A),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  paidDisplay,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w900,
                    color: isDark ? Colors.white : Colors.black,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // 3. YOUR GOLD (KARATS BREAKDOWN)
  // ==========================================
  Widget _buildYourGoldSection(bool isDark, bool isAr, bool isGold) {
    final d = _details!;
    final isGlass = Platform.isIOS;
    final cardBg = isDark
        ? const Color(0xFF212127).withValues(alpha: isGlass ? 0.62 : 1.0)
        : const Color(0xFFFFFFFF).withValues(alpha: isGlass ? 0.72 : 1.0);
    final borderColor = isDark
        ? const Color(0xFF2C2C36)
        : const Color(0xFFE4E4E7);
    final numberFormat = NumberFormat('#,##0', 'en_US');

    final goldAccent = isDark
        ? const Color(0xFFF3D898)
        : const Color(0xFFD4AF37);
    final accentColor = isGold
        ? goldAccent
        : (isDark ? const Color(0xFFCBD5E1) : const Color(0xFF94A3B8));

    // Get last purchase date string
    String lastPurchaseStr = context.l10n.noPurchases;
    if (d.transactions.isNotEmpty) {
      final buys = d.transactions
          .where((t) => t.type.toLowerCase() == 'buy')
          .toList();
      if (buys.isNotEmpty) {
        lastPurchaseStr =
            '${context.l10n.lastPurchase} · ${DateFormat('d MMM yyyy', context.l10n.en).format(buys.first.transactionDate)}';
      }
    }

    final items = d.karatBreakdown.where((kb) => kb.weightGrams > 0).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section Title
        Text(
          isGold
              ? (context.l10n.yourGold)
              : (context.l10n.yourSilver),
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: isDark ? Colors.white : Colors.black,
          ),
        ),
        const SizedBox(height: 6),

        if (items.isEmpty)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
            ),
            child: Center(
              child: Text(
                context.l10n.noMetalQuantitiesRecordedYet,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.grey[400] : Colors.grey[600],
                ),
              ),
            ),
          )
        else
          Column(
            children: List.generate(items.length, (index) {
              final kb = items[index];
              final formattedVal = kb.currentValue != null
                  ? '${d.currency} ${numberFormat.format(kb.currentValue)}'
                  : '—';

              return Container(
                margin: EdgeInsets.only(bottom: index < items.length - 1 ? 6 : 0),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor, width: 0.8),
                ),
                child: Row(
                  children: [
                    // Squircle Diamond / Metal Icon
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: accentColor.withValues(alpha: 0.35),
                          width: 1,
                        ),
                      ),
                      child: Center(
                        child: Icon(
                          Icons.crop_square_rounded,
                          size: 19,
                          color: accentColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),

                    // Karat & Weight info + Subtitle
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.l10n.metalKaratWeightSummary(
                              kb.karat,
                              kb.weightGrams.toStringAsFixed(2),
                            ),
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: isDark ? Colors.white : Colors.black,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            lastPurchaseStr,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: isDark
                                  ? const Color(0xFF8E8E93)
                                  : const Color(0xFF71717A),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Golden Value on right
                    Text(
                      formattedVal,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: accentColor,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
      ],
    );
  }

  // ==========================================
  // 4. ACTIVITY SECTION (OPERATIONS HISTORY)
  // ==========================================
  Widget _buildActivitySection(
    bool isDark,
    bool isAr,
    bool isGold,
    bool isIOS,
  ) {
    final d = _details!;
    final numberFormat = NumberFormat('#,##0', 'en_US');

    final transactionsToShow = _showAllActivity
        ? d.transactions
        : d.transactions.take(4).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header: "Activity" on start and "See all ›" on end
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              isIOS
                  ? (context.l10n.recentActivity)
                  : (context.l10n.activity),
              style: TextStyle(
                fontSize: isIOS ? 12 : 16,
                fontWeight: FontWeight.w800,
                letterSpacing: isIOS && !isAr ? 0.6 : 0,
                color: isDark ? Colors.white : Colors.black,
              ),
            ),
            if (d.transactions.length > 4)
              GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _showAllActivity = !_showAllActivity);
                },
                child: Text(
                  _showAllActivity
                      ? (context.l10n.showLess)
                      : (context.l10n.seeAll2),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isIOS
                        ? (isGold
                            ? (isDark ? const Color(0xFFE0BD77) : const Color(0xFFA9761A))
                            : (isDark ? const Color(0xFFCAD8E2) : const Color(0xFF718A9C)))
                        : (isDark ? const Color(0xFF8E8E93) : const Color(0xFF71717A)),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),

        if (d.transactions.isEmpty)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF212127) : Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Center(
              child: Text(
                context.l10n.noActivityRecordedYet,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: isDark ? Colors.grey[400] : Colors.grey[600],
                ),
              ),
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: transactionsToShow.length,
            separatorBuilder: (context, _) => isIOS
                ? Divider(
                    height: 0.5,
                    thickness: 0.5,
                    indent: isAr ? 0 : 48,
                    endIndent: isAr ? 48 : 0,
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.black.withValues(alpha: 0.08),
                  )
                : const SizedBox(height: 6),
            itemBuilder: (context, index) {
              final tx = transactionsToShow[index];
              final isBuy = tx.type.toLowerCase() == 'buy';
              final isDisposal = tx.type.toLowerCase() == 'disposal';

              final iconData = isBuy
                  ? Icons.add_rounded
                  : (isDisposal
                        ? Icons.card_giftcard_rounded
                        : Icons.remove_rounded);

              final actionTitle = isBuy
                  ? context.l10n.metalBoughtWeightKarat(
                      tx.weightGrams.toStringAsFixed(1),
                      tx.karat,
                    )
                  : (isDisposal
                        ? context.l10n.metalGiftedWeightKarat(
                            tx.weightGrams.toStringAsFixed(1),
                            tx.karat,
                          )
                        : context.l10n.metalSoldWeightKarat(
                            tx.weightGrams.toStringAsFixed(1),
                            tx.karat,
                          ));

              final dateStr = DateFormat(
                'd MMM yyyy',
                context.l10n.en,
              ).format(tx.transactionDate);

              return GestureDetector(
                onTap: () => _confirmDeleteTransaction(tx, isAr, isIOS),
                onLongPress: () => _confirmDeleteTransaction(tx, isAr, isIOS),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isIOS ? Colors.transparent : isDark
                        ? const Color(
                            0xFF212127,
                          ).withValues(alpha: Platform.isIOS ? 0.62 : 1.0)
                        : Colors.white.withValues(
                            alpha: Platform.isIOS ? 0.72 : 1.0,
                          ),
                    borderRadius: BorderRadius.circular(isIOS ? 0 : 16),
                    border: isIOS ? null : Border.all(
                      color: isDark
                          ? const Color(0xFF2C2C36)
                          : const Color(0xFFE4E4E7),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    children: [
                      // Circular Icon
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: isIOS
                              ? (isGold
                                  ? (isDark ? const Color(0xFF443922) : const Color(0xFFF4EBD7))
                                  : (isDark ? const Color(0xFF35414C) : const Color(0xFFE8EFF3)))
                              : (isDark ? const Color(0xFF2C2C36) : const Color(0xFFF1F3F5)),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          iconData,
                          size: 18,
                          color: isIOS
                              ? (isGold
                                  ? (isDark ? const Color(0xFFE0BD77) : const Color(0xFFA9761A))
                                  : (isDark ? const Color(0xFFCAD8E2) : const Color(0xFF718A9C)))
                              : (isDark ? Colors.white : Colors.black),
                        ),
                      ),
                      const SizedBox(width: 12),

                      // Title & Date
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              actionTitle,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: isDark ? Colors.white : Colors.black,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              tx.notes != null && tx.notes!.trim().isNotEmpty
                                  ? '$dateStr · ${tx.notes!.trim()}'
                                  : dateStr,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: isDark
                                    ? const Color(0xFF8E8E93)
                                    : const Color(0xFF71717A),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),

                      // Amount on right
                      if (!isDisposal)
                        Text(
                          '${d.currency} ${numberFormat.format(tx.totalAmount)}',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: isDark ? Colors.white : Colors.black,
                          ),
                        )
                      else
                        Text(
                          context.l10n.free,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? const Color(0xFF8E8E93)
                                : const Color(0xFF71717A),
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

  // ==========================================
  // 5. STICKY BOTTOM ACTION BUTTONS (+ Buy | - Sell/gift)
  // ==========================================
  Widget _buildBottomActionButtons(
    bool isDark,
    bool isAr,
    bool isGold,
    bool isIOS,
  ) {
    if (isIOS) {
      final primaryBg = isDark ? const Color(0xFFF1F3F4) : const Color(0xFF23292C);
      final primaryText = isDark ? const Color(0xFF17191B) : Colors.white;
      final secondaryBg = isDark ? const Color(0xFF2C2F34) : Colors.white;
      final secondaryText = isDark ? Colors.white : const Color(0xFF17191B);
      final secondaryBorder = isDark ? const Color(0xFF41454B) : const Color(0xFFDDE1E1);
      return Row(children: [
        Expanded(child: SizedBox(
          height: 50,
          child: CupertinoButton(
            padding: EdgeInsets.zero,
            borderRadius: BorderRadius.circular(17),
            color: primaryBg,
            onPressed: () {
              HapticFeedback.mediumImpact();
              _showBuyModal(context, isDark, isAr, isIOS);
            },
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(CupertinoIcons.add, size: 18, color: primaryText),
              const SizedBox(width: 8),
              Text(context.l10n.buy, style: TextStyle(
                  color: primaryText, fontSize: 15, fontWeight: FontWeight.w700)),
            ]),
          ),
        )),
        const SizedBox(width: 9),
        Expanded(child: Container(
          height: 50,
          decoration: BoxDecoration(color: secondaryBg,
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: secondaryBorder)),
          child: CupertinoButton(
            padding: EdgeInsets.zero,
            borderRadius: BorderRadius.circular(17),
            onPressed: () {
              HapticFeedback.mediumImpact();
              _showSellModal(context, isDark, isAr, isIOS);
            },
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(CupertinoIcons.minus, size: 18, color: secondaryText),
              const SizedBox(width: 8),
              Flexible(child: Text(context.l10n.sellGift,
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: secondaryText, fontSize: 15,
                      fontWeight: FontWeight.w700))),
            ]),
          ),
        )),
      ]);
    }

    // Luxurious Golden Gradient for + Buy button
    const goldGradient = LinearGradient(
      colors: [Color(0xFFF3D898), Color(0xFFC7A152)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );

    const silverGradient = LinearGradient(
      colors: [Color(0xFFE2E8F0), Color(0xFF94A3B8)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );

    final primaryGradient = isGold ? goldGradient : silverGradient;
    final buttonRadius = Platform.isIOS ? 24.0 : 16.0;

    return Row(
      children: [
        // + Buy Button (Floating)
        Expanded(
          child: GestureDetector(
            onTap: () {
              HapticFeedback.mediumImpact();
              _showBuyModal(context, isDark, isAr, isIOS);
            },
            child: Container(
              height: 50,
              decoration: BoxDecoration(
                gradient: primaryGradient,
                borderRadius: BorderRadius.circular(buttonRadius),
                boxShadow: [
                  BoxShadow(
                    color:
                        (isGold
                                ? const Color(0xFFC7A152)
                                : const Color(0xFF94A3B8))
                            .withValues(alpha: 0.35),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.add_rounded,
                      size: 18,
                      color: Color(0xFF141416),
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        context.l10n.buy,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF141416),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),

        // – Sell / gift Button (Floating Glass on iOS)
        Expanded(
          child: Platform.isIOS
              ? GlassButton.custom(
                  height: 50,
                  shape: LiquidRoundedRectangle(borderRadius: buttonRadius),
                  useOwnLayer: true,
                  quality: GlassQuality.premium,
                  settings: isDark
                      ? LiquidGlassSettings.ios27Dark.copyWith(
                          glassColor: const Color(0x28FFFFFF),
                          frostOpacity: 0.72,
                        )
                      : LiquidGlassSettings.ios27Light.copyWith(
                          glassColor: const Color(0xCCF4F4F6),
                          frostOpacity: 0.75,
                        ),
                  onTap: () {
                    HapticFeedback.mediumImpact();
                    _showSellModal(context, isDark, isAr, isIOS);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          CupertinoIcons.minus,
                          size: 17,
                          color: isDark ? Colors.white : Colors.black,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            context.l10n.sellGift,
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: isDark ? Colors.white : Colors.black,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : GestureDetector(
                  onTap: () {
                    HapticFeedback.mediumImpact();
                    _showSellModal(context, isDark, isAr, isIOS);
                  },
                  child: Container(
                    height: 50,
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF25252E)
                          : const Color(0xFFEBECEF),
                      borderRadius: BorderRadius.circular(buttonRadius),
                      border: Border.all(
                        color: isDark
                            ? const Color(0xFF33333E)
                            : const Color(0xFFD1D5DB),
                        width: 0.8,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: isDark ? 0.35 : 0.10,
                          ),
                          blurRadius: 14,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.remove_rounded,
                            size: 18,
                            color: isDark ? Colors.white : Colors.black,
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              context.l10n.sellGift,
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: isDark ? Colors.white : Colors.black,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  // ==========================================
  // ERROR VIEW
  // ==========================================
  Widget _buildErrorView(bool isDark, bool isAr) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.cloud_off_rounded, size: 46, color: Colors.amber[600]),
            const SizedBox(height: 14),
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isDark ? Colors.white : Colors.black,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: isDark ? Colors.white : Colors.black,
                foregroundColor: isDark ? Colors.black : Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              onPressed: _loadDetails,
              label: Text(
                context.l10n.retry,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // BUY QUANTITY MODAL
  // ==========================================
  void _showBuyModal(BuildContext context, bool isDark, bool isAr, bool isIOS) {
    final d = _details!;
    final isGold = d.metalType.toLowerCase() == 'gold';
    final karats = isGold
        ? ['18', '21', '22', '24']
        : ['800', '900', '925', '999'];

    String selectedKarat = isGold ? '21' : '925';
    final weightController = TextEditingController();
    final pricePerGramController = TextEditingController();
    final noteController = TextEditingController();
    DateTime transactionDate = DateTime.now();
    bool priceWasSuggested = false;
    int historicalPriceRequestId = 0;
    int? selectedFinAccountId;

    bool isHistoricalPurchase() =>
        DateUtils.dateOnly(transactionDate).isBefore(DateUtils.dateOnly(DateTime.now()));

    void updateSuggestedPrice({bool force = false}) {
      if (isHistoricalPurchase()) return;
      final p = _getPriceForKarat(selectedKarat, isGold);
      if (p != null && p > 0) {
        if (force || pricePerGramController.text.isEmpty) {
          pricePerGramController.text = p >= 100
              ? p.toStringAsFixed(0)
              : p.toStringAsFixed(2);
          priceWasSuggested = true;
        }
      }
    }

    updateSuggestedPrice(force: true);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.65),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            Future<void> loadHistoricalPrice() async {
              final requestId = ++historicalPriceRequestId;
              final date = transactionDate;
              final karat = selectedKarat;
              if (!isHistoricalPurchase()) return;
              try {
                final price = await _accountRepo.getHistoricalMetalPricePerGram(
                  metalType: d.metalType, karat: karat,
                  currency: d.currency, date: date,
                );
                if (modalCtx.mounted && requestId == historicalPriceRequestId) {
                  setModalState(() {
                    if (price != null && price > 0 &&
                        (priceWasSuggested || pricePerGramController.text.isEmpty)) {
                      pricePerGramController.text = price.toStringAsFixed(2);
                      priceWasSuggested = true;
                    }
                  });
                }
              } catch (_) {}
            }
            final w =
                double.tryParse(weightController.text.replaceAll(',', '')) ??
                0.0;
            final p =
                double.tryParse(
                  pricePerGramController.text.replaceAll(',', ''),
                ) ??
                0.0;
            final calcTotal = (w > 0 && p > 0) ? (w * p) : 0.0;

            final sheetBg = isDark ? const Color(0xFF16161A) : Colors.white;
            final sheetBorder = isDark
                ? const Color(0xFF26262E)
                : const Color(0xFFE5E7EB);
            final titleColor = isDark ? Colors.white : const Color(0xFF111827);
            final labelColor = isDark
                ? const Color(0xFFD1D5DB)
                : const Color(0xFF374151);
            final fieldBg = isDark
                ? const Color(0xFF212127)
                : const Color(0xFFF9FAFB);
            final fieldBorder = isDark
                ? const Color(0xFF2C2C36)
                : const Color(0xFFE5E7EB);
            final textColor = isDark ? Colors.white : const Color(0xFF111827);
            final hintColor = isDark
                ? const Color(0xFF6B7280)
                : const Color(0xFF9CA3AF);
            final suffixColor = isDark
                ? const Color(0xFF9CA3AF)
                : const Color(0xFF6B7280);

            OutlineInputBorder buildInputBorder({Color? color}) =>
                OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: color ?? fieldBorder,
                    width: 1.0,
                  ),
                );

            return Container(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 20,
                top: 14,
                left: 20,
                right: 20,
              ),
              decoration: BoxDecoration(
                color: sheetBg,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(isIOS ? 30 : 26),
                ),
                border: Border.all(color: sheetBorder, width: 0.8),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.60 : 0.15),
                    blurRadius: 32,
                    offset: const Offset(0, -6),
                  ),
                ],
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 38,
                        height: 4.5,
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.22)
                              : Colors.black.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(2.5),
                        ),
                      ),
                    ),
                    Text(
                      context.l10n.buyNewQuantity,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: titleColor,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Karat Selector
                    Text(
                      context.l10n.karat,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: labelColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: karats.map((k) {
                        final isSel = selectedKarat == k;
                        return Expanded(
                          child: GestureDetector(
                            onTap: () {
                              setModalState(() {
                                selectedKarat = k;
                                if (isHistoricalPurchase() && priceWasSuggested) {
                                  pricePerGramController.clear();
                                  priceWasSuggested = false;
                                }
                                updateSuggestedPrice(force: true);
                              });
                              loadHistoricalPrice();
                            },
                            child: Container(
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                gradient: isSel
                                    ? (isGold
                                          ? const LinearGradient(
                                              colors: [
                                                Color(0xFFF3D898),
                                                Color(0xFFC7A152),
                                              ],
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                            )
                                          : const LinearGradient(
                                              colors: [
                                                Color(0xFFE2E8F0),
                                                Color(0xFF94A3B8),
                                              ],
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                            ))
                                    : null,
                                color: isSel
                                    ? null
                                    : (isDark
                                          ? const Color(0xFF212127)
                                          : const Color(0xFFF3F4F6)),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isSel
                                      ? (isGold
                                            ? const Color(0xFFC7A152)
                                            : const Color(0xFF94A3B8))
                                      : fieldBorder,
                                  width: isSel ? 1.0 : 0.8,
                                ),
                                boxShadow: isSel
                                    ? [
                                        BoxShadow(
                                          color:
                                              (isGold
                                                      ? const Color(0xFFC7A152)
                                                      : const Color(0xFF94A3B8))
                                                  .withValues(alpha: 0.25),
                                          blurRadius: 8,
                                          offset: const Offset(0, 2),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Center(
                                child: Text(
                                  k,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                    color: isSel
                                        ? const Color(0xFF141416)
                                        : (isDark
                                              ? const Color(0xFF9CA3AF)
                                              : const Color(0xFF4B5563)),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),

                    // Weight Input
                    Text(
                      context.l10n.weightInGrams,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: labelColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    AppAdaptiveTextField(
                      controller: weightController,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        hintText: context.l10n.eG105,
                        hintStyle: TextStyle(color: hintColor, fontSize: 14),
                        suffixText: context.l10n.g,
                        suffixStyle: TextStyle(
                          color: suffixColor,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                        filled: true,
                        fillColor: fieldBg,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        border: buildInputBorder(),
                        enabledBorder: buildInputBorder(),
                        focusedBorder: buildInputBorder(
                          color: isGold
                              ? const Color(0xFFC7A152)
                              : const Color(0xFF94A3B8),
                        ),
                      ),
                      onChanged: (_) => setModalState(() {}),
                    ),
                    const SizedBox(height: 14),

                    // Price per gram
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          context.l10n.purchasePricePerGram,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: labelColor,
                          ),
                        ),
                        if (!isHistoricalPurchase() &&
                            _getPriceForKarat(selectedKarat, isGold) != null &&
                            _getPriceForKarat(selectedKarat, isGold)! > 0)
                          GestureDetector(
                            onTap: () {
                              setModalState(() {
                                updateSuggestedPrice(force: true);
                              });
                            },
                            child: Text(
                              context.l10n.metalMarketPriceQuote(
                                NumberFormat('#,##0').format(
                                  _getPriceForKarat(selectedKarat, isGold)!,
                                ),
                                d.currency,
                              ),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: isGold
                                    ? const Color(0xFFC7A152)
                                    : const Color(0xFF94A3B8),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    AppAdaptiveTextField(
                      controller: pricePerGramController,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: const [MoneyInputFormatter()],
                      decoration: InputDecoration(
                        hintText: isHistoricalPurchase()
                            ? (context.l10n.enterThePricePaidOnThat)
                            : _getPriceForKarat(selectedKarat, isGold) != null
                            ? _getPriceForKarat(
                                selectedKarat,
                                isGold,
                              )!.toStringAsFixed(0)
                            : (context.l10n.eG3800),
                        hintStyle: TextStyle(color: hintColor, fontSize: 14),
                        suffixText: d.currency,
                        suffixStyle: TextStyle(
                          color: suffixColor,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                        filled: true,
                        fillColor: fieldBg,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        border: buildInputBorder(),
                        enabledBorder: buildInputBorder(),
                        focusedBorder: buildInputBorder(
                          color: isGold
                              ? const Color(0xFFC7A152)
                              : const Color(0xFF94A3B8),
                        ),
                      ),
                      onChanged: (_) => setModalState(() => priceWasSuggested = false),
                    ),
                    if (calcTotal > 0) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color:
                              (isDark
                                      ? const Color(0xFF065F46)
                                      : const Color(0xFFECFDF5))
                                  .withValues(alpha: isDark ? 0.22 : 1.0),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isDark
                                ? const Color(0xFF059669).withValues(alpha: 0.4)
                                : const Color(0xFFA7F3D0),
                            width: 0.8,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              context.l10n.totalAmount,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? const Color(0xFF6EE7B7)
                                    : const Color(0xFF065F46),
                              ),
                            ),
                            Text(
                              '${NumberFormat('#,##0').format(calcTotal)} ${d.currency}',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w900,
                                color: isDark
                                    ? const Color(0xFF34D399)
                                    : const Color(0xFF047857),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),

                    // Source of funds selector
                    Text(
                      context.l10n.fundingSource,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: labelColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (isIOS)
                      GestureDetector(
                        onTap: () async {
                          final pickedId = await _showAdaptiveAccountPicker(
                            modalCtx,
                            currentAccountId: selectedFinAccountId,
                            availableAccounts:
                                widget.availableFinancialAccounts,
                            isDark: isDark,
                            isAr: isAr,
                            defaultLabel: context.l10n.notFromAnAccountIndependent,
                          );
                          setModalState(() => selectedFinAccountId = pickedId);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: fieldBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: fieldBorder, width: 1.0),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  selectedFinAccountId == null
                                      ? (context.l10n.notFromAnAccountIndependent)
                                      : (widget.availableFinancialAccounts
                                            .firstWhere(
                                              (a) =>
                                                  int.tryParse(a.id) ==
                                                  selectedFinAccountId,
                                              orElse: () => AccountItem(
                                                id: selectedFinAccountId
                                                    .toString(),
                                                name: context.l10n.selectedAccount,
                                                type: 'bank',
                                                balance: 0,
                                                currency: d.currency,
                                                icon: Icons.account_balance,
                                              ),
                                            )
                                            .name),
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: textColor,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Icon(
                                CupertinoIcons.chevron_up_chevron_down,
                                size: 16,
                                color: isDark
                                    ? const Color(0xFF9CA3AF)
                                    : const Color(0xFF6B7280),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: fieldBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: fieldBorder, width: 1.0),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<int?>(
                            isExpanded: true,
                            value: selectedFinAccountId,
                            icon: Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: isDark
                                  ? const Color(0xFF9CA3AF)
                                  : const Color(0xFF6B7280),
                            ),
                            dropdownColor: isDark
                                ? const Color(0xFF1F1F25)
                                : Colors.white,
                            items: [
                              DropdownMenuItem<int?>(
                                value: null,
                                child: Text(
                                  context.l10n.notFromAnAccountIndependent,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: textColor,
                                  ),
                                ),
                              ),
                              ...widget.availableFinancialAccounts
                                  .where(
                                    (a) =>
                                        a.type != 'gold' && a.type != 'silver',
                                  )
                                  .map(
                                    (a) => DropdownMenuItem<int?>(
                                      value: int.tryParse(a.id),
                                      child: Text(
                                        '${a.name} (${NumberFormat('#,##0').format(a.balance)} ${a.currency})',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: textColor,
                                        ),
                                      ),
                                    ),
                                  ),
                            ],
                            onChanged: (val) =>
                                setModalState(() => selectedFinAccountId = val),
                          ),
                        ),
                      ),
                    const SizedBox(height: 14),

                    // Date picker
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          context.l10n.date2,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: labelColor,
                          ),
                        ),
                        Builder(
                          builder: (btnContext) {
                            return GestureDetector(
                              onTap: () async {
                                FocusScope.of(modalCtx).unfocus();
                                final picked = await _showAdaptiveDatePicker(
                                  btnContext,
                                  initialDate: transactionDate,
                                  isDark: isDark,
                                  isAr: isAr,
                                  isIOS: isIOS,
                                  themeColor: isGold
                                      ? const Color(0xFFC7A152)
                                      : const Color(0xFF3B82F6),
                                );
                                if (picked != null) {
                                  setModalState(() {
                                    transactionDate = picked;
                                    if (isHistoricalPurchase() && priceWasSuggested) {
                                      pricePerGramController.clear();
                                      priceWasSuggested = false;
                                    } else if (!isHistoricalPurchase() &&
                                        pricePerGramController.text.isEmpty) {
                                      updateSuggestedPrice();
                                    }
                                  });
                                  loadHistoricalPrice();
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF222228)
                                      : const Color(0xFFF3F4F6),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: fieldBorder,
                                    width: 0.8,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      isIOS
                                          ? CupertinoIcons.calendar
                                          : Icons.calendar_today_rounded,
                                      size: 14.5,
                                      color: isGold
                                          ? const Color(0xFFC7A152)
                                          : (isDark
                                                ? Colors.white70
                                                : Colors.black54),
                                    ),
                                    const SizedBox(width: 7),
                                    Text(
                                      DateFormat(
                                        'd MMM yyyy',
                                        context.l10n.en,
                                      ).format(transactionDate),
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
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
                    ),
                    const SizedBox(height: 10),

                    // Notes
                    AppAdaptiveTextField(
                      controller: noteController,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: textColor,
                      ),
                      decoration: InputDecoration(
                        hintText: context.l10n.notesOptional,
                        hintStyle: TextStyle(color: hintColor, fontSize: 13.5),
                        filled: true,
                        fillColor: fieldBg,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        border: buildInputBorder(),
                        enabledBorder: buildInputBorder(),
                        focusedBorder: buildInputBorder(
                          color: isGold
                              ? const Color(0xFFC7A152)
                              : const Color(0xFF94A3B8),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Submit button
                    GestureDetector(
                      onTap: () async {
                        if (w <= 0) {
                          MessageService.showError(
                            context: modalCtx,
                            message: context.l10n.enterAValidWeight,
                          );
                          return;
                        }
                        Navigator.of(ctx).pop();
                        await _submitBuyTransaction(
                          karat: selectedKarat,
                          weight: w,
                          pricePerGram: p,
                          totalAmount: calcTotal > 0 ? calcTotal : (w * p),
                          financialAccountId: selectedFinAccountId,
                          date: transactionDate,
                          notes: noteController.text.trim(),
                        );
                      },
                      child: Container(
                        width: double.infinity,
                        height: 52,
                        decoration: BoxDecoration(
                          gradient: isGold
                              ? const LinearGradient(
                                  colors: [
                                    Color(0xFFF3D898),
                                    Color(0xFFC7A152),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                )
                              : const LinearGradient(
                                  colors: [
                                    Color(0xFFE2E8F0),
                                    Color(0xFF94A3B8),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color:
                                  (isGold
                                          ? const Color(0xFFC7A152)
                                          : const Color(0xFF94A3B8))
                                      .withValues(alpha: 0.28),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Center(
                          child: Text(
                            context.l10n.confirmPurchase,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF141416),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _submitBuyTransaction({
    required String karat,
    required double weight,
    required double pricePerGram,
    required double totalAmount,
    required int? financialAccountId,
    required DateTime date,
    required String notes,
  }) async {
    try {
      await _accountRepo.addMetalTransaction(widget.account.id, {
        'type': 'Buy',
        'karat': karat,
        'weightGrams': weight,
        'pricePerGram': pricePerGram,
        'totalAmount': totalAmount,
        'currency': widget.account.currency,
        'financialAccountId': financialAccountId,
        'transactionDate': date.toIso8601String(),
        'notes': notes.isNotEmpty ? notes : null,
      });

      widget.onAccountUpdated();
      await _loadDetails();
      if (mounted) {
        MessageService.showSuccess(
          context: context,
          message: context.l10n.purchaseAddedSuccessfully,
        );
      }
    } catch (e) {
      if (mounted) {
        MessageService.showError(
          context: context,
          message: e.toString().replaceFirst('Exception: ', ''),
        );
      }
    }
  }

  // ==========================================
  // SELL / DISPOSE MODAL
  // ==========================================
  void _showSellModal(
    BuildContext context,
    bool isDark,
    bool isAr,
    bool isIOS,
  ) {
    final d = _details!;
    final availableKarats = d.karatBreakdown
        .where((kb) => kb.weightGrams > 0)
        .toList();

    if (availableKarats.isEmpty) {
      MessageService.showError(
        context: context,
        message: context.l10n.noAvailableMetalToSell,
      );
      return;
    }

    String selectedKarat = availableKarats.first.karat;
    bool isFreeDisposal = false; // Default: Sale with proceeds
    final weightController = TextEditingController();
    final receivedAmountController = TextEditingController();
    final noteController = TextEditingController();
    DateTime transactionDate = DateTime.now();
    int? selectedFinAccountId;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.65),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            final isGold = d.metalType.toLowerCase() == 'gold';
            final activeKb = d.karatBreakdown.firstWhere(
              (kb) => kb.karat == selectedKarat,
              orElse: () => availableKarats.first,
            );
            final maxWeight = activeKb.weightGrams;
            final w =
                double.tryParse(weightController.text.replaceAll(',', '')) ??
                0.0;

            final sheetBg = isDark ? const Color(0xFF16161A) : Colors.white;
            final sheetBorder = isDark
                ? const Color(0xFF26262E)
                : const Color(0xFFE5E7EB);
            final titleColor = isDark ? Colors.white : const Color(0xFF111827);
            final labelColor = isDark
                ? const Color(0xFFD1D5DB)
                : const Color(0xFF374151);
            final fieldBg = isDark
                ? const Color(0xFF212127)
                : const Color(0xFFF9FAFB);
            final fieldBorder = isDark
                ? const Color(0xFF2C2C36)
                : const Color(0xFFE5E7EB);
            final textColor = isDark ? Colors.white : const Color(0xFF111827);
            final hintColor = isDark
                ? const Color(0xFF6B7280)
                : const Color(0xFF9CA3AF);
            final suffixColor = isDark
                ? const Color(0xFF9CA3AF)
                : const Color(0xFF6B7280);

            OutlineInputBorder buildInputBorder({Color? color}) =>
                OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: color ?? fieldBorder,
                    width: 1.0,
                  ),
                );

            return Container(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 20,
                top: 14,
                left: 20,
                right: 20,
              ),
              decoration: BoxDecoration(
                color: sheetBg,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(isIOS ? 30 : 26),
                ),
                border: Border.all(color: sheetBorder, width: 0.8),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.60 : 0.15),
                    blurRadius: 32,
                    offset: const Offset(0, -6),
                  ),
                ],
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 38,
                        height: 4.5,
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.22)
                              : Colors.black.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(2.5),
                        ),
                      ),
                    ),
                    Text(
                      context.l10n.sellDisposeMetal,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: titleColor,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Karat Selector
                    Text(
                      context.l10n.selectKarat,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: labelColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: availableKarats.map((kb) {
                        final isSel = selectedKarat == kb.karat;
                        return Expanded(
                          child: GestureDetector(
                            onTap: () {
                              setModalState(() {
                                selectedKarat = kb.karat;
                                if (!isFreeDisposal && w > 0) {
                                  final unitPrice =
                                      (kb.currentPricePerGram ?? 0) > 0
                                      ? kb.currentPricePerGram!
                                      : (_getPriceForKarat(kb.karat, isGold) ??
                                            0);
                                  if (unitPrice > 0) {
                                    receivedAmountController.text =
                                        MoneyFormatter.formatForInput(
                                          w * unitPrice,
                                        );
                                  }
                                }
                              });
                            },
                            child: Container(
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                gradient: isSel
                                    ? (isGold
                                          ? const LinearGradient(
                                              colors: [
                                                Color(0xFFF3D898),
                                                Color(0xFFC7A152),
                                              ],
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                            )
                                          : const LinearGradient(
                                              colors: [
                                                Color(0xFFE2E8F0),
                                                Color(0xFF94A3B8),
                                              ],
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                            ))
                                    : null,
                                color: isSel
                                    ? null
                                    : (isDark
                                          ? const Color(0xFF212127)
                                          : const Color(0xFFF3F4F6)),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isSel
                                      ? (isGold
                                            ? const Color(0xFFC7A152)
                                            : const Color(0xFF94A3B8))
                                      : fieldBorder,
                                  width: isSel ? 1.0 : 0.8,
                                ),
                                boxShadow: isSel
                                    ? [
                                        BoxShadow(
                                          color:
                                              (isGold
                                                      ? const Color(0xFFC7A152)
                                                      : const Color(0xFF94A3B8))
                                                  .withValues(alpha: 0.25),
                                          blurRadius: 8,
                                          offset: const Offset(0, 2),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Center(
                                child: Text(
                                  '${kb.karat} (${kb.weightGrams.toStringAsFixed(1)}g)',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: isSel
                                        ? const Color(0xFF141416)
                                        : (isDark
                                              ? const Color(0xFF9CA3AF)
                                              : const Color(0xFF4B5563)),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),

                    // Weight Input + Max indicator
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          context.l10n.weightToSellDispose,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: labelColor,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color:
                                (isGold
                                        ? const Color(0xFFD97706)
                                        : const Color(0xFF64748B))
                                    .withValues(alpha: isDark ? 0.16 : 0.10),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color:
                                  (isGold
                                          ? const Color(0xFFD97706)
                                          : const Color(0xFF64748B))
                                      .withValues(alpha: 0.35),
                              width: 0.8,
                            ),
                          ),
                          child: Text(
                            '${context.l10n.available} ${maxWeight.toStringAsFixed(2)} ${context.l10n.g}',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: isGold
                                  ? (isDark
                                        ? const Color(0xFFFBBF24)
                                        : const Color(0xFFB45309))
                                  : (isDark
                                        ? const Color(0xFFCBD5E1)
                                        : const Color(0xFF475569)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    AppAdaptiveTextField(
                      controller: weightController,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        hintText: context.l10n.metalMaxWeight(
                          maxWeight.toStringAsFixed(2),
                        ),
                        hintStyle: TextStyle(color: hintColor, fontSize: 14),
                        suffixText: context.l10n.g,
                        suffixStyle: TextStyle(
                          color: suffixColor,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                        filled: true,
                        fillColor: fieldBg,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        border: buildInputBorder(),
                        enabledBorder: buildInputBorder(),
                        focusedBorder: buildInputBorder(
                          color: isGold
                              ? const Color(0xFFC7A152)
                              : const Color(0xFF94A3B8),
                        ),
                      ),
                      onChanged: (val) {
                        setModalState(() {
                          final parsedW =
                              double.tryParse(val.replaceAll(',', '')) ?? 0.0;
                          if (!isFreeDisposal && parsedW > 0) {
                            final unitPrice =
                                (activeKb.currentPricePerGram ?? 0) > 0
                                ? activeKb.currentPricePerGram!
                                : (_getPriceForKarat(selectedKarat, isGold) ??
                                      0);
                            if (unitPrice > 0) {
                              receivedAmountController.text =
                                  MoneyFormatter.formatForInput(
                                    parsedW * unitPrice,
                                  );
                            }
                          }
                        });
                      },
                    ),
                    const SizedBox(height: 14),

                    // Type toggle: Sale with proceeds vs Given away
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF212127)
                            : const Color(0xFFF3F4F6),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: fieldBorder, width: 0.8),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () => setModalState(() {
                                isFreeDisposal = false;
                                if (w > 0) {
                                  final unitPrice =
                                      (activeKb.currentPricePerGram ?? 0) > 0
                                      ? activeKb.currentPricePerGram!
                                      : (_getPriceForKarat(
                                              selectedKarat,
                                              isGold,
                                            ) ??
                                            0);
                                  if (unitPrice > 0) {
                                    receivedAmountController.text =
                                        MoneyFormatter.formatForInput(
                                          w * unitPrice,
                                        );
                                  }
                                }
                              }),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  color: !isFreeDisposal
                                      ? (isDark
                                            ? const Color(0xFF2E2E38)
                                            : Colors.white)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(9),
                                  border: !isFreeDisposal
                                      ? Border.all(
                                          color: isDark
                                              ? const Color(0xFF3E3E4D)
                                              : const Color(0xFFE5E7EB),
                                          width: 0.8,
                                        )
                                      : null,
                                  boxShadow: !isFreeDisposal
                                      ? [
                                          BoxShadow(
                                            color: Colors.black.withValues(
                                              alpha: isDark ? 0.25 : 0.06,
                                            ),
                                            blurRadius: 4,
                                            offset: const Offset(0, 1),
                                          ),
                                        ]
                                      : null,
                                ),
                                child: Center(
                                  child: Text(
                                    context.l10n.saleWithProceeds,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: !isFreeDisposal
                                          ? textColor
                                          : (isDark
                                                ? const Color(0xFF9CA3AF)
                                                : const Color(0xFF6B7280)),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: GestureDetector(
                              onTap: () => setModalState(() {
                                isFreeDisposal = true;
                                receivedAmountController.clear();
                                selectedFinAccountId = null;
                              }),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  color: isFreeDisposal
                                      ? (isDark
                                            ? const Color(0xFF2E2E38)
                                            : Colors.white)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(9),
                                  border: isFreeDisposal
                                      ? Border.all(
                                          color: isDark
                                              ? const Color(0xFF3E3E4D)
                                              : const Color(0xFFE5E7EB),
                                          width: 0.8,
                                        )
                                      : null,
                                  boxShadow: isFreeDisposal
                                      ? [
                                          BoxShadow(
                                            color: Colors.black.withValues(
                                              alpha: isDark ? 0.25 : 0.06,
                                            ),
                                            blurRadius: 4,
                                            offset: const Offset(0, 1),
                                          ),
                                        ]
                                      : null,
                                ),
                                child: Center(
                                  child: Text(
                                    context.l10n.givenAwayFree,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: isFreeDisposal
                                          ? textColor
                                          : (isDark
                                                ? const Color(0xFF9CA3AF)
                                                : const Color(0xFF6B7280)),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    if (!isFreeDisposal) ...[
                      // Actual Proceeds
                      Text(
                        context.l10n.actualAmountReceived,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: labelColor,
                        ),
                      ),
                      const SizedBox(height: 6),
                      AppAdaptiveTextField(
                        controller: receivedAmountController,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: const [MoneyInputFormatter()],
                        decoration: InputDecoration(
                          hintText: context.l10n.eG40000,
                          hintStyle: TextStyle(color: hintColor, fontSize: 14),
                          suffixText: d.currency,
                          suffixStyle: TextStyle(
                            color: suffixColor,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                          filled: true,
                          fillColor: fieldBg,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          border: buildInputBorder(),
                          enabledBorder: buildInputBorder(),
                          focusedBorder: buildInputBorder(
                            color: isGold
                                ? const Color(0xFFC7A152)
                                : const Color(0xFF94A3B8),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Destination Account
                      Text(
                        context.l10n.destinationFinancialAccount,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: labelColor,
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (isIOS)
                        GestureDetector(
                          onTap: () async {
                            final pickedId = await _showAdaptiveAccountPicker(
                              modalCtx,
                              currentAccountId: selectedFinAccountId,
                              availableAccounts:
                                  widget.availableFinancialAccounts,
                              isDark: isDark,
                              isAr: isAr,
                              defaultLabel: context.l10n.notIntoAnAccountIndependent,
                            );
                            setModalState(
                              () => selectedFinAccountId = pickedId,
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: fieldBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: fieldBorder,
                                width: 1.0,
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    selectedFinAccountId == null
                                        ? (context.l10n.notIntoAnAccountIndependent)
                                        : (widget.availableFinancialAccounts
                                              .firstWhere(
                                                (a) =>
                                                    int.tryParse(a.id) ==
                                                    selectedFinAccountId,
                                                orElse: () => AccountItem(
                                                  id: selectedFinAccountId
                                                      .toString(),
                                                  name: context.l10n.selectedAccount,
                                                  type: 'bank',
                                                  balance: 0,
                                                  currency: d.currency,
                                                  icon: Icons.account_balance,
                                                ),
                                              )
                                              .name),
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: textColor,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Icon(
                                  CupertinoIcons.chevron_up_chevron_down,
                                  size: 16,
                                  color: isDark
                                      ? const Color(0xFF9CA3AF)
                                      : const Color(0xFF6B7280),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: fieldBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: fieldBorder, width: 1.0),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<int?>(
                              isExpanded: true,
                              value: selectedFinAccountId,
                              icon: Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: isDark
                                    ? const Color(0xFF9CA3AF)
                                    : const Color(0xFF6B7280),
                              ),
                              dropdownColor: isDark
                                  ? const Color(0xFF1F1F25)
                                  : Colors.white,
                              items: [
                                DropdownMenuItem<int?>(
                                  value: null,
                                  child: Text(
                                    context.l10n.notIntoAnAccountIndependent,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: textColor,
                                    ),
                                  ),
                                ),
                                ...widget.availableFinancialAccounts
                                    .where(
                                      (a) =>
                                          a.type != 'gold' &&
                                          a.type != 'silver',
                                    )
                                    .map(
                                      (a) => DropdownMenuItem<int?>(
                                        value: int.tryParse(a.id),
                                        child: Text(
                                          '${a.name} (${NumberFormat('#,##0').format(a.balance)} ${a.currency})',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: textColor,
                                          ),
                                        ),
                                      ),
                                    ),
                              ],
                              onChanged: (val) => setModalState(
                                () => selectedFinAccountId = val,
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 14),
                    ],

                    // Date picker
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          context.l10n.date2,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: labelColor,
                          ),
                        ),
                        Builder(
                          builder: (btnContext) {
                            return GestureDetector(
                              onTap: () async {
                                FocusScope.of(modalCtx).unfocus();
                                final picked = await _showAdaptiveDatePicker(
                                  btnContext,
                                  initialDate: transactionDate,
                                  isDark: isDark,
                                  isAr: isAr,
                                  isIOS: isIOS,
                                  themeColor: isGold
                                      ? const Color(0xFFC7A152)
                                      : const Color(0xFF3B82F6),
                                );
                                if (picked != null) {
                                  setModalState(() => transactionDate = picked);
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF222228)
                                      : const Color(0xFFF3F4F6),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: fieldBorder,
                                    width: 0.8,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      isIOS
                                          ? CupertinoIcons.calendar
                                          : Icons.calendar_today_rounded,
                                      size: 14.5,
                                      color: isGold
                                          ? const Color(0xFFC7A152)
                                          : (isDark
                                                ? Colors.white70
                                                : Colors.black54),
                                    ),
                                    const SizedBox(width: 7),
                                    Text(
                                      DateFormat(
                                        'd MMM yyyy',
                                        context.l10n.en,
                                      ).format(transactionDate),
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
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
                    ),
                    const SizedBox(height: 10),

                    // Notes
                    AppAdaptiveTextField(
                      controller: noteController,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: textColor,
                      ),
                      decoration: InputDecoration(
                        hintText: context.l10n.notesOptional,
                        hintStyle: TextStyle(color: hintColor, fontSize: 13.5),
                        filled: true,
                        fillColor: fieldBg,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        border: buildInputBorder(),
                        enabledBorder: buildInputBorder(),
                        focusedBorder: buildInputBorder(
                          color: isGold
                              ? const Color(0xFFC7A152)
                              : const Color(0xFF94A3B8),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Submit button
                    GestureDetector(
                      onTap: () async {
                        if (w <= 0 || w > maxWeight) {
                          MessageService.showError(
                            context: modalCtx,
                            message: context.l10n.metalValidWeightRange(
                              maxWeight.toStringAsFixed(2),
                            ),
                          );
                          return;
                        }
                        final received =
                            double.tryParse(
                              receivedAmountController.text.replaceAll(',', ''),
                            ) ??
                            0.0;
                        if (!isFreeDisposal && received <= 0) {
                          MessageService.showError(
                            context: modalCtx,
                            message: context.l10n.enterReceivedAmount,
                          );
                          return;
                        }
                        Navigator.of(ctx).pop();
                        await _submitSellTransaction(
                          type: isFreeDisposal ? 'Disposal' : 'Sell',
                          karat: selectedKarat,
                          weight: w,
                          totalAmount: isFreeDisposal ? 0.0 : received,
                          financialAccountId: isFreeDisposal
                              ? null
                              : selectedFinAccountId,
                          date: transactionDate,
                          notes: noteController.text.trim(),
                        );
                      },
                      child: Container(
                        width: double.infinity,
                        height: 52,
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF25252E)
                              : const Color(0xFF1E1E24),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isDark
                                ? const Color(0xFF33333E)
                                : const Color(0xFF111827),
                            width: 0.8,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: isDark ? 0.35 : 0.15,
                              ),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Center(
                          child: Text(
                            context.l10n.confirmOperation,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _submitSellTransaction({
    required String type,
    required String karat,
    required double weight,
    required double totalAmount,
    required int? financialAccountId,
    required DateTime date,
    required String notes,
  }) async {
    try {
      await _accountRepo.addMetalTransaction(widget.account.id, {
        'type': type,
        'karat': karat,
        'weightGrams': weight,
        'totalAmount': totalAmount,
        'pricePerGram': weight > 0 ? (totalAmount / weight) : 0.0,
        'currency': widget.account.currency,
        'financialAccountId': financialAccountId,
        'transactionDate': date.toIso8601String(),
        'notes': notes.isNotEmpty ? notes : null,
      });

      widget.onAccountUpdated();
      await _loadDetails();
      if (mounted) {
        MessageService.showSuccess(
          context: context,
          message: context.l10n.operationRecordedSuccessfully,
        );
      }
    } catch (e) {
      if (mounted) {
        MessageService.showError(
          context: context,
          message: e.toString().replaceFirst('Exception: ', ''),
        );
      }
    }
  }

  // ==========================================
  // DELETE TRANSACTION CONFIRMATION
  // ==========================================
  void _confirmDeleteTransaction(
    MetalTransactionItem tx,
    bool isAr,
    bool isIOS,
  ) {
    if (isIOS) {
      NeoAlertDialog.show(
        context: context,
        title: context.l10n.deleteOperation,
        message: context.l10n.thisTransactionWillBeDeletedAnd,
        actions: [
          NeoDialogAction(
            title: context.l10n.cancel,
            role: NeoDialogActionRole.cancel,
            onPressed: () {},
          ),
          NeoDialogAction(
            title: context.l10n.deleteOperation2,
            role: NeoDialogActionRole.destructive,
            onPressed: () async {
              try {
                await _accountRepo.deleteMetalTransaction(
                  widget.account.id,
                  tx.id,
                );
                widget.onAccountUpdated();
                await _loadDetails();
              } catch (e) {
                if (mounted) {
                  MessageService.showError(
                    context: context,
                    message: e.toString(),
                  );
                }
              }
            },
          ),
        ],
      );
    } else {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(context.l10n.deleteOperation3),
          content: Text(
            context.l10n.thisTransactionWillBeDeletedAnd,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(context.l10n.cancel),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red[600],
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                Navigator.of(ctx).pop();
                try {
                  await _accountRepo.deleteMetalTransaction(
                    widget.account.id,
                    tx.id,
                  );
                  widget.onAccountUpdated();
                  await _loadDetails();
                } catch (e) {
                  if (mounted) {
                    MessageService.showError(
                      context: context,
                      message: e.toString(),
                    );
                  }
                }
              },
              child: Text(context.l10n.delete),
            ),
          ],
        ),
      );
    }
  }

  // ==========================================
  // EDIT CARD SETTINGS SHEET
  // ==========================================
  void _showEditSettingsSheet(
    BuildContext context,
    bool isDark,
    bool isAr,
    bool isIOS,
  ) {
    final d = _details!;
    final isGold = d.metalType.toLowerCase() == 'gold';
    final nameController = TextEditingController(text: d.accountName);
    IconData selectedIcon = widget.account.icon;
    String selectedCurrency = d.currency;
    bool excludeFromTotal = d.excludeFromTotal;
    bool autoUpdatePrice = !d.useManualSellingPrice;
    MetalQuotesModel? selectedQuotes = _metalQuotes;

    final karats = isGold
        ? ['24', '22', '21', '18']
        : ['999', '925', '900', '800'];

    String selectedKarat = isGold ? '24' : '925';
    if (d.karatBreakdown.isNotEmpty) {
      final active = d.karatBreakdown.firstWhere(
        (kb) => kb.weightGrams > 0,
        orElse: () => d.karatBreakdown.first,
      );
      selectedKarat = active.karat;
    }

    double getPriceForSelectedKarat(String karat) {
      if (selectedCurrency != d.currency) {
        if (selectedQuotes?.currency.toUpperCase() != selectedCurrency.toUpperCase()) {
          return 0;
        }
        final prices = isGold ? selectedQuotes!.goldByKarat : selectedQuotes!.silverByKarat;
        return prices[karat] ?? 0;
      }
      final p = _getPriceForKarat(karat, isGold);
      if (p != null && p > 0) return p;
      if (d.totalWeightGrams > 0 && d.currentEstimatedValue > 0) {
        return d.currentEstimatedValue / d.totalWeightGrams;
      }
      return 0.0;
    }

    final manualPriceController = TextEditingController(
      text: autoUpdatePrice ? '0' :
          (d.manualSellingPricePerGram?.toStringAsFixed(2) ?? '0'),
    );

    bool isSaving = false;

    // Palette matching user screenshots
    final sheetBg = isDark ? const Color(0xFF0F0F14) : const Color(0xFFF2F4F7);
    final cardBg = isDark ? const Color(0xFF1B1B22) : Colors.white;
    final cardBorder =
        isDark ? const Color(0xFF282834) : const Color(0xFFE5E7EB);
    final inputBg = isDark ? const Color(0xFF22222C) : const Color(0xFFFAFAFA);
    final inputBorder =
        isDark ? const Color(0xFF2F2F3D) : const Color(0xFFE5E7EB);
    final readOnlyBg =
        isDark ? const Color(0xFF22222C) : const Color(0xFFF3F4F6);
    final textColor = isDark ? Colors.white : const Color(0xFF111827);
    final mutedColor =
        isDark ? const Color(0xFF8E8E93) : const Color(0xFF6B7280);
    final hintColor =
        isDark ? const Color(0xFF6B7280) : const Color(0xFF9CA3AF);
    final goldThemeColor =
        isGold ? const Color(0xFFCCA028) : const Color(0xFF94A3B8);
    final switchActiveTrackColor =
        isDark ? Colors.white : const Color(0xFF111111);
    final switchThumbColor =
        isDark ? Colors.black : Colors.white;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.65),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (sheetCtx, setSheetState) {
            final currentKaratPrice = getPriceForSelectedKarat(selectedKarat);
            final double estimatedVal;
            if (autoUpdatePrice) {
              estimatedVal = d.totalWeightGrams * currentKaratPrice;
            } else {
              final manualP = double.tryParse(
                    manualPriceController.text.replaceAll(',', ''),
                  ) ??
                  0.0;
              estimatedVal = d.totalWeightGrams * manualP;
            }

            String getCurrencyDisplay(String code) {
              final flag = switch (code) {
                'EGP' => '🇪🇬',
                'USD' => '🇺🇸',
                'EUR' => '🇪🇺',
                'SAR' => '🇸🇦',
                'AED' => '🇦🇪',
                'KWD' => '🇰🇼',
                'GBP' => '🇬🇧',
                _ => '🌐',
              };
              final name = switch (code) {
                'EGP' => context.l10n.currencyEGP,
                'USD' => context.l10n.currencyUSD,
                'EUR' => context.l10n.currencyEUR,
                'SAR' => context.l10n.currencySAR,
                'AED' => context.l10n.currencyAED,
                'KWD' => context.l10n.currencyKWD,
                'GBP' => context.l10n.britishPound,
                _ => code,
              };
              return '$flag  $code · $name';
            }

            Future<void> onSave() async {
              final trimmedName = nameController.text.trim();
              if (trimmedName.isEmpty) {
                MessageService.showError(
                  context: sheetCtx,
                  message: context.l10n.pleaseEnterCardName,
                );
                return;
              }

              final parsedManual = double.tryParse(
                manualPriceController.text.replaceAll(',', ''),
              );

              if (!autoUpdatePrice && (parsedManual == null || parsedManual <= 0)) {
                MessageService.showError(
                  context: sheetCtx,
                  message: context.l10n.pleaseEnterValidSellingPrice,
                );
                return;
              }

              setSheetState(() => isSaving = true);
              HapticFeedback.mediumImpact();

              try {
                await _accountRepo.updateMetalSettings(
                  widget.account.id,
                  {
                    'name': trimmedName,
                    'iconCode': selectedIcon.codePoint,
                    'currency': selectedCurrency,
                    'excludeFromTotal': excludeFromTotal,
                    'useManualSellingPrice': !autoUpdatePrice,
                    if (!autoUpdatePrice && parsedManual != null)
                      'manualSellingPricePerGram': parsedManual,
                  },
                );
                if (ctx.mounted) {
                  Navigator.of(ctx).pop();
                }
                widget.onAccountUpdated();
                await _loadDetails();
                if (mounted) {
                  MessageService.showSuccess(
                    context: this.context,
                    message: this.context.l10n.changesSavedSuccessfully,
                  );
                }
              } catch (e) {
                setSheetState(() => isSaving = false);
                if (sheetCtx.mounted) {
                  MessageService.showError(
                    context: sheetCtx,
                    message: e.toString().replaceFirst('Exception: ', ''),
                  );
                }
              }
            }

            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(sheetCtx).size.height * 0.94,
              ),
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(sheetCtx).viewInsets.bottom + (isIOS ? 14 : 12),
                top: 12,
                left: 16,
                right: 16,
              ),
              decoration: BoxDecoration(
                color: sheetBg,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(isIOS ? 34 : 28),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.65 : 0.12),
                    blurRadius: 36,
                    offset: const Offset(0, -6),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Top Bar (Close button - Title - Save checkmark button)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Close button (GlassButton on iOS, Round button on Android)
                        if (Platform.isIOS)
                          GlassButton(
                            width: 44,
                            height: 44,
                            shape: const LiquidOval(),
                            useOwnLayer: true,
                            quality: GlassQuality.premium,
                            settings: isDark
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
                              Navigator.of(ctx).pop();
                            },
                            icon: Icon(
                              CupertinoIcons.xmark,
                              size: 22,
                              color: textColor,
                            ),
                          )
                        else
                          GestureDetector(
                            onTap: () => Navigator.of(ctx).pop(),
                            child: Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF22222A)
                                    : Colors.white,
                                shape: BoxShape.circle,
                                border: isDark
                                    ? null
                                    : Border.all(
                                        color: const Color(0xFFE5E7EB),
                                        width: 1,
                                      ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(
                                      alpha: isDark ? 0.35 : 0.05,
                                    ),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Icon(
                                isIOS
                                    ? CupertinoIcons.xmark
                                    : Icons.close_rounded,
                                size: isIOS ? 20 : 21,
                                color: textColor,
                              ),
                            ),
                          ),

                        // Center Title (Edit Gold / Edit Silver)
                        Text(
                          isGold
                              ? context.l10n.editGold
                              : context.l10n.editSilver,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                        ),

                        // Save checkmark button (GlassButton.custom on iOS, Solid Black/White on Android)
                        if (Platform.isIOS)
                          GlassButton.custom(
                            width: 44,
                            height: 44,
                            shape: const LiquidOval(),
                            useOwnLayer: true,
                            quality: GlassQuality.premium,
                            settings: isDark
                                ? LiquidGlassSettings.ios27Dark.copyWith(
                                    glassColor: const Color(0xE6FFFFFF),
                                    frostOpacity: 0.85,
                                  )
                                : LiquidGlassSettings.ios27Light.copyWith(
                                    glassColor: const Color(0xEB111111),
                                    frostOpacity: 0.90,
                                  ),
                            onTap: () {
                              if (isSaving) return;
                              HapticFeedback.selectionClick();
                              onSave();
                            },
                            child: Center(
                              child: isSaving
                                  ? SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: isDark
                                            ? const Color(0xFF111111)
                                            : Colors.white,
                                      ),
                                    )
                                  : Icon(
                                      CupertinoIcons.check_mark,
                                      size: 23,
                                      color: isDark
                                          ? const Color(0xFF111111)
                                          : Colors.white,
                                    ),
                            ),
                          )
                        else
                          GestureDetector(
                            onTap: isSaving ? null : onSave,
                            child: Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? Colors.white
                                    : const Color(0xFF111111),
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: (isDark
                                            ? Colors.white
                                            : Colors.black)
                                        .withValues(
                                            alpha: isDark ? 0.25 : 0.18),
                                    blurRadius: 10,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Center(
                                child: isSaving
                                    ? SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.2,
                                          color: isDark
                                              ? Colors.black
                                              : Colors.white,
                                        ),
                                      )
                                    : Icon(
                                        isIOS
                                            ? CupertinoIcons.check_mark
                                            : Icons.check_rounded,
                                        size: isIOS ? 21 : 22,
                                        color: isDark
                                            ? Colors.black
                                            : Colors.white,
                                      ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),

                    Flexible(
                      child: SingleChildScrollView(
                        physics: isIOS
                            ? const BouncingScrollPhysics()
                            : const ClampingScrollPhysics(),
                        child: Column(
                          children: [
                            // Big Center Golden/Silver Squircle Icon (Tappable)
                            GestureDetector(
                              onTap: () async {
                                final picked = await showAppIconPicker(
                                  sheetCtx,
                                  selectedIcon: selectedIcon,
                                  isDarkMode: isDark,
                                  isAr: isAr,
                                );
                                if (picked != null) {
                                  setSheetState(() => selectedIcon = picked);
                                }
                              },
                              child: Container(
                                width: 74,
                                height: 74,
                                margin: const EdgeInsets.only(bottom: 18),
                                decoration: BoxDecoration(
                                  color: goldThemeColor,
                                  borderRadius: BorderRadius.circular(22),
                                  boxShadow: [
                                    BoxShadow(
                                      color: goldThemeColor.withValues(
                                        alpha: 0.35,
                                      ),
                                      blurRadius: 16,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: Center(
                                  child: Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Colors.white.withValues(alpha: 0.22),
                                      border: Border.all(
                                        color: Colors.white.withValues(alpha: 0.40),
                                        width: 1.2,
                                      ),
                                    ),
                                    child: Icon(
                                      selectedIcon,
                                      size: 26,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ),

                            // Main Card (White Card with All Properties)
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: cardBg,
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(
                                  color: cardBorder,
                                  width: 0.8,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(
                                      alpha: isDark ? 0.35 : 0.05,
                                    ),
                                    blurRadius: 18,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // 1. Name *
                                  Text(
                                    context.l10n.name2,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: textColor,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Container(
                                    decoration: BoxDecoration(
                                      color: inputBg,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: inputBorder,
                                        width: 1.0,
                                      ),
                                    ),
                                    child: AppAdaptiveTextField(
                                      controller: nameController,
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: textColor,
                                      ),
                                      decoration: InputDecoration(
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 13,
                                        ),
                                        border: InputBorder.none,
                                        hintText: context.l10n.cardName,
                                        hintStyle: TextStyle(
                                          color: hintColor,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 18),

                                  // 2. Currency *
                                  Text(
                                    context.l10n.currency2,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: textColor,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  GestureDetector(
                                    onTap: () async {
                                      final picked = await _showMetalCurrencySheet(
                                        sheetCtx, selectedCurrency, isDark, isAr,
                                      );
                                      if (picked != null) {
                                        setSheetState(() {
                                          selectedCurrency = picked;
                                          selectedQuotes = null;
                                        });
                                        if (picked != d.currency) {
                                          try {
                                            final quotes = await _accountRepo.getMetalLiveQuotes(currency: picked);
                                            if (sheetCtx.mounted && selectedCurrency == picked) {
                                              setSheetState(() => selectedQuotes = quotes);
                                            }
                                          } catch (_) {
                                            // No price is shown in a different currency without a quote.
                                          }
                                        }
                                      }
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 14,
                                      ),
                                      decoration: BoxDecoration(
                                        color: inputBg,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: inputBorder,
                                          width: 1.0,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              getCurrencyDisplay(selectedCurrency),
                                              style: TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w700,
                                                color: textColor,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          Icon(
                                            isIOS
                                                ? CupertinoIcons.chevron_forward
                                                : Icons.chevron_right_rounded,
                                            size: 16,
                                            color: hintColor,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 18),

                                  // 3. Weight (grams)
                                  Text(
                                    context.l10n.weightGrams,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: textColor,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 14,
                                    ),
                                    decoration: BoxDecoration(
                                      color: readOnlyBg,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Text(
                                      '${d.totalWeightGrams.toStringAsFixed(d.totalWeightGrams.truncateToDouble() == d.totalWeightGrams ? 1 : 2)} ${context.l10n.g}',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: textColor,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    context.l10n.boughtMoreOrSoldSomeAdd,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: hintColor,
                                      height: 1.35,
                                    ),
                                  ),
                                  const SizedBox(height: 18),

                                  // 4. Karat (purity) *
                                  Text(
                                    context.l10n.karatPurity,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: textColor,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      for (int i = 0; i < karats.length; i++) ...[
                                        if (i > 0) const SizedBox(width: 8),
                                        Expanded(
                                          child: GestureDetector(
                                            onTap: () {
                                              HapticFeedback.selectionClick();
                                              setSheetState(() {
                                                selectedKarat = karats[i];
                                                final p = getPriceForSelectedKarat(
                                                    selectedKarat);
                                                if (autoUpdatePrice && p > 0) {
                                                  manualPriceController.text =
                                                      p.toStringAsFixed(2);
                                                }
                                              });
                                            },
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                vertical: 12,
                                              ),
                                              decoration: BoxDecoration(
                                                color: selectedKarat == karats[i]
                                                    ? goldThemeColor
                                                    : (isDark
                                                        ? const Color(0xFF262632)
                                                        : const Color(0xFFF0F1F4)),
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                              child: Center(
                                                child: Text(
                                                  isGold
                                                      ? '${karats[i]}K'
                                                      : karats[i],
                                                  style: TextStyle(
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w800,
                                                    color: selectedKarat ==
                                                            karats[i]
                                                        ? Colors.white
                                                        : (isDark
                                                            ? const Color(
                                                                0xFF9CA3AF)
                                                            : const Color(
                                                                0xFF4B5563)),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    isGold
                                        ? (context.l10n.v21k21IsTheMostCommon)
                                        : (context.l10n.v925SilverIsTheMostCommon),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: hintColor,
                                    ),
                                  ),
                                  const SizedBox(height: 18),

                                  // 5. Today's price per gram *
                                  Text(
                                    context.l10n.todaySPricePerGram,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: textColor,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  if (autoUpdatePrice)
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 14,
                                      ),
                                      decoration: BoxDecoration(
                                        color: readOnlyBg,
                                        borderRadius:
                                            BorderRadius.circular(14),
                                      ),
                                      child: Text(
                                        '$selectedCurrency ${MoneyFormatter.format(currentKaratPrice)}',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          color: textColor,
                                        ),
                                      ),
                                    )
                                  else
                                    Container(
                                      decoration: BoxDecoration(
                                        color: inputBg,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: inputBorder,
                                          width: 1.0,
                                        ),
                                      ),
                                      child: AppAdaptiveTextField(
                                        controller: manualPriceController,
                                        keyboardType: const TextInputType
                                            .numberWithOptions(decimal: true),
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          color: textColor,
                                        ),
                                        onChanged: (_) =>
                                            setSheetState(() {}),
                                        decoration: InputDecoration(
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 13,
                                          ),
                                          border: InputBorder.none,
                                          prefixText: '$selectedCurrency ',
                                          prefixStyle: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                            color: mutedColor,
                                          ),
                                        ),
                                      ),
                                    ),
                                  const SizedBox(height: 16),

                                  // 6. Update price automatically Card
                                  Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? const Color(0xFF22222C)
                                          : const Color(0xFFF7F8FA),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: isDark
                                            ? const Color(0xFF2F2F3D)
                                            : const Color(0xFFE5E7EB),
                                        width: 1,
                                      ),
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Padding(
                                          padding: const EdgeInsets.only(top: 2),
                                          child: Icon(
                                            isIOS
                                                ? CupertinoIcons
                                                    .arrow_2_circlepath
                                                : Icons.sync_rounded,
                                            size: 20,
                                            color: isDark
                                                ? Colors.white70
                                                : const Color(0xFF374151),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                context.l10n.updatePriceAutomatically,
                                                style: TextStyle(
                                                  fontSize: 14.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: textColor,
                                                ),
                                              ),
                                              const SizedBox(height: 3),
                                              Text(
                                                context.l10n.usesTheLiveMarketPriceAnd,
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  color: mutedColor,
                                                  height: 1.3,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        isIOS
                                            ? CupertinoSwitch(
                                                activeTrackColor:
                                                    switchActiveTrackColor,
                                                thumbColor: isDark
                                                    ? (autoUpdatePrice
                                                        ? switchThumbColor
                                                        : Colors.white)
                                                    : Colors.white,
                                                value: autoUpdatePrice,
                                                onChanged: (val) {
                                                  HapticFeedback
                                                      .selectionClick();
                                                  setSheetState(() {
                                                    autoUpdatePrice = val;
                                                    if (!val) {
                                                      manualPriceController.text = '0';
                                                    }
                                                  });
                                                },
                                              )
                                            : Switch.adaptive(
                                                activeTrackColor:
                                                    switchActiveTrackColor,
                                                activeThumbColor: switchThumbColor,
                                                value: autoUpdatePrice,
                                                onChanged: (val) {
                                                  HapticFeedback
                                                      .selectionClick();
                                                  setSheetState(() {
                                                    autoUpdatePrice = val;
                                                    if (!val) {
                                                      manualPriceController.text = '0';
                                                    }
                                                  });
                                                },
                                              ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 16),

                                  // 7. Estimated value Card (Cream / Gold tint)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 16,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? const Color(0xFF282216)
                                          : const Color(0xFFFFFDF5),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: isDark
                                            ? const Color(0xFF4A3B18)
                                            : const Color(0xFFF4E8C1),
                                        width: 1,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          context.l10n.estimatedValue,
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                            color: textColor,
                                          ),
                                        ),
                                        Text(
                                          '$selectedCurrency ${MoneyFormatter.format(estimatedVal)}',
                                          style: TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w800,
                                            color: isGold
                                                ? (isDark
                                                    ? const Color(0xFFFBBF24)
                                                    : const Color(0xFFB45309))
                                                : textColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),

                            // Card 2 (Hide from totals)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),
                              decoration: BoxDecoration(
                                color: cardBg,
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(color: cardBorder, width: 1.2),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(
                                      alpha: isDark ? 0.25 : 0.04,
                                    ),
                                    blurRadius: 10,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    isIOS
                                        ? CupertinoIcons.eye_slash
                                        : Icons.visibility_off_outlined,
                                    size: 20,
                                    color: textColor,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          context.l10n.hideFromTotals,
                                          style: TextStyle(
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w700,
                                            color: textColor,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          context.l10n.excludeThisFromNetWorth,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: hintColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  isIOS
                                      ? CupertinoSwitch(
                                          activeTrackColor:
                                              switchActiveTrackColor,
                                          thumbColor: isDark
                                              ? (excludeFromTotal
                                                  ? switchThumbColor
                                                  : Colors.white)
                                              : Colors.white,
                                          value: excludeFromTotal,
                                          onChanged: (val) {
                                            HapticFeedback.selectionClick();
                                            setSheetState(
                                                () => excludeFromTotal = val);
                                          },
                                        )
                                      : Switch.adaptive(
                                          activeTrackColor:
                                              switchActiveTrackColor,
                                          activeThumbColor: switchThumbColor,
                                          value: excludeFromTotal,
                                          onChanged: (val) {
                                            HapticFeedback.selectionClick();
                                            setSheetState(
                                                () => excludeFromTotal = val);
                                          },
                                        ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),

                            // Delete button (Centered red text)
                            Center(
                              child: GestureDetector(
                                onTap: () {
                                  _confirmDeleteAccount(
                                    isAr,
                                    isIOS,
                                    editSheetContext: ctx,
                                  );
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                    horizontal: 16,
                                  ),
                                  child: Text(
                                    isGold
                                        ? context.l10n.deleteGold
                                        : context.l10n.deleteSilver,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: isDark
                                          ? const Color(0xFFF87171)
                                          : const Color(0xFFDC2626),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );

          },
        );
      },
    );
  }
  Future<String?> _showMetalCurrencySheet(
    BuildContext context, String selectedCurrency, bool isDark, bool isAr,
  ) async {
    final search = TextEditingController();
    var query = '';
    final background = isDark
        ? (Platform.isIOS ? const Color(0xFF16161A) : const Color(0xFF121214))
        : Colors.white;
    final foreground = isDark ? Colors.white : const Color(0xFF18181B);
    final muted = isDark ? const Color(0xFFA1A1AA) : const Color(0xFF71717A);

    Widget buildSheet(BuildContext sheetContext) => StatefulBuilder(
      builder: (ctx, refresh) {
        final matches = kAllCurrencies.where((c) => c.matches(query)).toList();
        return Material(
          color: background,
          child: Column(children: [
            const SizedBox(height: 28),
            Text(context.l10n.selectCurrency2,
                style: TextStyle(color: foreground, fontSize: 18,
                    fontWeight: FontWeight.w700)),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 12),
              child: AppAdaptiveSearchField(
                controller: search,
                autofocus: true,
                onChanged: (value) => refresh(() => query = value),
                placeholder: context.l10n.searchCurrencies,
              ),
            ),
            Expanded(child: ListView.builder(
              controller: Platform.isIOS ? ScrollControllerProvider.of(ctx)?.controller : null,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(18, 0, 18, MediaQuery.paddingOf(ctx).bottom + 18),
              itemCount: matches.length,
              itemBuilder: (_, index) {
                final currency = matches[index];
                final selected = currency.code == selectedCurrency;
                return Column(
                  children: [
                    InkWell(
                      onTap: () => Navigator.of(ctx).pop(currency.code),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        child: Row(children: [
                          Text(currency.flag, style: const TextStyle(fontSize: 23)),
                          const SizedBox(width: 12),
                          Expanded(child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(currency.code, style: TextStyle(color: foreground,
                                  fontSize: 15, fontWeight: FontWeight.w700)),
                              Text(isAr ? currency.nameAr : currency.nameEn,
                                  style: TextStyle(color: muted, fontSize: 12)),
                            ],
                          )),
                          if (selected) Icon(CupertinoIcons.check_mark,
                              color: foreground, size: 19),
                        ]),
                      ),
                    ),
                    if (index < matches.length - 1)
                      Divider(
                        height: 0.5,
                        thickness: 0.5,
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : Colors.black.withValues(alpha: 0.08),
                      ),
                  ],
                );
              },
            )),
          ]),
        );
      },
    );

    try {
      if (!Platform.isIOS) {
        return await showModalBottomSheet<String>(
          context: context,
          isScrollControlled: true,
          backgroundColor: background,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          builder: (ctx) => SizedBox(
            height: MediaQuery.sizeOf(ctx).height * 0.72,
            child: buildSheet(ctx),
          ),
        );
      }
      return await GlassModalSheet.present<String>(
        context: context,
        halfSize: 0.65,
        fullSize: 0.90,
        initialState: GlassSheetState.half,
        showDragIndicator: true,
        platformViewBackdrop: false,
        settings: LiquidGlassSettings(
          thickness: 0, blur: 0, glassColor: background,
          chromaticAberration: 0, lightIntensity: 0,
          ambientStrength: 0, fresnelStrength: 0,
          refractiveIndex: 1, glowIntensity: 0, shadowElevation: 0,
        ),
        builder: buildSheet,
      );
    } finally {
      search.dispose();
    }
  }

  void _confirmDeleteAccount(
    bool isAr,
    bool isIOS, {
    BuildContext? editSheetContext,
  }) {
    final isGold = widget.account.type.toLowerCase() == 'gold';
    final deleteTitle = isGold
        ? context.l10n.deleteGoldQuestion
        : context.l10n.deleteSilverQuestion;
    final deleteMessage = context.l10n.areYouSureYouWantTo;
    final deleteActionLabel = isGold
        ? context.l10n.deleteGold
        : context.l10n.deleteSilver;

    Future<void> performDelete() async {
      try {
        await _accountRepo.deleteAccount(widget.account.id);
        if (editSheetContext != null && editSheetContext.mounted) {
          Navigator.of(editSheetContext).pop();
        }
        if (mounted) {
          Navigator.of(context).pop();
          widget.onAccountDeleted();
        }
      } catch (e) {
        if (mounted) {
          MessageService.showError(
            context: context,
            message: e.toString(),
          );
        }
      }
    }

    final dialogContext =
        (editSheetContext != null && editSheetContext.mounted)
            ? editSheetContext
            : context;

    if (isIOS) {
      NeoAlertDialog.show(
        context: dialogContext,
        title: deleteTitle,
        message: deleteMessage,
        actions: [
          NeoDialogAction(
            title: context.l10n.cancel,
            role: NeoDialogActionRole.cancel,
            onPressed: () {},
          ),
          NeoDialogAction(
            title: deleteActionLabel,
            role: NeoDialogActionRole.destructive,
            onPressed: () {
              performDelete();
            },
          ),
        ],
      );
    } else {
      showDialog(
        context: dialogContext,
        builder: (ctx) => AlertDialog(
          title: Text(deleteTitle),
          content: Text(deleteMessage),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(context.l10n.cancel),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red[600],
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                Navigator.of(ctx).pop();
                await performDelete();
              },
              child: Text(context.l10n.confirmDelete),
            ),
          ],
        ),
      );
    }
  }
}

// ==========================================
// RECORDED METAL VALUATION SPARKLINE
// ==========================================
class _MetalSparklinePainter extends CustomPainter {
  final Color lineColor;
  final bool isDark;
  final List<MetalValuationPoint> points;

  const _MetalSparklinePainter({
    required this.lineColor,
    required this.isDark,
    required this.points,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final firstTime = points.first.recordedAt.millisecondsSinceEpoch;
    final lastTime = points.last.recordedAt.millisecondsSinceEpoch;
    final minValue = points.map((p) => p.value).reduce((a, b) => a < b ? a : b);
    final maxValue = points.map((p) => p.value).reduce((a, b) => a > b ? a : b);
    final timeSpan = (lastTime - firstTime).toDouble();
    final valueSpan = maxValue - minValue;
    final offsets = points.map((point) {
      final x = timeSpan == 0 ? size.width / 2
          : 8 + (point.recordedAt.millisecondsSinceEpoch - firstTime) / timeSpan * (size.width - 16);
      final y = valueSpan == 0 ? size.height / 2
          : size.height * (0.84 - (point.value - minValue) / valueSpan * 0.68);
      return Offset(x, y);
    }).toList();
    final path = Path()..moveTo(offsets.first.dx, offsets.first.dy);
    for (final point in offsets.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }

    // Fill beneath recorded values.
    final fillPath = Path.from(path)
      ..lineTo(offsets.last.dx, size.height)
      ..lineTo(offsets.first.dx, size.height)
      ..close();

    final fillGradient = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        lineColor.withValues(alpha: isDark ? 0.22 : 0.14),
        lineColor.withValues(alpha: 0.0),
      ],
      stops: const [0.0, 1.0],
    );

    final fillPaint = Paint()
      ..shader = fillGradient.createShader(Offset.zero & size)
      ..style = PaintingStyle.fill;

    canvas.drawPath(fillPath, fillPaint);

    // Draw the recorded values in time order.
    final strokePaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(path, strokePaint);
    canvas.drawCircle(offsets.last, 3.5, Paint()..color = lineColor);
  }

  @override
  bool shouldRepaint(covariant _MetalSparklinePainter oldDelegate) =>
      oldDelegate.lineColor != lineColor ||
      oldDelegate.isDark != isDark ||
      oldDelegate.points != points;
}
