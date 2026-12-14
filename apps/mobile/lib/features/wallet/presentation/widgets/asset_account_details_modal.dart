import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:my_wallet/core/data/request_coordinator.dart';
import 'package:my_wallet/core/data/resource_state.dart';
import 'package:my_wallet/core/services/wallet_cache_service.dart';
import 'package:my_wallet/core/services/wallet_data_sync_service.dart';
import 'package:my_wallet/core/widgets/app_adaptive_text_field.dart';
import 'package:my_wallet/core/extensions/context_extensions.dart';
import 'package:flutter/services.dart';
import 'package:neo_cupertino/neo_cupertino.dart';
import 'package:intl/intl.dart';
import 'package:my_wallet/core/constants/currency_constants.dart';
import 'package:my_wallet/core/services/message_service.dart';
import 'package:my_wallet/core/utils/money_formatter.dart';
import 'package:my_wallet/core/widgets/app_icon_picker_modal.dart';
import 'package:my_wallet/core/widgets/app_progress_indicator.dart';
import 'package:my_wallet/features/wallet/data/models/asset_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/account_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/home_tab.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';

Future<T?> _presentDirectValuationGlassSheet<T>({
  required BuildContext context,
  required bool isDark,
  required double halfSize,
  required double fullSize,
  required GlassSheetState initialState,
  required WidgetBuilder builder,
}) {
  final surface = isDark ? const Color(0xFF16161A) : const Color(0xFFF7F8F8);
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
  return GlassModalSheet.show<T>(
    context: context,
    useRootNavigator: true,
    platformViewBackdrop: false,
    halfSize: halfSize,
    fullSize: fullSize,
    initialState: initialState,
    topBorderRadius: 38,
    fullTopBorderRadius: 38,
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
    settings: glassSettings,
    halfSettings: glassSettings,
    fullSettings: glassSettings,
    builder: (sheetContext) => Material(
      type: MaterialType.transparency,
      child: DefaultTextStyle(
        style: Theme.of(
          sheetContext,
        ).textTheme.bodyMedium!.copyWith(decoration: TextDecoration.none),
        child: builder(sheetContext),
      ),
    ),
  );
}

class AssetAccountDetailsModal extends StatefulWidget {
  final AccountItem account;
  final List<AccountItem> availableFinancialAccounts;
  final VoidCallback onAccountUpdated;
  final VoidCallback onAccountDeleted;
  final String? initialAction;
  final GlassModalSheetController? sheetController;

  const AssetAccountDetailsModal({
    super.key,
    required this.account,
    required this.availableFinancialAccounts,
    this.initialAction,
    this.sheetController,
    required this.onAccountUpdated,
    required this.onAccountDeleted,
  });

  static Future<void> showValuationSheet(
    BuildContext context, {
    required AccountItem account,
    double? currentValue,
    required Future<void> Function() onAccountUpdated,
  }) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final accountRepository = AccountRepository();
    final currentAccount = account;
    final currentVal = currentValue ?? currentAccount.balance;
    final currency = currentAccount.currency;
    final controller = TextEditingController();
    final numberFormat = NumberFormat('#,##0.##', 'en_US');
    final formattedCurrentVal = '${numberFormat.format(currentVal)} $currency';

    String categoryLabelFor(String? propCat) {
      switch (propCat?.toLowerCase()) {
        case 'car':
          return context.l10n.car;
        case 'apartment':
          return context.l10n.apartment;
        case 'business':
          return context.l10n.business;
        case 'fund':
          return context.l10n.moneyMarketFund;
        default:
          return context.l10n.assetLabel;
      }
    }

    bool isSubmitting = false;

    Future<void> submitUpdate(
      BuildContext sheetCtx,
      StateSetter setDialogState,
    ) async {
      if (isSubmitting) return;
      final amount = double.tryParse(
        controller.text.trim().replaceAll(',', ''),
      );
      if (amount == null || amount < 0) {
        MessageService.showError(
          context: context,
          message: context.l10n.pleaseEnterValidAmount,
        );
        return;
      }
      setDialogState(() => isSubmitting = true);
      try {
        await accountRepository.addAssetTransaction(account.id, {
          'type': 'Valuation',
          'amount': amount,
          'transactionDate': DateTime.now().toIso8601String(),
          'title': context.l10n.assetValuationUpdate,
          'notes': null,
        });
        await onAccountUpdated();
        if (sheetCtx.mounted) {
          Navigator.pop(sheetCtx);
        }
        if (context.mounted) {
          MessageService.showSuccess(
            context: context,
            message: context.l10n.valuationUpdatedSuccessfully,
          );
        }
      } catch (e) {
        if (sheetCtx.mounted) {
          setDialogState(() => isSubmitting = false);
        }
        if (context.mounted) {
          MessageService.showError(context: context, message: e.toString());
        }
      }
    }

    Widget buildSheetContent(BuildContext ctx, {required bool isIosSheet}) {
      return StatefulBuilder(
        builder: (innerCtx, setDialogState) {
          final parsed = double.tryParse(
            controller.text.trim().replaceAll(',', ''),
          );
          final isValidInput = parsed != null && parsed >= 0;
          final diff = parsed != null ? (parsed - currentVal) : 0.0;
          final pct = (currentVal > 0 && parsed != null)
              ? (diff / currentVal) * 100
              : 0.0;
          final hasDiff = parsed != null && diff.abs() >= 0.01;
          final isGain = diff > 0;
          final mutedColor = isDark
              ? const Color(0xFF8E8E93)
              : const Color(0xFF71717A);
          final dividerColor = isDark
              ? const Color(0xFF27272A)
              : const Color(0xFFE5E7EB);
          final infoColor = !hasDiff
              ? mutedColor
              : (isGain
                    ? (isDark
                          ? const Color(0xFF10B981)
                          : const Color(0xFF059669))
                    : const Color(0xFFEF4444));
          final changeDisplay = hasDiff
              ? '${isGain ? '+' : '-'}${numberFormat.format(diff.abs())} $currency'
              : '0 $currency';
          final pctPillText = (hasDiff && currentVal > 0)
              ? '${isGain ? '+' : '-'}${pct.abs().toStringAsFixed(1)}%'
              : null;
          final catBreadcrumb =
              '${categoryLabelFor(currentAccount.propertyCategory)} / ${currentAccount.name}'
                  .toUpperCase();
          final todayLabel = DateFormat(
            'd MMM yyyy',
            isAr ? 'ar' : 'en',
          ).format(DateTime.now());

          final body = Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isIosSheet)
                Padding(
                  padding: const EdgeInsets.only(top: 6, bottom: 18),
                  child: Row(
                    children: [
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
                          Navigator.pop(ctx);
                        },
                        icon: Icon(
                          CupertinoIcons.xmark,
                          size: 20,
                          color: isDark
                              ? Colors.white
                              : const Color(0xFF18181B),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          context.l10n.recordValue,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: isDark ? Colors.white : Colors.black,
                          ),
                        ),
                      ),
                      const SizedBox(width: 44),
                    ],
                  ),
                )
              else ...[
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : Colors.black12,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Text(
                  context.l10n.recordValue,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : Colors.black,
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // 1. Asset Context Breadcrumb & Current Value Row (Design 01)
              Text(
                catBreadcrumb,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.6,
                  color: mutedColor,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.l10n.currentValue,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: mutedColor,
                      ),
                    ),
                  ),
                  Text(
                    formattedCurrentVal,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : const Color(0xFF111111),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Divider(height: 1, color: dividerColor),
              const SizedBox(height: 22),

              // 2. Prompt Title & Subtitle
              Text(
                context.l10n.whatIsItWorthNow,
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : const Color(0xFF111111),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                context.l10n.enterValueToday,
                style: TextStyle(fontSize: 13, color: mutedColor),
              ),
              const SizedBox(height: 22),

              // 3. Full-Width Underline Numeric Input (NO Box)
              Directionality(
                textDirection: ui.TextDirection.ltr,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      currency,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: mutedColor,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: controller,
                        autofocus: true,
                        cursorColor: const Color(0xFF10B981),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: const [MoneyInputFormatter()],
                        onChanged: (_) => setDialogState(() {}),
                        style: TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                          color: isDark
                              ? Colors.white
                              : const Color(0xFF111111),
                        ),
                        decoration: InputDecoration(
                          filled: false,
                          fillColor: Colors.transparent,
                          hintText: '0',
                          hintStyle: TextStyle(
                            fontSize: 34,
                            color: isDark ? Colors.grey[700] : Colors.grey[350],
                            fontWeight: FontWeight.w800,
                          ),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          errorBorder: InputBorder.none,
                          disabledBorder: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                height: 1.2,
                margin: const EdgeInsets.only(top: 8, bottom: 20),
                color: isDark ? Colors.white : const Color(0xFF111111),
              ),

              // 4. Change From Current Value Section
              Text(
                context.l10n.changeFromCurrentValue,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  color: mutedColor,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Directionality(
                      textDirection: ui.TextDirection.ltr,
                      child: Align(
                        alignment: isAr
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Text(
                          changeDisplay,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: infoColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (pctPillText != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF1F2128)
                            : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Directionality(
                        textDirection: ui.TextDirection.ltr,
                        child: Text(
                          pctPillText,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: infoColor,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                context.l10n.asOfDate(todayLabel),
                style: TextStyle(fontSize: 11.5, color: mutedColor),
              ),
              const SizedBox(height: 26),

              // 5. Primary CTA Button ("Record value") + Footer Caption
              SizedBox(
                height: 52,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: (isValidInput || isSubmitting)
                        ? (isDark ? Colors.white : const Color(0xFF111111))
                        : (isDark
                              ? Colors.white.withValues(alpha: 0.14)
                              : const Color(0xFFE2E8F0)),
                    foregroundColor: (isValidInput || isSubmitting)
                        ? (isDark ? const Color(0xFF111111) : Colors.white)
                        : (isDark
                              ? Colors.white.withValues(alpha: 0.45)
                              : const Color(0xFF94A3B8)),
                    disabledBackgroundColor: isSubmitting
                        ? (isDark ? Colors.white : const Color(0xFF111111))
                        : null,
                    disabledForegroundColor: isSubmitting
                        ? (isDark ? const Color(0xFF111111) : Colors.white)
                        : null,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(26),
                    ),
                    elevation: 0,
                  ),
                  onPressed: (isValidInput && !isSubmitting)
                      ? () {
                          HapticFeedback.mediumImpact();
                          submitUpdate(ctx, setDialogState);
                        }
                      : null,
                  child: isSubmitting
                      ? AppProgressIndicator.small(
                          strokeWidth: 2.2,
                          color: isDark
                              ? const Color(0xFF111111)
                              : Colors.white,
                        )
                      : Text(
                          context.l10n.recordValue,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15.5,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                context.l10n.updatesAssetNotCashBalance,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: mutedColor),
              ),
            ],
          );

          if (isIosSheet) {
            final bottomInset = MediaQueryData.fromView(
              View.of(context),
            ).padding.bottom;
            final kb = MediaQuery.of(ctx).viewInsets.bottom;
            return ListView(
              controller: ScrollControllerProvider.of(ctx)?.controller,
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              padding: EdgeInsets.fromLTRB(
                18,
                4,
                18,
                (kb > 0 ? kb : bottomInset) + 20,
              ),
              children: [body],
            );
          }

          final sheetBg = isDark ? const Color(0xFF1B1B22) : Colors.white;
          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
              decoration: BoxDecoration(
                color: sheetBg,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
              ),
              child: SafeArea(child: body),
            ),
          );
        },
      );
    }

    if (Platform.isIOS) {
      await _presentDirectValuationGlassSheet<void>(
        context: context,
        isDark: isDark,
        halfSize: 0.72,
        fullSize: 0.85,
        initialState: GlassSheetState.half,
        builder: (ctx) => buildSheetContent(ctx, isIosSheet: true),
      );
    } else {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) => buildSheetContent(ctx, isIosSheet: false),
      );
    }
  }

  /// Direct Top up (AddCapital) / Withdraw (WithdrawCapital) sheet for
  /// Car, Apartment, Business, and Something else you own — uses the exact
  /// same unified Add Transaction sheet experience.
  static Future<void> showCapitalSheet(
    BuildContext context, {
    required AccountItem account,
    required List<AccountItem> availableFinancialAccounts,
    required bool isTopUp,
    bool showModePicker = true,
    double? recoverableCapital,
    Future<double?> Function(String from, String to)? fetchExchangeRate,
    required Future<void> Function() onAccountUpdated,
  }) async {
    if (account.isArchived) return;
    final accountRepository = AccountRepository();
    final isAr = Localizations.localeOf(context).languageCode == 'ar';

    await HomeTab.showAssetCapitalSheet(
      context,
      assetAccount: account,
      availableFinancialAccounts: availableFinancialAccounts,
      currency: account.currency,
      initialIsTopUp: isTopUp,
      recoverableCapital: recoverableCapital,
      fetchExchangeRate: fetchExchangeRate ?? accountRepository.getExchangeRate,
      onSubmit:
          ({
            required bool isTopUp,
            required double amount,
            required String title,
            required String note,
            required DateTime date,
            required String? financialAccountId,
            required double? exchangeRate,
            double? newAssetValue,
          }) async {
            await accountRepository.addAssetTransaction(account.id, {
              'type': isTopUp ? 'AddCapital' : 'WithdrawCapital',
              'amount': amount,
              'transactionDate': date.toIso8601String(),
              'title': title.isNotEmpty
                  ? title
                  : (isTopUp
                        ? (isAr ? 'إيداع رأس مال' : 'Top up')
                        : (isAr ? 'سحب رأس مال' : 'Withdraw')),
              'notes': note.isNotEmpty ? note : null,
              'financialAccountId': financialAccountId != null
                  ? int.tryParse(financialAccountId)
                  : null,
              if (exchangeRate != null && exchangeRate > 0)
                'exchangeRate': exchangeRate,
              if (newAssetValue != null) 'newAssetValue': newAssetValue,
            });
            await onAccountUpdated();
            if (context.mounted) {
              MessageService.showSuccess(
                context: context,
                message: isTopUp
                    ? (isAr
                          ? 'تم إيداع رأس المال بنجاح'
                          : 'Capital added successfully')
                    : (isAr
                          ? 'تم سحب رأس المال بنجاح'
                          : 'Capital withdrawn successfully'),
              );
            }
          },
    );
  }

  static Future<void> showSellAssetSheet(
    BuildContext context, {
    required AccountItem account,
    required List<AccountItem> availableFinancialAccounts,
    double? purchaseBasis,
    bool hasReliableCostBasis = false,
    double? currentValue,
    DateTime? lastTransactionDate,
    Future<double?> Function(String from, String to)? fetchExchangeRate,
    required Future<void> Function() onAccountUpdated,
  }) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final accountRepository = AccountRepository();
    final currentAccount = account;
    final activeWallets = availableFinancialAccounts
        .where((a) => a.isLiquidPaymentAccount)
        .toList();
    final bool canComputePnl =
        hasReliableCostBasis && purchaseBasis != null && purchaseBasis > 0;
    final currencySymbol = getCurrencySymbol(
      currentAccount.currency,
      isAr: isAr,
    );
    final controller = TextEditingController();
    final rateController = TextEditingController(text: '1');
    final numberFormat = NumberFormat('#,##0.##', 'en_US');
    final basisDisplayVal = canComputePnl
        ? purchaseBasis
        : (currentValue ?? currentAccount.balance);
    final formattedBasis = isAr
        ? '${numberFormat.format(basisDisplayVal)} $currencySymbol'
        : '$currencySymbol ${numberFormat.format(basisDisplayVal)}';
    final now = DateTime.now();
    final todayDay = DateTime(now.year, now.month, now.day);
    final minDate = lastTransactionDate != null
        ? DateTime(
            lastTransactionDate.toLocal().year,
            lastTransactionDate.toLocal().month,
            lastTransactionDate.toLocal().day,
          )
        : DateTime(2000);
    DateTime selectedDate = todayDay.isBefore(minDate) ? minDate : now;
    String? selectedFinancialAccId = activeWallets.isNotEmpty
        ? activeWallets
              .firstWhere((a) => a.isMain, orElse: () => activeWallets.first)
              .id
        : null;

    double? fetchedFxRate = 1.0;
    bool isLoadingFx = false;
    bool fxFetchFailed = false;
    bool didInitFx = false;

    String categoryLabelFor(String? propCat) {
      switch (propCat?.toLowerCase()) {
        case 'car':
          return context.l10n.car;
        case 'apartment':
          return context.l10n.apartment;
        case 'business':
          return context.l10n.business;
        case 'fund':
          return context.l10n.moneyMarketFund;
        default:
          return context.l10n.assetLabel;
      }
    }

    var isSubmitting = false;

    Future<void> syncFxForWallet(
      String? walletId,
      StateSetter setDialogState,
    ) async {
      final wallet = activeWallets.where((a) => a.id == walletId).firstOrNull;
      if (wallet == null) return;
      final fromCurr = currentAccount.currency.trim().toUpperCase();
      final toCurr = wallet.currency.trim().toUpperCase();
      if (fromCurr == toCurr) {
        setDialogState(() {
          fetchedFxRate = 1.0;
          isLoadingFx = false;
          fxFetchFailed = false;
          rateController.text = '1';
        });
        return;
      }

      setDialogState(() {
        isLoadingFx = true;
        fxFetchFailed = false;
        fetchedFxRate = null;
        rateController.text = '';
      });
      try {
        final fetcher = fetchExchangeRate ?? accountRepository.getExchangeRate;
        final rate = await fetcher(fromCurr, toCurr);
        setDialogState(() {
          isLoadingFx = false;
          if (rate != null && rate > 0) {
            fetchedFxRate = rate;
            fxFetchFailed = false;
            rateController.text = rate
                .toStringAsFixed(4)
                .replaceFirst(RegExp(r'\.?0+$'), '');
          } else {
            fetchedFxRate = null;
            fxFetchFailed = true;
          }
        });
      } catch (_) {
        setDialogState(() {
          isLoadingFx = false;
          fetchedFxRate = null;
          fxFetchFailed = true;
        });
      }
    }

    Future<void> submitSale(
      BuildContext sheetCtx,
      StateSetter setDialogState, {
      required double? exchangeRate,
    }) async {
      final raw = controller.text.trim().replaceAll(',', '');
      final amount = double.tryParse(raw);
      if (amount == null || amount <= 0 || isSubmitting) return;

      setDialogState(() => isSubmitting = true);
      try {
        await accountRepository.addAssetTransaction(currentAccount.id, {
          'type': 'Sell',
          'amount': amount,
          'transactionDate': selectedDate.toIso8601String(),
          'title': context.l10n.assetSale,
          'notes': null,
          'financialAccountId': selectedFinancialAccId != null
              ? int.tryParse(selectedFinancialAccId!)
              : null,
          if (exchangeRate != null && exchangeRate > 0)
            'exchangeRate': exchangeRate,
        });
        await onAccountUpdated();
        if (sheetCtx.mounted) {
          Navigator.pop(sheetCtx);
        }
        if (context.mounted) {
          MessageService.showSuccess(
            context: context,
            message: context.l10n.assetSoldSuccessfully,
          );
        }
      } catch (e) {
        if (sheetCtx.mounted) {
          setDialogState(() => isSubmitting = false);
        }
        if (context.mounted) {
          MessageService.showError(context: context, message: e.toString());
        }
      }
    }

    Widget buildSheetContent(BuildContext ctx, {required bool isIosSheet}) {
      return StatefulBuilder(
        builder: (innerCtx, setDialogState) {
          if (!didInitFx) {
            didInitFx = true;
            final initWallet = activeWallets
                .where((a) => a.id == selectedFinancialAccId)
                .firstOrNull;
            if (initWallet != null &&
                initWallet.currency.trim().toUpperCase() !=
                    currentAccount.currency.trim().toUpperCase()) {
              Future.microtask(
                () => syncFxForWallet(selectedFinancialAccId, setDialogState),
              );
            }
          }

          final parsed = double.tryParse(
            controller.text.trim().replaceAll(',', ''),
          );
          final isValidInput = parsed != null && parsed > 0;
          final diff = (canComputePnl && parsed != null)
              ? (parsed - purchaseBasis)
              : 0.0;
          final pct = (canComputePnl && purchaseBasis > 0 && parsed != null)
              ? (diff / purchaseBasis) * 100
              : 0.0;
          final hasDiff = canComputePnl && parsed != null && diff.abs() >= 0.01;
          final isGain = diff > 0;
          final mutedColor = isDark
              ? const Color(0xFF8E8E93)
              : const Color(0xFF71717A);
          final dividerColor = isDark
              ? const Color(0xFF27272A)
              : const Color(0xFFE5E7EB);
          final positiveGreen = isDark
              ? const Color(0xFF10B981)
              : const Color(0xFF059669);
          final infoColor = !hasDiff
              ? mutedColor
              : (isGain ? positiveGreen : const Color(0xFFEF4444));
          final changeDisplay = hasDiff
              ? '${isGain ? '+' : '-'}${isAr ? '${numberFormat.format(diff.abs())} $currencySymbol' : '$currencySymbol ${numberFormat.format(diff.abs())}'}'
              : (isAr ? '0 $currencySymbol' : '$currencySymbol 0');
          final pctPillText = (hasDiff && purchaseBasis > 0)
              ? '${isGain ? '+' : '-'}${pct.abs().toStringAsFixed(1)}%'
              : null;
          final catBreadcrumb =
              '${categoryLabelFor(currentAccount.propertyCategory)} / ${currentAccount.name} · ${currentAccount.currency}'
                  .toUpperCase();
          final selectedWallet = activeWallets.isNotEmpty
              ? activeWallets.firstWhere(
                  (a) => a.id == selectedFinancialAccId,
                  orElse: () => activeWallets.first,
                )
              : null;
          final bool needsFxConversion =
              selectedWallet != null &&
              selectedWallet.currency.trim().toUpperCase() !=
                  currentAccount.currency.trim().toUpperCase();
          final double? effectiveRate = !needsFxConversion
              ? 1.0
              : (double.tryParse(
                      rateController.text.trim().replaceAll(',', ''),
                    ) ??
                    fetchedFxRate);
          final double? proceedsAmount =
              (isValidInput &&
                  selectedWallet != null &&
                  effectiveRate != null &&
                  effectiveRate > 0)
              ? double.parse((parsed * effectiveRate).toStringAsFixed(2))
              : null;
          final walletCurrencySym = selectedWallet != null
              ? getCurrencySymbol(selectedWallet.currency, isAr: isAr)
              : currencySymbol;
          final formattedProceeds = proceedsAmount != null
              ? (isAr
                    ? '${numberFormat.format(proceedsAmount)} $walletCurrencySym'
                    : '$walletCurrencySym ${numberFormat.format(proceedsAmount)}')
              : '—';
          final bool canSubmit =
              isValidInput &&
              !isSubmitting &&
              selectedWallet != null &&
              !isLoadingFx &&
              proceedsAmount != null;

          Future<void> confirmAndSubmitSale() async {
            if (!canSubmit) return;
            final saleAmount = parsed;
            if (saleAmount <= 0) return;
            FocusScope.of(ctx).unfocus();
            final formattedSalePrice = isAr
                ? '${numberFormat.format(saleAmount)} $currencySymbol'
                : '$currencySymbol ${numberFormat.format(saleAmount)}';
            final confirmMsg = ctx.l10n.confirmSellMessage(
              currentAccount.name,
              formattedSalePrice,
              formattedProceeds,
              selectedWallet.name,
            );

            var confirmed = false;
            if (Platform.isIOS) {
              await NeoAlertDialog.show(
                context: ctx,
                title: ctx.l10n.confirmSellTitle,
                message: confirmMsg,
                actions: [
                  NeoDialogAction(
                    title: ctx.l10n.cancel,
                    role: NeoDialogActionRole.cancel,
                    onPressed: () {},
                  ),
                  NeoDialogAction(
                    title: ctx.l10n.sellAction,
                    role: NeoDialogActionRole.destructive,
                    onPressed: () {
                      confirmed = true;
                    },
                  ),
                ],
              );
            } else {
              final dialogRes = await showDialog<bool>(
                context: ctx,
                builder: (dlgCtx) => AlertDialog(
                  backgroundColor: isDark
                      ? const Color(0xFF1C1C22)
                      : Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  title: Text(
                    ctx.l10n.confirmSellTitle,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: isDark ? Colors.white : Colors.black,
                    ),
                  ),
                  content: Text(
                    confirmMsg,
                    style: TextStyle(
                      color: isDark ? Colors.grey[300] : Colors.grey[700],
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dlgCtx, false),
                      child: Text(ctx.l10n.cancel),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(dlgCtx, true),
                      child: Text(
                        ctx.l10n.sellAction,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: Colors.red,
                        ),
                      ),
                    ),
                  ],
                ),
              );
              confirmed = dialogRes == true;
            }

            if (confirmed && ctx.mounted) {
              await submitSale(
                ctx,
                setDialogState,
                exchangeRate: needsFxConversion ? effectiveRate : null,
              );
            }
          }

          Future<void> pickWallet() async {
            if (activeWallets.isEmpty) return;
            await showModalBottomSheet<void>(
              context: ctx,
              useRootNavigator: true,
              backgroundColor: Colors.transparent,
              builder: (pickerCtx) {
                final bg = isDark ? const Color(0xFF1C1C20) : Colors.white;
                return Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
                  ),
                  child: SafeArea(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 36,
                            height: 4,
                            margin: const EdgeInsets.only(bottom: 14),
                            decoration: BoxDecoration(
                              color: isDark ? Colors.white24 : Colors.black12,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        Text(
                          context.l10n.depositProceedsTo,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: isDark ? Colors.white : Colors.black,
                          ),
                        ),
                        const SizedBox(height: 12),
                        for (final w in activeWallets)
                          ListTile(
                            leading: Icon(
                              w.icon,
                              color: isDark ? Colors.white : Colors.black,
                            ),
                            title: Text(
                              w.name,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: isDark ? Colors.white : Colors.black,
                              ),
                            ),
                            subtitle: Text(
                              '${numberFormat.format(w.balance)} ${getCurrencySymbol(w.currency, isAr: isAr)}',
                              style: TextStyle(color: mutedColor, fontSize: 12),
                            ),
                            trailing: w.id == selectedFinancialAccId
                                ? Icon(
                                    Icons.check_circle_rounded,
                                    color: positiveGreen,
                                  )
                                : null,
                            onTap: () {
                              setDialogState(
                                () => selectedFinancialAccId = w.id,
                              );
                              Navigator.pop(pickerCtx);
                              syncFxForWallet(w.id, setDialogState);
                            },
                          ),
                      ],
                    ),
                  ),
                );
              },
            );
          }

          final body = Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isIosSheet)
                Padding(
                  padding: const EdgeInsets.only(top: 6, bottom: 18),
                  child: Row(
                    children: [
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
                          Navigator.pop(ctx);
                        },
                        icon: Icon(
                          CupertinoIcons.xmark,
                          size: 20,
                          color: isDark
                              ? Colors.white
                              : const Color(0xFF18181B),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          context.l10n.sellAsset,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: isDark ? Colors.white : Colors.black,
                          ),
                        ),
                      ),
                      const SizedBox(width: 44),
                    ],
                  ),
                )
              else ...[
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : Colors.black12,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Text(
                  context.l10n.sellAsset,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : Colors.black,
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // 1. Breadcrumb & Cost Basis / Recorded Value Row
              Text(
                catBreadcrumb,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.6,
                  color: mutedColor,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      canComputePnl
                          ? context.l10n.purchasePrice
                          : context.l10n.currentValue,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: mutedColor,
                      ),
                    ),
                  ),
                  Directionality(
                    textDirection: ui.TextDirection.ltr,
                    child: Text(
                      formattedBasis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white : const Color(0xFF111111),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Divider(height: 1, color: dividerColor),
              const SizedBox(height: 22),

              // 2. Prompt Title & Subtitle
              Text(
                context.l10n.howMuchDidYouSellItFor,
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : const Color(0xFF111111),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                context.l10n.enterFinalSalePriceToTransfer,
                style: TextStyle(fontSize: 13, color: mutedColor),
              ),
              const SizedBox(height: 22),

              // 3. Full-Width Underline Numeric Input (NO Box)
              Directionality(
                textDirection: ui.TextDirection.ltr,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      currencySymbol,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: mutedColor,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: controller,
                        autofocus: true,
                        cursorColor: positiveGreen,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: const [MoneyInputFormatter()],
                        onChanged: (_) => setDialogState(() {}),
                        style: TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                          color: isDark
                              ? Colors.white
                              : const Color(0xFF111111),
                        ),
                        decoration: InputDecoration(
                          filled: false,
                          fillColor: Colors.transparent,
                          hintText: '0',
                          hintStyle: TextStyle(
                            fontSize: 34,
                            color: isDark ? Colors.grey[700] : Colors.grey[350],
                            fontWeight: FontWeight.w800,
                          ),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          errorBorder: InputBorder.none,
                          disabledBorder: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                height: 1.2,
                margin: const EdgeInsets.only(top: 8, bottom: 20),
                color: isDark ? Colors.white : const Color(0xFF111111),
              ),

              // 4. Net Profit / Loss Section (Realized vs true cost basis only)
              Text(
                context.l10n.realizedProfitLoss.toUpperCase(),
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  color: mutedColor,
                ),
              ),
              const SizedBox(height: 8),
              if (canComputePnl)
                Row(
                  children: [
                    Expanded(
                      child: Directionality(
                        textDirection: ui.TextDirection.ltr,
                        child: Align(
                          alignment: isAr
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Text(
                            changeDisplay,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: infoColor,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (pctPillText != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF1F2128)
                              : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Directionality(
                          textDirection: ui.TextDirection.ltr,
                          child: Text(
                            pctPillText,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: infoColor,
                            ),
                          ),
                        ),
                      ),
                  ],
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF1C1C22)
                        : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: dividerColor),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 16,
                        color: mutedColor,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          context.l10n.costBasisUnavailableNotice,
                          style: TextStyle(
                            fontSize: 12,
                            color: mutedColor,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 18),

              // 5. Receiving Wallet Selector & Proceeds Entering Wallet Preview
              if (selectedWallet != null) ...[
                Text(
                  context.l10n.depositProceedsTo,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: mutedColor,
                  ),
                ),
                const SizedBox(height: 8),
                InkWell(
                  onTap: pickWallet,
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1C1C20) : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: dividerColor),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: positiveGreen.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.arrow_downward_rounded,
                            size: 18,
                            color: positiveGreen,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                selectedWallet.name,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: isDark ? Colors.white : Colors.black,
                                ),
                              ),
                              Text(
                                '${numberFormat.format(selectedWallet.balance)} ${getCurrencySymbol(selectedWallet.currency, isAr: isAr)}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: mutedColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: mutedColor,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: positiveGreen.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: positiveGreen.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              context.l10n.amountEnteringWallet,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: isDark ? Colors.white70 : Colors.black87,
                              ),
                            ),
                          ),
                          Directionality(
                            textDirection: ui.TextDirection.ltr,
                            child: Text(
                              formattedProceeds,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: positiveGreen,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (needsFxConversion) ...[
                        const SizedBox(height: 8),
                        if (isLoadingFx)
                          Row(
                            children: [
                              const SizedBox(
                                width: 13,
                                height: 13,
                                child: CupertinoActivityIndicator(radius: 6.5),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '1 ${currentAccount.currency} → ${selectedWallet.currency}...',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: mutedColor,
                                ),
                              ),
                            ],
                          )
                        else
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  fxFetchFailed
                                      ? '${currentAccount.currency} → ${selectedWallet.currency}'
                                      : '1 ${currentAccount.currency} = ${effectiveRate != null ? effectiveRate.toStringAsFixed(4).replaceFirst(RegExp(r'\.?0+$'), '') : '?'} ${selectedWallet.currency}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: fxFetchFailed
                                        ? const Color(0xFFEF4444)
                                        : mutedColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 92,
                                child: AppAdaptiveTextField(
                                  controller: rateController,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  textAlign: TextAlign.end,
                                  onChanged: (_) => setDialogState(() {}),
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: isDark ? Colors.white : Colors.black,
                                  ),
                                  decoration: InputDecoration(
                                    isDense: true,
                                    hintText: 'Rate',
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 6,
                                    ),
                                    filled: true,
                                    fillColor: isDark
                                        ? const Color(0xFF18181B)
                                        : Colors.white,
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      borderSide: BorderSide(
                                        color: dividerColor,
                                      ),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      borderSide: BorderSide(
                                        color: dividerColor,
                                      ),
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
                const SizedBox(height: 10),
              ] else ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    context.l10n.pleaseSelectReceivingWallet,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFEF4444),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],

              // 6. Date Row (Add-Transaction style for both Android & iOS)
              Builder(
                builder: (dateRowContext) {
                  Future<void> openDatePicker(BuildContext anchorCtx) async {
                    FocusScope.of(ctx).unfocus();
                    HapticFeedback.selectionClick();
                    final initial = selectedDate.isBefore(minDate)
                        ? minDate
                        : selectedDate;
                    DateTime? picked;
                    if (Platform.isIOS) {
                      picked = await HomeTab.showFloatingDatePicker(
                        context: anchorCtx,
                        initialDate: initial,
                        minimumDate: minDate,
                        isDarkMode: isDark,
                        isAr: isAr,
                        themeColor: positiveGreen,
                      );
                    } else {
                      final lastD = todayDay.isBefore(minDate)
                          ? minDate
                          : todayDay;
                      picked = await showDatePicker(
                        context: ctx,
                        initialDate: initial.isAfter(lastD) ? lastD : initial,
                        firstDate: minDate,
                        lastDate: lastD,
                      );
                    }
                    if (picked != null) {
                      setDialogState(() => selectedDate = picked!);
                    }
                  }

                  return Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => openDatePicker(dateRowContext),
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF18181B)
                              : const Color(0xFFF4F4F5),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: dividerColor),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.calendar_month_outlined,
                              size: 24,
                              color: isDark
                                  ? Colors.grey[300]
                                  : Colors.grey[700],
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                context.l10n.pickDate,
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w600,
                                  color: isDark ? Colors.white : Colors.black87,
                                  letterSpacing: -0.2,
                                ),
                              ),
                            ),
                            Builder(
                              builder: (pillContext) {
                                return InkWell(
                                  onTap: () => openDatePicker(pillContext),
                                  borderRadius: BorderRadius.circular(16),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? const Color(0xFF27272A)
                                          : const Color(0xFFE4E4E7),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: isDark
                                            ? Colors.white.withValues(
                                                alpha: 0.08,
                                              )
                                            : Colors.black.withValues(
                                                alpha: 0.06,
                                              ),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          DateFormat(
                                            'd MMM yyyy',
                                            isAr ? 'ar' : 'en',
                                          ).format(selectedDate),
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                            color: isDark
                                                ? Colors.white
                                                : Colors.black87,
                                            letterSpacing: -0.2,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Icon(
                                          Icons.keyboard_arrow_down_rounded,
                                          size: 16,
                                          color: isDark
                                              ? Colors.white70
                                              : Colors.black54,
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 22),

              // 7. Primary CTA Button ("Sell" -> Native/Material Confirmation Alert)
              SizedBox(
                height: 52,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: (canSubmit || isSubmitting)
                        ? (isDark ? Colors.white : const Color(0xFF111111))
                        : (isDark
                              ? Colors.white.withValues(alpha: 0.14)
                              : const Color(0xFFE2E8F0)),
                    foregroundColor: (canSubmit || isSubmitting)
                        ? (isDark ? const Color(0xFF111111) : Colors.white)
                        : (isDark
                              ? Colors.white.withValues(alpha: 0.45)
                              : const Color(0xFF94A3B8)),
                    disabledBackgroundColor: isSubmitting
                        ? (isDark ? Colors.white : const Color(0xFF111111))
                        : null,
                    disabledForegroundColor: isSubmitting
                        ? (isDark ? const Color(0xFF111111) : Colors.white)
                        : null,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(26),
                    ),
                    elevation: 0,
                  ),
                  onPressed: canSubmit
                      ? () {
                          HapticFeedback.mediumImpact();
                          confirmAndSubmitSale();
                        }
                      : null,
                  child: isSubmitting
                      ? AppProgressIndicator.small(
                          strokeWidth: 2.2,
                          color: isDark
                              ? const Color(0xFF111111)
                              : Colors.white,
                        )
                      : Text(
                          context.l10n.sellAction,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15.5,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                context.l10n.transfersSaleProceedsToWallet,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: mutedColor),
              ),
            ],
          );

          if (isIosSheet) {
            final bottomInset = MediaQueryData.fromView(
              View.of(context),
            ).padding.bottom;
            final kb = MediaQuery.of(ctx).viewInsets.bottom;
            return ListView(
              controller: ScrollControllerProvider.of(ctx)?.controller,
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              padding: EdgeInsets.fromLTRB(
                18,
                4,
                18,
                (kb > 0 ? kb : bottomInset) + 20,
              ),
              children: [body],
            );
          }

          final sheetBg = isDark ? const Color(0xFF1B1B22) : Colors.white;
          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
              decoration: BoxDecoration(
                color: sheetBg,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
              ),
              child: SafeArea(child: body),
            ),
          );
        },
      );
    }

    if (Platform.isIOS) {
      await _presentDirectValuationGlassSheet<void>(
        context: context,
        isDark: isDark,
        halfSize: 0.80,
        fullSize: 0.92,
        initialState: GlassSheetState.full,
        builder: (ctx) => buildSheetContent(ctx, isIosSheet: true),
      );
    } else {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) => buildSheetContent(ctx, isIosSheet: false),
      );
    }
  }

  static Future<void> showOperatingTransactionSheet(
    BuildContext context, {
    required AccountItem account,
    required List<AccountItem> availableFinancialAccounts,
    required bool initialIsIncome,
    required Future<void> Function() onAccountUpdated,
  }) async {
    final accountRepository = AccountRepository();

    String defaultTitleFor(bool isIncome) {
      if (isIncome) {
        return account.propertyCategory == 'apartment'
            ? context.l10n.rentalIncome
            : account.propertyCategory == 'car'
            ? context.l10n.operatingIncome
            : context.l10n.revenue;
      }
      return account.propertyCategory == 'apartment'
          ? context.l10n.propertyMaintenance
          : account.propertyCategory == 'car'
          ? context.l10n.carMaintenanceGas
          : context.l10n.operatingExpense;
    }

    await HomeTab.showAssetOperatingTransactionSheet(
      context,
      assetAccount: account,
      availableFinancialAccounts: availableFinancialAccounts,
      currency: account.currency,
      initialType: initialIsIncome
          ? TransactionType.income
          : TransactionType.expense,
      fetchExchangeRate: accountRepository.getExchangeRate,
      onSubmit:
          ({
            required bool isIncome,
            required double amount,
            required String title,
            required String note,
            required DateTime date,
            required String? financialAccountId,
            required double? exchangeRate,
          }) async {
            final fallbackTitle = defaultTitleFor(isIncome);
            await accountRepository.addAssetTransaction(account.id, {
              'type': isIncome ? 'Income' : 'Expense',
              'amount': amount,
              'transactionDate': date.toIso8601String(),
              'title': title.isNotEmpty ? title : fallbackTitle,
              'notes': note.isNotEmpty ? note : null,
              'financialAccountId': financialAccountId != null
                  ? int.tryParse(financialAccountId)
                  : null,
              if (exchangeRate != null && exchangeRate > 0)
                'exchangeRate': exchangeRate,
            });
            await onAccountUpdated();
            if (context.mounted) {
              MessageService.showSuccess(
                context: context,
                message: isIncome
                    ? context.l10n.incomeRecordedSuccessfully
                    : context.l10n.expenseRecordedSuccessfully,
              );
            }
          },
    );
  }

  static Future<void> show(
    BuildContext context, {
    required AccountItem account,
    required List<AccountItem> availableFinancialAccounts,
    String? initialAction,
    required VoidCallback onAccountUpdated,
    required VoidCallback onAccountDeleted,
  }) {
    if (Platform.isIOS) {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      final surface = isDark
          ? const Color(0xFF16161A)
          : const Color(0xFFF7F8F8);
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
        halfSize: 0.68,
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
            child: AssetAccountDetailsModal(
              account: account,
              availableFinancialAccounts: availableFinancialAccounts,
              initialAction: initialAction,
              sheetController: sheetController,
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
      builder: (_) => AssetAccountDetailsModal(
        account: account,
        availableFinancialAccounts: availableFinancialAccounts,
        initialAction: initialAction,
        onAccountUpdated: onAccountUpdated,
        onAccountDeleted: onAccountDeleted,
      ),
    );
  }

  @override
  State<AssetAccountDetailsModal> createState() =>
      _AssetAccountDetailsModalState();
}

class _AssetAccountDetailsModalState extends State<AssetAccountDetailsModal> {
  final AccountRepository _accountRepo = AccountRepository();

  AssetAccountDetailsModel? _details;
  bool _isLoading = true;
  String? _errorMessage;
  bool _isOffline = false;
  DateTime? _lastUpdatedAt;
  int _loadSeq = 0;
  String _activeUserScope = WalletCacheService.resolveCurrentUserScope();
  StreamSubscription<ResourceState<AssetAccountDetailsModel>>? _swrSub;
  StreamSubscription<void>? _syncSub;
  bool _handledInitialAction = false;
  bool _showAllAssetHistory = false;
  DateTime? _selectedAssetHistoryDate;
  late final TextEditingController _detailNameController;
  late final TextEditingController _detailNoteController;
  late final FocusNode _detailNameFocusNode;
  late final FocusNode _detailNoteFocusNode;

  @override
  void initState() {
    super.initState();
    _detailNameController = TextEditingController(text: widget.account.name);
    _detailNoteController = TextEditingController(
      text: widget.account.note ?? '',
    );
    _detailNameFocusNode = FocusNode()
      ..addListener(() {
        if (!_detailNameFocusNode.hasFocus) {
          _commitDetailName(_detailNameController.text);
        }
      });
    _detailNoteFocusNode = FocusNode()
      ..addListener(() {
        if (!_detailNoteFocusNode.hasFocus) {
          _commitDetailNote(_detailNoteController.text);
        }
      });
    _loadDetails();
    _syncSub = WalletDataSyncService.onDataChanged.listen((_) {
      if (mounted) _loadDetails(forceRefresh: true);
    });
  }

  @override
  void dispose() {
    _swrSub?.cancel();
    _syncSub?.cancel();
    _detailNameController.dispose();
    _detailNoteController.dispose();
    _detailNameFocusNode.dispose();
    _detailNoteFocusNode.dispose();
    super.dispose();
  }

  Future<void> _persistAssetDetailUpdate(AccountItem updated) async {
    if (_isOffline) {
      final isAr = Localizations.localeOf(context).languageCode == 'ar';
      MessageService.showError(
        context: context,
        message: isAr
            ? 'لا يمكن تعديل الأصل دون اتصال بالإنترنت.'
            : 'Cannot update asset while offline.',
      );
      return;
    }
    try {
      await _accountRepo.updateAccount(updated);
      widget.onAccountUpdated();
      await _loadDetails(forceRefresh: true);
    } catch (e) {
      if (mounted) {
        MessageService.showError(context: context, message: e.toString());
      }
    }
  }

  Future<void> _commitDetailName(String raw) async {
    final trimmed = raw.trim();
    final currentAccount = _details?.account ?? widget.account;
    if (trimmed.isEmpty) {
      _detailNameController.text = currentAccount.name;
      return;
    }
    if (trimmed == currentAccount.name) return;
    await _persistAssetDetailUpdate(currentAccount.copyWith(name: trimmed));
  }

  Future<void> _commitDetailNote(String raw) async {
    final trimmed = raw.trim();
    final currentAccount = _details?.account ?? widget.account;
    final currentNote = (currentAccount.note ?? '').trim();
    if (trimmed == currentNote) return;
    await _persistAssetDetailUpdate(
      currentAccount.copyWith(note: trimmed.isEmpty ? null : trimmed),
    );
  }

  Future<void> _loadDetails({bool forceRefresh = false}) async {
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

    if (!forceRefresh && _details == null) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    final completer = Completer<void>();
    _swrSub = _accountRepo
        .loadAssetAccountDetailsSwr(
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
              final details = state.data!;
              setState(() {
                _details = details;
                _isLoading = false;
                _errorMessage = null;
                _isOffline = state.isOffline;
                _lastUpdatedAt = state.updatedAt;
              });
              if (!_detailNameFocusNode.hasFocus) {
                _detailNameController.text = details.account.name;
              }
              if (!_detailNoteFocusNode.hasFocus) {
                _detailNoteController.text = details.account.note ?? '';
              }
              if (Platform.isIOS && details.transactions.length > 2) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) {
                    widget.sheetController?.snapToState(GlassSheetState.full);
                  }
                });
              }
              _triggerInitialActionIfNeeded();
            } else if (!state.isRefreshing) {
              setState(() {
                _isOffline = state.isOffline;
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

  void _triggerInitialActionIfNeeded() {
    if (_handledInitialAction ||
        widget.initialAction == null ||
        _details == null) {
      return;
    }
    _handledInitialAction = true;
    final currentAccount = _details?.account ?? widget.account;
    if (currentAccount.isArchived) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final isDark = Theme.of(context).brightness == Brightness.dark;
      final isAr = Localizations.localeOf(context).languageCode == 'ar';
      final currentAccount = _details?.account ?? widget.account;
      final cat = currentAccount.propertyCategory?.toLowerCase();

      switch (widget.initialAction) {
        case 'valuation':
          _showUpdateValueDialog(isDark, isAr);
          break;
        case 'income':
          _showRecordIncomeDialog(isDark, isAr);
          break;
        case 'expense':
          _showRecordExpenseDialog(isDark, isAr);
          break;
        case 'topup':
          _showTopUpDialog(isDark, isAr);
          break;
        case 'withdraw':
          _showWithdrawDialog(isDark, isAr);
          break;
        case 'addcapital':
        case 'capital':
          _showAddCapitalDialog(isDark, isAr);
          break;
        case 'withdrawcapital':
          _showWithdrawCapitalDialog(isDark, isAr);
          break;
        case 'sell':
          _showSellAssetDialog(isDark, isAr);
          break;
        case 'more':
          _showMoreActionsSheet(isDark, isAr, cat);
          break;
        case 'edit':
          _showSettingsSheet(context, isDark, isAr);
          break;
      }
    });
  }

  String _getCategoryLabel(String? cat, bool isAr) {
    switch (cat?.toLowerCase()) {
      case 'car':
        return context.l10n.car;
      case 'apartment':
        return context.l10n.realEstate;
      case 'business':
        return context.l10n.business;
      case 'fund':
        return context.l10n.moneyMarketFund;
      default:
        return context.l10n.personalAsset;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final systemBottomInset = MediaQueryData.fromView(
      View.of(context),
    ).padding.bottom;
    final currentAccount = _details?.account ?? widget.account;
    final cat = currentAccount.propertyCategory?.toLowerCase();

    final bgColor = isDark ? const Color(0xFF131317) : Colors.white;
    final borderColor = isDark
        ? const Color(0xFF2A2A33)
        : const Color(0xFFE5E7EB);

    return Container(
      height: isIOS ? null : MediaQuery.of(context).size.height * 0.90,
      decoration: isIOS
          ? null
          : BoxDecoration(
              color: bgColor,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
              border: Border.all(color: borderColor, width: 0.8),
            ),
      child: SafeArea(
        top: false,
        bottom: false,
        child: Stack(
          children: [
            Column(
              children: [
                if (!isIOS)
                  Container(
                    width: 38,
                    height: 4.5,
                    margin: const EdgeInsets.only(top: 10, bottom: 6),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : Colors.black12,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),

                // Body Content with floating close button (no fixed header)
                Expanded(
                  child: Stack(
                    children: [
                      _isLoading
                          ? const Center(child: CupertinoActivityIndicator())
                          : _errorMessage != null
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.error_outline_rounded,
                                      size: 44,
                                      color: Colors.red[400],
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      _errorMessage!,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: isDark
                                            ? Colors.white
                                            : Colors.black,
                                        fontSize: 14,
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    ElevatedButton(
                                      onPressed: _loadDetails,
                                      child: Text(context.l10n.retry),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : Padding(
                              padding: EdgeInsets.only(bottom: keyboardInset),
                              child: RefreshIndicator(
                                onRefresh: _loadDetails,
                                child: ListView(
                                  controller: isIOS
                                      ? ScrollControllerProvider.of(
                                          context,
                                        )?.controller
                                      : null,
                                  physics: isIOS
                                      ? const BouncingScrollPhysics(
                                          parent:
                                              AlwaysScrollableScrollPhysics(),
                                        )
                                      : const ClampingScrollPhysics(
                                          parent:
                                              AlwaysScrollableScrollPhysics(),
                                        ),
                                  padding: EdgeInsets.only(
                                    left: isIOS ? 16 : 18,
                                    right: isIOS ? 16 : 18,
                                    top: isIOS ? 18 : 16,
                                    bottom: isIOS
                                        ? ((systemBottomInset > 12
                                                  ? systemBottomInset
                                                  : 16) +
                                              16)
                                        : 40,
                                  ),
                                  children: [
                                    if (_isOffline)
                                      Container(
                                        key: const ValueKey(
                                          'asset_offline_status_notice',
                                        ),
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
                                                ? Colors.white.withValues(
                                                    alpha: 0.08,
                                                  )
                                                : Colors.black.withValues(
                                                    alpha: 0.06,
                                                  ),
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
                                                  final ts =
                                                      _lastUpdatedAt?.toLocal();
                                                  final label = ts != null
                                                      ? DateFormat(
                                                          'd MMM, h:mm a',
                                                          isAr ? 'ar' : 'en',
                                                        ).format(ts)
                                                      : (isAr
                                                            ? 'غير معروف'
                                                            : 'Unknown');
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
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 48,
                                            ),
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  currentAccount.name,
                                                  textAlign: TextAlign.center,
                                                  style: TextStyle(
                                                    fontSize: 17,
                                                    fontWeight: FontWeight.w800,
                                                    color: isDark
                                                        ? Colors.white
                                                        : Colors.black,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                                if (currentAccount
                                                        .excludeFromTotal &&
                                                    !currentAccount
                                                        .isArchived) ...[
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    context
                                                        .l10n
                                                        .hiddenFromWealth,
                                                    style: TextStyle(
                                                      fontSize: 10.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: isDark
                                                          ? Colors.grey[400]
                                                          : Colors.grey[600],
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                          const SizedBox(height: 14),
                                          if (currentAccount.isArchived) ...[
                                            _buildArchivedSummaryCard(
                                              isDark,
                                              isAr,
                                              currentAccount,
                                              cat,
                                            ),
                                            const SizedBox(height: 12),
                                            _buildIosMetricCardsRow(
                                              isDark,
                                              isAr,
                                              currentAccount,
                                              cat,
                                            ),
                                            const SizedBox(height: 16),
                                            _buildOperatingSummaryCard(
                                              isDark,
                                              isAr,
                                            ),
                                            const SizedBox(height: 16),
                                            _buildArchivedTransactionsCard(
                                              isDark,
                                              isAr,
                                              currentAccount,
                                            ),
                                            const SizedBox(height: 16),
                                            _buildIosDetailsSection(
                                              isDark,
                                              isAr,
                                              currentAccount,
                                              cat,
                                              readOnly: true,
                                            ),
                                          ] else ...[
                                            _buildIosHeroValuation(
                                              isDark,
                                              isAr,
                                              currentAccount,
                                              cat,
                                            ),
                                            const SizedBox(height: 12),
                                            _buildIosMetricCardsRow(
                                              isDark,
                                              isAr,
                                              currentAccount,
                                              cat,
                                            ),
                                            const SizedBox(height: 16),
                                            _buildIosActionsSection(
                                              isDark,
                                              isAr,
                                              cat,
                                            ),
                                          ],
                                        ] else ...[
                                          Padding(
                                            padding:
                                                const EdgeInsetsDirectional.only(
                                                  end: 48,
                                                ),
                                            child: Row(
                                              children: [
                                                Container(
                                                  width: 42,
                                                  height: 42,
                                                  decoration: BoxDecoration(
                                                    color: isDark
                                                        ? Colors.white10
                                                        : Colors.black
                                                              .withValues(
                                                                alpha: 0.05,
                                                              ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          12,
                                                        ),
                                                    border: Border.all(
                                                      color: isDark
                                                          ? Colors.white12
                                                          : Colors.black12,
                                                      width: 1,
                                                    ),
                                                  ),
                                                  child: Icon(
                                                    currentAccount.icon,
                                                    color: isDark
                                                        ? Colors.white
                                                        : Colors.black,
                                                    size: 22,
                                                  ),
                                                ),
                                                const SizedBox(width: 12),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        currentAccount.name,
                                                        style: TextStyle(
                                                          fontSize: 17,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          color: isDark
                                                              ? Colors.white
                                                              : Colors.black,
                                                        ),
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                      const SizedBox(height: 2),
                                                      Row(
                                                        children: [
                                                          Text(
                                                            _getCategoryLabel(
                                                              cat,
                                                              isAr,
                                                            ),
                                                            style: TextStyle(
                                                              fontSize: 12,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                              color: isDark
                                                                  ? Colors
                                                                        .grey[400]
                                                                  : Colors
                                                                        .grey[600],
                                                            ),
                                                          ),
                                                          if (currentAccount
                                                                  .excludeFromTotal &&
                                                              !currentAccount
                                                                  .isArchived) ...[
                                                            const SizedBox(
                                                              width: 6,
                                                            ),
                                                            Container(
                                                              padding:
                                                                  const EdgeInsets.symmetric(
                                                                    horizontal:
                                                                        6,
                                                                    vertical: 2,
                                                                  ),
                                                              decoration: BoxDecoration(
                                                                color: Colors
                                                                    .amber
                                                                    .withValues(
                                                                      alpha:
                                                                          0.15,
                                                                    ),
                                                                borderRadius:
                                                                    BorderRadius.circular(
                                                                      6,
                                                                    ),
                                                              ),
                                                              child: Text(
                                                                context
                                                                    .l10n
                                                                    .hiddenFromWealth,
                                                                style: const TextStyle(
                                                                  fontSize: 10,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700,
                                                                  color: Colors
                                                                      .amber,
                                                                ),
                                                              ),
                                                            ),
                                                          ],
                                                        ],
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(height: 16),

                                          if (currentAccount.isArchived) ...[
                                            _buildArchivedSummaryCard(
                                              isDark,
                                              isAr,
                                              currentAccount,
                                              cat,
                                            ),
                                            const SizedBox(height: 16),
                                          ] else ...[
                                            // 1. Hero Valuation Card (Asset Valuation)
                                            _buildHeroValuationCard(
                                              isDark,
                                              isAr,
                                              currentAccount,
                                            ),
                                            const SizedBox(height: 16),

                                            // 2. Action Buttons Bar
                                            _buildActionButtonsBar(
                                              isDark,
                                              isAr,
                                              cat,
                                            ),
                                            const SizedBox(height: 20),
                                          ],

                                          // 3. Operating Summary
                                          _buildOperatingSummaryCard(
                                            isDark,
                                            isAr,
                                          ),
                                          const SizedBox(height: 16),

                                          // 4. Capital Movements
                                          _buildCapitalMovementsCard(
                                            isDark,
                                            isAr,
                                            cat,
                                          ),
                                          const SizedBox(height: 16),

                                          // 5. Fund Metrics (if MMF)
                                          if (cat == 'fund') ...[
                                            _buildFundMetricsCard(isDark, isAr),
                                            const SizedBox(height: 16),
                                          ],

                                          // 6. Read-only History List when archived
                                          if (currentAccount.isArchived)
                                            _buildArchivedTransactionsCard(
                                              isDark,
                                              isAr,
                                              currentAccount,
                                            ),
                                        ],
                                  ],
                                ),
                              ),
                            ),
                      Positioned.directional(
                        textDirection: Directionality.of(context),
                        top: 10,
                        start: isIOS ? 16 : null,
                        end: isIOS ? null : 16,
                        child: isIOS
                            ? GlassButton(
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
                                  color: isDark
                                      ? Colors.white
                                      : const Color(0xFF18181B),
                                ),
                              )
                            : Material(
                                color: isDark
                                    ? const Color(0xFF27272A)
                                    : const Color(0xFFF3F4F6),
                                shape: const CircleBorder(),
                                elevation: 1,
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: () => Navigator.of(context).pop(),
                                  child: Padding(
                                    padding: const EdgeInsets.all(9),
                                    child: Icon(
                                      Icons.close_rounded,
                                      size: 20,
                                      color: isDark
                                          ? Colors.grey[300]
                                          : Colors.grey[700],
                                    ),
                                  ),
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // iOS MINIMALIST HERO VALUATION + 2 METRIC CARDS + FLOATING BAR
  // ==========================================
  Widget _buildIosHeroValuation(
    bool isDark,
    bool isAr,
    AccountItem account,
    String? cat,
  ) {
    final d = _details!;
    final numberFormat = NumberFormat('#,##0.##', 'en_US');
    final formattedValue = numberFormat.format(d.currentValue);

    final isDiffPositive = d.valueDifference > 0;
    final isDiffNegative = d.valueDifference < 0;
    final Color diffColor = isDiffPositive
        ? const Color(0xFF22C55E)
        : (isDiffNegative
              ? const Color(0xFFEF4444)
              : (isDark ? const Color(0xFFA1A1AA) : const Color(0xFF71717A)));
    final diffSign = isDiffPositive ? '+' : '';
    final percentChange = d.totalInvestedCapital > 0
        ? (d.valueDifference / d.totalInvestedCapital) * 100
        : 0.0;
    final percentStr =
        '${isDiffPositive ? '+' : ''}${NumberFormat('#,##0.#', 'en_US').format(percentChange)}%';
    final currencySymbol = getCurrencySymbol(account.currency, isAr: isAr);
    final formattedDiff =
        '$diffSign${isAr ? '${numberFormat.format(d.valueDifference.abs())} $currencySymbol' : '$currencySymbol ${numberFormat.format(d.valueDifference.abs())}'}';

    final valuationPts = d.valueHistory;
    final recentCutoff = DateTime.now().subtract(const Duration(days: 7));
    final lastWeek = valuationPts
        .where((point) => !point.date.isBefore(recentCutoff))
        .toList();
    final dailyLastValues = <AssetValuePoint>[];
    for (final point in lastWeek) {
      if (dailyLastValues.isNotEmpty &&
          DateUtils.isSameDay(dailyLastValues.last.date, point.date)) {
        dailyLastValues[dailyLastValues.length - 1] = point;
      } else {
        dailyLastValues.add(point);
      }
    }
    final recentPts = dailyLastValues.length >= 2
        ? dailyLastValues
        : lastWeek.length >= 2
        ? lastWeek
        : (valuationPts.length > 4
              ? valuationPts.sublist(valuationPts.length - 4)
              : valuationPts);
    final displayedPts = _showAllAssetHistory ? valuationPts : recentPts;
    final selectedIndex = _selectedAssetHistoryDate == null
        ? null
        : displayedPts.indexWhere(
            (point) => point.date == _selectedAssetHistoryDate,
          );

    final lineColor = isDiffNegative
        ? const Color(0xFFEF4444)
        : const Color(0xFF22C55E);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.l10n.currentMarketValue.toUpperCase(),
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
            color: isDark ? const Color(0xFF8E8E93) : const Color(0xFF71717A),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          isAr
              ? '$formattedValue $currencySymbol'
              : '$currencySymbol $formattedValue',
          style: TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.6,
            color: isDark ? Colors.white : Colors.black,
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                '${_getCategoryLabel(cat, isAr)} · $currencySymbol',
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
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: diffColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: diffColor.withValues(alpha: 0.35),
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
                      color: diffColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    percentChange != 0
                        ? percentStr
                        : context.l10n.manualValuation,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: diffColor,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 82,
          width: double.infinity,
          child: displayedPts.length >= 2
              ? LayoutBuilder(
                  builder: (context, constraints) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (event) => _selectAssetHistoryPoint(
                      displayedPts,
                      event.localPosition.dx,
                      constraints.maxWidth,
                    ),
                    onHorizontalDragUpdate: (event) => _selectAssetHistoryPoint(
                      displayedPts,
                      event.localPosition.dx,
                      constraints.maxWidth,
                    ),
                    child: CustomPaint(
                      painter: _AssetSparklinePainter(
                        points: displayedPts,
                        lineColor: lineColor,
                        selectedIndex:
                            selectedIndex != null && selectedIndex >= 0
                            ? selectedIndex
                            : null,
                      ),
                    ),
                  ),
                )
              : Center(
                  child: Text(
                    isAr
                        ? 'سجّل تقييمًا آخر لعرض الرسم البياني'
                        : 'Record another value to see the chart',
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark
                          ? const Color(0xFFA1A1AA)
                          : const Color(0xFF71717A),
                    ),
                  ),
                ),
        ),
        if (displayedPts.length >= 2) ...[
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  selectedIndex != null && selectedIndex >= 0
                      ? '${DateFormat('d MMM yyyy', isAr ? 'ar' : 'en').format(displayedPts[selectedIndex].date)} · ${account.currency} ${numberFormat.format(displayedPts[selectedIndex].value)}'
                      : '${DateFormat('d MMM', isAr ? 'ar' : 'en').format(displayedPts.first.date)}  –  ${DateFormat('d MMM', isAr ? 'ar' : 'en').format(displayedPts.last.date)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: isDark
                        ? const Color(0xFFA1A1AA)
                        : const Color(0xFF71717A),
                  ),
                ),
              ),
              if (recentPts.length < valuationPts.length) ...[
                _assetHistoryPeriodButton(
                  isAr ? 'الأخير' : 'Recent',
                  !_showAllAssetHistory,
                  isDark,
                  () {
                    setState(() {
                      _showAllAssetHistory = false;
                      _selectedAssetHistoryDate = null;
                    });
                  },
                ),
                const SizedBox(width: 4),
                _assetHistoryPeriodButton(
                  isAr ? 'الكل' : 'All',
                  _showAllAssetHistory,
                  isDark,
                  () {
                    setState(() {
                      _showAllAssetHistory = true;
                      _selectedAssetHistoryDate = null;
                    });
                  },
                ),
              ],
            ],
          ),
        ],
        const SizedBox(height: 6),
        Row(
          children: [
            Text(
              isAr ? 'فرق القيمة' : 'Value change',
              style: TextStyle(
                fontSize: 12.5,
                color: isDark
                    ? const Color(0xFF8E8E93)
                    : const Color(0xFF71717A),
              ),
            ),
            const Spacer(),
            Flexible(
              child: Text(
                formattedDiff,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: diffColor,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  void _selectAssetHistoryPoint(
    List<AssetValuePoint> points,
    double x,
    double width,
  ) {
    if (points.length < 2 || width <= 0) return;
    final first = points.first.date.millisecondsSinceEpoch;
    final duration = points.last.date.millisecondsSinceEpoch - first;
    final fraction = ((x - 5) / (width - 10)).clamp(0.0, 1.0);
    var nearest = 0;
    var distance = double.infinity;
    for (var i = 0; i < points.length; i++) {
      final position = duration > 0
          ? (points[i].date.millisecondsSinceEpoch - first) / duration
          : i / (points.length - 1);
      final difference = (position - fraction).abs();
      if (difference < distance) {
        distance = difference;
        nearest = i;
      }
    }
    if (_selectedAssetHistoryDate != points[nearest].date) {
      setState(() => _selectedAssetHistoryDate = points[nearest].date);
    }
  }

  Widget _assetHistoryPeriodButton(
    String label,
    bool selected,
    bool isDark,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: selected
              ? (isDark ? Colors.white : Colors.black)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: selected
                ? (isDark ? Colors.black : Colors.white)
                : (isDark ? Colors.white54 : Colors.black54),
          ),
        ),
      ),
    );
  }

  Widget _buildIosMetricCardsRow(
    bool isDark,
    bool isAr,
    AccountItem account,
    String? cat,
  ) {
    final d = _details!;
    final numberFormat = NumberFormat('#,##0.##', 'en_US');
    final cardBg = isDark
        ? const Color(0xFF212127).withValues(alpha: 0.65)
        : Colors.white.withValues(alpha: 0.75);
    final borderColor = isDark
        ? const Color(0xFF2C2C36)
        : const Color(0xFFE4E4E7);

    final isFund = cat == 'fund';
    final leftLabel = isFund
        ? context.l10n.totalDeposited.toUpperCase()
        : context.l10n.netOperating.toUpperCase();
    final netOp = d.netOperatingProfit;
    final leftValue = isFund
        ? '${account.currency} ${numberFormat.format(d.totalInvestedCapital)}'
        : '${netOp >= 0 ? '+' : '-'}${account.currency} ${numberFormat.format(netOp.abs())}';
    final leftColor = isFund
        ? (isDark ? Colors.white : Colors.black)
        : (netOp > 0
              ? const Color(0xFF22C55E)
              : (netOp < 0
                    ? const Color(0xFFEF4444)
                    : (isDark ? Colors.white : Colors.black)));

    final rightLabel = isFund
        ? context.l10n.estYield.toUpperCase()
        : context.l10n.investedCapital.toUpperCase();
    final hasFundYield = account.annualYieldRate != null;
    final rightValue = isFund
        ? (hasFundYield
              ? '${account.annualYieldRate!.toStringAsFixed(1)}%'
              : (isAr ? 'العائد التقديري غير محدد' : 'Estimated yield not set'))
        : '${account.currency} ${numberFormat.format(d.totalInvestedCapital)}';
    final rightColor = isFund
        ? (hasFundYield
              ? const Color(0xFF22C55E)
              : (isDark ? Colors.white54 : Colors.black54))
        : (isDark ? Colors.white : Colors.black);

    return Row(
      children: [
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
                  leftLabel,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                    color: isDark
                        ? const Color(0xFF8E8E93)
                        : const Color(0xFF71717A),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  leftValue,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: leftColor,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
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
                  rightLabel,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                    color: isDark
                        ? const Color(0xFF8E8E93)
                        : const Color(0xFF71717A),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  rightValue,
                  style: TextStyle(
                    fontSize: isFund && !hasFundYield ? 12.5 : 16,
                    fontWeight: FontWeight.w900,
                    color: rightColor,
                  ),
                  maxLines: isFund && !hasFundYield ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildIosActionsSection(bool isDark, bool isAr, String? cat) {
    final isFund = cat == 'fund';
    final cardBg = isDark
        ? const Color(0xFF212127).withValues(alpha: 0.65)
        : Colors.white.withValues(alpha: 0.85);
    final borderColor = isDark
        ? const Color(0xFF2C2C36)
        : const Color(0xFFE4E4E7);
    final dividerColor = isDark
        ? const Color(0xFF2C2C36)
        : const Color(0xFFF1F3F5);

    Widget actionRow({
      required IconData icon,
      required Color iconColor,
      required String title,
      required String subtitle,
      required VoidCallback onTap,
      Color? titleColor,
      bool showChevron = true,
    }) {
      return InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 16, color: iconColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color:
                            titleColor ??
                            (isDark ? Colors.white : Colors.black),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.3,
                        color: isDark
                            ? const Color(0xFFA1A1AA)
                            : const Color(0xFF71717A),
                      ),
                    ),
                  ],
                ),
              ),
              if (showChevron)
                Icon(
                  isAr
                      ? CupertinoIcons.chevron_left
                      : CupertinoIcons.chevron_right,
                  size: 16,
                  color: isDark
                      ? const Color(0xFF636366)
                      : const Color(0xFFA1A1AA),
                ),
            ],
          ),
        ),
      );
    }

    final positiveGreen = isDark
        ? const Color(0xFF10B981)
        : const Color(0xFF059669);

    final catLower = cat?.toLowerCase();
    final isFourAsset =
        catLower == 'car' ||
        catLower == 'apartment' ||
        catLower == 'business' ||
        catLower == 'other' ||
        catLower == 'somethingelse';

    final rows = <Widget>[
      if (isFund) ...[
        actionRow(
          icon: CupertinoIcons.add,
          iconColor: positiveGreen,
          title: context.l10n.topUp,
          subtitle: isAr
              ? 'انقل فلوس من محفظة إلى الصندوق'
              : 'Move money from a wallet into the fund',
          onTap: () => _showTopUpDialog(isDark, isAr),
        ),
        actionRow(
          icon: Icons.remove_rounded,
          iconColor: const Color(0xFFEF4444),
          title: context.l10n.withdraw,
          subtitle: isAr
              ? 'ارجع فلوس من الصندوق إلى محفظة'
              : 'Move money from the fund back to a wallet',
          onTap: () => _showWithdrawDialog(isDark, isAr),
        ),
        actionRow(
          icon: CupertinoIcons.square_pencil,
          iconColor: isDark ? Colors.white : const Color(0xFF111111),
          title: context.l10n.recordValue,
          subtitle: isAr
              ? 'سجّل قيمة الصندوق الحالية لحساب الربح أو الخسارة'
              : 'Record its current value to track gains or losses',
          onTap: () => _showUpdateValueDialog(isDark, isAr),
        ),
      ] else if (isFourAsset) ...[
        actionRow(
          icon: Icons.swap_vert_rounded,
          iconColor: positiveGreen,
          title: isAr ? 'أضف عملية' : 'Add Transaction',
          subtitle: isAr
              ? 'سجّل إيرادًا أو مصروف تشغيل في حساب مالي؛ القيمة السوقية لا تتغير'
              : 'Record operating income or expense in a wallet; market value stays the same',
          onTap: () => _showRecordIncomeDialog(isDark, isAr),
        ),
        actionRow(
          icon: CupertinoIcons.add,
          iconColor: positiveGreen,
          title: isAr ? 'إيداع رأس مال' : 'Top up',
          subtitle: isAr
              ? 'انقل رأس مال من حساب مالي إلى الأصل دون افتراض تغيّر سعره السوقي'
              : 'Move capital from a financial account into this asset without assuming market change',
          onTap: () => _showAddCapitalDialog(isDark, isAr),
        ),
        actionRow(
          icon: Icons.remove_rounded,
          iconColor: const Color(0xFFEF4444),
          title: isAr ? 'سحب رأس مال' : 'Withdraw',
          subtitle: isAr
              ? 'استرد رأس مال من الأصل إلى حساب مالي ضمن رأس المال القابل للاسترداد'
              : 'Withdraw recoverable capital from this asset back into a financial account',
          onTap: () => _showWithdrawCapitalDialog(isDark, isAr),
        ),
        actionRow(
          icon: CupertinoIcons.square_pencil,
          iconColor: isDark ? Colors.white : const Color(0xFF111111),
          title: context.l10n.recordValue,
          subtitle: isAr
              ? 'سجّل القيمة السوقية الحالية يدويًا من غير نقل أموال'
              : 'Record the current market value manually without moving money',
          onTap: () => _showUpdateValueDialog(isDark, isAr),
        ),
        actionRow(
          icon: CupertinoIcons.waveform_path,
          iconColor: isDark ? Colors.white70 : const Color(0xFF444444),
          title: (_details?.account.autoEstimateValue ?? false)
              ? (isAr ? 'تقدير سنوي للقيمة' : 'Yearly value estimate')
              : (isAr
                    ? 'تتغير فقط عند تسجيلها'
                    : 'Moves only when you record it'),
          subtitle: (_details?.account.autoEstimateValue ?? false)
              ? (isAr
                    ? 'تقدير استرشادي؛ القيمة المسجّلة لا تتغير'
                    : 'An estimate; the recorded value stays unchanged')
              : (isAr
                    ? 'سجّل قيمتها بنفسك وحدد موعد تذكيرك'
                    : 'Record the value yourself and choose a reminder'),
          onTap: () => _showValuationPreferencesSheet(isDark, isAr),
        ),
      ] else ...[
        // Stocks & Crypto or other categories: keep original operating actions
        actionRow(
          icon: Icons.arrow_downward_rounded,
          iconColor: positiveGreen,
          title: context.l10n.recordIncome,
          subtitle: isAr
              ? 'سجّل إيراد الأصل في المحفظة التي استلمته'
              : 'Record money earned by this asset in a wallet',
          onTap: () => _showRecordIncomeDialog(isDark, isAr),
        ),
        actionRow(
          icon: Icons.arrow_upward_rounded,
          iconColor: const Color(0xFFEF4444),
          title: context.l10n.recordExpense,
          subtitle: isAr
              ? 'ادفع مصاريف التشغيل من محفظة؛ قيمة الأصل لا تتغير'
              : 'Pay running costs from a wallet; asset value stays the same',
          onTap: () => _showRecordExpenseDialog(isDark, isAr),
        ),
        actionRow(
          icon: CupertinoIcons.square_pencil,
          iconColor: isDark ? Colors.white : const Color(0xFF111111),
          title: context.l10n.recordValue,
          subtitle: isAr
              ? 'حدّد قيمته اليوم؛ هكذا تُسجّل زيادة القيمة أو نقصانها'
              : 'Set what it is worth today to record a gain or loss',
          onTap: () => _showUpdateValueDialog(isDark, isAr),
        ),
      ],
      if (!isFund)
        actionRow(
          icon: Icons.sell_rounded,
          iconColor: isDark ? Colors.white70 : const Color(0xFF111111),
          title: cat == 'business'
              ? context.l10n.sellBusinessAsset
              : context.l10n.sellAsset,
          subtitle: isAr
              ? 'سجّل مبلغ البيع وأرشف الأصل مع الاحتفاظ بتاريخه'
              : 'Record the sale and keep its history archived',
          onTap: () => _showSellAssetDialog(isDark, isAr),
        ),
      actionRow(
        icon: Icons.delete_outline_rounded,
        iconColor: const Color(0xFFEF4444),
        title: context.l10n.deleteAsset,
        subtitle: isAr
            ? 'احذف الأصل واختر ما يحدث لقيمته'
            : 'Remove the asset and choose what happens to its value',
        titleColor: const Color(0xFFEF4444),
        showChevron: false,
        onTap: () => _showDeleteAssetAlert(isDark, isAr),
      ),
    ];

    final currentAccount = _details?.account ?? widget.account;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            context.l10n.manage,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : Colors.black,
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Grouped Actions Card
        Container(
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: borderColor, width: 0.8),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    thickness: 1,
                    indent: 58,
                    color: dividerColor,
                  ),
                rows[i],
              ],
            ],
          ),
        ),
        const SizedBox(height: 22),

        _buildIosDetailsSection(
          isDark,
          isAr,
          currentAccount,
          cat,
          readOnly: currentAccount.isArchived,
        ),
      ],
    );
  }

  Widget _buildIosDetailsSection(
    bool isDark,
    bool isAr,
    AccountItem currentAccount,
    String? cat, {
    required bool readOnly,
  }) {
    final cardBg = isDark
        ? const Color(0xFF212127).withValues(alpha: 0.65)
        : Colors.white.withValues(alpha: 0.85);
    final borderColor = isDark
        ? const Color(0xFF2C2C36)
        : const Color(0xFFE4E4E7);
    final dividerColor = isDark
        ? const Color(0xFF2C2C36)
        : const Color(0xFFF1F3F5);
    final foreground = isDark ? Colors.white : Colors.black;
    final muted = isDark ? const Color(0xFF8E8E93) : const Color(0xFF71717A);

    Widget detailRow({
      required String label,
      required Widget trailing,
      VoidCallback? onTap,
      bool chevron = false,
    }) {
      return InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: foreground,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: trailing,
                ),
              ),
              if (chevron) ...[
                const SizedBox(width: 8),
                Icon(
                  isAr
                      ? CupertinoIcons.chevron_left
                      : CupertinoIcons.chevron_right,
                  size: 16,
                  color: isDark
                      ? const Color(0xFF636366)
                      : const Color(0xFFA1A1AA),
                ),
              ],
            ],
          ),
        ),
      );
    }

    final detailRows = <Widget>[
      if (readOnly) ...[
        detailRow(
          label: context.l10n.name,
          trailing: Text(
            currentAccount.name,
            style: TextStyle(
              color: foreground,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if ((currentAccount.note ?? '').trim().isNotEmpty)
          detailRow(
            label: context.l10n.noteOptional,
            trailing: Text(
              currentAccount.note!.trim(),
              style: TextStyle(
                color: foreground,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        detailRow(
          label: context.l10n.iconColor,
          trailing: Icon(currentAccount.icon, color: foreground, size: 22),
        ),
      ] else ...[
        detailRow(
          label: context.l10n.name,
          trailing: SizedBox(
            width: 170,
            child: CupertinoTextField(
              controller: _detailNameController,
              focusNode: _detailNameFocusNode,
              scrollPadding: const EdgeInsets.only(bottom: 48),
              textAlign: TextAlign.end,
              textDirection: isAr ? ui.TextDirection.rtl : ui.TextDirection.ltr,
              padding: EdgeInsets.zero,
              style: TextStyle(
                color: foreground,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
              decoration: null,
              cursorColor: foreground,
              placeholder: context.l10n.assetName,
              placeholderStyle: TextStyle(
                color: muted.withValues(alpha: 0.6),
                fontSize: 15,
              ),
              onSubmitted: _commitDetailName,
              onEditingComplete: () =>
                  _commitDetailName(_detailNameController.text),
            ),
          ),
          onTap: () => _detailNameFocusNode.requestFocus(),
        ),
        detailRow(
          label: context.l10n.noteOptional,
          trailing: SizedBox(
            width: 170,
            child: CupertinoTextField(
              controller: _detailNoteController,
              focusNode: _detailNoteFocusNode,
              scrollPadding: const EdgeInsets.only(bottom: 48),
              textAlign: TextAlign.end,
              textDirection: isAr ? ui.TextDirection.rtl : ui.TextDirection.ltr,
              padding: EdgeInsets.zero,
              style: TextStyle(
                color: foreground,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
              decoration: null,
              cursorColor: foreground,
              placeholder: context.l10n.none,
              placeholderStyle: TextStyle(
                color: muted.withValues(alpha: 0.6),
                fontSize: 15,
              ),
              onSubmitted: _commitDetailNote,
              onEditingComplete: () =>
                  _commitDetailNote(_detailNoteController.text),
            ),
          ),
          onTap: () => _detailNoteFocusNode.requestFocus(),
        ),
        Builder(
          builder: (rowContext) => detailRow(
            label: context.l10n.iconColor,
            trailing: Icon(currentAccount.icon, color: foreground, size: 22),
            chevron: true,
            onTap: () async {
              final renderBox = rowContext.findRenderObject() as RenderBox?;
              final selected = await showCupertinoIconPicker(
                context,
                widgetRenderBox: renderBox,
                selectedIcon: currentAccount.icon,
                isDarkMode: isDark,
                isAr: isAr,
                title: context.l10n.accountIcon,
              );
              if (selected != null && mounted) {
                await _persistAssetDetailUpdate(
                  currentAccount.copyWith(icon: selected),
                );
              }
            },
          ),
        ),
      ],
      detailRow(
        label: context.l10n.accountType,
        trailing: Text(
          _getCategoryLabel(cat, isAr),
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: muted,
          ),
        ),
      ),
      detailRow(
        label: context.l10n.currency,
        trailing: Text(
          currentAccount.currency,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: muted,
          ),
        ),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            context.l10n.details,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: foreground,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: borderColor, width: 0.8),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < detailRows.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    thickness: 1,
                    indent: 16,
                    color: dividerColor,
                  ),
                detailRows[i],
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildArchivedSummaryCard(
    bool isDark,
    bool isAr,
    AccountItem account,
    String? cat,
  ) {
    final d = _details!;
    final numberFormat = NumberFormat('#,##0.##', 'en_US');
    final dateFmt = DateFormat('d MMM yyyy', isAr ? 'ar' : 'en');
    final cardBg = isDark ? const Color(0xFF191920) : const Color(0xFFF9FAFC);
    final borderColor = isDark
        ? const Color(0xFF292934)
        : const Color(0xFFE8EAEE);
    final muted = isDark ? const Color(0xFF9CA3AF) : const Color(0xFF6B7280);
    final isSold = account.isSold;
    final badgeColor = isSold
        ? (isDark ? const Color(0xFF10B981) : const Color(0xFF059669))
        : const Color(0xFFEF4444);
    final statusLabel = isSold
        ? context.l10n.statusSold
        : context.l10n.statusRemoved;
    final actionDate = isSold
        ? (d.soldDate ?? account.soldDate ?? account.archivedAt)
        : (account.archivedAt ?? d.lastValuationDate);
    final dateText = actionDate != null
        ? dateFmt.format(actionDate.toLocal())
        : '—';
    final statusDateStr = isSold
        ? context.l10n.soldOnDate(dateText)
        : context.l10n.removedOnDate(dateText);
    final assetCurrSym = getCurrencySymbol(account.currency, isAr: isAr);
    final soldPriceVal = d.soldPrice ?? account.soldPrice;

    String fmtMoney(double v, String sym) => isAr
        ? '${numberFormat.format(v)} $sym'
        : '$sym ${numberFormat.format(v)}';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: badgeColor.withValues(alpha: 0.35)),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: badgeColor,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  statusDateStr,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: muted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            context.l10n.archivedReadOnlyNotice,
            style: TextStyle(fontSize: 12, color: muted),
          ),
          if (isSold && soldPriceVal != null) ...[
            const SizedBox(height: 14),
            Divider(height: 1, color: borderColor),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.salePriceLabel,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: muted,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        fmtMoney(soldPriceVal, assetCurrSym),
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white : Colors.black,
                        ),
                      ),
                    ],
                  ),
                ),
                if (d.saleProceedsAmount != null)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.l10n.proceedsReceived,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: muted,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          fmtMoney(
                            d.saleProceedsAmount!,
                            getCurrencySymbol(
                              d.saleProceedsCurrency ?? account.currency,
                              isAr: isAr,
                            ),
                          ),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: badgeColor,
                          ),
                        ),
                        if (d.saleFinancialAccountName != null)
                          Text(
                            d.saleExchangeRate != null &&
                                    d.saleExchangeRate! != 1.0
                                ? '${d.saleFinancialAccountName!} (×${d.saleExchangeRate!.toStringAsFixed(2)})'
                                : d.saleFinancialAccountName!,
                            style: TextStyle(fontSize: 11, color: muted),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (d.hasReliableCostBasis && d.realizedProfitLoss != null) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    context.l10n.realizedProfitLoss,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: muted,
                    ),
                  ),
                  Text(
                    '${d.realizedProfitLoss! >= 0 ? '+' : '-'}${fmtMoney(d.realizedProfitLoss!.abs(), assetCurrSym)}',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: d.realizedProfitLoss! >= 0
                          ? (isDark
                                ? const Color(0xFF10B981)
                                : const Color(0xFF059669))
                          : const Color(0xFFEF4444),
                    ),
                  ),
                ],
              ),
            ] else
              Text(
                context.l10n.costBasisUnavailableNotice,
                style: TextStyle(fontSize: 11.5, color: muted),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildArchivedTransactionsCard(
    bool isDark,
    bool isAr,
    AccountItem account,
  ) {
    final txs = _details?.transactions ?? const <AssetTransactionItem>[];
    if (txs.isEmpty) return const SizedBox.shrink();
    final numberFormat = NumberFormat('#,##0.##', 'en_US');
    final dateFmt = DateFormat('d MMM yyyy', isAr ? 'ar' : 'en');
    final cardBg = isDark ? const Color(0xFF191920) : const Color(0xFFF9FAFC);
    final borderColor = isDark
        ? const Color(0xFF292934)
        : const Color(0xFFE8EAEE);
    final muted = isDark ? const Color(0xFF9CA3AF) : const Color(0xFF6B7280);
    final currSym = getCurrencySymbol(account.currency, isAr: isAr);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.transactions,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : Colors.black,
            ),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < txs.length; i++) ...[
            if (i > 0) Divider(height: 14, color: borderColor),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        txs[i].title.isNotEmpty ? txs[i].title : txs[i].type,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white : Colors.black,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${dateFmt.format(txs[i].transactionDate.toLocal())}${txs[i].financialAccountName != null ? ' · ${txs[i].financialAccountName}' : ''}',
                        style: TextStyle(fontSize: 11.5, color: muted),
                      ),
                    ],
                  ),
                ),
                Text(
                  isAr
                      ? '${numberFormat.format(txs[i].amount)} $currSym'
                      : '$currSym ${numberFormat.format(txs[i].amount)}',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: txs[i].type.toLowerCase() == 'sell'
                        ? (isDark
                              ? const Color(0xFF10B981)
                              : const Color(0xFF059669))
                        : (isDark ? Colors.white : Colors.black),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ==========================================
  // HERO VALUATION CARD
  // ==========================================
  Widget _buildHeroValuationCard(bool isDark, bool isAr, AccountItem account) {
    final d = _details!;
    final cardBg = isDark ? const Color(0xFF191920) : const Color(0xFFF9FAFC);
    final borderColor = isDark
        ? const Color(0xFF292934)
        : const Color(0xFFE8EAEE);

    final numberFormat = NumberFormat('#,##0.##', 'en_US');
    final formattedValue = numberFormat.format(d.currentValue);
    final formattedCapital = numberFormat.format(d.totalInvestedCapital);

    final isDiffPositive = d.valueDifference > 0;
    final isDiffNegative = d.valueDifference < 0;
    final Color diffColor = isDiffPositive
        ? (isDark ? const Color(0xFF10B981) : const Color(0xFF059669))
        : (isDiffNegative
              ? const Color(0xFFEF4444)
              : (isDark ? const Color(0xFF9CA3AF) : const Color(0xFF4B5563)));
    final diffSign = isDiffPositive ? '+' : '';
    final percentChange = d.totalInvestedCapital > 0
        ? (d.valueDifference / d.totalInvestedCapital) * 100
        : 0.0;
    final formattedPercent = percentChange != 0
        ? ' (${isDiffPositive ? '+' : ''}${percentChange.toStringAsFixed(1)}%)'
        : '';
    final formattedDiff =
        '$diffSign${numberFormat.format(d.valueDifference)} ${account.currency}$formattedPercent';

    String lastUpdatedText = context.l10n.manualNoValuationYet;
    if (d.lastValuationDate != null) {
      lastUpdatedText = DateFormat(
        'd MMM yyyy',
        isAr ? 'ar' : 'en',
      ).format(d.lastValuationDate!);
    }

    final cat = account.propertyCategory?.toLowerCase();
    final costBasisLabel = cat == 'fund'
        ? (context.l10n.totalDeposited)
        : (cat == 'business'
              ? (context.l10n.investedCapital)
              : (context.l10n.purchasePrice));

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                context.l10n.currentMarketValue,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.grey[400] : Colors.grey[600],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white10
                      : Colors.black.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  context.l10n.manualValuation,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.grey[300] : Colors.grey[700],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                formattedValue,
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.6,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                account.currency,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.grey[300] : Colors.grey[700],
                ),
              ),
            ],
          ),
          if (!account.isArchived &&
              account.autoEstimateValue &&
              _details?.estimatedValue != null) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.05)
                    : const Color(0xFFF4F4F5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            CupertinoIcons.waveform_path,
                            size: 14,
                            color: isDark
                                ? const Color(0xFF34D399)
                                : const Color(0xFF059669),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            isAr ? 'تقدير استرشادي' : 'Indicative estimate',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? Colors.grey[200]
                                  : Colors.grey[800],
                            ),
                          ),
                        ],
                      ),
                      Text(
                        '${numberFormat.format(_details!.estimatedValue!)} ${account.currency}',
                        textDirection: ui.TextDirection.ltr,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: isDark
                              ? const Color(0xFF34D399)
                              : const Color(0xFF059669),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    () {
                      final rateVal = account.estimateRateYearly ?? 0;
                      final rateStr = rateVal
                          .toStringAsFixed(1)
                          .replaceFirst(RegExp(r'\.0$'), '');
                      final sign = account.estimateDirection == 'down'
                          ? '-'
                          : '+';
                      final baseDate =
                          _details?.lastValuationDate ??
                          account.lastValuationDate;
                      final dateStr = baseDate != null
                          ? DateFormat(
                              'd MMM yyyy',
                              isAr ? 'ar' : 'en',
                            ).format(baseDate.toLocal())
                          : null;
                      if (isAr) {
                        return dateStr != null
                            ? '$sign$rateStr% سنويًا من آخر تقييم في $dateStr · لا يغيّر الرصيد'
                            : '$sign$rateStr% سنويًا · تقدير منفصل لا يغيّر الرصيد';
                      }
                      return dateStr != null
                          ? '$sign$rateStr%/yr from last valuation on $dateStr · Does not change balance'
                          : '$sign$rateStr%/yr · Separate estimate, does not change balance';
                    }(),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: isDark ? Colors.grey[400] : Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Divider(height: 1, color: borderColor),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      costBasisLabel,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: isDark ? Colors.grey[400] : Colors.grey[600],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$formattedCapital ${account.currency}',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.grey[200] : Colors.grey[800],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.valueDifference,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: isDark ? Colors.grey[400] : Colors.grey[600],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      formattedDiff,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: diffColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                Icons.history_toggle_off_rounded,
                size: 13,
                color: isDark ? Colors.grey[500] : Colors.grey[400],
              ),
              const SizedBox(width: 5),
              Text(
                '${context.l10n.lastValuation} $lastUpdatedText',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: isDark ? Colors.grey[400] : Colors.grey[500],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================
  // OPERATING SUMMARY CARD
  // ==========================================
  Widget _buildOperatingSummaryCard(bool isDark, bool isAr) {
    final d = _details!;
    final cardBg = isDark ? const Color(0xFF191920) : const Color(0xFFF9FAFC);
    final borderColor = isDark
        ? const Color(0xFF292934)
        : const Color(0xFFE8EAEE);
    final numberFormat = NumberFormat('#,##0.##', 'en_US');

    final isProfitPositive = d.netOperatingProfit > 0;
    final isProfitNegative = d.netOperatingProfit < 0;
    final Color profitColor = isProfitPositive
        ? (isDark ? const Color(0xFF10B981) : const Color(0xFF059669))
        : (isProfitNegative
              ? const Color(0xFFEF4444)
              : (isDark ? const Color(0xFF9CA3AF) : const Color(0xFF4B5563)));
    final profitSign = isProfitPositive ? '+' : '';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.receipt_long_rounded,
                size: 17,
                color: isDark ? Colors.white70 : Colors.black87,
              ),
              const SizedBox(width: 8),
              Text(
                context.l10n.operatingPerformance,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            context.l10n.revenuesExpensesFromRunningTheAsset,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: isDark ? Colors.grey[400] : Colors.grey[600],
              height: 1.3,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color:
                        (isDark
                                ? const Color(0xFF10B981)
                                : const Color(0xFF059669))
                            .withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.revenues,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? const Color(0xFF10B981)
                              : const Color(0xFF059669),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '+${numberFormat.format(d.totalRevenues)}',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: isDark
                              ? const Color(0xFF10B981)
                              : const Color(0xFF059669),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.expenses,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFEF4444),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '-${numberFormat.format(d.totalExpenses)}',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFEF4444),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: profitColor.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.netOperating,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: profitColor,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '$profitSign${numberFormat.format(d.netOperatingProfit)}',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: profitColor,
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
    );
  }

  // ==========================================
  // CAPITAL MOVEMENTS CARD
  // ==========================================
  Widget _buildCapitalMovementsCard(bool isDark, bool isAr, String? cat) {
    final d = _details!;
    final cardBg = isDark ? const Color(0xFF191920) : const Color(0xFFF9FAFC);
    final borderColor = isDark
        ? const Color(0xFF292934)
        : const Color(0xFFE8EAEE);
    final numberFormat = NumberFormat('#,##0.##', 'en_US');

    double capitalAdded = 0.0;
    double capitalWithdrawn = 0.0;
    for (final t in d.transactions) {
      final typeLower = t.type.toLowerCase();
      if ((typeLower == 'addcapital' || typeLower == 'topup') &&
          !t.isInitialFunding) {
        capitalAdded += t.amount;
      } else if (typeLower == 'withdrawcapital' || typeLower == 'withdraw') {
        capitalWithdrawn += t.amount;
      }
    }

    final initialCapital =
        d.purchasePrice ??
        (d.totalInvestedCapital - capitalAdded + capitalWithdrawn);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.account_balance_wallet_rounded,
                size: 17,
                color: isDark ? Colors.white70 : Colors.black87,
              ),
              const SizedBox(width: 8),
              Text(
                context.l10n.capitalMovements,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            context.l10n.fundsTransferredBetweenFinancialWalletsAnd,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: isDark ? Colors.grey[400] : Colors.grey[600],
              height: 1.3,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF24242C)
                        : const Color(0xFFF3F4F6),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.initialCapital,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.grey[400] : Colors.grey[600],
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        numberFormat.format(initialCapital),
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white : Colors.black,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color:
                        (isDark
                                ? const Color(0xFF10B981)
                                : const Color(0xFF059669))
                            .withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.additionsTopUp,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? const Color(0xFF10B981)
                              : const Color(0xFF059669),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '+${numberFormat.format(capitalAdded)}',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: isDark
                              ? const Color(0xFF10B981)
                              : const Color(0xFF059669),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.withdrawals,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFEF4444),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '-${numberFormat.format(capitalWithdrawn)}',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFEF4444),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF24242C) : const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  context.l10n.netInvestedCapital,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.grey[300] : Colors.grey[700],
                  ),
                ),
                Text(
                  '${numberFormat.format(d.totalInvestedCapital)} ${d.account.currency}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : Colors.black,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // FUND METRICS CARD (MMF)
  // ==========================================
  Widget _buildFundMetricsCard(bool isDark, bool isAr) {
    final d = _details!;
    final cardBg = isDark ? const Color(0xFF191920) : const Color(0xFFF9FAFC);
    final borderColor = isDark
        ? const Color(0xFF292934)
        : const Color(0xFFE8EAEE);
    final currentAccount = d.account;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.pie_chart_outline_rounded,
                    size: 17,
                    color: isDark ? Colors.white70 : Colors.black87,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    context.l10n.fundPerformance,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : Colors.black,
                    ),
                  ),
                ],
              ),
              if (currentAccount.annualYieldRate != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color:
                        (isDark
                                ? const Color(0xFF10B981)
                                : const Color(0xFF059669))
                            .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${currentAccount.annualYieldRate}% ${context.l10n.estYield}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isDark
                          ? const Color(0xFF10B981)
                          : const Color(0xFF059669),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            context.l10n.theAnnouncedRateIsAnEstimate,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: isDark ? Colors.grey[400] : Colors.grey[600],
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // ACTION BUTTONS BAR
  // ==========================================
  Widget _buildActionButtonsBar(bool isDark, bool isAr, String? cat) {
    if (cat == 'fund') {
      // Money Market Fund: Top up · Withdraw · حدّث القيمة · المزيد
      return Row(
        children: [
          Expanded(
            child: _buildActionButton(
              icon: Icons.add_rounded,
              label: context.l10n.topUp,
              color: isDark ? const Color(0xFF10B981) : const Color(0xFF059669),
              onTap: () => _showTopUpDialog(isDark, isAr),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _buildActionButton(
              icon: Icons.remove_rounded,
              label: context.l10n.withdraw,
              color: const Color(0xFFEF4444),
              onTap: () => _showWithdrawDialog(isDark, isAr),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _buildActionButton(
              icon: Icons.tune_rounded,
              label: context.l10n.update2,
              color: isDark ? Colors.white : Colors.black,
              onTap: () => _showUpdateValueDialog(isDark, isAr),
            ),
          ),
          const SizedBox(width: 8),
          _buildMoreButton(isDark, isAr, cat),
        ],
      );
    }

    final catLower = cat?.toLowerCase();
    final isFourAsset =
        catLower == 'car' ||
        catLower == 'apartment' ||
        catLower == 'business' ||
        catLower == 'other' ||
        catLower == 'somethingelse';

    if (!isFourAsset) {
      // Stocks & Crypto or other non-four-asset categories: keep original 4-button row
      return Row(
        children: [
          Expanded(
            child: _buildActionButton(
              icon: Icons.tune_rounded,
              label: context.l10n.update2,
              color: isDark ? Colors.white : Colors.black,
              onTap: () => _showUpdateValueDialog(isDark, isAr),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _buildActionButton(
              icon: Icons.arrow_downward_rounded,
              label: context.l10n.income2,
              color: isDark ? const Color(0xFF10B981) : const Color(0xFF059669),
              onTap: () => _showRecordIncomeDialog(isDark, isAr),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _buildActionButton(
              icon: Icons.arrow_upward_rounded,
              label: context.l10n.expense2,
              color: const Color(0xFFEF4444),
              onTap: () => _showRecordExpenseDialog(isDark, isAr),
            ),
          ),
          const SizedBox(width: 8),
          _buildMoreButton(isDark, isAr, cat),
        ],
      );
    }

    // Car / Apartment / Business / Something else you own:
    // Add Transaction · Top up · Withdraw · Record value · More (horizontally scrollable)
    final accentGreen = isDark
        ? const Color(0xFF10B981)
        : const Color(0xFF059669);
    final valueColor = isDark ? Colors.white : Colors.black;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          SizedBox(
            width: 98,
            child: _buildActionButton(
              icon: Icons.swap_vert_rounded,
              label: isAr ? 'أضف عملية' : 'Add Transaction',
              color: accentGreen,
              onTap: () => _showRecordIncomeDialog(isDark, isAr),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 84,
            child: _buildActionButton(
              icon: Icons.add_rounded,
              label: isAr ? 'إيداع' : 'Top up',
              color: accentGreen,
              onTap: () => _showAddCapitalDialog(isDark, isAr),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 84,
            child: _buildActionButton(
              icon: Icons.remove_rounded,
              label: isAr ? 'سحب' : 'Withdraw',
              color: const Color(0xFFEF4444),
              onTap: () => _showWithdrawCapitalDialog(isDark, isAr),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 92,
            child: _buildActionButton(
              icon: Icons.tune_rounded,
              label: context.l10n.recordValue,
              color: valueColor,
              onTap: () => _showUpdateValueDialog(isDark, isAr),
            ),
          ),
          const SizedBox(width: 8),
          _buildMoreButton(isDark, isAr, cat),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withValues(alpha: 0.25), width: 1),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 20, color: color),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMoreButton(bool isDark, bool isAr, String? cat) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          _showMoreActionsSheet(isDark, isAr, cat);
        },
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: 52,
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF22222A) : const Color(0xFFF1F3F5),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isDark ? const Color(0xFF33333F) : const Color(0xFFE2E4E8),
              width: 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.more_horiz_rounded,
                size: 20,
                color: isDark ? Colors.grey[300] : Colors.grey[700],
              ),
              const SizedBox(height: 4),
              Text(
                context.l10n.more,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.grey[300] : Colors.grey[700],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // MORE ACTIONS SHEET
  // ==========================================
  Future<T?> _presentGlassSheet<T>({
    required BuildContext context,
    required bool isDark,
    double halfSize = 0.62,
    double fullSize = 0.90,
    GlassSheetState initialState = GlassSheetState.half,
    required WidgetBuilder builder,
  }) {
    final surface = isDark ? const Color(0xFF16161A) : const Color(0xFFF7F8F8);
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

    return GlassModalSheet.show<T>(
      context: context,
      useRootNavigator: true,
      platformViewBackdrop: false,
      halfSize: halfSize,
      fullSize: fullSize,
      initialState: initialState,
      topBorderRadius: 38,
      fullTopBorderRadius: 38,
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
      settings: glassSettings,
      halfSettings: glassSettings,
      fullSettings: glassSettings,
      builder: (sheetContext) => Material(
        type: MaterialType.transparency,
        child: DefaultTextStyle(
          style: Theme.of(
            sheetContext,
          ).textTheme.bodyMedium!.copyWith(decoration: TextDecoration.none),
          child: builder(sheetContext),
        ),
      ),
    );
  }

  void _showMoreActionsSheet(bool isDark, bool isAr, String? cat) {
    Widget buildActionsBody(BuildContext ctx, {required bool isIosSheet}) {
      final dividerColor = isDark
          ? const Color(0xFF2A2A35)
          : const Color(0xFFECEEF2);
      final cardBg = isDark ? const Color(0xFF23252B) : Colors.white;
      final listContent = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isIosSheet) ...[
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 12),
              child: Row(
                children: [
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
                      Navigator.pop(ctx);
                    },
                    icon: Icon(
                      CupertinoIcons.xmark,
                      size: 22,
                      color: isDark ? Colors.white : const Color(0xFF18181B),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      context.l10n.more,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : Colors.black,
                      ),
                    ),
                  ),
                  const SizedBox(width: 44),
                ],
              ),
            ),
          ] else
            Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: isDark ? Colors.white24 : Colors.black12,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          Container(
            decoration: isIosSheet
                ? BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: dividerColor, width: 0.8),
                  )
                : null,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // iOS primary quick actions inside More sheet
                if (Platform.isIOS) ...[
                  if (cat == 'fund') ...[
                    ListTile(
                      leading: const Icon(
                        Icons.remove_circle_outline_rounded,
                        color: Color(0xFFEF4444),
                      ),
                      title: Text(
                        context.l10n.withdraw,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white : Colors.black,
                        ),
                      ),
                      onTap: () {
                        Navigator.pop(ctx);
                        _showWithdrawDialog(isDark, isAr);
                      },
                    ),
                    Divider(height: 1, color: dividerColor),
                    ListTile(
                      leading: Icon(
                        Icons.refresh_rounded,
                        color: isDark ? Colors.white70 : Colors.black87,
                      ),
                      title: Text(
                        context.l10n.update,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white : Colors.black,
                        ),
                      ),
                      onTap: () {
                        Navigator.pop(ctx);
                        _showUpdateValueDialog(isDark, isAr);
                      },
                    ),
                    Divider(height: 1, color: dividerColor),
                  ] else ...[
                    ListTile(
                      leading: const Icon(
                        Icons.add_circle_outline_rounded,
                        color: Color(0xFF22C55E),
                      ),
                      title: Text(
                        context.l10n.income,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white : Colors.black,
                        ),
                      ),
                      onTap: () {
                        Navigator.pop(ctx);
                        _showRecordIncomeDialog(isDark, isAr);
                      },
                    ),
                    Divider(height: 1, color: dividerColor),
                    ListTile(
                      leading: const Icon(
                        Icons.remove_circle_outline_rounded,
                        color: Color(0xFFEF4444),
                      ),
                      title: Text(
                        context.l10n.expense,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white : Colors.black,
                        ),
                      ),
                      onTap: () {
                        Navigator.pop(ctx);
                        _showRecordExpenseDialog(isDark, isAr);
                      },
                    ),
                    Divider(height: 1, color: dividerColor),
                  ],
                ],

                // Valuation update method & reminder (non-fund assets on Android / More sheet)
                if (cat != 'fund') ...[
                  ListTile(
                    leading: Icon(
                      CupertinoIcons.waveform_path,
                      color: isDark ? Colors.white70 : const Color(0xFF444444),
                    ),
                    title: Text(
                      (_details?.account.autoEstimateValue ?? false)
                          ? (isAr
                                ? 'تقدير سنوي للقيمة'
                                : 'Yearly value estimate')
                          : (isAr
                                ? 'تتغير فقط عند تسجيلها'
                                : 'Moves only when you record it'),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white : Colors.black,
                      ),
                    ),
                    subtitle: Text(
                      (_details?.account.autoEstimateValue ?? false)
                          ? (isAr
                                ? 'تقدير استرشادي؛ القيمة المسجّلة لا تتغير'
                                : 'An estimate; the recorded value stays unchanged')
                          : (isAr
                                ? 'سجّل قيمتها بنفسك وحدد موعد تذكيرك'
                                : 'Record the value yourself and choose a reminder'),
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? Colors.grey[400] : Colors.grey[600],
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      _showValuationPreferencesSheet(isDark, isAr);
                    },
                  ),
                  Divider(height: 1, color: dividerColor),
                ],

                // Capital additions for Car, Apartment, Business, Something else (isolated from stocks_crypto & fund)
                if (cat == 'car' ||
                    cat == 'apartment' ||
                    cat == 'business' ||
                    cat == 'other' ||
                    cat == 'somethingelse') ...[
                  ListTile(
                    leading: const Icon(
                      Icons.account_balance_wallet_rounded,
                      color: Color(0xFF22C55E),
                    ),
                    title: Text(
                      context.l10n.addCapital,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white : Colors.black,
                      ),
                    ),
                    subtitle: Text(
                      context.l10n.transferMoneyFromAWalletInto,
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? Colors.grey[400] : Colors.grey[600],
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      _showAddCapitalDialog(isDark, isAr);
                    },
                  ),
                  Divider(height: 1, color: dividerColor),
                  ListTile(
                    leading: const Icon(
                      Icons.move_down_rounded,
                      color: Color(0xFFEF4444),
                    ),
                    title: Text(
                      context.l10n.withdrawCapitalToWallet,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white : Colors.black,
                      ),
                    ),
                    subtitle: Text(
                      context.l10n.withdrawCapitalBackToAFinancial,
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? Colors.grey[400] : Colors.grey[600],
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      _showWithdrawCapitalDialog(isDark, isAr);
                    },
                  ),
                  Divider(height: 1, color: dividerColor),
                ],

                // Sell Asset option (for Car, Apartment, Business, Other)
                if (cat != 'fund') ...[
                  ListTile(
                    leading: Icon(
                      Icons.sell_rounded,
                      color: isDark ? Colors.white70 : Colors.black87,
                    ),
                    title: Text(
                      cat == 'business'
                          ? (context.l10n.sellBusinessAsset)
                          : (context.l10n.sellAsset),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white : Colors.black,
                      ),
                    ),
                    subtitle: Text(
                      context.l10n.recordSaleAmountAndTransferTo,
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? Colors.grey[400] : Colors.grey[600],
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      _showSellAssetDialog(isDark, isAr);
                    },
                  ),
                  Divider(height: 1, color: dividerColor),
                ],

                // Edit
                ListTile(
                  leading: Icon(
                    Icons.edit_rounded,
                    color: isDark ? Colors.white70 : Colors.black87,
                  ),
                  title: Text(
                    context.l10n.editAsset,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : Colors.black,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _showSettingsSheet(context, isDark, isAr);
                  },
                ),
                Divider(height: 1, color: dividerColor),

                // Delete
                ListTile(
                  leading: const Icon(
                    Icons.delete_outline_rounded,
                    color: Color(0xFFEF4444),
                  ),
                  title: Text(
                    context.l10n.deleteAsset,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFEF4444),
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _showDeleteAssetAlert(isDark, isAr);
                  },
                ),
              ],
            ),
          ),
        ],
      );

      if (isIosSheet) {
        final bottomInset = MediaQueryData.fromView(
          View.of(context),
        ).padding.bottom;
        return ListView(
          controller: ScrollControllerProvider.of(ctx)?.controller,
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          padding: EdgeInsets.fromLTRB(16, 4, 16, bottomInset + 20),
          children: [listContent],
        );
      }

      final bgColor = isDark ? const Color(0xFF1B1B22) : Colors.white;
      return Material(
        color: bgColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          child: SafeArea(child: SingleChildScrollView(child: listContent)),
        ),
      );
    }

    if (Platform.isIOS) {
      _presentGlassSheet<void>(
        context: context,
        isDark: isDark,
        halfSize: 0.62,
        fullSize: 0.84,
        initialState: GlassSheetState.half,
        builder: (ctx) => buildActionsBody(ctx, isIosSheet: true),
      );
    } else {
      showModalBottomSheet(
        context: context,
        backgroundColor: Colors.transparent,
        isScrollControlled: true,
        builder: (ctx) => buildActionsBody(ctx, isIosSheet: false),
      );
    }
  }

  // ==========================================
  // DIALOGS & ACTIONS
  // ==========================================

  // 1. RECORD VALUE DIALOG (تسجيل القيمة) — Reference "Record value" Sheet
  Future<void> _showUpdateValueDialog(bool isDark, bool isAr) async {
    final account = _details?.account ?? widget.account;
    var didUpdate = false;
    await AssetAccountDetailsModal.showValuationSheet(
      context,
      account: account,
      currentValue: _details?.currentValue ?? account.balance,
      onAccountUpdated: () async {
        didUpdate = true;
        widget.onAccountUpdated();
      },
    );
    if (didUpdate && mounted) {
      Navigator.of(context).pop();
    }
  }

  // 2. RECORD INCOME DIALOG (سجّل إيراد)
  void _showRecordIncomeDialog(bool isDark, bool isAr) {
    _showOperatingTransactionSheet(isDark, isAr, initialIsIncome: true);
  }

  // 3. RECORD EXPENSE DIALOG (سجّل مصروف)
  void _showRecordExpenseDialog(bool isDark, bool isAr) {
    _showOperatingTransactionSheet(isDark, isAr, initialIsIncome: false);
  }

  // UNIFIED ADD-TRANSACTION-STYLE SHEET (Income | Expense with Transfer-style direction)
  Future<void> _showOperatingTransactionSheet(
    bool isDark,
    bool isAr, {
    required bool initialIsIncome,
  }) async {
    final assetAccount = _details?.account ?? widget.account;
    var didUpdate = false;
    await AssetAccountDetailsModal.showOperatingTransactionSheet(
      context,
      account: assetAccount,
      availableFinancialAccounts: widget.availableFinancialAccounts,
      initialIsIncome: initialIsIncome,
      onAccountUpdated: () async {
        didUpdate = true;
        widget.onAccountUpdated();
      },
    );
    if (didUpdate && mounted) {
      Navigator.of(context).pop();
    }
  }

  // 4. TOP UP DIALOG (MMF)
  void _showTopUpDialog(bool isDark, bool isAr) {
    final amountController = TextEditingController();
    DateTime selectedDate = DateTime.now();
    final noteController = TextEditingController();
    String? selectedFinancialAccId =
        widget.availableFinancialAccounts.isNotEmpty
        ? widget.availableFinancialAccounts.first.id
        : null;

    _showCustomActionSheet(
      title: context.l10n.topUpFund,
      subtitle: context.l10n.transferMoneyFromAWalletInto2,
      content: StatefulBuilder(
        builder: (ctx, setDialogState) {
          return Column(
            children: [
              _buildAmountField(amountController, isDark, isAr),
              const SizedBox(height: 14),
              _buildFinancialAccountPicker(
                label: context.l10n.sourceFinancialWallet,
                selectedId: selectedFinancialAccId,
                accounts: widget.availableFinancialAccounts,
                isDark: isDark,
                isAr: isAr,
                onSelected: (id) =>
                    setDialogState(() => selectedFinancialAccId = id),
              ),
              const SizedBox(height: 14),
              _buildDatePickerTile(
                selectedDate,
                isDark,
                isAr,
                (newDate) => setDialogState(() => selectedDate = newDate),
              ),
              const SizedBox(height: 14),
              _buildNoteField(noteController, isDark, isAr),
            ],
          );
        },
      ),
      confirmLabel: context.l10n.confirmTopUp,
      onConfirm: () async {
        final amount = double.tryParse(
          amountController.text.trim().replaceAll(',', ''),
        );
        if (amount == null || amount <= 0) {
          MessageService.showError(
            context: context,
            message: context.l10n.pleaseEnterValidAmount,
          );
          return;
        }

        try {
          await _accountRepo.addAssetTransaction(widget.account.id, {
            'type': 'TopUp',
            'amount': amount,
            'transactionDate': selectedDate.toIso8601String(),
            'title': context.l10n.topUp3,
            'notes': noteController.text.trim().isNotEmpty
                ? noteController.text.trim()
                : null,
            'financialAccountId': selectedFinancialAccId != null
                ? int.tryParse(selectedFinancialAccId!)
                : null,
          });
          widget.onAccountUpdated();
          if (mounted) {
            MessageService.showSuccess(
              context: context,
              message: context.l10n.topUpSuccessful,
            );
            Navigator.of(context).pop();
          }
        } catch (e) {
          if (mounted) {
            MessageService.showError(context: context, message: e.toString());
          }
        }
      },
    );
  }

  // 5. WITHDRAW DIALOG (MMF)
  void _showWithdrawDialog(bool isDark, bool isAr) {
    final amountController = TextEditingController();
    DateTime selectedDate = DateTime.now();
    final noteController = TextEditingController();
    String? selectedFinancialAccId =
        widget.availableFinancialAccounts.isNotEmpty
        ? widget.availableFinancialAccounts.first.id
        : null;

    _showCustomActionSheet(
      title: context.l10n.withdrawFromFund,
      subtitle: context.l10n.transferMoneyFromTheFundBack,
      content: StatefulBuilder(
        builder: (ctx, setDialogState) {
          return Column(
            children: [
              _buildAmountField(amountController, isDark, isAr),
              const SizedBox(height: 14),
              _buildFinancialAccountPicker(
                label: context.l10n.destinationFinancialWallet,
                selectedId: selectedFinancialAccId,
                accounts: widget.availableFinancialAccounts,
                isDark: isDark,
                isAr: isAr,
                onSelected: (id) =>
                    setDialogState(() => selectedFinancialAccId = id),
              ),
              const SizedBox(height: 14),
              _buildDatePickerTile(
                selectedDate,
                isDark,
                isAr,
                (newDate) => setDialogState(() => selectedDate = newDate),
              ),
              const SizedBox(height: 14),
              _buildNoteField(noteController, isDark, isAr),
            ],
          );
        },
      ),
      confirmLabel: context.l10n.confirmWithdrawal,
      onConfirm: () async {
        final amount = double.tryParse(
          amountController.text.trim().replaceAll(',', ''),
        );
        if (amount == null || amount <= 0) {
          MessageService.showError(
            context: context,
            message: context.l10n.pleaseEnterValidAmount,
          );
          return;
        }

        final currentAvailable =
            _details?.currentValue ?? widget.account.balance;
        if (amount > currentAvailable) {
          MessageService.showError(
            context: context,
            message: context.l10n.assetWithdrawalExceedsBalance(
              amount.toString(),
              currentAvailable.toString(),
              widget.account.currency,
            ),
          );
          return;
        }

        try {
          await _accountRepo.addAssetTransaction(widget.account.id, {
            'type': 'Withdraw',
            'amount': amount,
            'transactionDate': selectedDate.toIso8601String(),
            'title': context.l10n.withdrawal,
            'notes': noteController.text.trim().isNotEmpty
                ? noteController.text.trim()
                : null,
            'financialAccountId': selectedFinancialAccId != null
                ? int.tryParse(selectedFinancialAccId!)
                : null,
          });
          widget.onAccountUpdated();
          if (mounted) {
            MessageService.showSuccess(
              context: context,
              message: context.l10n.withdrawalSuccessful,
            );
            Navigator.of(context).pop();
          }
        } catch (e) {
          if (mounted) {
            MessageService.showError(context: context, message: e.toString());
          }
        }
      },
    );
  }

  // 6. TOP UP / ADD CAPITAL SHEET (Car, Apartment, Business, Something else)
  Future<void> _showAddCapitalDialog(bool isDark, bool isAr) async {
    final account = _details?.account ?? widget.account;
    await AssetAccountDetailsModal.showCapitalSheet(
      context,
      account: account,
      availableFinancialAccounts: widget.availableFinancialAccounts,
      isTopUp: true,
      recoverableCapital: _details?.totalInvestedCapital,
      onAccountUpdated: () async {
        widget.onAccountUpdated();
        await _loadDetails();
      },
    );
  }

  // 7. WITHDRAW CAPITAL SHEET (Car, Apartment, Business, Something else)
  Future<void> _showWithdrawCapitalDialog(bool isDark, bool isAr) async {
    final account = _details?.account ?? widget.account;
    await AssetAccountDetailsModal.showCapitalSheet(
      context,
      account: account,
      availableFinancialAccounts: widget.availableFinancialAccounts,
      isTopUp: false,
      recoverableCapital: _details?.totalInvestedCapital,
      onAccountUpdated: () async {
        widget.onAccountUpdated();
        await _loadDetails();
      },
    );
  }

  // 8. SELL ASSET DIALOG (بيع الأصل) — Option 1 Editorial Underline Sheet
  Future<void> _showSellAssetDialog(bool isDark, bool isAr) async {
    final account = _details?.account ?? widget.account;
    if (account.isArchived) return;
    DateTime? lastTxDate = account.lastValuationDate;
    final txs = _details?.transactions ?? const [];
    for (final tx in txs) {
      if (lastTxDate == null || tx.transactionDate.isAfter(lastTxDate)) {
        lastTxDate = tx.transactionDate;
      }
    }
    var didSell = false;
    await AssetAccountDetailsModal.showSellAssetSheet(
      context,
      account: account,
      availableFinancialAccounts: widget.availableFinancialAccounts,
      purchaseBasis: _details?.totalInvestedCapital,
      hasReliableCostBasis:
          _details?.hasReliableCostBasis ??
          (account.hasExplicitPurchasePrice &&
              (account.purchasePrice ?? 0) > 0),
      currentValue: _details?.currentValue ?? account.balance,
      lastTransactionDate: lastTxDate,
      onAccountUpdated: () async {
        didSell = true;
        widget.onAccountUpdated();
      },
    );
    if (didSell && mounted) {
      Navigator.of(context).pop();
    }
  }

  // 9. DELETE ASSET ALERT (3-Choice Alert in strict order)
  Future<void> _showDeleteAssetAlert(bool isDark, bool isAr) async {
    final currentAccount = _details?.account ?? widget.account;
    if (currentAccount.isArchived) return;
    final snapshotBalance = _details?.currentValue ?? currentAccount.balance;
    final numberFormat = NumberFormat('#,##0.##', 'en_US');
    final balanceStr = numberFormat.format(snapshotBalance);
    final currencySym = getCurrencySymbol(currentAccount.currency, isAr: isAr);
    final formattedValue = isAr
        ? '$balanceStr $currencySym'
        : '$currencySym $balanceStr';
    final activeWallets = widget.availableFinancialAccounts
        .where((a) => a.isLiquidPaymentAccount)
        .toList();
    final defaultWallet = activeWallets.where((a) => a.isMain).firstOrNull;
    final fromCurr = currentAccount.currency.trim().toUpperCase();
    final toCurr = defaultWallet?.currency.trim().toUpperCase();
    final bool needsFx =
        defaultWallet != null && toCurr != null && fromCurr != toCurr;

    double? snapshotRate = needsFx ? null : 1.0;
    if (needsFx && snapshotBalance > 0) {
      try {
        snapshotRate = await _accountRepo.getExchangeRate(fromCurr, toCurr);
      } catch (_) {
        snapshotRate = null;
      }
      if (!mounted) return;
    }

    final bool hasValidRate =
        !needsFx || (snapshotRate != null && snapshotRate > 0);
    final double? snapshotProceeds =
        (snapshotBalance > 0 &&
            defaultWallet != null &&
            hasValidRate &&
            snapshotRate != null)
        ? double.parse((snapshotBalance * snapshotRate).toStringAsFixed(2))
        : null;
    final walletCurrSym = defaultWallet != null
        ? getCurrencySymbol(defaultWallet.currency, isAr: isAr)
        : currencySym;
    final formattedProceeds = snapshotProceeds != null
        ? (isAr
              ? '${numberFormat.format(snapshotProceeds)} $walletCurrSym'
              : '$walletCurrSym ${numberFormat.format(snapshotProceeds)}')
        : formattedValue;

    final transferOptionLabel = defaultWallet != null
        ? context.l10n.transferNamedValueToDefaultWallet(
            formattedProceeds,
            defaultWallet.name,
          )
        : context.l10n.transferValueToDefaultWalletThen;

    final bool fxUnavailable = needsFx && snapshotBalance > 0 && !hasValidRate;

    final titleText = context.l10n.deleteAsset;
    final String messageText;
    if (fxUnavailable) {
      messageText = context.l10n.exchangeRateUnavailableForConversion(
        fromCurr,
        toCurr,
      );
    } else if (needsFx && snapshotBalance > 0 && snapshotRate != null) {
      final rateStr =
          '1 $fromCurr = ${snapshotRate.toStringAsFixed(4).replaceFirst(RegExp(r'\.?0+$'), '')} $toCurr';
      messageText = context.l10n.deleteAlertFxPreview(
        formattedValue,
        rateStr,
        formattedProceeds,
        defaultWallet.name,
      );
    } else {
      messageText = context.l10n.assetCurrentValuePrompt(
        balanceStr,
        currentAccount.currency,
      );
    }

    Future<void> handleTransferAndDelete() async {
      if (snapshotBalance <= 0) {
        if (mounted) {
          MessageService.showError(
            context: context,
            message: context.l10n.cannotTransferZeroValue,
          );
        }
        return;
      }
      if (defaultWallet == null) {
        if (mounted) {
          MessageService.showError(
            context: context,
            message: context.l10n.noEligibleDefaultWallet,
          );
        }
        return;
      }
      if (fxUnavailable) {
        if (mounted) {
          MessageService.showError(
            context: context,
            message: context.l10n.exchangeRateUnavailableForConversion(
              fromCurr,
              toCurr,
            ),
          );
        }
        return;
      }

      await _performDeleteAsset(
        'transferToDefault',
        isAr,
        targetFinancialAccountId: defaultWallet.id,
        exchangeRate: needsFx ? snapshotRate : null,
        expectedAssetValue: snapshotBalance,
        expectedExchangeRate: needsFx ? snapshotRate : null,
      );
    }

    if (Platform.isIOS) {
      NeoAlertDialog.show(
        context: context,
        title: titleText,
        message: messageText,
        actions: [
          if (!fxUnavailable)
            NeoDialogAction(
              title: transferOptionLabel,
              role: NeoDialogActionRole.standard,
              onPressed: () {
                handleTransferAndDelete();
              },
            ),
          NeoDialogAction(
            title: context.l10n.goneDeleteOnly,
            role: NeoDialogActionRole.destructive,
            onPressed: () {
              _performDeleteAsset('writeOff', isAr);
            },
          ),
          NeoDialogAction(
            title: context.l10n.cancel,
            role: NeoDialogActionRole.cancel,
            onPressed: () {},
          ),
        ],
      );
    } else {
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: isDark ? const Color(0xFF1C1C22) : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            titleText,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : Colors.black,
            ),
          ),
          content: Text(
            messageText,
            style: TextStyle(
              color: isDark ? Colors.grey[300] : Colors.grey[700],
            ),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          actions: [
            SizedBox(
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextButton(
                    onPressed: fxUnavailable
                        ? null
                        : () {
                            Navigator.of(ctx).pop();
                            handleTransferAndDelete();
                          },
                    child: Text(
                      transferOptionLabel,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _performDeleteAsset('writeOff', isAr);
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFFEF4444),
                    ),
                    child: Text(
                      context.l10n.goneDeleteOnly,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: Text(
                      context.l10n.cancel,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _performDeleteAsset(
    String option,
    bool isAr, {
    String? targetFinancialAccountId,
    double? exchangeRate,
    double? expectedAssetValue,
    double? expectedExchangeRate,
  }) async {
    try {
      await _accountRepo.deleteAssetWithOption(
        widget.account.id,
        option,
        targetFinancialAccountId: targetFinancialAccountId,
        exchangeRate: exchangeRate,
        expectedAssetValue: expectedAssetValue,
        expectedExchangeRate: expectedExchangeRate,
      );
      if (mounted) {
        Navigator.of(context).pop(); // Close details modal
        widget.onAccountDeleted();
        MessageService.showSuccess(
          context: context,
          message: context.l10n.assetDeletedSuccessfully,
        );
      }
    } catch (e) {
      if (mounted) {
        MessageService.showError(context: context, message: e.toString());
      }
    }
  }

  Future<void> _showValuationPreferencesSheet(bool isDark, bool isAr) async {
    final account = _details?.account ?? widget.account;
    final rateController = TextEditingController(
      text: (account.estimateRateYearly ?? 0) > 0
          ? account.estimateRateYearly!
                .toStringAsFixed(1)
                .replaceFirst(RegExp(r'\.0$'), '')
          : '',
    );
    var useEstimate = account.autoEstimateValue;
    var direction = account.estimateDirection == 'down' ? 'down' : 'up';
    var reminder = account.reminderFrequency ?? 'monthly';
    var saving = false;

    Widget buildSheet(BuildContext sheetContext) => StatefulBuilder(
      builder: (ctx, updateSheet) {
        final foreground = isDark ? Colors.white : const Color(0xFF09090B);
        final muted = isDark
            ? const Color(0xFFA1A1AA)
            : const Color(0xFF71717A);
        final sheetBg = isDark
            ? (Platform.isIOS
                  ? const Color(0xFF16161A)
                  : const Color(0xFF121214))
            : Colors.white;
        final cardBg = isDark
            ? (Platform.isIOS
                  ? const Color(0xFF242428)
                  : const Color(0xFF18181B))
            : const Color(0xFFFAFAFA);
        final trackBg = isDark
            ? const Color(0xFF1E1E22)
            : const Color(0xFFF4F4F5);
        final borderCol = isDark
            ? const Color(0xFF27272A)
            : const Color(0xFFE4E4E7);
        final fieldBg = isDark ? const Color(0xFF222226) : Colors.white;

        final rate = double.tryParse(
          rateController.text.trim().replaceAll(',', '.'),
        );
        final lastDate = account.lastValuationDate ?? DateTime.now();
        final days = DateTime.now().difference(lastDate).inDays.clamp(0, 36500);
        final yearlyFactor = direction == 'down'
            ? 1 - ((rate ?? 0) / 100)
            : 1 + ((rate ?? 0) / 100);
        final preview = useEstimate && rate != null && rate > 0 && rate <= 100
            ? account.balance * math.pow(yearlyFactor, days / 365).toDouble()
            : null;
        final isIosSheet = Platform.isIOS;
        final isGlass = PlatformInfo.isIOS26OrHigher();
        final formattedRecorded =
            '${NumberFormat('#,##0.##', 'en_US').format(account.balance)} ${account.currency}';
        final formattedLastDate = DateFormat.yMMMd(
          isAr ? 'ar' : 'en',
        ).format(lastDate);

        Widget buildModeTabs() {
          final manualLabel = isAr ? 'تسجيل يدوي' : 'Record manually';
          final estimateLabel = isAr ? 'تقدير سنوي' : 'Yearly estimate';

          if (isGlass) {
            return GlassSegmentedControl(
              selectedIndex: useEstimate ? 1 : 0,
              onSegmentSelected: (idx) {
                HapticFeedback.selectionClick();
                if (idx == 0) {
                  FocusScope.of(ctx).unfocus();
                }
                updateSheet(() => useEstimate = idx == 1);
              },
              segments: [
                GlassSegment(label: manualLabel),
                GlassSegment(label: estimateLabel),
              ],
              height: 42,
              useOwnLayer: true,
              interactionBehavior: GlassInteractionBehavior.full,
              backgroundColor: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.black.withValues(alpha: 0.06),
              indicatorColor: isDark ? const Color(0xFF2C2C30) : Colors.white,
              selectedTextStyle: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: foreground,
                fontFamily: isAr ? 'Cairo' : null,
              ),
              unselectedTextStyle: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: muted,
                fontFamily: isAr ? 'Cairo' : null,
              ),
            );
          }

          // Android Mahfazti underline tab bar (distinct from iOS Glass capsule)
          return Container(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: borderCol, width: 1)),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final tabWidth = constraints.maxWidth / 2;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        for (final entry in [
                          (isEstimateTab: false, label: manualLabel),
                          (isEstimateTab: true, label: estimateLabel),
                        ])
                          Expanded(
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(12),
                                ),
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  if (!entry.isEstimateTab) {
                                    FocusScope.of(ctx).unfocus();
                                  }
                                  updateSheet(
                                    () => useEstimate = entry.isEstimateTab,
                                  );
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                    horizontal: 8,
                                  ),
                                  child: AnimatedDefaultTextStyle(
                                    duration: const Duration(milliseconds: 200),
                                    curve: Curves.easeOutCubic,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight:
                                          useEstimate == entry.isEstimateTab
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      color: useEstimate == entry.isEstimateTab
                                          ? foreground
                                          : muted,
                                      fontFamily: isAr ? 'Cairo' : null,
                                    ),
                                    child: Text(
                                      entry.label,
                                      textAlign: TextAlign.center,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    SizedBox(
                      height: 2.5,
                      width: constraints.maxWidth,
                      child: Stack(
                        children: [
                          AnimatedPositionedDirectional(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutCubic,
                            start: useEstimate ? tabWidth : 0,
                            top: 0,
                            bottom: 0,
                            width: tabWidth,
                            child: Center(
                              child: Container(
                                width: tabWidth * 0.58,
                                height: 2.5,
                                decoration: BoxDecoration(
                                  color: foreground,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          );
        }

        Widget buildReminderSelector() {
          final options = [
            ('monthly', isAr ? 'شهريًا' : 'Monthly'),
            ('3_months', isAr ? '٣ شهور' : '3 months'),
            ('6_months', isAr ? '٦ شهور' : '6 months'),
            ('never', isAr ? 'أبدًا' : 'Never'),
          ];
          final activeIdx = options
              .indexWhere((o) => o.$1 == reminder)
              .clamp(0, options.length - 1);

          const activePillBlack = Color(0xFF09090B);

          if (isGlass) {
            return GlassSegmentedControl(
              selectedIndex: activeIdx,
              onSegmentSelected: (idx) {
                HapticFeedback.selectionClick();
                updateSheet(() => reminder = options[idx].$1);
              },
              segments: options.map((o) => GlassSegment(label: o.$2)).toList(),
              height: 40,
              useOwnLayer: true,
              interactionBehavior: GlassInteractionBehavior.full,
              backgroundColor: isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : Colors.black.withValues(alpha: 0.06),
              indicatorColor: activePillBlack,
              selectedTextStyle: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                fontFamily: isAr ? 'Cairo' : null,
              ),
              unselectedTextStyle: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: muted,
                fontFamily: isAr ? 'Cairo' : null,
              ),
            );
          }

          return Container(
            height: 42,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.08) : trackBg,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: borderCol, width: 0.8),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final itemWidth = constraints.maxWidth / options.length;
                return Stack(
                  children: [
                    AnimatedPositionedDirectional(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      start: activeIdx * itemWidth,
                      top: 0,
                      bottom: 0,
                      width: itemWidth,
                      child: Container(
                        decoration: BoxDecoration(
                          color: activePillBlack,
                          borderRadius: BorderRadius.circular(10),
                          border: isDark
                              ? Border.all(color: const Color(0xFF3F3F46))
                              : null,
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (var i = 0; i < options.length; i++)
                          Expanded(
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  updateSheet(() => reminder = options[i].$1);
                                },
                                child: Center(
                                  child: Text(
                                    options[i].$2,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: activeIdx == i
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      color: activeIdx == i
                                          ? Colors.white
                                          : muted,
                                      fontFamily: isAr ? 'Cairo' : null,
                                    ),
                                  ),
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
          );
        }

        Widget buildDirectionSelector() {
          final isUpSelected = direction == 'up';
          final activeBg = isUpSelected
              ? (isDark ? const Color(0xFF064E3B) : const Color(0xFFECFDF5))
              : (isDark ? const Color(0xFF3F1D22) : const Color(0xFFFEF2F2));
          final activeBorder = isUpSelected
              ? (isDark ? const Color(0xFF059669) : const Color(0xFF6EE7B7))
              : (isDark ? const Color(0xFF991B1B) : const Color(0xFFFCA5A5));
          final upFg = isDark
              ? const Color(0xFF6EE7B7)
              : const Color(0xFF059669);
          final downFg = isDark
              ? const Color(0xFFFCA5A5)
              : const Color(0xFFDC2626);

          return Container(
            height: 44,
            padding: const EdgeInsets.all(3.5),
            decoration: BoxDecoration(
              color: isGlass
                  ? (isDark
                        ? Colors.white.withValues(alpha: 0.07)
                        : Colors.black.withValues(alpha: 0.045))
                  : trackBg,
              borderRadius: BorderRadius.circular(isGlass ? 22 : 13),
              border: Border.all(color: borderCol, width: 0.8),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final itemWidth = constraints.maxWidth / 2;
                return Stack(
                  children: [
                    AnimatedPositionedDirectional(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      start: isUpSelected ? 0 : itemWidth,
                      top: 0,
                      bottom: 0,
                      width: itemWidth,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        decoration: BoxDecoration(
                          color: activeBg,
                          borderRadius: BorderRadius.circular(
                            isGlass ? 18.5 : 9.5,
                          ),
                          border: Border.all(color: activeBorder, width: 1),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (final entry in [
                          (
                            id: 'up',
                            label: isAr ? 'زيادة' : 'Up',
                            icon: Icons.trending_up_rounded,
                            fg: upFg,
                          ),
                          (
                            id: 'down',
                            label: isAr ? 'نقصان' : 'Down',
                            icon: Icons.trending_down_rounded,
                            fg: downFg,
                          ),
                        ])
                          Expanded(
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(
                                  isGlass ? 18.5 : 9.5,
                                ),
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  updateSheet(() => direction = entry.id);
                                },
                                child: Center(
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        entry.icon,
                                        size: 16,
                                        color: direction == entry.id
                                            ? entry.fg
                                            : muted,
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          entry.label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: direction == entry.id
                                                ? FontWeight.w800
                                                : FontWeight.w600,
                                            color: direction == entry.id
                                                ? entry.fg
                                                : muted,
                                            fontFamily: isAr ? 'Cairo' : null,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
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
          );
        }

        return Material(
          color: sheetBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                if (!isIosSheet)
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      margin: const EdgeInsets.only(top: 10, bottom: 4),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF3F3F46)
                            : const Color(0xFFD4D4D8),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  )
                else
                  const SizedBox(height: 10),

                // Standard Mahfazti Header: Title + Circular Close (iOS at start, Android at end; respects RTL/LTR)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
                  child: Row(
                    children: [
                      if (isIosSheet)
                        GlassButton(
                          width: 38,
                          height: 38,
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
                            size: 18,
                            color: foreground,
                          ),
                        )
                      else
                        const SizedBox(width: 36),
                      Expanded(
                        child: Text(
                          isAr ? 'طريقة تحديث القيمة' : 'How value updates',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 17.5,
                            fontWeight: FontWeight.w800,
                            color: foreground,
                            letterSpacing: -0.3,
                            fontFamily: isAr ? 'Cairo' : null,
                          ),
                        ),
                      ),
                      if (isIosSheet)
                        const SizedBox(width: 38)
                      else
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              Navigator.of(ctx).pop();
                            },
                            borderRadius: BorderRadius.circular(19),
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: trackBg,
                                shape: BoxShape.circle,
                                border: Border.all(color: borderCol),
                              ),
                              child: Icon(
                                Icons.close_rounded,
                                size: 19,
                                color: foreground,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: () => FocusScope.of(ctx).unfocus(),
                    child: ListView(
                      controller: isIosSheet
                          ? ScrollControllerProvider.of(ctx)?.controller
                          : null,
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: EdgeInsets.fromLTRB(
                        20,
                        4,
                        20,
                        MediaQuery.of(ctx).viewInsets.bottom + 16,
                      ),
                      children: [
                        // Mode Segmented Control (iOS Glass / Android Mahfazti Underline Tabs)
                        buildModeTabs(),

                        // Smooth tab content transition without losing typed rate
                        AnimatedSize(
                          duration: const Duration(milliseconds: 240),
                          curve: Curves.easeOutCubic,
                          alignment: AlignmentDirectional.topCenter,
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 200),
                            switchInCurve: Curves.easeOut,
                            switchOutCurve: Curves.easeIn,
                            transitionBuilder: (child, animation) =>
                                FadeTransition(
                                  opacity: animation,
                                  child: child,
                                ),
                            child: useEstimate
                                ? KeyedSubtree(
                                    key: const ValueKey(
                                      'yearly_estimate_panel',
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        const SizedBox(height: 20),
                                        Align(
                                          alignment:
                                              AlignmentDirectional.centerStart,
                                          child: Text(
                                            isAr
                                                ? 'معدل التغير السنوي'
                                                : 'Yearly change',
                                            style: TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w700,
                                              color: foreground,
                                              fontFamily: isAr ? 'Cairo' : null,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Container(
                                          padding: const EdgeInsets.all(14),
                                          decoration: BoxDecoration(
                                            color: cardBg,
                                            borderRadius: BorderRadius.circular(
                                              18,
                                            ),
                                            border: Border.all(
                                              color: borderCol,
                                            ),
                                          ),
                                          child: Column(
                                            children: [
                                              SizedBox(
                                                height: 50,
                                                child: Directionality(
                                                  textDirection:
                                                      ui.TextDirection.ltr,
                                                  child: AppAdaptiveTextField(
                                                    controller: rateController,
                                                    scrollPadding:
                                                        const EdgeInsets.only(
                                                          bottom: 110,
                                                        ),
                                                    keyboardType:
                                                        const TextInputType.numberWithOptions(
                                                          decimal: true,
                                                        ),
                                                    cursorColor: foreground,
                                                    textAlign: TextAlign.center,
                                                    onChanged: (_) =>
                                                        updateSheet(() {}),
                                                    style: TextStyle(
                                                      fontSize: 19,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      color: foreground,
                                                    ),
                                                    decoration: InputDecoration(
                                                      hintText: '8',
                                                      hintStyle: TextStyle(
                                                        color: muted,
                                                      ),
                                                      suffixIcon: Padding(
                                                        padding:
                                                            const EdgeInsets.only(
                                                              right: 14,
                                                            ),
                                                        child: Column(
                                                          mainAxisAlignment:
                                                              MainAxisAlignment
                                                                  .center,
                                                          children: [
                                                            Text(
                                                              isAr
                                                                  ? '٪ سنويًا'
                                                                  : '% / year',
                                                              style: TextStyle(
                                                                fontSize: 13,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                                color: muted,
                                                                fontFamily: isAr
                                                                    ? 'Cairo'
                                                                    : null,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                      suffixIconConstraints:
                                                          const BoxConstraints(
                                                            minWidth: 0,
                                                            minHeight: 0,
                                                          ),
                                                      prefixIcon:
                                                          const SizedBox(
                                                            width: 56,
                                                          ),
                                                      prefixIconConstraints:
                                                          const BoxConstraints(
                                                            minWidth: 56,
                                                            minHeight: 0,
                                                          ),
                                                      filled: true,
                                                      fillColor: fieldBg,
                                                      contentPadding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 12,
                                                            vertical: 12,
                                                          ),
                                                      enabledBorder:
                                                          OutlineInputBorder(
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  14,
                                                                ),
                                                            borderSide:
                                                                BorderSide(
                                                                  color:
                                                                      borderCol,
                                                                ),
                                                          ),
                                                      focusedBorder:
                                                          OutlineInputBorder(
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  14,
                                                                ),
                                                            borderSide:
                                                                BorderSide(
                                                                  color:
                                                                      foreground,
                                                                  width: 1.4,
                                                                ),
                                                          ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(height: 10),
                                              buildDirectionSelector(),
                                              if (preview != null) ...[
                                                const SizedBox(height: 12),
                                                Divider(
                                                  height: 1,
                                                  color: borderCol,
                                                ),
                                                const SizedBox(height: 12),
                                                Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment
                                                          .spaceBetween,
                                                  children: [
                                                    Flexible(
                                                      child: Text(
                                                        isAr
                                                            ? 'التقدير الاسترشادي اليوم'
                                                            : 'Estimated today',
                                                        style: TextStyle(
                                                          fontSize: 12.5,
                                                          fontWeight:
                                                              FontWeight.w500,
                                                          color: muted,
                                                          fontFamily: isAr
                                                              ? 'Cairo'
                                                              : null,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Text(
                                                      '${NumberFormat('#,##0.##', 'en_US').format(preview)} ${account.currency}',
                                                      textDirection:
                                                          ui.TextDirection.ltr,
                                                      style: TextStyle(
                                                        fontSize: 13.5,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        color: isDark
                                                            ? const Color(
                                                                0xFF34D399,
                                                              )
                                                            : const Color(
                                                                0xFF059669,
                                                              ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                if (account.lastValuationDate !=
                                                    null) ...[
                                                  const SizedBox(height: 4),
                                                  Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .spaceBetween,
                                                    children: [
                                                      Flexible(
                                                        child: Text(
                                                          isAr
                                                              ? 'مبني على آخر تسجيل'
                                                              : 'Based on last recorded',
                                                          style: TextStyle(
                                                            fontSize: 11.5,
                                                            color: muted,
                                                            fontFamily: isAr
                                                                ? 'Cairo'
                                                                : null,
                                                          ),
                                                        ),
                                                      ),
                                                      const SizedBox(width: 8),
                                                      Text(
                                                        formattedLastDate,
                                                        style: TextStyle(
                                                          fontSize: 11.5,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color: muted,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ],
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                : KeyedSubtree(
                                    key: const ValueKey(
                                      'record_manually_panel',
                                    ),
                                    child: Container(
                                      margin: const EdgeInsets.only(top: 16),
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: cardBg,
                                        borderRadius: BorderRadius.circular(18),
                                        border: Border.all(color: borderCol),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          Row(
                                            children: [
                                              Icon(
                                                isIosSheet
                                                    ? CupertinoIcons.lock_shield
                                                    : Icons.edit_note_rounded,
                                                size: 18,
                                                color: foreground,
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  isAr
                                                      ? 'تتغير القيمة فقط عند تسجيلها يدويًا'
                                                      : 'Moves only when you record it',
                                                  style: TextStyle(
                                                    fontSize: 13.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: foreground,
                                                    fontFamily: isAr
                                                        ? 'Cairo'
                                                        : null,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 10),
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  isAr
                                                      ? 'القيمة المسجّلة الحالية'
                                                      : 'Current recorded value',
                                                  style: TextStyle(
                                                    fontSize: 12.5,
                                                    color: muted,
                                                    fontFamily: isAr
                                                        ? 'Cairo'
                                                        : null,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                formattedRecorded,
                                                textDirection:
                                                    ui.TextDirection.ltr,
                                                style: TextStyle(
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: foreground,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                          ),
                        ),

                        const SizedBox(height: 22),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            isAr
                                ? 'التذكير بتسجيل القيمة'
                                : 'Value update reminder',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: foreground,
                              fontFamily: isAr ? 'Cairo' : null,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        buildReminderSelector(),

                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: trackBg,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            isAr
                                ? 'القيمة المسجّلة تدخل في صافي الثروة، بينما التقدير السنوي للعرض الاسترشادي فقط ولا يغيّرها.'
                                : 'Your recorded value counts toward net worth, while the yearly estimate is for preview only and does not change it.',
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.45,
                              fontWeight: FontWeight.w500,
                              color: muted,
                              fontFamily: isAr ? 'Cairo' : null,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Bottom Save Button
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton(
                      onPressed: saving
                          ? null
                          : () async {
                              HapticFeedback.mediumImpact();
                              if (useEstimate &&
                                  (rate == null || rate <= 0 || rate > 100)) {
                                MessageService.showError(
                                  context: ctx,
                                  message: isAr
                                      ? 'اكتب نسبة أكبر من صفر ولا تتجاوز ١٠٠٪'
                                      : 'Enter a rate above 0% and at most 100%',
                                );
                                return;
                              }
                              updateSheet(() => saving = true);
                              try {
                                await _accountRepo.updateAccount(
                                  account.copyWith(
                                    autoEstimateValue: useEstimate,
                                    estimateRateYearly: useEstimate ? rate : 0,
                                    estimateDirection: direction,
                                    reminderFrequency: reminder,
                                  ),
                                );
                                if (!mounted || !ctx.mounted) return;
                                Navigator.of(ctx).pop();
                                widget.onAccountUpdated();
                                await _loadDetails();
                              } catch (error) {
                                if (!ctx.mounted) return;
                                updateSheet(() => saving = false);
                                MessageService.showError(
                                  context: ctx,
                                  message: error.toString(),
                                );
                              }
                            },
                      style: FilledButton.styleFrom(
                        backgroundColor: foreground,
                        foregroundColor: isDark ? Colors.black : Colors.white,
                        disabledBackgroundColor: saving ? foreground : null,
                        disabledForegroundColor: saving
                            ? (isDark ? Colors.black : Colors.white)
                            : null,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      child: saving
                          ? AppProgressIndicator.small(
                              strokeWidth: 2.2,
                              color: isDark ? Colors.black : Colors.white,
                            )
                          : Text(
                              context.l10n.saveChanges,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                fontFamily: isAr ? 'Cairo' : null,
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

    try {
      if (Platform.isIOS) {
        await _presentGlassSheet<void>(
          context: context,
          isDark: isDark,
          halfSize: 0.72,
          fullSize: 0.92,
          initialState: GlassSheetState.full,
          builder: buildSheet,
        );
      } else {
        await showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (ctx) =>
              FractionallySizedBox(heightFactor: 0.82, child: buildSheet(ctx)),
        );
      }
    } finally {
      // Allow modal route exit transition to finish before disposing controller.
      Future<void>.delayed(
        const Duration(milliseconds: 350),
        rateController.dispose,
      );
    }
  }

  // 11. SETTINGS SHEET
  void _showSettingsSheet(BuildContext pageContext, bool isDark, bool isAr) {
    final currentAccount = _details?.account ?? widget.account;
    final nameController = TextEditingController(text: currentAccount.name);
    final noteController = TextEditingController(
      text: currentAccount.note ?? '',
    );
    bool excludeFromTotal = currentAccount.excludeFromTotal;

    showModalBottomSheet(
      context: pageContext,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            final sheetBg = isDark
                ? (Platform.isIOS
                      ? const Color(0xFF16161A)
                      : const Color(0xFF1B1B22))
                : Colors.white;
            final borderColor = isDark
                ? const Color(0xFF2A2A35)
                : const Color(0xFFE5E7EB);

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(modalCtx).viewInsets.bottom,
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 18,
                ),
                decoration: BoxDecoration(
                  color: sheetBg,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                ),
                child: SafeArea(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        width: 36,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 16),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white24 : Colors.black12,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      Text(
                        context.l10n.assetSettings,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white : Colors.black,
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Name
                      Text(
                        context.l10n.assetName,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.grey[300] : Colors.grey[700],
                        ),
                      ),
                      const SizedBox(height: 6),
                      AppAdaptiveTextField(
                        controller: nameController,
                        style: TextStyle(
                          color: isDark ? Colors.white : Colors.black,
                          fontSize: 15,
                        ),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: isDark
                              ? const Color(0xFF24242E)
                              : const Color(0xFFF4F5F7),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: borderColor),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      // Note
                      Text(
                        context.l10n.noteOptional,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.grey[300] : Colors.grey[700],
                        ),
                      ),
                      const SizedBox(height: 6),
                      AppAdaptiveTextField(
                        controller: noteController,
                        style: TextStyle(
                          color: isDark ? Colors.white : Colors.black,
                          fontSize: 14,
                        ),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: isDark
                              ? const Color(0xFF24242E)
                              : const Color(0xFFF4F5F7),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: borderColor),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Exclude from Wealth toggle
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF24242E)
                              : const Color(0xFFF4F5F7),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    context.l10n.hideFromNetWorth,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: isDark
                                          ? Colors.white
                                          : Colors.black,
                                    ),
                                  ),
                                  Text(
                                    context
                                        .l10n
                                        .excludesFromWealthTotalsWhileKeeping,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: isDark
                                          ? Colors.grey[400]
                                          : Colors.grey[600],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Switch.adaptive(
                              value: excludeFromTotal,
                              activeTrackColor: const Color(0xFF0284C7),
                              onChanged: (val) {
                                setModalState(() => excludeFromTotal = val);
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          backgroundColor: isDark
                              ? Colors.white
                              : const Color(0xFF09090B),
                          foregroundColor: isDark ? Colors.black : Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          elevation: 0,
                        ),
                        onPressed: () async {
                          final newName = nameController.text.trim();
                          if (newName.isEmpty) return;

                          Navigator.pop(modalCtx);
                          try {
                            await _accountRepo.updateAccount(
                              currentAccount.copyWith(
                                name: newName,
                                note: noteController.text.trim().isNotEmpty
                                    ? noteController.text.trim()
                                    : null,
                                excludeFromTotal: excludeFromTotal,
                              ),
                            );
                            widget.onAccountUpdated();
                            await _loadDetails();
                            if (!mounted) return;
                            // ignore: use_build_context_synchronously
                            MessageService.showSuccess(
                              context: context,
                              message: context.l10n.settingsSaved,
                            );
                          } catch (e) {
                            if (!mounted) return;
                            // ignore: use_build_context_synchronously
                            MessageService.showError(
                              context: context,
                              message: e.toString(),
                            );
                          }
                        },
                        child: Text(
                          context.l10n.saveChanges,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ==========================================
  // SHARED MODAL HELPERS & FIELD BUILDERS
  // ==========================================

  void _showCustomActionSheet({
    required String title,
    required String subtitle,
    required Widget content,
    required String confirmLabel,
    required Future<void> Function() onConfirm,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (Platform.isIOS) {
      _presentGlassSheet<void>(
        context: context,
        isDark: isDark,
        halfSize: 0.78,
        fullSize: 0.93,
        initialState: GlassSheetState.full,
        builder: (ctx) {
          final bottomInset = MediaQueryData.fromView(
            View.of(context),
          ).padding.bottom;
          final kb = MediaQuery.of(ctx).viewInsets.bottom;

          return ListView(
            controller: ScrollControllerProvider.of(ctx)?.controller,
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            padding: EdgeInsets.fromLTRB(
              18,
              10,
              18,
              (kb > 0 ? kb : bottomInset) + 24,
            ),
            children: [
              // Add Transaction style Header (NO segmented tabs)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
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
                        Navigator.pop(ctx);
                      },
                      icon: Icon(
                        CupertinoIcons.xmark,
                        size: 22,
                        color: isDark ? Colors.white : const Color(0xFF18181B),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 17.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          color: isDark ? Colors.white : Colors.black,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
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
                      onTap: () async {
                        HapticFeedback.selectionClick();
                        Navigator.pop(ctx);
                        await onConfirm();
                      },
                      child: Icon(
                        CupertinoIcons.check_mark,
                        size: 23,
                        color: isDark ? const Color(0xFF111111) : Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: isDark ? Colors.grey[400] : Colors.grey[600],
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 18),
              content,
            ],
          );
        },
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final sheetBg = isDark ? const Color(0xFF1B1B22) : Colors.white;

        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            decoration: BoxDecoration(
              color: sheetBg,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
            ),
            child: SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : Colors.black12,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: isDark ? Colors.white : Colors.black,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: isDark ? Colors.grey[400] : Colors.grey[600],
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 16),
                  content,
                  const SizedBox(height: 20),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      backgroundColor: isDark
                          ? Colors.white
                          : const Color(0xFF09090B),
                      foregroundColor: isDark ? Colors.black : Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 0,
                    ),
                    onPressed: () async {
                      Navigator.pop(ctx);
                      await onConfirm();
                    },
                    child: Text(
                      confirmLabel,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildAmountField(
    TextEditingController controller,
    bool isDark,
    bool isAr,
  ) {
    final borderColor = isDark
        ? const Color(0xFF2A2A35)
        : const Color(0xFFE5E7EB);
    final currency = _details?.account.currency ?? widget.account.currency;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.l10n.amount,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: isDark ? Colors.grey[300] : Colors.grey[700],
          ),
        ),
        const SizedBox(height: 6),
        AppAdaptiveTextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: const [MoneyInputFormatter()],
          style: TextStyle(
            color: isDark ? Colors.white : Colors.black,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
          decoration: InputDecoration(
            filled: true,
            fillColor: isDark
                ? const Color(0xFF24242E)
                : const Color(0xFFF4F5F7),
            suffixText: currency,
            suffixStyle: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white70 : Colors.black87,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: borderColor),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFinancialAccountPicker({
    required String label,
    required String? selectedId,
    required List<AccountItem> accounts,
    required bool isDark,
    required bool isAr,
    required ValueChanged<String?> onSelected,
  }) {
    final borderColor = isDark
        ? const Color(0xFF2A2A35)
        : const Color(0xFFE5E7EB);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: isDark ? Colors.grey[300] : Colors.grey[700],
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF24242E) : const Color(0xFFF4F5F7),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String?>(
              value: selectedId,
              isExpanded: true,
              dropdownColor: isDark ? const Color(0xFF22222B) : Colors.white,
              icon: Icon(
                Icons.keyboard_arrow_down_rounded,
                color: isDark ? Colors.grey[400] : Colors.grey[600],
              ),
              items: [
                DropdownMenuItem<String?>(
                  value: null,
                  child: Text(
                    context.l10n.noFinancialAccount,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: isDark ? Colors.grey[400] : Colors.grey[600],
                    ),
                  ),
                ),
                ...accounts.map((acc) {
                  return DropdownMenuItem<String?>(
                    value: acc.id,
                    child: Row(
                      children: [
                        Icon(
                          acc.icon,
                          size: 18,
                          color: isDark ? Colors.white : Colors.black,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            acc.name,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white : Colors.black,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          '${NumberFormat('#,##0.##', 'en_US').format(acc.balance)} ${acc.currency}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: isDark ? Colors.grey[400] : Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
              onChanged: onSelected,
            ),
          ),
        ),
        if (selectedId != null &&
            accounts.any(
              (a) =>
                  a.id == selectedId &&
                  a.currency.trim().toUpperCase() !=
                      widget.account.currency.trim().toUpperCase(),
            )) ...[
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF24242E) : const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isDark ? Colors.white12 : Colors.black12,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.currency_exchange_rounded,
                  size: 15,
                  color: isDark ? Colors.white70 : Colors.black87,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    context.l10n.assetCurrencyMismatchNote(
                      widget.account.currency,
                    ),
                    style: TextStyle(
                      fontSize: 11.5,
                      color: isDark ? Colors.grey[300] : Colors.grey[700],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildDatePickerTile(
    DateTime currentDate,
    bool isDark,
    bool isAr,
    ValueChanged<DateTime> onDatePicked,
  ) {
    final borderColor = isDark
        ? const Color(0xFF2A2A35)
        : const Color(0xFFE5E7EB);
    final dateStr = DateFormat(
      'd MMMM yyyy',
      isAr ? 'ar' : 'en',
    ).format(currentDate);

    return InkWell(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: currentDate,
          firstDate: DateTime(2000),
          lastDate: DateTime.now().add(const Duration(days: 365)),
        );
        if (picked != null) {
          onDatePicked(picked);
        }
      },
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF24242E) : const Color(0xFFF4F5F7),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Icon(
              Icons.calendar_today_rounded,
              size: 18,
              color: isDark ? Colors.white70 : Colors.black87,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                dateStr,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
            ),
            Icon(
              Icons.edit_calendar_rounded,
              size: 18,
              color: isDark ? Colors.grey[400] : Colors.grey[600],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoteField(
    TextEditingController controller,
    bool isDark,
    bool isAr,
  ) {
    final borderColor = isDark
        ? const Color(0xFF2A2A35)
        : const Color(0xFFE5E7EB);

    return AppAdaptiveTextField(
      controller: controller,
      style: TextStyle(
        color: isDark ? Colors.white : Colors.black,
        fontSize: 13.5,
      ),
      decoration: InputDecoration(
        hintText: context.l10n.noteOptional2,
        hintStyle: TextStyle(
          color: isDark ? Colors.grey[500] : Colors.grey[400],
          fontSize: 13,
        ),
        filled: true,
        fillColor: isDark ? const Color(0xFF24242E) : const Color(0xFFF4F5F7),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: borderColor),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
      ),
    );
  }
}

class _AssetSparklinePainter extends CustomPainter {
  final List<AssetValuePoint> points;
  final Color lineColor;
  final int? selectedIndex;

  _AssetSparklinePainter({
    required this.points,
    required this.lineColor,
    this.selectedIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;

    final values = points.map((point) => point.value).toList();
    final minVal = values.reduce((a, b) => a < b ? a : b);
    final maxVal = values.reduce((a, b) => a > b ? a : b);
    final range = maxVal - minVal;
    final start = points.first.date.millisecondsSinceEpoch;
    final duration = points.last.date.millisecondsSinceEpoch - start;

    final offsets = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final x = duration > 0
          ? 5 +
                ((points[i].date.millisecondsSinceEpoch - start) / duration) *
                    (size.width - 10)
          : 5 + (i / (values.length - 1)) * (size.width - 10);
      final normalizedY = range == 0 ? 0.5 : (values[i] - minVal) / range;
      final y = size.height - 8 - (normalizedY * (size.height - 16));
      offsets.add(Offset(x, y));
    }

    final linePath = Path()..moveTo(offsets.first.dx, offsets.first.dy);
    for (var i = 0; i < offsets.length - 1; i++) {
      final next = offsets[i + 1];
      linePath.lineTo(next.dx, next.dy);
    }

    final fillPath = Path.from(linePath)
      ..lineTo(offsets.last.dx, size.height)
      ..lineTo(offsets.first.dx, size.height)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          lineColor.withValues(alpha: 0.24),
          lineColor.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    canvas.drawPath(fillPath, fillPaint);

    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 2.4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(linePath, linePaint);
    canvas.drawCircle(offsets.last, 3.5, Paint()..color = lineColor);
    if (selectedIndex != null &&
        selectedIndex! >= 0 &&
        selectedIndex! < offsets.length) {
      final selected = offsets[selectedIndex!];
      canvas.drawLine(
        Offset(selected.dx, 4),
        Offset(selected.dx, size.height - 4),
        Paint()
          ..color = lineColor.withValues(alpha: 0.25)
          ..strokeWidth = 1,
      );
      canvas.drawCircle(selected, 5, Paint()..color = lineColor);
    }
  }

  @override
  bool shouldRepaint(covariant _AssetSparklinePainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.lineColor != lineColor ||
      oldDelegate.selectedIndex != selectedIndex;
}
