import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:my_wallet/core/widgets/app_adaptive_text_field.dart';
import 'package:my_wallet/core/widgets/app_adaptive_search_field.dart';
import 'package:flutter/services.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:intl/intl.dart';
import 'package:neo_cupertino/neo_cupertino.dart';
import 'package:my_wallet/core/constants/app_constants.dart';
import 'package:my_wallet/core/constants/currency_constants.dart';
import 'package:my_wallet/core/data/offline_session_service.dart';
import 'package:my_wallet/core/data/request_coordinator.dart';
import 'package:my_wallet/core/data/resource_state.dart';
import 'package:my_wallet/core/extensions/context_extensions.dart';
import 'package:my_wallet/core/services/api_service.dart';
import 'package:my_wallet/core/services/hide_balance_service.dart';
import 'package:my_wallet/core/services/message_service.dart';
import 'package:my_wallet/core/services/push_notification_service.dart';
import 'package:my_wallet/core/services/wallet_cache_service.dart';
import 'package:my_wallet/core/themes/app_surfaces.dart';
import 'package:my_wallet/core/themes/app_icons.dart';
import 'package:my_wallet/core/services/wallet_data_sync_service.dart';
import 'package:my_wallet/core/widgets/app_back_button.dart';
import 'package:my_wallet/core/widgets/app_progress_indicator.dart';
import 'package:my_wallet/core/utils/api_error_handler.dart';
import 'package:my_wallet/core/utils/app_responsive.dart';
import 'package:my_wallet/core/utils/money_formatter.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:my_wallet/features/settings/presentation/screens/categories_management_screen.dart';
import 'package:my_wallet/features/settings/presentation/screens/settings_screen.dart';
import 'package:my_wallet/features/wallet/data/models/budget_models.dart';
import 'package:my_wallet/features/wallet/data/models/category_group_model.dart';
import 'package:my_wallet/features/wallet/data/repositories/category_group_service.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/asset_valuation_reminder_handler.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/hero_account_menu.dart';
import 'package:my_wallet/features/wallet/data/models/asset_models.dart';
import 'package:my_wallet/features/wallet/data/models/category_model.dart';
import 'package:my_wallet/features/wallet/data/models/savings_goal_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/account_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/savings_goal_repository.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/credit_card_details_modal.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/certificate_details_modal.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/savings_goal_details_modal.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/goals_overview_sheet.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/investments_overview_sheet.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/subscription_service_picker_sheet.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/investment_portfolio_details_modal.dart';
import 'package:my_wallet/features/wallet/data/repositories/bank_repository.dart';
import 'package:my_wallet/features/wallet/data/models/voice_expense_model.dart';
import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/category_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/credit_card_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/add_account_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/bank_picker_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/financial_analytics_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/analytics_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/daily_spending_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/daily_spending_math.dart';
import 'package:my_wallet/features/wallet/presentation/screens/income_breakdown_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/money_flow_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/spending_breakdown_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/what_changed_screen.dart';
import 'package:my_wallet/features/wallet/data/models/recurring_income_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/recurring_income_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/recurring_income_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/transactions_page.dart';
import 'package:my_wallet/features/wallet/presentation/screens/subscriptions_tab.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/metal_account_details_modal.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/asset_account_details_modal.dart';
import 'package:my_wallet/core/widgets/app_icon_picker_modal.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/voice_expense_button.dart';
import 'package:my_wallet/features/wallet/presentation/utils/category_icon_helper.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/inferred_wallet_label.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart';

part '../widgets/home_tab_dialogs.dart';
part '../widgets/home_tab_widgets.dart';

class HomeTab extends StatefulWidget {
  final ValueChanged<int>? onNavigateToTab;
  final VoidCallback? onOpenMonthlyBudgetSetup;
  static _HomeTabState? _activeState;

  const HomeTab({
    super.key,
    this.onNavigateToTab,
    this.onOpenMonthlyBudgetSetup,
  });

  /// Opens the same account sheet used by the Home account card.
  static void openFinancialAccountDetails(AccountItem account) {
    final state = _activeState;
    if (state != null && state.mounted) {
      final current = state._customAccounts
          .where((candidate) => candidate.id == account.id)
          .firstOrNull;
      final target = current ?? account;
      final isDark = Theme.of(state.context).brightness == Brightness.dark;
      final isAr = Localizations.localeOf(state.context).languageCode == 'ar';
      state._showEditAccountModal(target, isDark, isAr);
    }
  }

  /// Presents the unified Add Transaction modal sheet for Asset Operating
  /// Exposes the floating iOS calendar picker used in Add Transaction.
  static Future<DateTime?> showFloatingDatePicker({
    required BuildContext context,
    required DateTime initialDate,
    required bool isDarkMode,
    required bool isAr,
    required Color themeColor,
    DateTime? minimumDate,
    DateTime? maximumDate,
  }) {
    return _showFloatingDatePicker(
      context: context,
      initialDate: initialDate,
      isDarkMode: isDarkMode,
      isAr: isAr,
      themeColor: themeColor,
      minimumDate: minimumDate,
      maximumDate: maximumDate,
    );
  }

  /// Income / Expense (with Expense | Income tabs and Transfer-style flow).
  static Future<void> showAssetOperatingTransactionSheet(
    BuildContext context, {
    required AccountItem assetAccount,
    required List<AccountItem> availableFinancialAccounts,
    required String currency,
    required TransactionType initialType,
    Future<double?> Function(String from, String to)? fetchExchangeRate,
    required Future<void> Function({
      required bool isIncome,
      required double amount,
      required String title,
      required String note,
      required DateTime date,
      required String? financialAccountId,
      required double? exchangeRate,
    })
    onSubmit,
  }) => _presentAssetUnifiedSheet(
    context,
    assetAccount: assetAccount,
    availableFinancialAccounts: availableFinancialAccounts,
    currency: currency,
    initialType: initialType,
    fetchExchangeRate: fetchExchangeRate,
    onAssetSubmit: onSubmit,
  );

  static Future<void> showAssetCapitalSheet(
    BuildContext context, {
    required AccountItem assetAccount,
    required List<AccountItem> availableFinancialAccounts,
    required String currency,
    required bool initialIsTopUp,
    double? recoverableCapital,
    Future<double?> Function(String from, String to)? fetchExchangeRate,
    required Future<void> Function({
      required bool isTopUp,
      required double amount,
      required String title,
      required String note,
      required DateTime date,
      required String? financialAccountId,
      required double? exchangeRate,
      double? newAssetValue,
    })
    onSubmit,
  }) => _presentAssetUnifiedSheet(
    context,
    assetAccount: assetAccount,
    availableFinancialAccounts: availableFinancialAccounts,
    currency: currency,
    initialType: initialIsTopUp
        ? TransactionType.income
        : TransactionType.expense,
    fetchExchangeRate: fetchExchangeRate,
    isCapitalMode: true,
    recoverableCapital: recoverableCapital,
    onCapitalSubmit: onSubmit,
  );

  static Future<void> _presentAssetUnifiedSheet(
    BuildContext context, {
    required AccountItem assetAccount,
    required List<AccountItem> availableFinancialAccounts,
    required String currency,
    required TransactionType initialType,
    Future<double?> Function(String from, String to)? fetchExchangeRate,
    bool isCapitalMode = false,
    double? recoverableCapital,
    Future<void> Function({
      required bool isIncome,
      required double amount,
      required String title,
      required String note,
      required DateTime date,
      required String? financialAccountId,
      required double? exchangeRate,
    })?
    onAssetSubmit,
    Future<void> Function({
      required bool isTopUp,
      required double amount,
      required String title,
      required String note,
      required DateTime date,
      required String? financialAccountId,
      required double? exchangeRate,
      double? newAssetValue,
    })?
    onCapitalSubmit,
  }) async {
    final isIOS =
        Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final opaqueSurfaceColor = isDarkMode
        ? const Color(0xFF1C1C1E)
        : Colors.white;

    if (isIOS) {
      final sheetController = GlassModalSheetController();
      final glassSettings = LiquidGlassSettings(
        thickness: 0,
        blur: 0,
        glassColor: opaqueSurfaceColor,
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

      await GlassModalSheet.show<void>(
        context: context,
        useRootNavigator: true,
        platformViewBackdrop: false,
        controller: sheetController,
        initialState: GlassSheetState.full,
        halfSize: 0.69,
        fullSize: 0.93,
        detents: const {GlassSheetDetent.large},
        dismissible: true,
        horizontalMargin: 0,
        bottomMargin: 0,
        topBorderRadius: 44,
        bottomBorderRadius: 0,
        fullTopBorderRadius: 40,
        fullBottomBorderRadius: 0,
        showDragIndicator: true,
        dragIndicatorColor: isDarkMode
            ? Colors.white.withValues(alpha: 0.35)
            : const Color(0x33000000),
        barrierColor: isDarkMode
            ? const Color(0x80000000)
            : const Color(0x33000000),
        enableInteractionGlow: false,
        enableSaturationGlow: false,
        fillThreshold: 1.0,
        expandedColor: Colors.white,
        expandedDarkColor: const Color(0xFF16161A),
        quality: GlassQuality.minimal,
        settings: glassSettings,
        halfSettings: glassSettings,
        fullSettings: glassSettings,
        builder: (ctx) => Directionality(
          textDirection: Directionality.of(context),
          child: Material(
            type: MaterialType.transparency,
            child: _UnifiedAddTransactionSheet(
              homeState: null,
              assetAccount: assetAccount,
              accountsOverride: availableFinancialAccounts,
              currencyOverride: currency,
              hideTransferTab: true,
              initialType: initialType,
              isGlass: true,
              isPage: false,
              fetchExchangeRate: fetchExchangeRate,
              onAssetSubmit: onAssetSubmit,
              isCapitalMode: isCapitalMode,
              recoverableCapital: recoverableCapital,
              onCapitalSubmit: onCapitalSubmit,
            ),
          ),
        ),
      );
    } else {
      await showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        enableDrag: true,
        isDismissible: true,
        backgroundColor: Colors.transparent,
        builder: (sheetContext) => _UnifiedAddTransactionSheet(
          homeState: null,
          assetAccount: assetAccount,
          accountsOverride: availableFinancialAccounts,
          currencyOverride: currency,
          hideTransferTab: true,
          initialType: initialType,
          isGlass: false,
          isPage: false,
          fetchExchangeRate: fetchExchangeRate,
          onAssetSubmit: onAssetSubmit,
          isCapitalMode: isCapitalMode,
          recoverableCapital: recoverableCapital,
          onCapitalSubmit: onCapitalSubmit,
        ),
      );
    }
  }

  /// Redesigned Adjust Balance sheet (matching Asset "Record value" Design 01).
  static Future<double?> showAdjustBalanceSheet(
    BuildContext context, {
    required AccountItem account,
    required Future<void> Function(double newBalance) onSave,
    List<AccountItem> availableSourceAccounts = const [],
    Future<void> Function(double newBalance, String sourceAccountId)?
        onSaveWithSource,
  }) async {
    final isIOS =
        Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final currentVal = account.balance;
    final currencySymbol = getCurrencySymbol(account.currency, isAr: isAr);
    final formattedNumber = MoneyFormatter.format(currentVal);
    final formattedCurrentVal = isAr
        ? '$formattedNumber $currencySymbol'
        : '$currencySymbol $formattedNumber';
    final controller = TextEditingController();
    final focusNode = FocusNode();
    var isSubmitting = false;
    String? selectedSourceId;
    final sourceAccounts = availableSourceAccounts.where((candidate) =>
        candidate.id != account.id &&
        candidate.isLiquidPaymentAccount &&
        candidate.currency.toUpperCase() == account.currency.toUpperCase()).toList();

    Future<void> submitUpdate(
      BuildContext sheetCtx,
      StateSetter setDialogState,
    ) async {
      final newBal = MoneyFormatter.parse(controller.text);
      if (newBal == null || newBal < 0 || isSubmitting) return;
      final difference = newBal - currentVal;
      final selectedSource = sourceAccounts
          .where((candidate) => candidate.id == selectedSourceId)
          .firstOrNull;
      if (difference > 0 && selectedSourceId != null &&
          (selectedSource == null || selectedSource.balance < difference)) {
        MessageService.showError(
          context: context,
          message: context.l10n.sourceInsufficientForAdjustment,
        );
        return;
      }
      setDialogState(() => isSubmitting = true);
      try {
        if (difference > 0 && selectedSourceId != null &&
            onSaveWithSource != null) {
          await onSaveWithSource(newBal, selectedSourceId!);
        } else {
          await onSave(newBal);
        }
        if (sheetCtx.mounted) {
          Navigator.pop(sheetCtx, newBal);
        }
        if (context.mounted) {
          MessageService.showSuccess(
            context: context,
            message: context.l10n.balanceUpdatedForAccount(account.name),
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
          final parsed = MoneyFormatter.parse(controller.text);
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
          final formattedDiff = MoneyFormatter.format(diff.abs());
          final changeDisplay = hasDiff
              ? '${isGain ? '+' : '-'}${isAr ? '$formattedDiff $currencySymbol' : '$currencySymbol $formattedDiff'}'
              : (isAr ? '0 $currencySymbol' : '$currencySymbol 0');
          final pctPillText = (hasDiff && currentVal > 0)
              ? '${isGain ? '+' : '-'}${pct.abs().toStringAsFixed(1)}%'
              : null;
          final breadcrumb = '${account.name} · ${account.currency}'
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
                          context.l10n.adjustBalance,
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
                  context.l10n.adjustBalance,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : Colors.black,
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // 1. Account Breadcrumb & Current Balance Row
              Text(
                breadcrumb,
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
                      context.l10n.currentBalance,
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
                      formattedCurrentVal,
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
                context.l10n.newBalance,
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : const Color(0xFF111111),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                context.l10n.enterCurrentWalletBalance,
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
                        focusNode: focusNode,
                        autofocus: true,
                        cursorColor: isDark
                            ? const Color(0xFF10B981)
                            : const Color(0xFF059669),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        keyboardAppearance: isDark
                            ? Brightness.dark
                            : Brightness.light,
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

              // 4. Change From Current Balance Section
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
              if (diff > 0 && sourceAccounts.isNotEmpty &&
                  onSaveWithSource != null) ...[
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  icon: const Icon(Icons.account_balance_wallet_outlined),
                  label: Text(
                    selectedSourceId == null
                        ? context.l10n.sourceOutsideAccounts
                        : sourceAccounts
                            .firstWhere((candidate) => candidate.id == selectedSourceId)
                            .name,
                  ),
                  onPressed: () async {
                    final picked = await showModalBottomSheet<String>(
                      context: ctx,
                      isScrollControlled: true,
                      backgroundColor: isDark ? const Color(0xFF1B1B22) : Colors.white,
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                      ),
                      builder: (pickerCtx) => SafeArea(
                        child: SizedBox(
                          height: math.min(160 + sourceAccounts.length * 60.0,
                              MediaQuery.sizeOf(pickerCtx).height * 0.65),
                          child: ListView(
                            children: [
                              ListTile(
                                title: Text(context.l10n.outsideYourAccounts),
                                onTap: () => Navigator.pop(pickerCtx, ''),
                              ),
                              for (final candidate in sourceAccounts)
                                ListTile(
                                  title: Text(candidate.name),
                                  subtitle: Text(candidate.currency),
                                  onTap: () => Navigator.pop(pickerCtx, candidate.id),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                    if (picked != null && ctx.mounted) {
                      setDialogState(() => selectedSourceId =
                          picked.isEmpty ? null : picked);
                    }
                  },
                ),
              ],
              const SizedBox(height: 26),

              // 5. Primary CTA Button ("Update Balance")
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
                          context.l10n.updateBalance,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15.5,
                          ),
                        ),
                ),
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
              child: SafeArea(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(ctx).height -
                        MediaQuery.viewInsetsOf(ctx).bottom -
                        MediaQuery.paddingOf(ctx).top -
                        12,
                  ),
                  child: SingleChildScrollView(child: body),
                ),
              ),
            ),
          );
        },
      );
    }

    double? result;
    if (isIOS) {
      final surface = isDark
          ? const Color(0xFF16161A)
          : const Color(0xFFF7F8F8);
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
      final sheetController = GlassModalSheetController();
      result = await GlassModalSheet.show<double>(
        context: context,
        useRootNavigator: true,
        platformViewBackdrop: false,
        controller: sheetController,
        halfSize: 0.72,
        fullSize: 0.85,
        initialState: GlassSheetState.half,
        detents: const {GlassSheetDetent.medium, GlassSheetDetent.large},
        dismissible: true,
        horizontalMargin: 0,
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
        builder: (sheetCtx) => Directionality(
          textDirection: Directionality.of(context),
          child: Material(
            type: MaterialType.transparency,
            child: DefaultTextStyle(
              style: Theme.of(
                sheetCtx,
              ).textTheme.bodyMedium!.copyWith(decoration: TextDecoration.none),
              child: buildSheetContent(sheetCtx, isIosSheet: true),
            ),
          ),
        ),
      );
    } else {
      result = await showModalBottomSheet<double>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (sheetCtx) => buildSheetContent(sheetCtx, isIosSheet: false),
      );
    }
    // The route result completes before its closing animation removes the
    // TextField. Keep its notifiers alive until the sheet has left the tree.
    await Future<void>.delayed(const Duration(milliseconds: 400));
    controller.dispose();
    focusNode.dispose();
    return result;
  }

  @override
  State<HomeTab> createState() => _HomeTabConcrete();
}

abstract class _HomeTabState extends State<HomeTab>
    with AutomaticKeepAliveClientMixin<HomeTab> {
  @override
  bool get wantKeepAlive => true;

  //#region Private Fields
  final WalletRepository _walletRepository = WalletRepository();
  StreamSubscription<WalletDataMutationEvent>? _syncSubscription;
  StreamSubscription<ResourceState<WalletHomeData>>? _homeSwrSub;
  StreamSubscription<ResourceState<BudgetDto>>? _budgetSwrSub;
  int _homeLoadSeq = 0;
  int _prefetchSeq = 0;
  int _accountOverridesLoadSeq = 0;
  final Map<String, ResourceState<WalletHomeData>> _inMemoryHomeScopes = {};
  String _activeUserScope = WalletCacheService.resolveCurrentUserScope();
  bool _isLoading = true;
  bool _isOffline = false;
  bool _isPartialData = false;
  List<String> _unconvertedCurrencies = const [];
  DateTime? _lastUpdatedAt;
  bool _isOpeningAllTransactions = false;
  WalletHomeData? _homeData;
  BudgetDto? _budgetData = BudgetDto.defaultSeed();
  List<SubscriptionItem> _subscriptions = [];
  String? _errorMessage;

  List<Category> _categories = [];
  String? _currencyCode;

  String _selectedAccountId = 'all';
  String? _assetSummaryAccountId;
  Future<AssetAccountDetailsModel>? _assetSummaryFuture;
  final List<AccountItem> _customAccounts = [];
  bool _hasCustomAccountOrder = false;
  StreamSubscription<Map<String, dynamic>>? _notificationTapSubscription;
  double _heroPeriodSpent = 0;
  double _heroTodaySpent = 0;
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
  int _getStartedCardIndex = 0;
  final Set<String> _dismissedGetStartedCards = <String>{};
  bool _hasExploredInsights = false;
  String? _animatingDismissCardId;
  bool _isDismissingCard = false;
  PageController _getStartedPageController = PageController(
    viewportFraction: 0.90,
  );
  final GlobalKey _insightsSectionKey = GlobalKey();
  final ScrollController _walletsScrollController = ScrollController();
  final ScrollController _mainScrollController = ScrollController();
  final Map<String, double> _accountBalancesOverrides = {};
  final Map<String, String> _accountNamesOverrides = {};
  final Map<String, int> _accountIconsOverrides = {};
  final List<String> _insightOrder = [
    'top_spending',
    'daily_average',
    'category_changes',
    'money_flow',
    'income_breakdown',
    'payday',
    'subscriptions',
    'budget',
    'goals',
    'accounts',
    'investments',
  ];
  final List<String> _insightGroupOrder = [
    'spending',
    'money_flow',
    'plans',
    'wealth',
  ];
  //#endregion

  //#region Lifecycle
  @override
  void initState() {
    super.initState();
    HomeTab._activeState = this;
    _dismissedGetStartedCards.addAll(SharedPrefs.getDismissedGetStartedCards());
    _hasExploredInsights = SharedPrefs.getStartedInsightsExplored;
    SharedPrefs.currencyNotifier.addListener(_onCurrencyPreferenceChanged);
    _loadCurrency().then((_) {
      _loadHomeData();
    });
    _loadCategories();
    _loadAccountOverrides().then((_) {
      if (!mounted) return;
      final pending = PushNotificationService.consumePendingNotificationData();
      if (pending != null) {
        _handleNotificationTap(pending);
      }
    });
    _notificationTapSubscription = PushNotificationService.onNotificationTap
        .listen((data) {
          if (!mounted) return;
          PushNotificationService.consumePendingNotificationData();
          _handleNotificationTap(data);
        });
    _syncSubscription = WalletDataSyncService.onMutation.listen((event) {
      if (mounted) {
        final currentScope = WalletCacheService.resolveCurrentUserScope();
        final switchedUser = currentScope != _activeUserScope;
        if (switchedUser) {
          setState(() => _resetForUserSwitch(currentScope));
        } else {
          _inMemoryHomeScopes.clear();
          _applyTransactionMutationImmediately(event);
        }
        _invalidateAssetSummary();
        _loadAccountOverrides();
        _loadHomeData(forceRefresh: !switchedUser);
        _loadCategories();
      }
    });
    WalletDataSyncService.ensureConnectivityObserverStarted();
  }

  bool _matchesHomeAccountScope(WalletTransaction tx) {
    if (_selectedAccountId == 'all') return true;
    final accId = int.tryParse(_selectedAccountId);
    if (accId == null) return true;
    return tx.accountId == accId || tx.toAccountId == accId;
  }

  void _applyTransactionMutationImmediately(WalletDataMutationEvent event) {
    final current = _homeData;
    if (current == null) return;

    final list = List<WalletTransaction>.from(current.recentTransactions);
    var changed = false;

    if (event.kind == WalletMutationKind.deleted &&
        event.deletedTransactionId != null) {
      final beforeLen = list.length;
      list.removeWhere((t) => t.id == event.deletedTransactionId);
      changed = list.length != beforeLen;
    } else if (event.kind == WalletMutationKind.created &&
        event.transaction != null) {
      final tx = event.transaction!;
      list.removeWhere((t) => t.id == tx.id);
      if (_matchesHomeAccountScope(tx)) {
        list.insert(0, tx);
        list.sort((a, b) => b.transactionDate.compareTo(a.transactionDate));
      }
      changed = true;
    } else if (event.kind == WalletMutationKind.updated &&
        event.transaction != null) {
      final tx = event.transaction!;
      final idx = list.indexWhere((t) => t.id == tx.id);
      if (_matchesHomeAccountScope(tx)) {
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
        _homeData = WalletHomeData(
          balance: current.balance,
          recentTransactions: list,
          totalTransactionCount: current.totalTransactionCount,
        );
      });
    }
  }

  @override
  void dispose() {
    if (identical(HomeTab._activeState, this)) {
      HomeTab._activeState = null;
    }
    SharedPrefs.currencyNotifier.removeListener(_onCurrencyPreferenceChanged);
    _notificationTapSubscription?.cancel();
    _syncSubscription?.cancel();
    _homeSwrSub?.cancel();
    _budgetSwrSub?.cancel();
    _mainScrollController.dispose();
    _getStartedPageController.dispose();
    _walletsScrollController.dispose();
    super.dispose();
  }

  void _onCurrencyPreferenceChanged() {
    if (!mounted) return;
    final nextCurrency = SharedPrefs.currencyNotifier.value
        .trim()
        .toUpperCase();
    if (nextCurrency == (_currencyCode ?? '').trim().toUpperCase()) return;
    setState(() {
      _prefetchSeq++;
      _inMemoryHomeScopes.clear();
      _currencyCode = nextCurrency;
      _homeData = null;
      _budgetData = BudgetDto.defaultSeed();
      _heroPeriodSpent = 0;
      _heroTodaySpent = 0;
      _lastUpdatedAt = null;
      _isOffline = false;
      _isPartialData = false;
      _unconvertedCurrencies = const [];
      _isLoading = true;
      _errorMessage = null;
    });
    _loadHomeData();
  }

  void _resetForUserSwitch(String nextScope) {
    _homeSwrSub?.cancel();
    _budgetSwrSub?.cancel();
    _homeLoadSeq++;
    _prefetchSeq++;
    _accountOverridesLoadSeq++;
    _inMemoryHomeScopes.clear();
    _heroSpendRequestId++;
    _dailyPaceRequestId++;
    _moneyFlowRequestId++;
    _activeUserScope = nextScope;
    _selectedAccountId = 'all';
    _customAccounts.clear();
    _accountBalancesOverrides.clear();
    _accountNamesOverrides.clear();
    _accountIconsOverrides.clear();
    _foreignRatesToBase.clear();
    _hasCustomAccountOrder = false;
    _categories = [];
    _subscriptions = [];
    _invalidateAssetSummary();
    _homeData = null;
    _budgetData = BudgetDto.defaultSeed();
    _heroPeriodSpent = 0;
    _heroTodaySpent = 0;
    _dailyPaceTransactions = [];
    _dailyPaceUsualDaily = null;
    _hasDailyPaceLoaded = false;
    _moneyFlowSummary = null;
    _prevMoneyFlowSummary = null;
    _hasMoneyFlowLoaded = false;
    _lastUpdatedAt = null;
    _isOffline = false;
    _isPartialData = false;
    _unconvertedCurrencies = const [];
    _errorMessage = null;
    _isLoading = true;
  }

  bool _matchesHomeScope({
    required String expectedUserScope,
    required String expectedAccountId,
    required DateTime expectedStartDate,
    required DateTime expectedEndDate,
    required String expectedCurrency,
  }) {
    if (expectedUserScope != WalletCacheService.resolveCurrentUserScope()) {
      return false;
    }
    if (expectedAccountId != _selectedAccountId) return false;
    if (expectedStartDate != _startDate || expectedEndDate != _endDate) {
      return false;
    }
    final activeCurrency = (_currencyCode ?? SharedPrefs.currencyNotifier.value)
        .trim()
        .toUpperCase();
    return expectedCurrency == activeCurrency;
  }

  Future<void> _handleNotificationTap(Map<String, dynamic> data) async {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    await handleAssetValuationReminderTap(
      data: data,
      isAr: isAr,
      cachedAccounts: _customAccounts,
      fetchAllAccounts: () =>
          AccountRepository().getAccounts(includeArchived: true),
      onOpenValuation: (target) {
        if (!mounted) return;
        _showAssetAccountDetailsModal(target, initialAction: 'valuation');
      },
      onOpenMetal: (target) {
        if (!mounted) return;
        _showMetalAccountDetailsModal(target);
      },
      onOpenFinancial: (target) {
        if (!mounted) return;
        _showEditAccountModal(target, isDarkMode, isAr);
      },
      onError: (msg) {
        if (!mounted) return;
        MessageService.showError(context: context, message: msg);
      },
    );
  }
  //#endregion

  //#region Accounts Data Getter & Overrides
  Future<void> _loadAccountOverrides() async {
    final expectedScope = WalletCacheService.resolveCurrentUserScope();
    final loadSeq = ++_accountOverridesLoadSeq;
    bool isCurrent() =>
        mounted &&
        loadSeq == _accountOverridesLoadSeq &&
        expectedScope == _activeUserScope &&
        expectedScope == WalletCacheService.resolveCurrentUserScope();
    final previousSelectedAccountId = _selectedAccountId;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!isCurrent()) return;
      _accountBalancesOverrides.clear();
      _accountNamesOverrides.clear();
      _accountIconsOverrides.clear();
      final balancesStr = prefs.getString(
        WalletCacheService.scopedAccountKey(
          'wallet_override_balances',
          userScope: expectedScope,
        ),
      );
      if (balancesStr != null) {
        final decoded = jsonDecode(balancesStr) as Map<String, dynamic>;
        _accountBalancesOverrides.clear();
        decoded.forEach((key, val) {
          if (val is num) _accountBalancesOverrides[key] = val.toDouble();
        });
      }

      final namesStr = prefs.getString(
        WalletCacheService.scopedAccountKey(
          'wallet_override_names',
          userScope: expectedScope,
        ),
      );
      if (namesStr != null) {
        final decoded = jsonDecode(namesStr) as Map<String, dynamic>;
        _accountNamesOverrides.clear();
        decoded.forEach((key, val) {
          if (val is String) _accountNamesOverrides[key] = val;
        });
      }

      final iconsStr = prefs.getString(
        WalletCacheService.scopedAccountKey(
          'wallet_override_icons',
          userScope: expectedScope,
        ),
      );
      if (iconsStr != null) {
        final decoded = jsonDecode(iconsStr) as Map<String, dynamic>;
        _accountIconsOverrides.clear();
        decoded.forEach((key, val) {
          if (val is int) _accountIconsOverrides[key] = val;
        });
      }

      final savedOrder = await AccountRepository.getAccountOrder();
      if (!isCurrent()) return;
      _hasCustomAccountOrder = savedOrder.isNotEmpty;

      final customStr = prefs.getString(
        WalletCacheService.scopedAccountKey(
          'wallet_custom_accounts',
          userScope: expectedScope,
        ),
      );
      if (customStr != null) {
        final list = jsonDecode(customStr) as List<dynamic>;
        _customAccounts.clear();
        for (final item in list) {
          if (item is Map<String, dynamic>) {
            _customAccounts.add(AccountItem.fromJson(item));
          }
        }
        if (_hasCustomAccountOrder && _customAccounts.length > 1) {
          final ordered = await AccountRepository.applyAccountOrder(
            _customAccounts.toList(),
          );
          if (!isCurrent()) return;
          _customAccounts
            ..clear()
            ..addAll(ordered);
        }
      }

      // Render this user's cached cards before waiting for account APIs.
      if (isCurrent()) setState(() {});

      // Sync with Accounts & Savings Goals APIs
      try {
        final accountResult = await AccountRepository().getAccountsWithSource();
        if (!isCurrent()) return;
        final apiAccounts = accountResult.accounts;
        List<AccountItem> mergedAccounts;
        try {
          final apiGoals = await SavingsGoalRepository().getGoals();
          if (!isCurrent()) return;
          mergedAccounts = mergeAccountsAndSavingsGoals(apiAccounts, apiGoals);
        } catch (_) {
          mergedAccounts = mergeAccountsAndCachedSavingsGoals(
            apiAccounts,
            _customAccounts,
          );
        }
        if (!isCurrent()) return;
        // A saved manual balance is only a temporary display value. Once the
        // server responds, its balance must win (including linked funding).
        if (!accountResult.isFromCache) {
          for (final account in apiAccounts) {
            _accountBalancesOverrides.remove(account.id);
          }
        }
        if (_hasCustomAccountOrder && mergedAccounts.length > 1) {
          mergedAccounts = await AccountRepository.applyAccountOrder(
            mergedAccounts,
          );
          if (!isCurrent()) return;
        }
        _customAccounts.clear();
        _customAccounts.addAll(mergedAccounts);
        await _saveAccountOverrides();
        _refreshForeignExchangeRates();
        if (mergedAccounts.any(
          (a) =>
              a.id == _selectedAccountId &&
              (a.isMetal || a.isCertificate || a.isSavingsGoal),
        )) {
          _selectedAccountId = 'all';
        }
        if (mergedAccounts.isNotEmpty &&
            _selectedAccountId != 'all' &&
            !mergedAccounts.any((a) => a.id == _selectedAccountId)) {
          final heroAccounts = mergedAccounts
              .where((a) => !a.isMetal && !a.isCertificate && !a.isSavingsGoal)
              .toList();
          _selectedAccountId = heroAccounts.isEmpty
              ? 'all'
              : heroAccounts
                    .firstWhere(
                      (a) => a.isMain,
                      orElse: () => heroAccounts.first,
                    )
                    .id;
        }
      } catch (_) {}
      final hiddenStr = prefs.getString('wallet_hidden_insights');
      if (hiddenStr != null) {
        final list = jsonDecode(hiddenStr) as List<dynamic>;
        _hiddenInsights
          ..clear()
          ..addAll(list.whereType<String>());
      }
      final insightOrderStr = prefs.getString('wallet_insights_order');
      if (insightOrderStr != null) {
        final savedOrder = (jsonDecode(insightOrderStr) as List)
            .whereType<String>()
            .where(_insightOrder.contains)
            .toList();
        for (final id in _insightOrder) {
          if (!savedOrder.contains(id)) savedOrder.add(id);
        }
        _insightOrder
          ..clear()
          ..addAll(savedOrder);
      }
      final insightGroupOrderStr = prefs.getString(
        'wallet_insight_group_order',
      );
      if (insightGroupOrderStr != null) {
        final savedGroupOrder = (jsonDecode(insightGroupOrderStr) as List)
            .whereType<String>()
            .where(_insightGroupOrder.contains)
            .toList();
        for (final id in _insightGroupOrder) {
          if (!savedGroupOrder.contains(id)) savedGroupOrder.add(id);
        }
        _insightGroupOrder
          ..clear()
          ..addAll(savedGroupOrder);
      }
      if (hiddenStr == null) {
        await prefs.setString(
          'wallet_hidden_insights',
          jsonEncode(_hiddenInsights.toList()),
        );
        await prefs.setInt('wallet_insights_layout_version', 6);
      } else if ((prefs.getInt('wallet_insights_layout_version') ?? 5) < 6) {
        await prefs.setInt('wallet_insights_layout_version', 6);
      }

      if (isCurrent()) {
        setState(() {});
        if (_selectedAccountId != previousSelectedAccountId) {
          _refreshHeroSpend();
        }
      }
    } catch (e) {
      debugPrint('Error loading account overrides: $e');
    }
  }

  Future<void> _saveHiddenInsights() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'wallet_hidden_insights',
        jsonEncode(_hiddenInsights.toList()),
      );
    } catch (e) {
      debugPrint('Error saving hidden insights: $e');
    }
  }

  Future<void> _saveInsightGroupOrder() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'wallet_insight_group_order',
        jsonEncode(_insightGroupOrder),
      );
    } catch (e) {
      debugPrint('Error saving insight group order: $e');
    }
  }

  Future<void> _saveAccountOverrides() async {
    try {
      final scope = WalletCacheService.resolveCurrentUserScope();
      if (scope != _activeUserScope) return;
      final balances = jsonEncode(_accountBalancesOverrides);
      final names = jsonEncode(_accountNamesOverrides);
      final icons = jsonEncode(_accountIconsOverrides);
      final accounts = jsonEncode(
        _customAccounts.map((a) => a.toJson()).toList(),
      );
      final prefs = await SharedPreferences.getInstance();
      if (scope != WalletCacheService.resolveCurrentUserScope()) return;
      await prefs.setString(
        WalletCacheService.scopedAccountKey(
          'wallet_override_balances',
          userScope: scope,
        ),
        balances,
      );
      await prefs.setString(
        WalletCacheService.scopedAccountKey(
          'wallet_override_names',
          userScope: scope,
        ),
        names,
      );
      await prefs.setString(
        WalletCacheService.scopedAccountKey(
          'wallet_override_icons',
          userScope: scope,
        ),
        icons,
      );
      await prefs.setString(
        WalletCacheService.scopedAccountKey(
          'wallet_custom_accounts',
          userScope: scope,
        ),
        accounts,
      );
    } catch (e) {
      debugPrint('Error saving account overrides: $e');
    }
  }

  Future<void> _updateAccountBalance(
    String id,
    double newBalance, {
    String? sourceAccountId,
  }) async {
    final customIndex = _customAccounts.indexWhere((a) => a.id == id);
    if (customIndex == -1) {
      throw StateError('Account is unavailable for editing');
    }
    final previousBalance = _customAccounts[customIndex].balance;
    final updated = _customAccounts[customIndex].copyWith(balance: newBalance);
    final saved = await AccountRepository().updateAccount(
      updated,
      adjustmentSourceAccountId: sourceAccountId,
    );
    if (!mounted) return;
    setState(() {
      _accountBalancesOverrides[id] = saved.balance;
      _customAccounts[customIndex] = saved;
      if (sourceAccountId != null) {
        final sourceIndex = _customAccounts.indexWhere(
          (a) => a.id == sourceAccountId,
        );
        if (sourceIndex >= 0) {
          final source = _customAccounts[sourceIndex];
          _customAccounts[sourceIndex] = source.copyWith(
            balance: source.balance - (saved.balance - previousBalance),
          );
        }
      }
    });
    await _saveAccountOverrides();
  }

  Future<void> _updateAccountDetails(AccountItem account) async {
    final id = account.id;
    final customIndex = _customAccounts.indexWhere(
      (account) => account.id == id,
    );
    if (customIndex == -1) {
      throw StateError('Account is unavailable for editing');
    }

    final saved = await AccountRepository().updateAccount(account);
    if (!mounted) return;
    setState(() {
      _customAccounts[customIndex] = saved;
      _accountNamesOverrides.remove(id);
      _accountIconsOverrides.remove(id);
      if (saved.isMain) {
        _selectedAccountId = id;
        for (var i = 0; i < _customAccounts.length; i++) {
          if (i != customIndex) {
            _customAccounts[i] = _customAccounts[i].copyWith(isMain: false);
          }
        }
      }
    });
    await _saveAccountOverrides();
    if (saved.isMain) {
      _refreshHeroSpend();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _syncWalletsCarouselToSelected();
      });
    }
  }

  /// Insight cards removed from the Home overview.
  /// New installs start with 3 core cards: top_spending, money_flow, budget.
  final Set<String> _hiddenInsights = <String>{
    'daily_average',
    'category_changes',
    'income_breakdown',
    'payday',
    'subscriptions',
    'goals',
    'accounts',
    'investments',
  };

  final Map<String, double> _foreignRatesToBase = {};

  CreditDebtSummary get _creditDebtSummary => computeCreditDebtSummary(
    accounts: _customAccounts,
    baseCurrency: _currencyCode ?? 'EGP',
    overrides: _accountBalancesOverrides,
    exchangeRatesToBase: _foreignRatesToBase,
  );

  CurrencyAmountSummary get _spendableBalanceSummary =>
      computeSpendableBalanceSummary(
        accounts: _customAccounts,
        baseCurrency: _currencyCode ?? 'EGP',
        overrides: _accountBalancesOverrides,
        exchangeRatesToBase: _foreignRatesToBase,
      );

  Future<void> _refreshForeignExchangeRates() async {
    final expectedScope = WalletCacheService.resolveCurrentUserScope();
    final base = (_currencyCode ?? 'EGP').trim().toUpperCase();
    final foreignCurrencies = _customAccounts
        .where((a) => !a.isAll && !a.isArchived)
        .map((a) => a.currency.trim().toUpperCase())
        .where((c) => c.isNotEmpty && c != base)
        .toSet();
    if (foreignCurrencies.isEmpty) return;

    final repo = AccountRepository();
    bool changed = false;
    for (final curr in foreignCurrencies) {
      try {
        final rate = await repo.getExchangeRate(curr, base);
        if (!mounted ||
            expectedScope != WalletCacheService.resolveCurrentUserScope()) {
          return;
        }
        if (rate != null && rate > 0 && _foreignRatesToBase[curr] != rate) {
          _foreignRatesToBase[curr] = rate;
          changed = true;
        }
      } catch (_) {}
    }
    if (changed && mounted) {
      setState(() {});
    }
  }

  CurrencyAmountSummary get _allAccountsDisplay => resolveAllAccountsDisplay(
    backendBalance: _homeData?.balance,
    localSpendableSummary: _spendableBalanceSummary,
    hasCustomAccounts: _customAccounts.isNotEmpty,
  );

  List<AccountItem> get _accounts {
    final income = _homeData?.balance.totalDeposits ?? 0.0;
    final expense = _homeData?.balance.totalWithdrawals ?? 0.0;
    final totalEffectiveBalance = _allAccountsDisplay.convertedTotal ?? 0.0;

    IconData getAccountIcon(String id, IconData fallback) {
      final codePoint = _accountIconsOverrides[id];
      if (codePoint != null) {
        for (final icon in kAvailableAccountIcons) {
          if (icon.codePoint == codePoint) return icon;
        }
      }
      return fallback;
    }

    final currency = _currencyCode ?? 'EGP';

    if (_customAccounts.isEmpty) {
      return [
        AccountItem(
          id: 'all',
          name: context.l10n.allAccounts,
          type: 'all',
          balance: totalEffectiveBalance,
          income: income,
          expense: expense,
          icon: Icons.account_balance_wallet_rounded,
          isAll: true,
          currency: currency,
        ),
      ];
    }

    final hasMainAccount = _customAccounts.any((account) => account.isMain);
    final userAccounts = _customAccounts.asMap().entries.map((entry) {
      final account = entry.value;
      return account.copyWith(
        name: _accountNamesOverrides[account.id] ?? account.name,
        balance: account.isAsset
            ? account.balance
            : (_accountBalancesOverrides[account.id] ?? account.balance),
        icon: getAccountIcon(account.id, account.icon),
        isMain: account.isMain || (!hasMainAccount && entry.key == 0),
      );
    }).toList();

    if (!_hasCustomAccountOrder && userAccounts.length > 1) {
      userAccounts.sort((a, b) {
        if (a.isMain && !b.isMain) return -1;
        if (!a.isMain && b.isMain) return 1;
        final ca = a.createdAt;
        final cb = b.createdAt;
        if (ca != null && cb != null) {
          final cmp = ca.compareTo(cb);
          if (cmp != 0) return cmp;
        } else if (ca != null) {
          return -1;
        } else if (cb != null) {
          return 1;
        }
        return 0;
      });
    }

    return [
      AccountItem(
        id: 'all',
        name: context.l10n.allAccounts,
        type: 'all',
        balance: totalEffectiveBalance,
        income: income,
        expense: expense,
        icon: Icons.account_balance_wallet_rounded,
        isAll: true,
        isMain: false,
        currency: currency,
      ),
      ...userAccounts,
    ];
  }

  List<AccountItem> get _walletsCarouselList {
    final list = _accounts.toList();
    list.sort((a, b) {
      if (a.isAll && !b.isAll) return -1;
      if (!a.isAll && b.isAll) return 1;
      if (!_hasCustomAccountOrder) {
        if (a.isMain && !b.isMain) return -1;
        if (!a.isMain && b.isMain) return 1;
      }
      return 0;
    });
    return list;
  }

  List<AccountItem> get _heroAccounts => _accounts
      .where(
        (account) =>
            !account.isMetal &&
            !account.isCertificate &&
            !account.isSavingsGoal,
      )
      .toList();

  Widget _buildAccountLogo(
    AccountItem item,
    bool isDarkMode, {
    double size = 48,
  }) {
    final radius = size <= 28 ? 7.0 : size * 0.28;
    final iconSize = size <= 28 ? 14.0 : size * 0.50;

    Widget buildFallback(IconData icon, {Color? bg, Color? fg}) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color:
              bg ??
              (isDarkMode
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.black.withValues(alpha: 0.05)),
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(
            color: isDarkMode
                ? Colors.white.withValues(alpha: 0.10)
                : Colors.black.withValues(alpha: 0.06),
            width: size <= 28 ? 0.5 : 0.8,
          ),
        ),
        child: Center(
          child: Icon(
            icon,
            size: iconSize,
            color: fg ?? (isDarkMode ? Colors.white : Colors.black),
          ),
        ),
      );
    }

    Widget buildImageLogo(String url, IconData fallbackIcon) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: isDarkMode ? const Color(0xFF18181E) : Colors.white,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(
            color: isDarkMode
                ? Colors.white.withValues(alpha: 0.12)
                : Colors.black.withValues(alpha: 0.08),
            width: size <= 28 ? 0.5 : 0.8,
          ),
          boxShadow: size > 30
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: isDarkMode ? 0.35 : 0.08,
                    ),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: Image.network(
            url,
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) =>
                buildFallback(fallbackIcon),
          ),
        ),
      );
    }

    String? resolveWalletProvider(AccountItem acc) {
      final raw = acc.provider?.trim().toLowerCase();
      if (raw != null && raw.isNotEmpty && raw != 'other') {
        if (raw.contains('voda') || raw.contains('فودافون') || raw == '010') {
          return 'vodafone';
        }
        if (raw.contains('orange') ||
            raw.contains('اورانج') ||
            raw.contains('أورانج') ||
            raw == '012') {
          return 'orange';
        }
        if (raw.contains('etisalat') ||
            raw.contains('اتصالات') ||
            raw.contains('e&') ||
            raw == '011') {
          return 'etisalat';
        }
        if (raw.contains('we') || raw.contains('وي') || raw == '015') {
          return 'wepay';
        }
        if (raw.contains('insta') ||
            raw.contains('انستا') ||
            raw.contains('إنستا')) {
          return 'instapay';
        }
        if (raw.contains('telda') || raw.contains('تيلدا')) {
          return 'telda';
        }
        if (raw.contains('fawry') || raw.contains('فوري')) {
          return 'fawry';
        }
        for (final w in kEWalletProviders) {
          if (w.id != 'other' && (raw == w.id || raw.contains(w.id))) {
            return w.id;
          }
        }
        return raw;
      }
      final lowerName = acc.name.trim().toLowerCase();
      if (lowerName.contains('voda') ||
          lowerName.contains('فودافون') ||
          lowerName.contains('010')) {
        return 'vodafone';
      }
      if (lowerName.contains('orange') ||
          lowerName.contains('اورانج') ||
          lowerName.contains('أورانج') ||
          lowerName.contains('012')) {
        return 'orange';
      }
      if (lowerName.contains('etisalat') ||
          lowerName.contains('اتصالات') ||
          lowerName.contains('e&') ||
          lowerName.contains('011')) {
        return 'etisalat';
      }
      if (lowerName.contains('we pay') ||
          lowerName.contains('wepay') ||
          lowerName.contains('وي باي') ||
          lowerName.contains('015')) {
        return 'wepay';
      }
      if (lowerName.contains('insta') ||
          lowerName.contains('انستا') ||
          lowerName.contains('إنستا')) {
        return 'instapay';
      }
      if (lowerName.contains('telda') || lowerName.contains('تيلدا')) {
        return 'telda';
      }
      if (lowerName.contains('fawry') || lowerName.contains('فوري')) {
        return 'fawry';
      }
      return null;
    }

    String? resolveBankLogo(AccountItem acc) {
      final allBanks = [...BankRepository().cachedBanks, ...kAllEgyptianBanks];
      final provider = acc.provider?.trim().toLowerCase();
      if (provider != null && provider.isNotEmpty) {
        for (final b in allBanks) {
          if (b.id.toLowerCase() == provider ||
              b.shortName.toLowerCase() == provider ||
              b.cleanName(false).toLowerCase() == provider ||
              b.nameAr.toLowerCase() == provider ||
              b.nameEn.toLowerCase() == provider) {
            return b.effectiveLogoUrl;
          }
        }
      }

      final bankName = acc.bankName?.trim().toLowerCase();
      if (bankName != null && bankName.isNotEmpty) {
        for (final b in allBanks) {
          if (b.nameAr.toLowerCase() == bankName ||
              b.nameEn.toLowerCase() == bankName ||
              b.cleanName(true).toLowerCase() == bankName ||
              b.cleanName(false).toLowerCase() == bankName ||
              (b.shortName.isNotEmpty &&
                  (b.shortName.toLowerCase() == bankName ||
                      bankName.contains(b.shortName.toLowerCase()))) ||
              b.id.toLowerCase() == bankName) {
            return b.effectiveLogoUrl;
          }
        }
      }

      final accName = acc.name.trim().toLowerCase();
      if (accName.isNotEmpty) {
        for (final b in allBanks) {
          if ((b.shortName.isNotEmpty &&
                  (accName.contains(b.shortName.toLowerCase()) ||
                      b.shortName.toLowerCase() == accName)) ||
              (b.nameAr.isNotEmpty &&
                  (accName.contains(b.nameAr.toLowerCase()) ||
                      b.nameAr.toLowerCase() == accName)) ||
              (b.nameEn.isNotEmpty &&
                  (accName.contains(b.nameEn.toLowerCase()) ||
                      b.nameEn.toLowerCase() == accName))) {
            return b.effectiveLogoUrl;
          }
        }
      }
      return null;
    }

    final normType = item.type.toLowerCase().replaceAll(RegExp(r'[-_ ]'), '');
    final detectedWallet = resolveWalletProvider(item);
    final detectedBankLogo = resolveBankLogo(item);

    if (normType == 'gold') {
      return buildFallback(
        item.icon == Icons.diamond_outlined ? Icons.toll_rounded : item.icon,
        bg: isDarkMode ? const Color(0xFF3D311C) : const Color(0xFFFFF2D4),
        fg: isDarkMode ? const Color(0xFFF5CE77) : const Color(0xFF9A6812),
      );
    }

    if (item.isSavingsGoal || normType == 'savings') {
      return buildFallback(Icons.track_changes_rounded);
    }

    final hasExplicitBank =
        (normType == 'bank' ||
            normType == 'creditcard' ||
            normType == 'credit') &&
        detectedBankLogo != null &&
        detectedBankLogo.isNotEmpty;
    final hasExplicitWallet =
        (normType == 'ewallet' || normType == 'wallet') &&
        detectedWallet != null &&
        detectedWallet.isNotEmpty &&
        detectedWallet != 'other';

    final hasCustomIcon =
        item.icon != Icons.account_balance_rounded &&
        item.icon != Icons.account_balance_wallet_rounded &&
        item.icon != Icons.phone_android_rounded &&
        item.icon != Icons.credit_card_rounded &&
        item.icon != Icons.payments_rounded &&
        item.icon != Icons.savings_outlined &&
        item.icon != Icons.savings_rounded;
    if (hasCustomIcon &&
        !item.isAll &&
        !item.isMetal &&
        !hasExplicitBank &&
        !hasExplicitWallet) {
      return buildFallback(item.icon);
    }

    // 1. E-Wallet Check
    final isEWallet =
        normType == 'ewallet' ||
        normType == 'wallet' ||
        (detectedWallet != null &&
            normType != 'bank' &&
            normType != 'creditcard');

    if (isEWallet) {
      if (detectedWallet != null &&
          detectedWallet.isNotEmpty &&
          detectedWallet != 'other') {
        final netLogo =
            'https://mahfazati.runasp.net/images/wallets/$detectedWallet.png';
        return buildImageLogo(netLogo, Icons.phone_android_rounded);
      } else {
        // No provider chosen yet -> Phone icon or user-chosen icon
        return buildFallback(
          item.icon != Icons.account_balance_rounded
              ? item.icon
              : Icons.phone_android_rounded,
        );
      }
    }

    // 2. Bank or Credit Card Check
    final isBank =
        normType == 'bank' ||
        normType == 'creditcard' ||
        normType == 'credit' ||
        (item.bankName != null && item.bankName!.isNotEmpty) ||
        detectedBankLogo != null;

    if (isBank) {
      final defaultBankIcon = (normType == 'creditcard' || normType == 'credit')
          ? CupertinoIcons.creditcard
          : Icons.account_balance_rounded;

      if (detectedBankLogo != null && detectedBankLogo.isNotEmpty) {
        return buildImageLogo(detectedBankLogo, defaultBankIcon);
      } else {
        // No bank chosen yet -> Default bank / card icon or user-chosen icon
        return buildFallback(
          item.icon != Icons.account_balance_rounded
              ? item.icon
              : defaultBankIcon,
        );
      }
    }

    // 3. Cash or All Accounts or Generic
    final isCash = item.type == 'cash' || normType == 'cash';
    final isAll = item.isAll;
    final defaultMainIcon = AppIcons.wallet(isIOS: Platform.isIOS);
    final fallbackIcon = isAll
        ? Icons.account_balance_wallet_rounded
        : (item.isMain || isCash ? defaultMainIcon : item.icon);

    return buildFallback(fallbackIcon);
  }

  void _syncWalletsCarouselToSelected() {
    if (!_walletsScrollController.hasClients) return;
    final wallets = _walletsCarouselList;
    final targetIndex = wallets.indexWhere((a) => a.id == _selectedAccountId);
    if (targetIndex != -1) {
      final targetOffset = (targetIndex * (168.0 + 10.0)).clamp(
        0.0,
        _walletsScrollController.position.maxScrollExtent,
      );
      _walletsScrollController.animateTo(
        targetOffset,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  /// Redesigned Adjust Balance sheet (matching Asset "Record value" Design 01).

  AccountItem get _selectedAccount {
    final accounts = _heroAccounts;
    return accounts.firstWhere(
      (a) => a.id == _selectedAccountId,
      orElse: () => accounts.first,
    );
  }

  double _heroDragDistance = 0.0;
  bool _heroSlideFromLeft = false;
  int _heroSpendRequestId = 0;
  WalletSummary? _moneyFlowSummary;
  WalletSummary? _prevMoneyFlowSummary;
  RecurringIncomeOverview? _recurringIncomeOverview;
  bool _hasMoneyFlowLoaded = false;
  int _moneyFlowRequestId = 0;
  List<WalletTransaction> _dailyPaceTransactions = [];
  double? _dailyPaceUsualDaily;
  bool _hasDailyPaceLoaded = false;
  int _dailyPaceRequestId = 0;

  String _selectedAccountLabel(bool isAr) {
    if (_selectedAccountId == 'all') {
      return context.l10n.allAccountsLabel;
    }
    return _selectedAccount.name;
  }

  Future<void> _refreshMoneyFlowSummary() async {
    final reqId = ++_moneyFlowRequestId;
    if (mounted) {
      setState(() {
        _moneyFlowSummary = null;
        _prevMoneyFlowSummary = null;
        _hasMoneyFlowLoaded = false;
      });
    }
    final expectedUserScope = WalletCacheService.resolveCurrentUserScope();
    final expectedAccountId = _selectedAccountId;
    final expectedStartDate = _startDate;
    final expectedEndDate = _endDate;
    final expectedCurrency =
        (_currencyCode ?? SharedPrefs.currencyNotifier.value)
            .trim()
            .toUpperCase();
    final selectedId = expectedAccountId == 'all'
        ? null
        : int.tryParse(expectedAccountId);
    final prevStart = DateTime(_startDate.year, _startDate.month - 1, 1);
    final prevEnd = DateTime(
      _startDate.year,
      _startDate.month,
      1,
    ).subtract(const Duration(milliseconds: 1));
    bool isCurrentScope() => mounted &&
        reqId == _moneyFlowRequestId &&
        _matchesHomeScope(
            expectedUserScope: expectedUserScope,
            expectedAccountId: expectedAccountId,
            expectedStartDate: expectedStartDate,
            expectedEndDate: expectedEndDate,
            expectedCurrency: expectedCurrency,
          );

    Future<void> loadCurrent() async {
      await for (final state in _walletRepository.loadSummarySwr(
        fromDate: expectedStartDate,
        toDate: expectedEndDate,
        accountId: selectedId,
        displayCurrency: expectedCurrency,
        priority: RequestPriority.high,
      )) {
        if (state.data != null && isCurrentScope()) {
          setState(() => _moneyFlowSummary = state.data);
        }
      }
    }

    Future<void> loadPrevious() async {
      await for (final state in _walletRepository.loadSummarySwr(
        fromDate: prevStart,
        toDate: prevEnd,
        accountId: selectedId,
        displayCurrency: expectedCurrency,
        priority: RequestPriority.low,
      )) {
        if (state.data != null && isCurrentScope()) {
          setState(() => _prevMoneyFlowSummary = state.data);
        }
      }
    }

    Future<void> loadRecurring() async {
      final overview = await RecurringIncomeRepository().getOverview(
        accountId: selectedId,
        month: expectedStartDate.month,
        year: expectedStartDate.year,
      );
      if (isCurrentScope()) {
        setState(() => _recurringIncomeOverview = overview);
      }
    }

    await Future.wait([
      loadCurrent().catchError((_) {}),
      loadPrevious().catchError((_) {}),
      loadRecurring().catchError((_) {}),
    ]);
    if (isCurrentScope()) setState(() => _hasMoneyFlowLoaded = true);
  }

  bool get _heroPeriodIncludesToday {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = DateTime(_startDate.year, _startDate.month, _startDate.day);
    final end = DateTime(_endDate.year, _endDate.month, _endDate.day);
    return !today.isBefore(start) && !today.isAfter(end);
  }

  Future<void> _refreshHeroSpend() async {
    await _loadHomeData(resetScopeDataIfUncached: true);
  }

  Future<void> _refreshTodaySpend({
    required int expectedSeq,
    required String expectedUserScope,
    required String expectedAccountId,
    required DateTime expectedStartDate,
    required DateTime expectedEndDate,
    required String expectedCurrency,
  }) async {
    final requestId = ++_heroSpendRequestId;
    if (!_heroPeriodIncludesToday) {
      if (mounted &&
          _matchesHomeScope(
            expectedUserScope: expectedUserScope,
            expectedAccountId: expectedAccountId,
            expectedStartDate: expectedStartDate,
            expectedEndDate: expectedEndDate,
            expectedCurrency: expectedCurrency,
          )) {
        setState(() => _heroTodaySpent = 0);
      }
      return;
    }

    final selectedId = expectedAccountId == 'all'
        ? null
        : int.tryParse(expectedAccountId);
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final todayEnd = todayStart
        .add(const Duration(days: 1))
        .subtract(const Duration(microseconds: 1));

    try {
      final todayData = await _walletRepository.getHomeData(
        accountId: selectedId,
        fromDate: todayStart,
        toDate: todayEnd,
        displayCurrency: expectedCurrency,
        priority: RequestPriority.high,
      );
      if (!mounted ||
          requestId != _heroSpendRequestId ||
          expectedSeq != _homeLoadSeq ||
          !_matchesHomeScope(
            expectedUserScope: expectedUserScope,
            expectedAccountId: expectedAccountId,
            expectedStartDate: expectedStartDate,
            expectedEndDate: expectedEndDate,
            expectedCurrency: expectedCurrency,
          )) {
        return;
      }
      setState(() => _heroTodaySpent = todayData.balance.totalWithdrawals);
    } catch (_) {
      // Keep the last successful today's total while offline.
    }
  }

  Future<List<WalletTransaction>> _fetchPaceWindowTransactions({
    required DateTime fromDate,
    required DateTime toDate,
    required int? accountId,
    required String displayCurrency,
  }) async {
    final collected = <WalletTransaction>[];
    int page = 1;
    int totalPages = 1;
    do {
      TransactionListResponse? res;
      await for (final state in _walletRepository.loadTransactionsSwr(
        page: page,
        pageSize: 50,
        accountId: accountId,
        fromDate: fromDate,
        toDate: toDate,
        displayCurrency: displayCurrency,
        priority: RequestPriority.low,
      )) {
        if (state.data != null) res = state.data;
      }
      if (res == null) throw StateError('Pace transactions unavailable');
      collected.addAll(res.transactions);
      totalPages = res.totalPages;
      page++;
    } while (page <= totalPages);
    return collected;
  }

  Future<void> _refreshDailyPaceData() async {
    final reqId = ++_dailyPaceRequestId;
    final expectedUserScope = WalletCacheService.resolveCurrentUserScope();
    final expectedAccountId = _selectedAccountId;
    final expectedStartDate = _startDate;
    final expectedEndDate = _endDate;
    final expectedCurrency =
        (_currencyCode ?? SharedPrefs.currencyNotifier.value)
            .trim()
            .toUpperCase();
    setState(() {
      _hasDailyPaceLoaded = false;
      _dailyPaceTransactions = [];
      _dailyPaceUsualDaily = null;
    });
    final selectedId = expectedAccountId == 'all'
        ? null
        : int.tryParse(expectedAccountId);

    final effectiveEnd = DateTime.now();
    final endDay = DateTime(
      effectiveEnd.year,
      effectiveEnd.month,
      effectiveEnd.day,
    );
    final monthStart = DateTime(endDay.year, endDay.month, 1);
    final sevenDaysEnd = DateTime(
      endDay.year,
      endDay.month,
      endDay.day,
      23,
      59,
      59,
      999,
    );

    final currentDay = endDay.day;
    final prev1Month = DateTime(endDay.year, endDay.month - 1, 1);
    final prev1Days = DateTime(prev1Month.year, prev1Month.month + 1, 0).day;
    final prev1Cap = math.min(currentDay, prev1Days);
    final prev1End = DateTime(
      prev1Month.year,
      prev1Month.month,
      prev1Cap,
      23,
      59,
      59,
      999,
    );

    final prev2Month = DateTime(endDay.year, endDay.month - 2, 1);
    final prev2Days = DateTime(prev2Month.year, prev2Month.month + 1, 0).day;
    final prev2Cap = math.min(currentDay, prev2Days);
    final prev2End = DateTime(
      prev2Month.year,
      prev2Month.month,
      prev2Cap,
      23,
      59,
      59,
      999,
    );

    void applyPaceData(List<List<WalletTransaction>> results) {
      if (!mounted ||
          reqId != _dailyPaceRequestId ||
          !_matchesHomeScope(
            expectedUserScope: expectedUserScope,
            expectedAccountId: expectedAccountId,
            expectedStartDate: expectedStartDate,
            expectedEndDate: expectedEndDate,
            expectedCurrency: expectedCurrency,
          )) {
        return;
      }
      final p1 = DailySpendingMath.sum(DailySpendingMath.dailyNetTotals(
        results[1],
        month: prev1Month,
        throughDay: prev1Cap,
        accountId: selectedId,
      ));
      final p2 = DailySpendingMath.sum(DailySpendingMath.dailyNetTotals(
        results[2],
        month: prev2Month,
        throughDay: prev2Cap,
        accountId: selectedId,
      ));
      final priorTotals = <double>[if (p1 > 0) p1, if (p2 > 0) p2];
      final usualByNow = priorTotals.isNotEmpty
          ? priorTotals.fold(0.0, (s, v) => s + v) / priorTotals.length
          : 0.0;
      setState(() {
        _dailyPaceTransactions = results[0];
        _dailyPaceUsualDaily = currentDay > 0 && usualByNow > 0
            ? usualByNow / currentDay
            : null;
        _hasDailyPaceLoaded = true;
      });
    }

    try {
      final cached = await Future.wait([
        _walletRepository.readCachedTransactionWindow(
          fromDate: monthStart,
          toDate: sevenDaysEnd,
          accountId: selectedId,
          displayCurrency: expectedCurrency,
        ),
        _walletRepository.readCachedTransactionWindow(
          fromDate: prev1Month,
          toDate: prev1End,
          accountId: selectedId,
          displayCurrency: expectedCurrency,
        ),
        _walletRepository.readCachedTransactionWindow(
          fromDate: prev2Month,
          toDate: prev2End,
          accountId: selectedId,
          displayCurrency: expectedCurrency,
        ),
      ]);
      if (cached[0] != null) {
        applyPaceData([
          cached[0]!,
          cached[1] ?? <WalletTransaction>[],
          cached[2] ?? <WalletTransaction>[],
        ]);
      }
      final results = await Future.wait([
        _fetchPaceWindowTransactions(
          fromDate: monthStart,
          toDate: sevenDaysEnd,
          accountId: selectedId,
          displayCurrency: expectedCurrency,
        ),
        _fetchPaceWindowTransactions(
          fromDate: prev1Month,
          toDate: prev1End,
          accountId: selectedId,
          displayCurrency: expectedCurrency,
        ).catchError((_) => <WalletTransaction>[]),
        _fetchPaceWindowTransactions(
          fromDate: prev2Month,
          toDate: prev2End,
          accountId: selectedId,
          displayCurrency: expectedCurrency,
        ).catchError((_) => <WalletTransaction>[]),
      ]);
      applyPaceData(results);
    } catch (_) {}
  }

  void _switchToNextAccount({bool isRtl = false}) {
    final accounts = _heroAccounts;
    if (accounts.length <= 1) return;
    final currentIndex = accounts.indexWhere((a) => a.id == _selectedAccountId);
    if (currentIndex == -1) return;
    final nextIndex = (currentIndex + 1) % accounts.length;
    HapticFeedback.selectionClick();
    setState(() {
      _heroSlideFromLeft = isRtl;
      _selectedAccountId = accounts[nextIndex].id;
    });
    _refreshHeroSpend();
    _syncWalletsCarouselToSelected();
  }

  void _switchToPreviousAccount({bool isRtl = false}) {
    final accounts = _heroAccounts;
    if (accounts.length <= 1) return;
    final currentIndex = accounts.indexWhere((a) => a.id == _selectedAccountId);
    if (currentIndex == -1) return;
    final prevIndex = (currentIndex - 1 + accounts.length) % accounts.length;
    HapticFeedback.selectionClick();
    setState(() {
      _heroSlideFromLeft = !isRtl;
      _selectedAccountId = accounts[prevIndex].id;
    });
    _refreshHeroSpend();
    _syncWalletsCarouselToSelected();
  }
  //#endregion

  //#region Data Loading
  Future<void> _loadCurrency() async {
    final code = await SharedPrefs.getCurrency();
    setState(() {
      _currencyCode = code ?? 'EGP';
    });
  }

  Future<void> _loadCategories() async {
    final expectedScope = WalletCacheService.resolveCurrentUserScope();
    try {
      final repo = CategoryRepository();
      final cached = await repo.getCachedCategories();
      if (mounted &&
          cached != null &&
          expectedScope == WalletCacheService.resolveCurrentUserScope()) {
        _categories = cached;
      }
      final categories = await repo.getAllCategories();
      if (!mounted ||
          expectedScope != WalletCacheService.resolveCurrentUserScope()) {
        return;
      }
      _categories = categories;
    } catch (e) {
      final errorMsg = ApiErrorHandler.getErrorMessage(e);
      debugPrint('Error loading categories: $errorMsg');
      if (!mounted) return;
      MessageService.showError(
        context: context,
        message: context.l10n.failedToLoadCategories(errorMsg),
      );
    }
  }

  /// Redesigned Adjust Balance sheet (matching Asset "Record value" Design 01).

  Future<void> _loadHomeData({
    bool forceRefresh = false,
    bool resetScopeDataIfUncached = false,
  }) async {
    final currentUserScope = WalletCacheService.resolveCurrentUserScope();
    if (currentUserScope != _activeUserScope) {
      setState(() => _resetForUserSwitch(currentUserScope));
    }

    if (forceRefresh) {
      unawaited(_loadAccountOverrides());
    }

    if (AppConstants.useMockBackend && !ApiService().hasTestingDio) {
      setState(() {
        if (_homeData == null || resetScopeDataIfUncached) {
          _isLoading = true;
        }
        _errorMessage = null;
      });
      await _fetchHomeFromApi();
      return;
    }

    unawaited(_homeSwrSub?.cancel());
    unawaited(_budgetSwrSub?.cancel());

    final expectedSeq = ++_homeLoadSeq;
    final expectedPrefetchSeq = ++_prefetchSeq;
    final expectedAccountId = _selectedAccountId;
    final selectedId = expectedAccountId == 'all'
        ? null
        : int.tryParse(expectedAccountId);
    final expectedStartDate = _startDate;
    final expectedEndDate = _endDate;
    final expectedCurrency =
        (_currencyCode ?? SharedPrefs.currencyNotifier.value)
            .trim()
            .toUpperCase();
    if (forceRefresh) {
      _inMemoryHomeScopes.clear();
    }
    final targetScope = _walletRepository.homeScope(
      accountId: selectedId,
      fromDate: expectedStartDate,
      toDate: expectedEndDate,
      displayCurrency: expectedCurrency,
    );

    if (resetScopeDataIfUncached) {
      final memCached =
          !forceRefresh ? _inMemoryHomeScopes[targetScope.storageKey] : null;
      if (memCached != null && memCached.hasData) {
        final data = memCached.data!;
        setState(() {
          _homeData = data;
          _heroPeriodSpent = data.balance.totalWithdrawals;
          _heroTodaySpent = 0;
          _moneyFlowSummary = null;
          _prevMoneyFlowSummary = null;
          _hasMoneyFlowLoaded = false;
          _dailyPaceTransactions = [];
          _hasDailyPaceLoaded = false;
          _isOffline = memCached.isOffline;
          _isPartialData = memCached.isPartial;
          _unconvertedCurrencies = memCached.missingFields;
          _lastUpdatedAt = memCached.updatedAt;
          _isLoading = false;
          _errorMessage = null;
        });
      } else {
        setState(() {
          _homeData = null;
          _heroPeriodSpent = 0;
          _heroTodaySpent = 0;
          _moneyFlowSummary = null;
          _prevMoneyFlowSummary = null;
          _hasMoneyFlowLoaded = false;
          _dailyPaceTransactions = [];
          _hasDailyPaceLoaded = false;
          _isOffline = false;
          _isPartialData = false;
          _unconvertedCurrencies = const [];
          _lastUpdatedAt = null;
          _isLoading = true;
          _errorMessage = null;
        });
      }
    }

    unawaited(_loadUpcomingSubscription());

    var secondaryStarted = false;
    final completer = Completer<void>();

    _homeSwrSub = _walletRepository
        .loadHomeDataSwr(
          accountId: selectedId,
          fromDate: expectedStartDate,
          toDate: expectedEndDate,
          displayCurrency: expectedCurrency,
          priority: forceRefresh
              ? RequestPriority.high
              : RequestPriority.critical,
          forceRefresh: forceRefresh,
        )
        .listen(
          (state) {
            if (!mounted ||
                expectedSeq != _homeLoadSeq ||
                !_matchesHomeScope(
                  expectedUserScope: currentUserScope,
                  expectedAccountId: expectedAccountId,
                  expectedStartDate: expectedStartDate,
                  expectedEndDate: expectedEndDate,
                  expectedCurrency: expectedCurrency,
                )) {
              if (!completer.isCompleted) completer.complete();
              return;
            }

            if (state.hasData) {
              final data = state.data!;
              _inMemoryHomeScopes[targetScope.storageKey] = state;
              setState(() {
                _homeData = data;
                _heroPeriodSpent = data.balance.totalWithdrawals;
                _isLoading = false;
                _errorMessage = null;
                _isOffline = state.isOffline;
                _isPartialData = state.isPartial;
                _unconvertedCurrencies = state.missingFields;
                _lastUpdatedAt = state.updatedAt;
              });

              if (!secondaryStarted) {
                secondaryStarted = true;
                _loadBudgetSwr(
                  expectedSeq: expectedSeq,
                  expectedUserScope: currentUserScope,
                  expectedAccountId: expectedAccountId,
                  expectedStartDate: expectedStartDate,
                  expectedEndDate: expectedEndDate,
                  expectedCurrency: expectedCurrency,
                  forceRefresh: forceRefresh,
                );
                unawaited(
                  _refreshTodaySpend(
                    expectedSeq: expectedSeq,
                    expectedUserScope: currentUserScope,
                    expectedAccountId: expectedAccountId,
                    expectedStartDate: expectedStartDate,
                    expectedEndDate: expectedEndDate,
                    expectedCurrency: expectedCurrency,
                  ),
                );
                unawaited(_refreshDailyPaceData());
                unawaited(_refreshMoneyFlowSummary());
              }

              if (!state.isRefreshing && !state.isOffline) {
                unawaited(
                  _scheduleAdjacentAccountPrefetch(
                    expectedPrefetchSeq: expectedPrefetchSeq,
                    expectedUserScope: currentUserScope,
                    expectedAccountId: expectedAccountId,
                    expectedStartDate: expectedStartDate,
                    expectedEndDate: expectedEndDate,
                    expectedCurrency: expectedCurrency,
                  ),
                );
              }
            } else if (state.isRefreshing) {
              if (_homeData == null) {
                setState(() {
                  _isLoading = true;
                  _errorMessage = null;
                });
              }
            } else {
              final errorMsg = state.error != null
                  ? ApiErrorHandler.getErrorMessage(state.error)
                  : null;
              setState(() {
                _isLoading = false;
                _isOffline = state.isOffline;
                _errorMessage = errorMsg;
              });
              if (state.error != null &&
                  !state.isOffline &&
                  !ApiErrorHandler.isNetworkError(state.error)) {
                MessageService.showError(
                  context: context,
                  message: errorMsg ?? '',
                );
              }
            }

            if (!state.isRefreshing && !completer.isCompleted) {
              completer.complete();
            }
          },
          onError: (Object error) {
            if (!mounted || expectedSeq != _homeLoadSeq) {
              if (!completer.isCompleted) completer.complete();
              return;
            }
            if (_homeData == null) {
              setState(() {
                _isLoading = false;
                _errorMessage = ApiErrorHandler.getErrorMessage(error);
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

  Future<void> _scheduleAdjacentAccountPrefetch({
    required int expectedPrefetchSeq,
    required String expectedUserScope,
    required String expectedAccountId,
    required DateTime expectedStartDate,
    required DateTime expectedEndDate,
    required String expectedCurrency,
  }) async {
    bool isStillRelevant() =>
        mounted &&
        expectedPrefetchSeq == _prefetchSeq &&
        !_isOffline &&
        _matchesHomeScope(
          expectedUserScope: expectedUserScope,
          expectedAccountId: expectedAccountId,
          expectedStartDate: expectedStartDate,
          expectedEndDate: expectedEndDate,
          expectedCurrency: expectedCurrency,
        );

    if (!isStillRelevant()) return;

    final accounts = _heroAccounts;
    if (accounts.length <= 1) return;

    final currentIndex = accounts.indexWhere((a) => a.id == expectedAccountId);
    if (currentIndex == -1) return;

    final candidateIndices = <int>[
      (currentIndex + 1) % accounts.length,
      (currentIndex - 1 + accounts.length) % accounts.length,
    ];

    final targetIds = <int?>[];
    final seenAccountIds = <String>{expectedAccountId};
    for (final idx in candidateIndices) {
      final candidate = accounts[idx];
      if (!seenAccountIds.add(candidate.id)) continue;
      if (candidate.isAll) {
        targetIds.add(null);
      } else {
        final parsed = int.tryParse(candidate.id);
        if (parsed != null) {
          targetIds.add(parsed);
        }
      }
      if (targetIds.length >= 2) break;
    }

    if (targetIds.isEmpty) return;

    await _walletRepository.prefetchAdjacentHomeData(
      targetAccountIds: targetIds,
      fromDate: expectedStartDate,
      toDate: expectedEndDate,
      displayCurrency: expectedCurrency,
      shouldContinue: isStillRelevant,
      maxTargets: 2,
    );
  }

  void _loadBudgetSwr({
    required int expectedSeq,
    required String expectedUserScope,
    required String expectedAccountId,
    required DateTime expectedStartDate,
    required DateTime expectedEndDate,
    required String expectedCurrency,
    bool forceRefresh = false,
  }) {
    _budgetSwrSub?.cancel();
    _budgetSwrSub = _walletRepository
        .loadBudgetSwr(
          month: expectedStartDate.month,
          year: expectedStartDate.year,
          displayCurrency: expectedCurrency,
          priority: RequestPriority.normal,
          forceRefresh: forceRefresh,
        )
        .listen(
          (state) {
            if (!mounted ||
                expectedSeq != _homeLoadSeq ||
                !_matchesHomeScope(
                  expectedUserScope: expectedUserScope,
                  expectedAccountId: expectedAccountId,
                  expectedStartDate: expectedStartDate,
                  expectedEndDate: expectedEndDate,
                  expectedCurrency: expectedCurrency,
                )) {
              return;
            }
            if (state.hasData && state.data != null) {
              final fetchedBudget = state.data!;
              setState(() {
                _budgetData = fetchedBudget.monthlyBudget > 0
                    ? fetchedBudget
                    : BudgetDto.defaultSeed(
                        month: expectedStartDate.month,
                        year: expectedStartDate.year,
                      );
              });
            }
          },
          onError: (_) {
            // Budget failure must never block balances or recent transactions.
          },
        );
  }

  Future<void> _loadUpcomingSubscription() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.containsKey('user_subscriptions_list')) {
        await prefs.remove('user_subscriptions_list');
      }
      final raw = prefs.getString(
        WalletCacheService.scopedAccountKey('user_subscriptions_list'),
      );
      final list = raw == null
          ? <SubscriptionItem>[]
          : (jsonDecode(raw) as List)
                .map((item) => SubscriptionItem.fromJson(item))
                .toList();
      final now = DateTime.now();
      list.sort((a, b) {
        final daysA = (a.renewalDay - now.day + 30) % 30;
        final daysB = (b.renewalDay - now.day + 30) % 30;
        return daysA.compareTo(daysB);
      });
      if (!mounted) return;
      setState(() {
        _subscriptions = list;
      });
    } catch (_) {}
  }

  Future<void> _fetchHomeFromApi({bool silent = false}) async {
    try {
      final data = await _walletRepository.getHomeData(
        fromDate: _startDate,
        toDate: _endDate,
      );
      final cacheMap = data.toJson();
      final now = DateTime.now();
      final isCurrentMonth =
          _startDate.year == now.year &&
          _startDate.month == now.month &&
          _startDate.day == 1 &&
          _endDate.year == now.year &&
          _endDate.month == now.month;
      if (isCurrentMonth) {
        await WalletCacheService.saveHome(cacheMap);
      }

      BudgetDto? fetchedBudget;
      try {
        fetchedBudget = await _walletRepository.getBudget(
          month: _startDate.month,
          year: _startDate.year,
        );
      } catch (_) {}
      await _loadUpcomingSubscription();

      if (mounted) {
        setState(() {
          _homeData = data;
          _budgetData =
              (fetchedBudget != null && fetchedBudget.monthlyBudget > 0)
              ? fetchedBudget
              : BudgetDto.defaultSeed();
          if (!silent) _isLoading = false;
        });
        _refreshHeroSpend();
      }
    } catch (e) {
      final errorMsg = ApiErrorHandler.getErrorMessage(e);
      if (mounted && !silent) {
        setState(() {
          _errorMessage = errorMsg;
          _isLoading = false;
        });
      }
      if (!ApiErrorHandler.isNetworkError(e)) {
        if (!mounted) return;
        MessageService.showError(context: context, message: errorMsg);
      }
    }
  }

  Future<void> _refreshData() async {
    _invalidateAssetSummary();
    await _loadAccountOverrides();
    await _loadHomeData(forceRefresh: true);
  }

  Future<void> _refreshAfterAssetMutation() async {
    if (!mounted) return;
    setState(_invalidateAssetSummary);
    await _loadAccountOverrides();
    if (!mounted) return;
    await _loadHomeData(forceRefresh: true);
  }

  Future<AssetAccountDetailsModel> _getAssetSummary(AccountItem account) {
    if (_assetSummaryAccountId != account.id || _assetSummaryFuture == null) {
      _assetSummaryAccountId = account.id;
      _assetSummaryFuture = AccountRepository().getAssetAccountDetails(
        account.id,
      );
    }
    return _assetSummaryFuture!;
  }

  void _invalidateAssetSummary() {
    _assetSummaryAccountId = null;
    _assetSummaryFuture = null;
  }
  //#endregion

  //#region Filter Helpers
  List<WalletTransaction> get _filteredTransactions {
    final serverTransactions = _homeData?.recentTransactions ?? [];
    if (_selectedAccountId == 'all') return serverTransactions;

    final selectedAccId = int.tryParse(_selectedAccountId);
    if (selectedAccId != null) {
      return serverTransactions
          .where(
            (t) =>
                t.accountId == selectedAccId || t.toAccountId == selectedAccId,
          )
          .toList();
    }
    return serverTransactions;
  }

  String get _formattedDateRange {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final startStr = DateFormat('d MMM', isAr ? 'ar' : 'en').format(_startDate);
    final endStr = DateFormat('d MMM', isAr ? 'ar' : 'en').format(_endDate);
    return '$startStr - $endStr';
  }

  //#endregion

  //#region Transaction Actions
  Future<void> _deleteTransaction(WalletTransaction transaction) async {
    if (_isOffline) {
      if (!mounted) return;
      MessageService.showError(
        context: context,
        message: OfflineSessionService.formatOfflineMutationError(
          Localizations.localeOf(context).languageCode == 'ar',
        ),
      );
      return;
    }
    try {
      final success = await _walletRepository.deleteTransaction(transaction.id);

      if (success) {
        if (!mounted) return;
        MessageService.showSuccess(
          context: context,
          message: context.l10n.transactionDeletedSuccess,
        );
      } else {
        if (!mounted) return;
        MessageService.showError(
          context: context,
          message: context.l10n.failedToDeleteTransaction,
        );
      }
    } catch (e) {
      if (!mounted) return;
      MessageService.showError(
        context: context,
        message: context.l10n.errorDeletingTransaction(e.toString()),
      );
    }
  }

  /// Redesigned Adjust Balance sheet (matching Asset "Record value" Design 01).
  //#endregion

  //#region Cross-Mixin Abstract Declarations
  bool get _hasVisibleGetStartedCards;
  Widget _buildSayHeroSection(bool isDarkMode, HideBalanceService hideService);
  Widget _buildWalletsCarousel(bool isDarkMode, HideBalanceService hideService);
  Widget _buildAutoTrackingBanner(bool isDarkMode);
  Widget _buildRecentTransactionsSection(bool isDarkMode);
  Widget _buildInsightsGridSection(
    bool isDarkMode,
    HideBalanceService hideService,
  );
  Widget _buildAssetHowDoingSection(
    AccountItem account,
    bool isDarkMode,
    HideBalanceService hideService,
  );
  void _showEditTransactionDialog(WalletTransaction transaction);
  void _showDeleteConfirmationDialog(WalletTransaction transaction);
  Widget _buildSkeletonLoading(bool isDarkMode);
  Widget _buildErrorWidget(bool isDarkMode);
  Future<void> _showUnifiedAddModal({
    VoiceExpenseResult? prefillFromVoice,
    TransactionType? initialType,
    String? initialAccountId,
    // ignore: unused_element_parameter
    bool initialRecurring = false,
  });
  Future<double?> _showAdjustBalanceModal(
    AccountItem acc,
    bool isDarkMode,
    bool isAr,
  );
  void _showEditAccountModal(AccountItem acc, bool isDarkMode, bool isAr);
  void _showMetalAccountDetailsModal(AccountItem acc);
  void _showAssetAccountDetailsModal(AccountItem acc, {String? initialAction});
  Future<void> _openAssetDetailsById(String assetId);
  void _showAddAccountModal();
  void _showManageAccountsModal();
  void _showAccountSwitcherModal();
  void _showAllTransactionsModal(List<WalletTransaction>? transactions);
  //#endregion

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
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Container(
        key: const ValueKey('home_offline_status_notice'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isDarkMode ? const Color(0xFF1F2026) : const Color(0xFFF3F4F6),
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
              _isOffline ? Icons.cloud_off_rounded : Icons.info_outline_rounded,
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

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final hideService = Provider.of<HideBalanceService>(context);
    final topPadding = MediaQuery.paddingOf(context).top;

    final homeContent = Stack(
      clipBehavior: Clip.none,
      children: [
        if (!Platform.isIOS)
          // Top overscroll extension: matches top of hero gradient seamlessly
          Positioned(
            top: -1000,
            left: -1000,
            right: -1000,
            height: 1000,
            child: Container(
              color: isDarkMode
                  ? const Color(0xFF16161B)
                  : const Color(0xFF141418),
            ),
          ),
        ResponsiveWrapper(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Say-Style Hero Section with Atmospheric Black Gradient / Shadow (Status bar down to actions)
              _buildSayHeroSection(isDarkMode, hideService),

              if (_homeData != null && (_isOffline || _isPartialData))
                _buildOfflineStatusNotice(isDarkMode),

              if (_homeData == null && _customAccounts.isEmpty) ...[
                if (_isLoading)
                  _buildSkeletonLoading(isDarkMode)
                else if (_errorMessage != null)
                  _buildErrorWidget(isDarkMode)
                else
                  const SizedBox.shrink(),
              ] else ...[
                if (_homeData == null && _errorMessage != null && !_isLoading) ...[
                  _buildErrorWidget(isDarkMode),
                  const SizedBox(height: 12),
                ],
                // "Get Started" Banner Cards
                AnimatedSize(
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.easeInOutCubic,
                  child: _hasVisibleGetStartedCards
                      ? Column(
                          children: [
                            _buildAutoTrackingBanner(isDarkMode),
                            const SizedBox(height: 20),
                          ],
                        )
                      : const SizedBox.shrink(),
                ),

                // Wallets Carousel (Always visible, showing Main Account + Add button)
                _buildWalletsCarousel(isDarkMode, hideService),
                const SizedBox(height: 20),

                // Recent Transactions Section
                _buildRecentTransactionsSection(isDarkMode),

                const SizedBox(height: 24),
                _selectedAccount.isAsset
                    ? _buildAssetHowDoingSection(
                        _selectedAccount,
                        isDarkMode,
                        hideService,
                      )
                    : KeyedSubtree(
                        key: _insightsSectionKey,
                        child: _buildInsightsGridSection(
                          isDarkMode,
                          hideService,
                        ),
                      ),
                const SizedBox(height: 120),
              ],
            ],
          ),
        ),
      ],
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarBrightness: Brightness.dark,
        statusBarIconBrightness: Brightness.light,
      ),
      child: Container(
        color: isDarkMode ? const Color(0xFF09090B) : Colors.white,
        child: Platform.isIOS
            ? CustomScrollView(
                controller: _mainScrollController,
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                slivers: [
                  CupertinoSliverRefreshControl(
                    onRefresh: _refreshData,
                    refreshTriggerPullDistance: topPadding > 0
                        ? topPadding + 75
                        : 100.0,
                    refreshIndicatorExtent: topPadding > 0
                        ? topPadding + 45
                        : 60.0,
                    builder:
                        (
                          BuildContext context,
                          RefreshIndicatorMode refreshState,
                          double pulledExtent,
                          double refreshTriggerPullDistance,
                          double refreshIndicatorExtent,
                        ) {
                          if (refreshState == RefreshIndicatorMode.inactive ||
                              pulledExtent <= 0) {
                            return const SizedBox.shrink();
                          }

                          final percentage =
                              (pulledExtent / refreshTriggerPullDistance).clamp(
                                0.0,
                                1.0,
                              );

                          Widget indicator;
                          switch (refreshState) {
                            case RefreshIndicatorMode.drag:
                              indicator = Opacity(
                                opacity: Interval(
                                  0.0,
                                  0.4,
                                  curve: Curves.easeInOut,
                                ).transform(percentage),
                                child:
                                    CupertinoActivityIndicator.partiallyRevealed(
                                      radius: 13,
                                      progress: percentage,
                                      color: Colors.white,
                                    ),
                              );
                              break;
                            case RefreshIndicatorMode.armed:
                            case RefreshIndicatorMode.refresh:
                              indicator = const CupertinoActivityIndicator(
                                radius: 13,
                                color: Colors.white,
                              );
                              break;
                            case RefreshIndicatorMode.done:
                              indicator = CupertinoActivityIndicator(
                                radius: 13 * percentage,
                                color: Colors.white,
                              );
                              break;
                            case RefreshIndicatorMode.inactive:
                              indicator = const SizedBox.shrink();
                              break;
                          }

                          final heroBgColor = isDarkMode
                              ? const Color(0xFF16161B)
                              : const Color(0xFF141418);

                          return Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Positioned(
                                top: -400,
                                left: -200,
                                right: -200,
                                // Slightly overlap the hero to hide a hairline
                                // seam at the refresh sliver boundary.
                                bottom: -4,
                                child: Container(color: heroBgColor),
                              ),
                              Positioned(
                                top: topPadding > 0 ? topPadding + 8 : 16,
                                left: 0,
                                right: 0,
                                child: Center(child: indicator),
                              ),
                            ],
                          );
                        },
                  ),
                  SliverToBoxAdapter(child: homeContent),
                ],
              )
            : RefreshIndicator(
                onRefresh: _refreshData,
                color: Colors.white,
                backgroundColor: isDarkMode
                    ? const Color(0xFF26262E)
                    : const Color(0xFF202026),
                child: SingleChildScrollView(
                  controller: _mainScrollController,
                  clipBehavior: Clip.none,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.zero,
                  child: homeContent,
                ),
              ),
      ),
    );
  }

  //#region Formatting Helpers
  String _formatAmount(
    double amount, {
    String? currencyCode,
    String prefix = '',
  }) {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final targetCode = currencyCode ?? _currencyCode ?? 'EGP';
    final symbol = getCurrencySymbol(targetCode, isAr: isAr);
    final formattedNum = MoneyFormatter.format(amount.abs());

    String sign = prefix.trim();
    if (sign.isEmpty && amount < 0) {
      sign = '-';
    }

    final signPart = sign.isNotEmpty ? '$sign ' : '';

    if (isAr) {
      return '$signPart$formattedNum $symbol';
    } else {
      return '$signPart$symbol $formattedNum';
    }
  }

  String _formatDate(DateTime date) {
    final localDate = date.toLocal();
    final now = DateTime.now();
    final locale = context.l10n.enUs;

    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(localDate.year, localDate.month, localDate.day);
    final diffDays = today.difference(day).inDays;
    final timeStr = DateFormat('h:mm a', locale).format(localDate);

    if (diffDays <= 0) return '${context.l10n.today}, $timeStr';
    if (diffDays == 1) return '${context.l10n.yesterday}, $timeStr';

    // Older: "28 Nov, 3:40 AM"
    return DateFormat('d MMM, h:mm a', locale).format(localDate);
  }

  Future<T?> _showAdaptiveBottomSheet<T>({
    required Widget Function(
      BuildContext context,
      bool isGlass,
      GlassModalSheetController? controller,
    )
    builder,
    bool isScrollControlled = true,
    bool useOpaqueSurface = false,
    bool showDragHandle = true,
    bool dismissible = true,
    bool enableDrag = true,
    double topBorderRadius = 38,
    double bottomBorderRadius = 0,
    double fullTopBorderRadius = 24,
    double fullBottomBorderRadius = 0,
    double horizontalMargin = 0.0,
    double bottomMargin = 0.0,
    double halfSize = 0.69,
    double fullSize = 0.88,
    GlassSheetState initialState = GlassSheetState.half,
    Set<GlassSheetDetent> detents = const {
      GlassSheetDetent.medium,
      GlassSheetDetent.large,
    },
    GlassModalSheetController? controller,
    List<FocusNode>? focusNodes,
    ValueChanged<GlassSheetState>? onStateChanged,
  }) async {
    final isIOS = Platform.isIOS;
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final opaqueSurfaceColor = isDarkMode
        ? const Color(0xFF1C1C1E)
        : Colors.white;

    if (isIOS) {
      final sheetController = controller ?? GlassModalSheetController();
      final glassSettings = useOpaqueSurface
          ? LiquidGlassSettings(
              thickness: 0,
              blur: 0,
              glassColor: opaqueSurfaceColor,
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
            )
          : isDarkMode
          ? const LiquidGlassSettings(
              thickness: 20,
              blur: 28,
              glassColor: Color(0x661E1E26),
              refractiveIndex: 1.18,
              lightIntensity: 0.90,
              whitenStrength: 0.08,
            )
          : const LiquidGlassSettings(
              thickness: 18,
              blur: 24,
              glassColor: Color(0xCCFFFFFF),
              refractiveIndex: 1.12,
              whitenStrength: 0.15,
            );

      return await GlassModalSheet.show<T>(
        context: context,
        useRootNavigator: true,
        platformViewBackdrop: !useOpaqueSurface,
        controller: sheetController,
        initialState: initialState,
        halfSize: halfSize,
        fullSize: fullSize,
        detents: detents,
        dismissible: dismissible,
        enableDrag: enableDrag,
        stretch: enableDrag ? 0.5 : 0.0,
        horizontalMargin: horizontalMargin,
        bottomMargin: bottomMargin,
        topBorderRadius: topBorderRadius,
        bottomBorderRadius: bottomBorderRadius,
        fullTopBorderRadius: fullTopBorderRadius,
        fullBottomBorderRadius: fullBottomBorderRadius,
        showDragIndicator: showDragHandle,
        dragIndicatorColor: isDarkMode
            ? Colors.white.withValues(alpha: 0.35)
            : const Color(0x33000000),
        barrierColor: isDarkMode
            ? const Color(0x80000000)
            : const Color(0x33000000),
        enableInteractionGlow: false,
        enableSaturationGlow: false,
        fillThreshold: 1.0,
        expandedColor: useOpaqueSurface ? Colors.white : Colors.transparent,
        expandedDarkColor: useOpaqueSurface
            ? const Color(0xFF16161A)
            : Colors.transparent,
        quality: useOpaqueSurface ? GlassQuality.minimal : null,
        settings: glassSettings,
        halfSettings: glassSettings,
        fullSettings: glassSettings,
        onStateChanged: (state) {
          if (state == GlassSheetState.half && focusNodes != null) {
            for (final node in focusNodes) {
              node.unfocus();
            }
          }
          onStateChanged?.call(state);
        },
        builder: (ctx) => Directionality(
          textDirection: Directionality.of(context),
          child: Material(
            type: MaterialType.transparency,
            child: builder(ctx, true, sheetController),
          ),
        ),
      );
    } else {
      return await showModalBottomSheet<T>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: isScrollControlled,
        enableDrag: enableDrag,
        backgroundColor: Colors.transparent,
        builder: (ctx) => Directionality(
          textDirection: Directionality.of(context),
          child: builder(ctx, false, null),
        ),
      );
    }
  }

  /// Redesigned Adjust Balance sheet (matching Asset "Record value" Design 01).
  //#endregion
}

class AdaptiveSheetFocusScope extends StatefulWidget {
  final Widget child;
  final GlassModalSheetController? controller;
  final List<FocusNode> focusNodes;

  const AdaptiveSheetFocusScope({
    super.key,
    required this.child,
    this.controller,
    required this.focusNodes,
  });

  @override
  State<AdaptiveSheetFocusScope> createState() =>
      _AdaptiveSheetFocusScopeState();
}

class _AdaptiveSheetFocusScopeState extends State<AdaptiveSheetFocusScope>
    with WidgetsBindingObserver {
  bool _wasKeyboardOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    for (final node in widget.focusNodes) {
      node.addListener(_handleFocusChange);
    }
  }

  void _handleFocusChange() {
    final anyHasFocus = widget.focusNodes.any((n) => n.hasFocus);
    if (widget.controller == null) return;
    if (anyHasFocus) {
      if (widget.controller!.currentState != GlassSheetState.full) {
        widget.controller!.snapToState(GlassSheetState.full);
      }
    } else {
      if (widget.controller!.currentState == GlassSheetState.full) {
        widget.controller!.snapToState(GlassSheetState.half);
      }
    }
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    final bottomInset = View.of(context).viewInsets.bottom;
    final isKeyboardOpen = bottomInset > 0;
    if (_wasKeyboardOpen && !isKeyboardOpen) {
      if (widget.controller?.currentState == GlassSheetState.full) {
        widget.controller?.snapToState(GlassSheetState.half);
      }
      for (final node in widget.focusNodes) {
        node.unfocus();
      }
    }
    _wasKeyboardOpen = isKeyboardOpen;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final node in widget.focusNodes) {
      node.removeListener(_handleFocusChange);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        for (final node in widget.focusNodes) {
          if (node.hasFocus) node.unfocus();
        }
      },
      child: widget.child,
    );
  }
}

class _HomeTabConcrete extends _HomeTabState
    with _HomeTabDialogs, _HomeTabWidgets {}
