import 'dart:io' show Platform;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:my_wallet/core/services/message_service.dart';
import 'package:my_wallet/core/utils/money_formatter.dart';
import 'package:my_wallet/features/wallet/data/models/category_model.dart';
import 'package:my_wallet/features/wallet/data/models/savings_goal_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/account_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/category_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/certificate_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/savings_goal_repository.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:neo_cupertino/neo_cupertino.dart';

class SavingsGoalDetailsModal {
  static Widget _buildSheetCloseButton(
    BuildContext context, {
    required bool isDark,
    VoidCallback? onClose,
    bool disabled = false,
  }) {
    final iconColor = isDark ? Colors.white : const Color(0xFF09090B);
    if (Platform.isIOS) {
      return GlassButton(
        width: 36,
        height: 36,
        shape: const LiquidOval(),
        useOwnLayer: true,
        quality: GlassQuality.premium,
        settings: isDark
            ? LiquidGlassSettings.ios27Dark
            : LiquidGlassSettings.ios27Light,
        onTap: () {
          if (disabled) return;
          if (onClose != null) {
            onClose();
          } else {
            Navigator.of(context).pop();
          }
        },
        icon: Icon(
          CupertinoIcons.xmark,
          size: 17,
          color: iconColor,
        ),
      );
    }
    return IconButton(
      onPressed: disabled ? null : (onClose ?? () => Navigator.of(context).pop()),
      icon: Icon(
        Icons.close_rounded,
        color: isDark ? Colors.white : Colors.black,
      ),
    );
  }

  static Widget _buildSheetShell({
    required BuildContext sheetCtx,
    required String title,
    String? subtitle,
    required Widget body,
    String? primaryLabel,
    bool submitting = false,
    VoidCallback? onPrimary,
    Key? primaryKey,
    Color? primaryColor,
    Color? primaryForeground,
    VoidCallback? onSecondary,
    String? secondaryLabel,
    VoidCallback? onClose,
    bool wrapInCard = true,
  }) {
    final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
    final isIOS = Platform.isIOS;
    final cardColor = isDark ? const Color(0xFF1F1F23) : Colors.white;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.05);
    final mutedColor = isDark ? Colors.grey[400]! : const Color(0xFF8E8E93);
    final bottomPad = MediaQuery.paddingOf(sheetCtx).bottom + 20;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, isIOS ? 18 : 14, 16, bottomPad),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: isDark ? Colors.white : Colors.black,
                  ),
                ),
              ),
              _buildSheetCloseButton(
                sheetCtx,
                isDark: isDark,
                disabled: submitting,
                onClose: onClose,
              ),
            ],
          ),
          if (subtitle != null && subtitle.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: TextStyle(fontSize: 13, color: mutedColor),
            ),
          ],
          const SizedBox(height: 16),
          if (wrapInCard)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(20),
                border: isIOS ? Border.all(color: borderColor) : null,
              ),
              child: Material(
                type: MaterialType.transparency,
                child: body,
              ),
            )
          else
            body,
          if (primaryLabel != null && onPrimary != null) ...[
            const SizedBox(height: 16),
            if (onSecondary != null && secondaryLabel != null)
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: OutlinedButton(
                        onPressed: submitting ? null : onSecondary,
                        style: OutlinedButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                        child: Text(
                          secondaryLabel,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: SizedBox(
                      height: 48,
                      child: FilledButton(
                        key: primaryKey,
                        onPressed: submitting ? null : onPrimary,
                        style: FilledButton.styleFrom(
                          backgroundColor: primaryColor ??
                              (isDark ? Colors.white : Colors.black),
                          foregroundColor: primaryForeground ??
                              (isDark ? Colors.black : Colors.white),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                        child: submitting
                            ? const CupertinoActivityIndicator()
                            : Text(
                                primaryLabel,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ),
                  ),
                ],
              )
            else
              SizedBox(
                height: 48,
                child: FilledButton(
                  key: primaryKey,
                  onPressed: submitting ? null : onPrimary,
                  style: FilledButton.styleFrom(
                    backgroundColor:
                        primaryColor ?? (isDark ? Colors.white : Colors.black),
                    foregroundColor: primaryForeground ??
                        (isDark ? Colors.black : Colors.white),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  child: submitting
                      ? const CupertinoActivityIndicator()
                      : Text(
                          primaryLabel,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  static Widget _buildLabeledInput({
    required BuildContext context,
    required String label,
    required TextEditingController controller,
    Key? fieldKey,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    String? suffixText,
    String? hintText,
    bool autofocus = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fill = isDark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7);
    final muted = isDark ? Colors.grey[400]! : const Color(0xFF8E8E93);
    final isRtl = Directionality.of(context) == ui.TextDirection.rtl;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: muted,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(14),
          ),
          alignment: Alignment.center,
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  key: fieldKey,
                  controller: controller,
                  autofocus: autofocus,
                  keyboardType: keyboardType,
                  inputFormatters: inputFormatters,
                  textDirection: keyboardType != null
                      ? ui.TextDirection.ltr
                      : null,
                  textAlign: keyboardType != null
                      ? (isRtl ? TextAlign.right : TextAlign.left)
                      : TextAlign.start,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : Colors.black,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    errorBorder: InputBorder.none,
                    focusedErrorBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    filled: false,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                    hintText: hintText,
                    hintStyle: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: muted.withValues(alpha: 0.7),
                    ),
                  ),
                ),
              ),
              if (suffixText != null && suffixText.isNotEmpty) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: (isDark ? Colors.white : Colors.black)
                        .withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    suffixText,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : Colors.black,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  static Future<T?> _showPickerSheet<T>(
    BuildContext context, {
    required String title,
    required List<({T value, String title, String? subtitle, IconData icon})>
    items,
    required T? selectedValue,
  }) {
    return _showAdaptiveSheet<T>(
      context,
      halfSize: 0.56,
      fullSize: 0.85,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final isIOS = Platform.isIOS;
        final cardBg = isDark ? const Color(0xFF1F1F23) : Colors.white;
        final borderColor = isDark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.black.withValues(alpha: 0.05);
        final dividerColor = isDark
            ? Colors.white.withValues(alpha: 0.07)
            : const Color(0xFFF1F5F9);
        final muted = isDark ? Colors.grey[400]! : const Color(0xFF8E8E93);
        final textColor = isDark ? Colors.white : Colors.black;

        return _buildSheetShell(
          sheetCtx: ctx,
          title: title,
          wrapInCard: false,
          body: Container(
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(20),
              border: isIOS ? Border.all(color: borderColor) : null,
            ),
            clipBehavior: Clip.antiAlias,
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              itemCount: items.length,
              separatorBuilder: (_, _) => Divider(
                height: 1,
                thickness: 1,
                color: dividerColor,
              ),
              itemBuilder: (_, index) {
                final item = items[index];
                final isSelected = item.value == selectedValue;
                return InkWell(
                  onTap: () => Navigator.of(ctx).pop(item.value),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 13,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: (isSelected
                                    ? const Color(0xFF10B981)
                                    : (isDark ? Colors.white : Colors.black))
                                .withValues(alpha: 0.09),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            item.icon,
                            size: 17,
                            color: isSelected
                                ? const Color(0xFF10B981)
                                : muted,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: textColor,
                                ),
                              ),
                              if (item.subtitle != null &&
                                  item.subtitle!.isNotEmpty)
                                Text(
                                  item.subtitle!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: muted,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          isSelected
                              ? CupertinoIcons.check_mark_circled_solid
                              : CupertinoIcons.circle,
                          size: 20,
                          color: isSelected
                              ? const Color(0xFF10B981)
                              : muted.withValues(alpha: 0.45),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  static Widget _buildPickerField<T>({
    required BuildContext context,
    required String label,
    required List<({T value, String title, String? subtitle, IconData icon})>
    items,
    required T? selectedValue,
    required ValueChanged<T>? onSelected,
    Key? containerKey,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fill = isDark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7);
    final muted = isDark ? Colors.grey[400]! : const Color(0xFF8E8E93);
    final textColor = isDark ? Colors.white : Colors.black;
    final selectedItem = items
        .where((e) => e.value == selectedValue)
        .firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: muted,
          ),
        ),
        const SizedBox(height: 6),
        Material(
          color: fill,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            key: containerKey,
            borderRadius: BorderRadius.circular(14),
            onTap: onSelected == null || items.isEmpty
                ? null
                : () async {
                    final picked = await _showPickerSheet<T>(
                      context,
                      title: label,
                      items: items,
                      selectedValue: selectedValue,
                    );
                    if (picked != null) {
                      onSelected(picked);
                    }
                  },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  if (selectedItem != null) ...[
                    Icon(
                      selectedItem.icon,
                      size: 18,
                      color: isDark ? Colors.white70 : Colors.black87,
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          selectedItem?.title ?? '—',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                        ),
                        if (selectedItem?.subtitle != null &&
                            selectedItem!.subtitle!.isNotEmpty)
                          Text(
                            selectedItem.subtitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5, color: muted),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    CupertinoIcons.chevron_up_chevron_down,
                    size: 16,
                    color: muted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  static Future<T?> _showAdaptiveSheet<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    double halfSize = 0.66,
    double fullSize = 0.89,
    GlassSheetState initialState = GlassSheetState.half,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    if (Platform.isIOS) {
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
        barrierColor:
            isDark ? const Color(0x80000000) : const Color(0x33000000),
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
          glassColor:
              isDark ? const Color(0xFF16161A) : const Color(0xFFF7F8F8),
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
        builder: (sheetCtx) => Directionality(
          textDirection: isAr ? ui.TextDirection.rtl : ui.TextDirection.ltr,
          child: Material(
            type: MaterialType.transparency,
            child: DefaultTextStyle(
              style: Theme.of(sheetCtx)
                  .textTheme
                  .bodyMedium!
                  .copyWith(decoration: TextDecoration.none),
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.viewInsetsOf(sheetCtx).bottom,
                ),
                child: SingleChildScrollView(child: builder(sheetCtx)),
              ),
            ),
          ),
        ),
      );
    }
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: true,
      backgroundColor:
          isDark ? const Color(0xFF16161A) : const Color(0xFFF7F8F8),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetCtx) => Directionality(
        textDirection: isAr ? ui.TextDirection.rtl : ui.TextDirection.ltr,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(sheetCtx).bottom,
          ),
          child: SingleChildScrollView(child: builder(sheetCtx)),
        ),
      ),
    );
  }

  static Future<void> showGoalCreatedFundingPrompt(
    BuildContext context, {
    required AccountItem goalAccount,
    required List<AccountItem> availableAccounts,
    SavingsGoalRepository? savingsGoalRepository,
    CertificateRepository? certificateRepository,
    VoidCallback? onUpdated,
  }) async {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final goalRepo = savingsGoalRepository ?? SavingsGoalRepository();
    final certRepo = certificateRepository ?? CertificateRepository();

    String? action;
    await _showAdaptiveSheet(
      context,
      halfSize: 0.56,
      fullSize: 0.68,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final cardBg = isDark ? const Color(0xFF1F1F23) : Colors.white;
        final borderColor = isDark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.black.withValues(alpha: 0.05);
        final mutedColor =
            isDark ? Colors.grey[400]! : const Color(0xFF8E8E93);

        Widget optionTile({
          required Key tileKey,
          required IconData icon,
          required String title,
          required String subtitle,
          required VoidCallback onTap,
        }) {
          return InkWell(
            key: tileKey,
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: (isDark ? Colors.white : Colors.black)
                          .withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      icon,
                      size: 20,
                      color: isDark ? Colors.white : Colors.black,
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
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: isDark ? Colors.white : Colors.black,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: TextStyle(fontSize: 12.5, color: mutedColor),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: mutedColor,
                  ),
                ],
              ),
            ),
          );
        }

        return _buildSheetShell(
          sheetCtx: ctx,
          title: isAr ? 'خطوة أخيرة' : 'One more thing',
          subtitle: isAr
              ? 'الهدف "${goalAccount.name}" جاهز. الأهداف التي تبدأ بتمويل من اليوم الأول هي التي تكتمل — كيف ستغذيه؟'
              : '${goalAccount.name} is ready. Goals that get funded from day one are the ones that finish — how will you feed it?',
          wrapInCard: false,
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              optionTile(
                tileKey: const ValueKey('goal_prompt_add_money_btn'),
                icon: Icons.payments_outlined,
                title: isAr ? 'أضف مالًا الآن' : 'Add money now',
                subtitle: isAr
                    ? 'مبلغ لمرة واحدة خصصته بالفعل.'
                    : "A one-time amount you've already set aside.",
                onTap: () {
                  action = 'add_money';
                  Navigator.of(ctx).pop();
                },
              ),
              const SizedBox(height: 10),
              optionTile(
                tileKey: const ValueKey('goal_prompt_back_asset_btn'),
                icon: Icons.link_rounded,
                title: isAr
                    ? 'اربطه بذهب أو شهادة'
                    : 'Back it with gold or a certificate',
                subtitle: isAr
                    ? 'لن يُنقل أي مال — الهدف يحتسب فقط ما تملكه بالفعل.'
                    : 'Nothing moves — the goal just counts what you already have.',
                onTap: () {
                  action = 'back_asset';
                  Navigator.of(ctx).pop();
                },
              ),
              const SizedBox(height: 14),
              TextButton(
                key: const ValueKey('goal_prompt_later_btn'),
                onPressed: () {
                  action = 'later';
                  Navigator.of(ctx).pop();
                },
                child: Text(
                  isAr ? 'لاحقًا' : "I'll do this later",
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: mutedColor,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );

    if (!context.mounted) return;
    if (action == 'add_money') {
      await showAddMoneySheet(
        context,
        goalAccount: goalAccount,
        availableAccounts: availableAccounts,
        savingsGoalRepository: goalRepo,
        onUpdated: (_) => onUpdated?.call(),
      );
    } else if (action == 'back_asset') {
      await showAssetBackingSheet(
        context,
        goalAccount: goalAccount,
        availableAccounts: availableAccounts,
        certificateRepository: certRepo,
        savingsGoalRepository: goalRepo,
        onUpdated: (_) => onUpdated?.call(),
      );
    }
  }

  static Future<void> showAddMoneySheet(
    BuildContext context, {
    required AccountItem goalAccount,
    required List<AccountItem> availableAccounts,
    SavingsGoalRepository? savingsGoalRepository,
    ValueChanged<AccountItem>? onUpdated,
  }) async {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final goalRepo = savingsGoalRepository ?? SavingsGoalRepository();
    final goalId = goalAccount.savingsGoalId ?? int.tryParse(goalAccount.id) ?? 0;
    final amountCtrl = TextEditingController();
    final fxCtrl = TextEditingController();

    final liquidAccounts = availableAccounts
        .where(
          (a) =>
              a.isLiquidPaymentAccount &&
              int.tryParse(a.id) != null,
        )
        .toList();
    int? selectedSourceId =
        liquidAccounts.isNotEmpty ? int.tryParse(liquidAccounts.first.id) : null;
    bool useSourceAccount = liquidAccounts.isNotEmpty;
    bool submitting = false;
    String? error;
    final idempotencyKey =
        'topup_${goalId}_${DateTime.now().microsecondsSinceEpoch}';

    await _showAdaptiveSheet<void>(
      context,
      halfSize: 0.72,
      fullSize: 0.88,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final selectedSource = useSourceAccount && selectedSourceId != null
              ? liquidAccounts
                  .where((a) => int.tryParse(a.id) == selectedSourceId)
                  .firstOrNull
              : null;
          final needsFx = selectedSource != null &&
              selectedSource.currency.toUpperCase() !=
                  goalAccount.currency.toUpperCase();

          return _buildSheetShell(
            sheetCtx: ctx,
            title: isAr ? 'إضافة مال للهدف' : 'Add money to goal',
            subtitle: useSourceAccount
                ? (isAr
                      ? 'يُخصم المبلغ من الحساب المختار ويُضاف لتقدم الهدف دون تغيير صافي الثروة.'
                      : 'Deducts from the selected account and adds to your goal without changing Net Worth.')
                : (isAr
                      ? 'تخصيص مبلغ نقدي موجود بالفعل خارج الحسابات المسجلة.'
                      : 'Sets aside cash already held outside tracked accounts.'),
            submitting: submitting,
            primaryKey: const ValueKey('goal_add_money_confirm_btn'),
            primaryLabel: isAr ? 'إضافة للهدف' : 'Add to goal',
            onPrimary: () async {
              final amt = MoneyFormatter.parse(amountCtrl.text);
              if (amt == null || amt <= 0) {
                setSheetState(() {
                  error = isAr
                      ? 'أدخل مبلغًا صحيحًا أكبر من صفر.'
                      : 'Enter a valid amount greater than zero.';
                });
                return;
              }
              double? fx;
              if (needsFx) {
                fx = double.tryParse(fxCtrl.text.trim());
                if (fx == null || fx <= 0) {
                  setSheetState(() {
                    error = isAr
                        ? 'أدخل سعر صرف صحيحًا.'
                        : 'Enter a valid exchange rate.';
                  });
                  return;
                }
              }
              setSheetState(() {
                submitting = true;
                error = null;
              });
              try {
                final updated = await goalRepo.topUpGoal(
                  goalId: goalId,
                  amount: amt,
                  sourceAccountId: useSourceAccount ? selectedSourceId : null,
                  exchangeRate: fx,
                  isExternalInitial: !useSourceAccount,
                  idempotencyKey: idempotencyKey,
                );
                onUpdated?.call(updated.toGoalAccountItem());
                if (ctx.mounted) Navigator.of(ctx).pop();
              } catch (e) {
                setSheetState(() {
                  submitting = false;
                  error = e.toString().replaceFirst('Exception: ', '');
                });
              }
            },
            body: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildLabeledInput(
                  context: ctx,
                  label: isAr
                      ? 'المبلغ (${goalAccount.currency})'
                      : 'Amount (${goalAccount.currency})',
                  controller: amountCtrl,
                  fieldKey: const ValueKey('goal_add_money_amount_input'),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: const [MoneyInputFormatter()],
                  suffixText: goalAccount.currency,
                  hintText: '0.00',
                ),
                if (liquidAccounts.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  SwitchListTile.adaptive(
                    key: const ValueKey('goal_add_money_use_source_switch'),
                    contentPadding: EdgeInsets.zero,
                    value: useSourceAccount,
                    onChanged: submitting
                        ? null
                        : (v) => setSheetState(() {
                            useSourceAccount = v;
                            error = null;
                          }),
                    title: Text(
                      isAr
                          ? 'الخصم من حساب حالي'
                          : 'Deduct from an existing account',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white : Colors.black,
                      ),
                    ),
                  ),
                  if (useSourceAccount) ...[
                    const SizedBox(height: 8),
                    _buildPickerField<int>(
                      context: ctx,
                      containerKey:
                          const ValueKey('goal_add_money_source_dropdown'),
                      label: isAr ? 'من حساب' : 'From account',
                      selectedValue: selectedSourceId,
                      onSelected: submitting
                          ? null
                          : (v) => setSheetState(() {
                              selectedSourceId = v;
                              error = null;
                            }),
                      items: liquidAccounts
                          .map(
                            (a) => (
                              value: int.tryParse(a.id) ?? 0,
                              title: a.name,
                              subtitle:
                                  '${MoneyFormatter.format(a.balance)} ${a.currency}',
                              icon: CupertinoIcons.creditcard,
                            ),
                          )
                          .toList(),
                    ),
                    if (needsFx) ...[
                      const SizedBox(height: 12),
                      _buildLabeledInput(
                        context: ctx,
                        label: isAr
                            ? 'سعر الصرف (1 ${goalAccount.currency} = ? ${selectedSource.currency})'
                            : 'Exchange rate (1 ${goalAccount.currency} = ? ${selectedSource.currency})',
                        controller: fxCtrl,
                        fieldKey: const ValueKey('goal_add_money_fx_input'),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        suffixText: selectedSource.currency,
                        hintText: '0.00',
                      ),
                    ],
                  ],
                ],
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    error!,
                    style: const TextStyle(
                      color: Color(0xFFEF4444),
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  static Future<void> showWithdrawSheet(
    BuildContext context, {
    required AccountItem goalAccount,
    required List<AccountItem> availableAccounts,
    SavingsGoalRepository? savingsGoalRepository,
    ValueChanged<AccountItem>? onUpdated,
  }) async {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final goalRepo = savingsGoalRepository ?? SavingsGoalRepository();
    final goalId = goalAccount.savingsGoalId ?? int.tryParse(goalAccount.id) ?? 0;
    final availableCash = goalAccount.balance;
    final amountCtrl = TextEditingController();
    final fxCtrl = TextEditingController();
    final noteCtrl = TextEditingController();

    final liquidAccounts = availableAccounts
        .where(
          (a) => a.isLiquidPaymentAccount && int.tryParse(a.id) != null,
        )
        .toList();
    int? selectedDestId =
        liquidAccounts.isNotEmpty ? int.tryParse(liquidAccounts.first.id) : null;
    bool submitting = false;
    String? error;
    final idempotencyKey =
        'withdraw_${goalId}_${DateTime.now().microsecondsSinceEpoch}';

    await _showAdaptiveSheet<void>(
      context,
      halfSize: 0.72,
      fullSize: 0.88,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final selectedDest = selectedDestId != null
              ? liquidAccounts
                  .where((a) => int.tryParse(a.id) == selectedDestId)
                  .firstOrNull
              : null;
          final needsFx = selectedDest != null &&
              selectedDest.currency.toUpperCase() !=
                  goalAccount.currency.toUpperCase();

          return _buildSheetShell(
            sheetCtx: ctx,
            title: isAr ? 'سحب من الهدف إلى حساب' : 'Withdraw from goal',
            subtitle: isAr
                ? 'الرصيد النقدي المتاح للسحب: ${MoneyFormatter.format(availableCash)} ${goalAccount.currency} (الأصول المرتبطة من ذهب وشهادات لا تُسحب من الهدف).'
                : 'Available direct cash: ${MoneyFormatter.format(availableCash)} ${goalAccount.currency}. Linked gold & certificates stay in their accounts.',
            submitting: submitting,
            primaryKey: const ValueKey('goal_withdraw_submit_btn'),
            primaryLabel: isAr ? 'سحب المبلغ' : 'Withdraw to account',
            onPrimary: selectedDestId == null
                ? null
                : () async {
                    final amt = MoneyFormatter.parse(amountCtrl.text);
                    if (amt == null || amt <= 0) {
                      setSheetState(() {
                        error = isAr
                            ? 'أدخل مبلغًا صحيحًا أكبر من صفر.'
                            : 'Enter a valid amount greater than zero.';
                      });
                      return;
                    }
                    if (amt > availableCash) {
                      setSheetState(() {
                        error = isAr
                            ? 'المبلغ يتجاوز الرصيد النقدي المتاح بالهدف.'
                            : 'Amount exceeds direct cash available in this goal.';
                      });
                      return;
                    }
                    double? fx;
                    if (needsFx) {
                      fx = double.tryParse(fxCtrl.text.trim());
                      if (fx == null || fx <= 0) {
                        setSheetState(() {
                          error = isAr
                              ? 'أدخل سعر صرف صحيحًا.'
                              : 'Enter a valid exchange rate.';
                        });
                        return;
                      }
                    }
                    setSheetState(() {
                      submitting = true;
                      error = null;
                    });
                    try {
                      final updated = await goalRepo.withdrawFromGoal(
                        goalId: goalId,
                        amount: amt,
                        destinationAccountId: selectedDestId!,
                        exchangeRate: fx,
                        note: noteCtrl.text.trim(),
                        idempotencyKey: idempotencyKey,
                      );
                      onUpdated?.call(updated.toGoalAccountItem());
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    } catch (e) {
                      setSheetState(() {
                        submitting = false;
                        error = e.toString().replaceFirst('Exception: ', '');
                      });
                    }
                  },
            body: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildLabeledInput(
                  context: ctx,
                  label: isAr
                      ? 'المبلغ (${goalAccount.currency})'
                      : 'Amount (${goalAccount.currency})',
                  controller: amountCtrl,
                  fieldKey: const ValueKey('goal_withdraw_amount_field'),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: const [MoneyInputFormatter()],
                  suffixText: goalAccount.currency,
                  hintText: '0.00',
                ),
                const SizedBox(height: 12),
                if (liquidAccounts.isEmpty)
                  Text(
                    isAr
                        ? 'لا يوجد حساب نقدي أو بنكي متاح للتحويل إليه.'
                        : 'No liquid account available to receive funds.',
                    style: const TextStyle(
                      color: Color(0xFFEF4444),
                      fontSize: 12.5,
                    ),
                  )
                else
                  _buildPickerField<int>(
                    context: ctx,
                    containerKey:
                        const ValueKey('goal_withdraw_account_dropdown'),
                    label: isAr ? 'إلى حساب' : 'To account',
                    selectedValue: selectedDestId,
                    onSelected: (v) => setSheetState(() => selectedDestId = v),
                    items: liquidAccounts
                        .map(
                          (a) => (
                            value: int.tryParse(a.id) ?? 0,
                            title: a.name,
                            subtitle:
                                '${MoneyFormatter.format(a.balance)} ${a.currency}',
                            icon: CupertinoIcons.creditcard,
                          ),
                        )
                        .toList(),
                  ),
                if (needsFx) ...[
                  const SizedBox(height: 12),
                  _buildLabeledInput(
                    context: ctx,
                    label: isAr
                        ? 'سعر الصرف (1 ${goalAccount.currency} = ؟ ${selectedDest.currency})'
                        : 'Exchange rate (1 ${goalAccount.currency} = ? ${selectedDest.currency})',
                    controller: fxCtrl,
                    fieldKey: const ValueKey('goal_withdraw_fx_field'),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    suffixText: selectedDest.currency,
                    hintText: '0.00',
                  ),
                ],
                const SizedBox(height: 12),
                _buildLabeledInput(
                  context: ctx,
                  label: isAr ? 'ملاحظة (اختياري)' : 'Note (optional)',
                  controller: noteCtrl,
                  fieldKey: const ValueKey('goal_withdraw_note_field'),
                  hintText: isAr ? 'مثال: تحويل طوارئ' : 'Optional note',
                ),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    error!,
                    style: const TextStyle(
                      color: Color(0xFFEF4444),
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  static Future<void> showSpendSheet(
    BuildContext context, {
    required AccountItem goalAccount,
    SavingsGoalRepository? savingsGoalRepository,
    CategoryRepository? categoryRepository,
    ValueChanged<AccountItem>? onUpdated,
  }) async {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final goalRepo = savingsGoalRepository ?? SavingsGoalRepository();
    final catRepo = categoryRepository ?? CategoryRepository();
    final goalId = goalAccount.savingsGoalId ?? int.tryParse(goalAccount.id) ?? 0;
    final availableCash = goalAccount.balance;
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();

    List<Category> categories = const [];
    int? selectedCategoryId;
    bool loadingCats = true;
    bool submitting = false;
    String? error;
    final idempotencyKey =
        'spend_${goalId}_${DateTime.now().microsecondsSinceEpoch}';

    await _showAdaptiveSheet<void>(
      context,
      halfSize: 0.72,
      fullSize: 0.88,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          if (loadingCats) {
            loadingCats = false;
            catRepo.getAllCategories().then((all) {
              final expenseCats = all
                  .where(
                    (c) =>
                        c.type.toLowerCase() == 'expense' ||
                        c.type.toLowerCase() == 'both',
                  )
                  .toList();
              final list = expenseCats.isNotEmpty ? expenseCats : all;
              if (ctx.mounted) {
                setSheetState(() {
                  categories = list;
                  if (list.isNotEmpty) {
                    selectedCategoryId ??= list.first.id;
                  }
                });
              }
            }).catchError((_) {});
          }

          return _buildSheetShell(
            sheetCtx: ctx,
            title: isAr ? 'صرف من الهدف' : 'Spend from goal',
            subtitle: isAr
                ? 'يسجّل مصروفًا حقيقيًا في التدفق المالي ويخصم من الرصيد النقدي للهدف (${MoneyFormatter.format(availableCash)} ${goalAccount.currency}).'
                : 'Records a real Expense in Money Flow and deducts from direct goal cash (${MoneyFormatter.format(availableCash)} ${goalAccount.currency}).',
            submitting: submitting,
            primaryKey: const ValueKey('goal_spend_submit_btn'),
            primaryLabel: isAr ? 'تسجيل الصرف' : 'Record spend',
            onPrimary: selectedCategoryId == null
                ? null
                : () async {
                    final amt = MoneyFormatter.parse(amountCtrl.text);
                    if (amt == null || amt <= 0) {
                      setSheetState(() {
                        error = isAr
                            ? 'أدخل مبلغًا صحيحًا أكبر من صفر.'
                            : 'Enter a valid amount greater than zero.';
                      });
                      return;
                    }
                    if (amt > availableCash) {
                      setSheetState(() {
                        error = isAr
                            ? 'المبلغ يتجاوز الرصيد النقدي المتاح بالهدف.'
                            : 'Amount exceeds direct cash available in this goal.';
                      });
                      return;
                    }
                    setSheetState(() {
                      submitting = true;
                      error = null;
                    });
                    try {
                      final updated = await goalRepo.spendFromGoal(
                        goalId: goalId,
                        amount: amt,
                        categoryId: selectedCategoryId!,
                        note: noteCtrl.text.trim(),
                        idempotencyKey: idempotencyKey,
                      );
                      onUpdated?.call(updated.toGoalAccountItem());
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    } catch (e) {
                      setSheetState(() {
                        submitting = false;
                        error = e.toString().replaceFirst('Exception: ', '');
                      });
                    }
                  },
            body: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildLabeledInput(
                  context: ctx,
                  label: isAr
                      ? 'المبلغ (${goalAccount.currency})'
                      : 'Amount (${goalAccount.currency})',
                  controller: amountCtrl,
                  fieldKey: const ValueKey('goal_spend_amount_field'),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: const [MoneyInputFormatter()],
                  suffixText: goalAccount.currency,
                  hintText: '0.00',
                ),
                const SizedBox(height: 12),
                if (categories.isNotEmpty) ...[
                  _buildPickerField<int>(
                    context: ctx,
                    containerKey:
                        const ValueKey('goal_spend_category_dropdown'),
                    label: isAr ? 'فئة المصروف' : 'Expense category',
                    selectedValue: selectedCategoryId,
                    onSelected: (v) =>
                        setSheetState(() => selectedCategoryId = v),
                    items: categories
                        .map(
                          (c) => (
                            value: c.id,
                            title: isAr ? c.nameAr : c.nameEn,
                            subtitle: null,
                            icon: CupertinoIcons.tag,
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 12),
                ],
                _buildLabeledInput(
                  context: ctx,
                  label: isAr ? 'ملاحظة (اختياري)' : 'Note (optional)',
                  controller: noteCtrl,
                  fieldKey: const ValueKey('goal_spend_note_field'),
                  hintText: isAr ? 'مثال: صيانة' : 'Optional note',
                ),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    error!,
                    style: const TextStyle(
                      color: Color(0xFFEF4444),
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  static Future<void> showAssetBackingSheet(
    BuildContext context, {
    required AccountItem goalAccount,
    required List<AccountItem> availableAccounts,
    CertificateRepository? certificateRepository,
    SavingsGoalRepository? savingsGoalRepository,
    ValueChanged<AccountItem>? onUpdated,
  }) async {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final certRepo = certificateRepository ?? CertificateRepository();
    final goalRepo = savingsGoalRepository ?? SavingsGoalRepository();
    final goalId = goalAccount.savingsGoalId ?? int.tryParse(goalAccount.id) ?? 0;
    final targetKind =
        goalAccount.savingsGoalId != null ? 'savings_goal' : 'legacy_account';

    final linkedCertIds =
        goalAccount.linkedCertificates.map((c) => c.certificateAccountId).toSet();
    final linkedGoldIds =
        goalAccount.linkedGoldAccounts.map((g) => g.goldAccountId).toSet();

    final eligibleAssets = <({String kind, int id, AccountItem account})>[
      for (final a in availableAccounts)
        if (a.isCertificate &&
            a.currency.toUpperCase() == goalAccount.currency.toUpperCase() &&
            !linkedCertIds.contains(int.tryParse(a.id) ?? 0) &&
            (int.tryParse(a.id) ?? 0) > 0)
          (kind: 'certificate', id: int.parse(a.id), account: a),
      for (final a in availableAccounts)
        if (a.type.toLowerCase() == 'gold' &&
            goalAccount.savingsGoalId != null &&
            a.currency.toUpperCase() == goalAccount.currency.toUpperCase() &&
            !linkedGoldIds.contains(int.tryParse(a.id) ?? 0) &&
            (int.tryParse(a.id) ?? 0) > 0)
          (kind: 'gold', id: int.parse(a.id), account: a),
    ];

    String? selectedKey = eligibleAssets.isNotEmpty
        ? '${eligibleAssets.first.kind}_${eligibleAssets.first.id}'
        : null;
    bool submitting = false;
    String? localError;

    await _showAdaptiveSheet<void>(
      context,
      halfSize: 0.62,
      fullSize: 0.80,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final isEmpty = eligibleAssets.isEmpty;

          return _buildSheetShell(
            sheetCtx: ctx,
            title: isAr
                ? 'اربط الهدف بذهب أو شهادة'
                : 'Back goal with gold or a certificate',
            subtitle: isAr
                ? 'لن يُنقل أي مال — يحتسب الهدف ما تملكه بالفعل دون تغيير الأرصدة أو صافي الثروة.'
                : 'Nothing moves — the goal just counts what you already have without changing balances or Net Worth.',
            submitting: submitting,
            primaryKey:
                isEmpty ? null : const ValueKey('goal_link_asset_confirm_btn'),
            primaryLabel: isEmpty ? null : (isAr ? 'احتسابه في الهدف' : 'Count it'),
            onPrimary: isEmpty
                ? null
                : () async {
                    final picked = eligibleAssets
                        .where((e) => '${e.kind}_${e.id}' == selectedKey)
                        .firstOrNull;
                    if (picked == null) return;
                    setSheetState(() {
                      submitting = true;
                      localError = null;
                    });
                    try {
                      if (picked.kind == 'gold') {
                        final updated = await goalRepo.linkGold(
                          goalId: goalId,
                          goldAccountId: picked.id,
                        );
                        onUpdated?.call(updated.toGoalAccountItem());
                      } else {
                        await certRepo.linkToGoal(
                          accountId: picked.id.toString(),
                          goalAccountId: goalId,
                          targetKind: targetKind,
                        );
                        final goals = await goalRepo.getGoals();
                        final match =
                            goals.where((g) => g.id == goalId).firstOrNull;
                        if (match != null) {
                          onUpdated?.call(match.toGoalAccountItem());
                        }
                      }
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    } catch (e) {
                      setSheetState(() {
                        submitting = false;
                        localError = e.toString().replaceFirst(
                          'Exception: ',
                          '',
                        );
                      });
                    }
                  },
            body: isEmpty
                ? Text(
                    isAr
                        ? 'لا توجد شهادات بنكية أو أصول ذهب متاحة بعملة ${goalAccount.currency} غير مرتبطة بهذا الهدف.'
                        : 'No unlinked ${goalAccount.currency} certificates or gold assets found.',
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark ? Colors.white70 : Colors.black87,
                    ),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildPickerField<String>(
                        context: ctx,
                        containerKey:
                            const ValueKey('goal_link_asset_dropdown'),
                        label: isAr
                            ? 'الشهادة البنكية أو الذهب'
                            : 'Certificate or gold asset',
                        selectedValue: selectedKey,
                        onSelected: submitting
                            ? null
                            : (v) => setSheetState(() => selectedKey = v),
                        items: eligibleAssets.map((item) {
                          final typeLabel = item.kind == 'gold'
                              ? (isAr ? 'ذهب' : 'Gold')
                              : (isAr ? 'شهادة' : 'Certificate');
                          return (
                            value: '${item.kind}_${item.id}',
                            title: item.account.name,
                            subtitle:
                                '$typeLabel · ${MoneyFormatter.format(item.account.balance)} ${item.account.currency}',
                            icon: item.kind == 'gold'
                                ? CupertinoIcons.sparkles
                                : CupertinoIcons.doc_checkmark,
                          );
                        }).toList(),
                      ),
                      if (localError != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          localError!,
                          style: const TextStyle(
                            color: Color(0xFFEF4444),
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ],
                  ),
          );
        },
      ),
    );
  }

  static Future<void> show(
    BuildContext context, {
    required AccountItem goalAccount,
    required List<AccountItem> availableAccounts,
    CertificateRepository? certificateRepository,
    AccountRepository? accountRepository,
    SavingsGoalRepository? savingsGoalRepository,
    VoidCallback? onUpdated,
  }) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final certRepo = certificateRepository ?? CertificateRepository();
    final accRepo = accountRepository ?? AccountRepository();

    Widget buildSheet() => _SavingsGoalDetailsSheet(
      goalAccount: goalAccount,
      availableAccounts: availableAccounts,
      certificateRepository: certRepo,
      accountRepository: accRepo,
      savingsGoalRepository: savingsGoalRepository ?? SavingsGoalRepository(),
      onUpdated: onUpdated,
    );

    if (Platform.isIOS) {
      return GlassModalSheet.show<void>(
        context: context,
        useRootNavigator: true,
        platformViewBackdrop: false,
        halfSize: goalAccount.balance <= 0 &&
                goalAccount.linkedCertificatesBalance <= 0 &&
                goalAccount.linkedGoldBalance <= 0 &&
                (goalAccount.targetSavingsGoal ?? 0) <= 0
            ? 0.82
            : 0.68,
        fullSize: 0.90,
        initialState: goalAccount.balance <= 0 &&
                goalAccount.linkedCertificatesBalance <= 0 &&
                goalAccount.linkedGoldBalance <= 0 &&
                (goalAccount.targetSavingsGoal ?? 0) <= 0
            ? GlassSheetState.half
            : GlassSheetState.full,
        topBorderRadius: 38,
        fullTopBorderRadius: 38,
        bottomMargin: 0,
        bottomBorderRadius: 0,
        fullBottomBorderRadius: 0,
        showDragIndicator: true,
        dragIndicatorColor: isDark
            ? Colors.white.withValues(alpha: 0.35)
            : const Color(0x33000000),
        barrierColor:
            isDark ? const Color(0x80000000) : const Color(0x33000000),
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
          glassColor:
              isDark ? const Color(0xFF16161A) : const Color(0xFFF7F8F8),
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
            style: Theme.of(sheetCtx)
                .textTheme
                .bodyMedium!
                .copyWith(decoration: TextDecoration.none),
            child: buildSheet(),
          ),
        ),
      );
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => buildSheet(),
    );
  }
}

class _SavingsGoalDetailsSheet extends StatefulWidget {
  final AccountItem goalAccount;
  final List<AccountItem> availableAccounts;
  final CertificateRepository certificateRepository;
  final AccountRepository accountRepository;
  final SavingsGoalRepository savingsGoalRepository;
  final VoidCallback? onUpdated;

  const _SavingsGoalDetailsSheet({
    required this.goalAccount,
    required this.availableAccounts,
    required this.certificateRepository,
    required this.accountRepository,
    required this.savingsGoalRepository,
    this.onUpdated,
  });

  @override
  State<_SavingsGoalDetailsSheet> createState() =>
      _SavingsGoalDetailsSheetState();
}

class _SavingsGoalDetailsSheetState extends State<_SavingsGoalDetailsSheet> {
  late AccountItem _goal;
  SavingsGoalModel? _goalModel;
  bool _busy = false;
  bool _resolvingGoal = false;
  String? _goalResolutionError;
  List<SavingsGoalTransactionModel> _transactions = const [];
  bool _loadingTx = false;
  String? _txError;

  @override
  void initState() {
    super.initState();
    _goal = widget.goalAccount;
    _loadTransactions();
    _loadGoalBreakdown();
  }

  int get _resolvedGoalId => _goal.savingsGoalId ?? int.tryParse(_goal.id) ?? 0;
  String get _resolvedTargetKind =>
      _goal.savingsGoalId != null ? 'savings_goal' : 'legacy_account';

  Future<void> _loadGoalBreakdown() async {
    final needsLegacyResolution = _goal.savingsGoalId == null;
    if (needsLegacyResolution && mounted) {
      setState(() {
        _resolvingGoal = true;
        _goalResolutionError = null;
      });
    }
    try {
      SavingsGoalModel fetched;
      if (needsLegacyResolution) {
        final legacyId =
            _goal.legacySavingsAccountId ?? int.tryParse(_goal.id);
        if (legacyId == null) {
          throw StateError('This savings account has no server ID.');
        }
        final goals = await widget.savingsGoalRepository.getGoals();
        final matches = goals
            .where((g) => g.legacySavingsAccountId == legacyId)
            .toList();
        if (matches.isEmpty) {
          throw StateError('No linked savings goal was found.');
        }
        fetched = matches.first;
      } else {
        fetched = await widget.savingsGoalRepository.getGoalById(
          _goal.savingsGoalId!,
        );
      }
      if (mounted) {
        setState(() {
          _goalModel = fetched;
          _goal = fetched.toGoalAccountItem().copyWith(icon: _goal.icon);
          _resolvingGoal = false;
          _goalResolutionError = null;
        });
        if (needsLegacyResolution) await _loadTransactions();
      }
    } catch (_) {
      if (needsLegacyResolution && mounted) {
        setState(() {
          _resolvingGoal = false;
          _goalResolutionError = 'Could not load the linked savings goal.';
        });
      }
    }
  }

  Future<void> _loadTransactions() async {
    if (_goal.savingsGoalId == null) return;
    if (mounted) {
      setState(() {
        _loadingTx = true;
        _txError = null;
      });
    }
    try {
      final list = await widget.savingsGoalRepository.getTransactions(
        _goal.savingsGoalId!,
      );
      if (mounted) {
        setState(() {
          _transactions = list;
          _loadingTx = false;
          _txError = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadingTx = false;
          _txError = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  Future<void> _refreshFromAccounts() async {
    try {
      if (_goal.savingsGoalId != null) {
        final goals = await widget.savingsGoalRepository.getGoals();
        final match = goals.where((g) => g.id == _goal.savingsGoalId).toList();
        if (match.isNotEmpty && mounted) {
          setState(() {
            _goalModel = match.first;
            _goal = match.first.toGoalAccountItem();
          });
          await _loadTransactions();
          return;
        }
      }
      final all = await widget.accountRepository.getAccounts();
      final match = all.where((a) => a.id == _goal.id).toList();
      if (match.isNotEmpty && mounted) {
        setState(() => _goal = match.first);
      }
    } catch (_) {}
  }

  Future<void> _showDeleteGoalDialog(bool isAr) async {
    final goalId = _goal.savingsGoalId;
    if (goalId == null) {
      MessageService.showError(
        context: context,
        message: isAr
            ? 'حساب الادخار القديم يُحذف من شاشة تعديل الحساب.'
            : 'Legacy savings accounts are deleted from account settings.',
      );
      return;
    }

    final needsReturn = _goal.balance > 0;
    final liquidAccounts = widget.availableAccounts
        .where((a) => a.isLiquidPaymentAccount && int.tryParse(a.id) != null)
        .toList();
    int? selectedDestId =
        liquidAccounts.isNotEmpty ? int.tryParse(liquidAccounts.first.id) : null;
    final fxCtrl = TextEditingController();
    bool deleting = false;
    String? error;

    final deleted = await SavingsGoalDetailsModal._showAdaptiveSheet<bool>(
      context,
      halfSize: 0.62,
      fullSize: 0.80,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final selectedDest = selectedDestId != null
              ? liquidAccounts
                  .where((a) => int.tryParse(a.id) == selectedDestId)
                  .firstOrNull
              : null;
          final needsFx = needsReturn &&
              selectedDest != null &&
              selectedDest.currency.toUpperCase() !=
                  _goal.currency.toUpperCase();

          return SavingsGoalDetailsModal._buildSheetShell(
            sheetCtx: ctx,
            title: isAr ? 'حذف الهدف "${_goal.name}"' : 'Delete "${_goal.name}"',
            subtitle: needsReturn
                ? (isAr
                      ? 'يوجد رصيد نقدي بالهدف (${MoneyFormatter.format(_goal.balance)} ${_goal.currency}). اختر الحساب الذي سيعود إليه المبلغ قبل الحذف. الأصول المرتبطة (ذهب/شهادات) سيتم فك ربطها فقط دون بيعها.'
                      : 'This goal has ${MoneyFormatter.format(_goal.balance)} ${_goal.currency} in direct cash. Choose a liquid account to return it to before deleting. Linked gold/certificates will only be unlinked.')
                : (isAr
                      ? 'سيتم حذف الهدف وفك ربط أي شهادات أو ذهب مرتبطة به دون المساس بأرصدتها.'
                      : 'This goal will be deleted and any linked certificates or gold will be unlinked without affecting their balances.'),
            submitting: deleting,
            onClose: () => Navigator.of(ctx).pop(false),
            wrapInCard: needsReturn || error != null,
            secondaryLabel: isAr ? 'إلغاء' : 'Cancel',
            onSecondary: () => Navigator.of(ctx).pop(false),
            primaryKey: const ValueKey('goal_delete_confirm_btn'),
            primaryLabel: isAr ? 'حذف الهدف' : 'Delete goal',
            primaryColor: const Color(0xFFEF4444),
            primaryForeground: Colors.white,
            onPrimary: (needsReturn && selectedDestId == null)
                ? null
                : () async {
                    double? fx;
                    if (needsFx) {
                      fx = double.tryParse(fxCtrl.text.trim());
                      if (fx == null || fx <= 0) {
                        setSheetState(() {
                          error = isAr
                              ? 'أدخل سعر صرف صحيحًا.'
                              : 'Enter a valid exchange rate.';
                        });
                        return;
                      }
                    }
                    setSheetState(() {
                      deleting = true;
                      error = null;
                    });
                    try {
                      await SavingsGoalRepository().deleteGoal(
                        goalId: goalId,
                        destinationAccountId:
                            needsReturn ? selectedDestId : null,
                        exchangeRate: fx,
                      );
                      if (ctx.mounted) {
                        Navigator.of(ctx).pop(true);
                      }
                    } catch (e) {
                      setSheetState(() {
                        deleting = false;
                        error = e.toString().replaceFirst('Exception: ', '');
                      });
                    }
                  },
            body: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (needsReturn) ...[
                  if (liquidAccounts.isEmpty)
                    Text(
                      isAr
                          ? 'لا يوجد حساب نقدي أو بنكي متاح لإرجاع الرصيد إليه.'
                          : 'No liquid account available to return funds to.',
                      style: const TextStyle(
                        color: Color(0xFFEF4444),
                        fontSize: 12.5,
                      ),
                    )
                  else
                    SavingsGoalDetailsModal._buildPickerField<int>(
                      context: ctx,
                      containerKey: const ValueKey(
                        'goal_delete_return_account_dropdown',
                      ),
                      label: isAr ? 'إرجاع الرصيد إلى' : 'Return funds to',
                      selectedValue: selectedDestId,
                      onSelected: (v) =>
                          setSheetState(() => selectedDestId = v),
                      items: liquidAccounts
                          .map(
                            (a) => (
                              value: int.tryParse(a.id) ?? 0,
                              title: a.name,
                              subtitle:
                                  '${MoneyFormatter.format(a.balance)} ${a.currency}',
                              icon: CupertinoIcons.creditcard,
                            ),
                          )
                          .toList(),
                    ),
                  if (needsFx) ...[
                    const SizedBox(height: 12),
                    SavingsGoalDetailsModal._buildLabeledInput(
                      context: ctx,
                      label: isAr
                          ? 'سعر الصرف (1 ${_goal.currency} = ؟ ${selectedDest.currency})'
                          : 'Exchange rate (1 ${_goal.currency} = ? ${selectedDest.currency})',
                      controller: fxCtrl,
                      fieldKey: const ValueKey('goal_delete_fx_field'),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      suffixText: selectedDest.currency,
                      hintText: '0.00',
                    ),
                  ],
                ],
                if (error != null) ...[
                  if (needsReturn) const SizedBox(height: 10),
                  Text(
                    error!,
                    style: const TextStyle(
                      color: Color(0xFFEF4444),
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );

    if (deleted == true && mounted) {
      widget.onUpdated?.call();
      Navigator.of(context).pop();
    }
  }

  Future<void> _showEditGoalDialog(bool isAr) async {
    final nameCtrl = TextEditingController(text: _goal.name);
    final targetCtrl = TextEditingController(
      text: _goal.targetSavingsGoal != null
          ? (_goal.targetSavingsGoal! % 1 == 0
                ? _goal.targetSavingsGoal!.toStringAsFixed(0)
                : _goal.targetSavingsGoal!.toStringAsFixed(2))
          : '',
    );
    String? error;
    bool hasTargetDate = _goal.targetDate != null;
    DateTime targetDate =
        _goal.targetDate ?? DateTime.now().add(const Duration(days: 365));
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final inputFill =
        isDark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7);

    await SavingsGoalDetailsModal._showAdaptiveSheet<void>(
      context,
      halfSize: 0.68,
      fullSize: 0.86,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SavingsGoalDetailsModal._buildSheetShell(
          sheetCtx: ctx,
          title: isAr ? 'تعديل هدف الادخار' : 'Edit savings goal',
          primaryKey: const ValueKey('goal_edit_save_btn'),
          primaryLabel: isAr ? 'حفظ التعديلات' : 'Save changes',
          onPrimary: () async {
            final newName = nameCtrl.text.trim();
            if (newName.isEmpty) {
              setSheetState(() {
                error = isAr ? 'أدخل اسم الهدف' : 'Enter a goal name';
              });
              return;
            }
            final rawTarget = targetCtrl.text.trim().replaceAll(',', '');
            double? newTarget;
            if (rawTarget.isNotEmpty) {
              newTarget = double.tryParse(rawTarget);
              if (newTarget == null || newTarget <= 0) {
                setSheetState(() {
                  error = isAr
                      ? 'أدخل مبلغًا مستهدفًا صحيحًا'
                      : 'Enter a valid target amount';
                });
                return;
              }
            }
            final updatedAcc = AccountItem(
              id: _goal.id,
              name: newName,
              type: _goal.type,
              balance: _goal.balance,
              icon: _goal.icon,
              currency: _goal.currency,
              targetSavingsGoal: newTarget,
              targetDate: hasTargetDate ? targetDate : null,
              savingsGoalId: _goal.savingsGoalId,
              legacySavingsAccountId: _goal.legacySavingsAccountId,
              note: _goal.note,
              linkedCertificatesBalance: _goal.linkedCertificatesBalance,
              linkedCertificates: _goal.linkedCertificates,
              linkedGoldBalance: _goal.linkedGoldBalance,
              linkedGoldAccounts: _goal.linkedGoldAccounts,
            );
            if (_goal.savingsGoalId != null) {
              final updatedGoal = await SavingsGoalRepository().updateGoal(
                id: _goal.savingsGoalId!,
                name: newName,
                targetAmount: newTarget ?? 0.0,
                targetDate: hasTargetDate ? targetDate : null,
                clearTargetDate: !hasTargetDate,
              );
              if (mounted) {
                setState(() => _goal = updatedGoal.toGoalAccountItem());
              }
            } else {
              await widget.accountRepository.updateAccount(updatedAcc);
              if (mounted) {
                setState(() => _goal = updatedAcc);
              }
            }
            widget.onUpdated?.call();
            if (ctx.mounted) Navigator.of(ctx).pop();
          },
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SavingsGoalDetailsModal._buildLabeledInput(
                context: ctx,
                label: isAr ? 'اسم الهدف' : 'Goal name',
                controller: nameCtrl,
                fieldKey: const ValueKey('goal_edit_name_input'),
              ),
              const SizedBox(height: 12),
              SavingsGoalDetailsModal._buildLabeledInput(
                context: ctx,
                label: isAr
                    ? 'المبلغ المستهدف (${_goal.currency})'
                    : 'Target amount (${_goal.currency})',
                controller: targetCtrl,
                fieldKey: const ValueKey('goal_edit_target_input'),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: const [MoneyInputFormatter()],
                suffixText: _goal.currency,
                hintText: '0.00',
              ),
              const SizedBox(height: 12),
              SwitchListTile.adaptive(
                key: const ValueKey('goal_edit_target_date_switch'),
                contentPadding: EdgeInsets.zero,
                value: hasTargetDate,
                onChanged: (v) => setSheetState(() => hasTargetDate = v),
                title: Text(
                  isAr ? 'تاريخ مستهدف (اختياري)' : 'Target date (optional)',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : Colors.black,
                  ),
                ),
              ),
              if (hasTargetDate) ...[
                const SizedBox(height: 4),
                Material(
                  color: inputFill,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    key: const ValueKey('goal_edit_target_date_btn'),
                    borderRadius: BorderRadius.circular(14),
                    onTap: () async {
                      final now = DateTime.now();
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: targetDate.isAfter(now)
                            ? targetDate
                            : now.add(const Duration(days: 30)),
                        firstDate: now,
                        lastDate: DateTime(now.year + 30),
                      );
                      if (picked != null) {
                        setSheetState(() => targetDate = picked);
                      }
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            CupertinoIcons.calendar,
                            size: 18,
                            color: isDark ? Colors.white70 : Colors.black87,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              DateFormat('d MMM yyyy', isAr ? 'ar' : 'en_US')
                                  .format(targetDate),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: isDark ? Colors.white : Colors.black,
                              ),
                            ),
                          ),
                          Icon(
                            CupertinoIcons.chevron_up_chevron_down,
                            size: 16,
                            color: isDark
                                ? Colors.grey[400]!
                                : const Color(0xFF8E8E93),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
              if (error != null) ...[
                const SizedBox(height: 10),
                Text(
                  error!,
                  style: const TextStyle(
                    color: Color(0xFFEF4444),
                    fontSize: 12.5,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showLinkCertificateSheet(bool isAr) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final linkedCertIds =
        _goal.linkedCertificates.map((c) => c.certificateAccountId).toSet();
    final eligibleCerts = widget.availableAccounts.where((a) {
      final id = int.tryParse(a.id) ?? 0;
      return a.isCertificate &&
          a.currency.toUpperCase() == _goal.currency.toUpperCase() &&
          !linkedCertIds.contains(id);
    }).toList();

    int? selectedCertId = eligibleCerts.isNotEmpty
        ? int.tryParse(eligibleCerts.first.id)
        : null;
    bool submitting = false;
    String? localError;

    await SavingsGoalDetailsModal._showAdaptiveSheet<void>(
      context,
      halfSize: 0.62,
      fullSize: 0.80,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final isEmpty = eligibleCerts.isEmpty;
          return SavingsGoalDetailsModal._buildSheetShell(
            sheetCtx: ctx,
            title: isAr
                ? 'ربط شهادة بهذا الهدف'
                : 'Back goal with a certificate',
            subtitle: isAr
                ? 'لن يُنقل أي مال — تُحتسب الشهادة ضمن تغطية الهدف دون تغيير الأرصدة أو صافي الثروة.'
                : 'Nothing moves — the goal counts the linked certificate without changing balances or Net Worth.',
            submitting: submitting,
            primaryKey:
                isEmpty ? null : const ValueKey('goal_link_cert_confirm_btn'),
            primaryLabel: isEmpty ? null : (isAr ? 'تأكيد الربط' : 'Confirm link'),
            onPrimary: isEmpty
                ? null
                : () async {
                    if (selectedCertId == null || selectedCertId! <= 0) {
                      return;
                    }
                    setSheetState(() {
                      submitting = true;
                      localError = null;
                    });
                    try {
                      await widget.certificateRepository.linkToGoal(
                        accountId: selectedCertId.toString(),
                        goalAccountId: _resolvedGoalId,
                        targetKind: _resolvedTargetKind,
                      );
                      await _refreshFromAccounts();
                      widget.onUpdated?.call();
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    } catch (e) {
                      setSheetState(() {
                        submitting = false;
                        localError = e.toString().replaceFirst(
                          'Exception: ',
                          '',
                        );
                      });
                    }
                  },
            body: isEmpty
                ? Text(
                    isAr
                        ? 'لا توجد شهادات بنكية متاحة بعملة ${_goal.currency} غير مرتبطة بهذا الهدف.'
                        : 'No unlinked ${_goal.currency} bank certificates found.',
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark ? Colors.white70 : Colors.black87,
                    ),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SavingsGoalDetailsModal._buildPickerField<int>(
                        context: ctx,
                        containerKey:
                            const ValueKey('goal_link_cert_dropdown'),
                        label: isAr ? 'الشهادة البنكية' : 'Bank certificate',
                        selectedValue: selectedCertId,
                        onSelected: submitting
                            ? null
                            : (v) => setSheetState(() => selectedCertId = v),
                        items: eligibleCerts
                            .map(
                              (c) => (
                                value: int.tryParse(c.id) ?? 0,
                                title: c.name,
                                subtitle:
                                    '${MoneyFormatter.format(c.balance)} ${c.currency}',
                                icon: CupertinoIcons.doc_checkmark,
                              ),
                            )
                            .toList(),
                      ),
                      if (localError != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          localError!,
                          style: const TextStyle(
                            color: Color(0xFFEF4444),
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ],
                  ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sheetBg = isDark ? const Color(0xFF16161A) : const Color(0xFFF7F8F8);
    final cardColor = isDark ? const Color(0xFF1F1F23) : Colors.white;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.05);
    final mutedColor = isDark ? Colors.grey[400]! : const Color(0xFF8E8E93);
    final textColor = isDark ? Colors.white : const Color(0xFF111114);
    final dividerColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : const Color(0xFFF1F3F5);

    final linkedBalance =
        _goal.linkedCertificatesBalance + _goal.linkedGoldBalance;
    final totalBacked = _goal.balance + linkedBalance;
    final target = _goal.targetSavingsGoal ?? 0.0;
    final progress = target > 0 ? (totalBacked / target).clamp(0.0, 1.0) : null;
    final goalTargetDate = _goal.targetDate;
    final goalModel = SavingsGoalModel(
      id: _resolvedGoalId,
      name: _goal.name,
      currency: _goal.currency,
      targetAmount: target,
      contributedAmount: _goal.balance,
      totalContributedAmount: _goal.balance,
      linkedCertificatesBalance: _goal.linkedCertificatesBalance,
      linkedGoldBalance: _goal.linkedGoldBalance,
      totalProgressAmount: totalBacked,
      targetDate: goalTargetDate,
    );
    final status = goalModel.evaluateStatus();
    final monthlyRequired = goalModel.requiredMonthlyPace();
    final isLate =
        status == SavingsGoalStatus.overdue ||
        status == SavingsGoalStatus.behind;
    final statusColor = isLate
        ? (isDark ? const Color(0xFFF2B65D) : const Color(0xFFB76A11))
        : totalBacked > 0
        ? (isDark ? const Color(0xFF4ADE80) : const Color(0xFF16A34A))
        : mutedColor;
    final statusBg = isLate
        ? (isDark ? const Color(0xFF3B3021) : const Color(0xFFFFF4E5))
        : totalBacked > 0
        ? (isDark ? const Color(0xFF26352E) : const Color(0xFFE8F6EC))
        : (isDark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7));
    final statusLabel = isLate
        ? (status == SavingsGoalStatus.overdue
              ? (isAr ? 'فات الموعد' : 'Overdue')
              : (isAr ? 'متأخر عن المسار' : 'Behind schedule'))
        : totalBacked <= 0
        ? (isAr ? 'لم يبدأ بعد' : 'Not started')
        : goalModel.isCompletedViaLinkedAssetsOnly
        ? (isAr ? 'مكتمل بالأصول' : 'Backed by assets')
        : switch (status) {
            SavingsGoalStatus.completed => isAr ? 'مكتمل' : 'Completed',
            SavingsGoalStatus.overdue => isAr ? 'فات الموعد' : 'Overdue',
            SavingsGoalStatus.behind =>
              isAr ? 'متأخر عن المسار' : 'Behind schedule',
            SavingsGoalStatus.onTrack => isAr ? 'على المسار' : 'On track',
          };
    final helperText = goalModel.isCompletedViaLinkedAssetsOnly
        ? (isAr
              ? 'الأصول محسوبة في التقدم، والنقدي المتاح للسحب ${MoneyFormatter.format(_goal.balance)} ${_goal.currency}.'
              : 'Linked assets count toward progress. Withdrawable cash: ${MoneyFormatter.format(_goal.balance)} ${_goal.currency}.')
        : isLate
        ? (isAr
              ? 'تقدر تعدّل الموعد أو تزود مساهمتك.'
              : 'You can change the date or add more money.')
        : totalBacked <= 0
        ? (isAr
              ? 'إضافة مال أو ربط أصل هتبدأ تقدم الهدف.'
              : 'Add money or link an asset to start this goal.')
        : (isAr
              ? 'الأصول المرتبطة محسوبة في التقدم من غير نقل مال.'
              : 'Linked assets count toward progress without moving money.');

    return Container(
      key: const ValueKey('goal_details_surface'),
      decoration: BoxDecoration(
        color: sheetBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (Platform.isIOS)
                    GlassButton(
                      width: 40,
                      height: 40,
                      shape: const LiquidOval(),
                      useOwnLayer: true,
                      quality: GlassQuality.premium,
                      settings: isDark
                          ? LiquidGlassSettings.ios27Dark
                          : LiquidGlassSettings.ios27Light,
                      onTap: () => Navigator.of(context).pop(),
                      icon: Icon(
                        CupertinoIcons.xmark,
                        size: 18,
                        color: textColor,
                      ),
                    )
                  else
                    IconButton(
                      tooltip: isAr ? 'إغلاق' : 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                      style: IconButton.styleFrom(
                        backgroundColor: isDark
                            ? const Color(0xFF2C2C2E)
                            : const Color(0xFFF2F2F7),
                        foregroundColor: textColor,
                      ),
                      icon: const Icon(Icons.close_rounded, size: 19),
                    ),
                  const Spacer(),
                  if (Platform.isIOS)
                    GlassButton(
                      key: const ValueKey('goal_edit_btn'),
                      width: 40,
                      height: 40,
                      shape: const LiquidOval(),
                      useOwnLayer: true,
                      quality: GlassQuality.premium,
                      settings: isDark
                          ? LiquidGlassSettings.ios27Dark
                          : LiquidGlassSettings.ios27Light,
                      onTap: () {
                        if (!_busy && _goal.savingsGoalId != null) {
                          _showEditGoalDialog(isAr);
                        }
                      },
                      icon: Icon(
                        CupertinoIcons.pencil,
                        size: 18,
                        color: textColor,
                      ),
                    )
                  else
                    IconButton(
                      key: const ValueKey('goal_edit_btn'),
                      tooltip: isAr ? 'تعديل الهدف' : 'Edit goal',
                      onPressed: _busy || _goal.savingsGoalId == null
                          ? null
                          : () => _showEditGoalDialog(isAr),
                      icon: const Icon(Icons.edit_outlined, size: 20),
                    ),
                  if (_goal.savingsGoalId != null) ...[
                    const SizedBox(width: 8),
                    if (Platform.isIOS)
                      GlassButton(
                        key: const ValueKey('goal_delete_btn'),
                        width: 40,
                        height: 40,
                        shape: const LiquidOval(),
                        useOwnLayer: true,
                        quality: GlassQuality.premium,
                        settings: isDark
                            ? LiquidGlassSettings.ios27Dark
                            : LiquidGlassSettings.ios27Light,
                        onTap: () {
                          if (!_busy) _showDeleteGoalDialog(isAr);
                        },
                        icon: const Icon(
                          CupertinoIcons.trash,
                          size: 18,
                          color: Color(0xFFEF4444),
                        ),
                      )
                    else
                      IconButton(
                        key: const ValueKey('goal_delete_btn'),
                        tooltip: isAr ? 'حذف الهدف' : 'Delete goal',
                        onPressed: _busy
                            ? null
                            : () => _showDeleteGoalDialog(isAr),
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 20,
                          color: Color(0xFFEF4444),
                        ),
                      ),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              Center(
                child: Container(
                  width: 46,
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: cardColor,
                    border: Border.all(color: borderColor),
                  ),
                  child: Icon(
                    Icons.track_changes_rounded,
                    size: 22,
                    color: textColor,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _goal.name,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                (isAr ? 'هدف ادخار · ' : 'Savings goal · ') + _goal.currency,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11.5, color: mutedColor),
              ),
              const SizedBox(height: 20),
              Text(
                '${MoneyFormatter.format(totalBacked)} ${_goal.currency}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.1,
                  color: textColor,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (target > 0) ...[
                const SizedBox(height: 1),
                Text(
                  '${isAr ? 'من ' : 'of '}${MoneyFormatter.format(target)} ${_goal.currency}',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: mutedColor),
                ),
              ],
              const SizedBox(height: 8),
              Center(
                child: Container(
                  key: const ValueKey('goal_status_badge'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    statusLabel,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: statusColor,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (target <= 0)
                InkWell(
                  key: const ValueKey('goal_set_target_action'),
                  borderRadius: BorderRadius.circular(18),
                  onTap: _busy || _goal.savingsGoalId == null
                      ? null
                      : () => _showEditGoalDialog(isAr),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.flag_outlined, size: 19, color: textColor),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isAr ? 'حدد المبلغ المستهدف' : 'Set a target amount',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: textColor,
                                ),
                              ),
                              Text(
                                isAr
                                    ? 'علشان تتابع تقدم الهدف'
                                    : 'To see your progress',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: mutedColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: mutedColor,
                        ),
                      ],
                    ),
                  ),
                )
              else
                Container(
                padding: const EdgeInsets.fromLTRB(16, 13, 16, 12),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Text(
                          isAr ? 'التقدم' : 'Progress',
                          style: TextStyle(fontSize: 12, color: mutedColor),
                        ),
                        const Spacer(),
                        Text(
                          progress == null
                              ? '—'
                              : '${(progress * 100).toStringAsFixed(0)}%',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 9),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: progress ?? 0,
                        minHeight: 6,
                        backgroundColor: isDark
                            ? Colors.white12
                            : const Color(0xFFE4E5E7),
                        valueColor: AlwaysStoppedAnimation(statusColor),
                      ),
                    ),
                    if (goalTargetDate != null) ...[
                      const SizedBox(height: 14),
                      Divider(height: 1, color: dividerColor),
                      const SizedBox(height: 9),
                      Row(
                        children: [
                          Text(
                            isAr ? 'الموعد المستهدف' : 'Target date',
                            style: TextStyle(fontSize: 11, color: mutedColor),
                          ),
                          const Spacer(),
                          Text(
                            DateFormat(
                              'd MMM yyyy',
                              isAr ? 'ar' : 'en_US',
                            ).format(goalTargetDate),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: textColor,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            isAr ? 'نقدي مباشر' : 'Direct cash',
                            style: TextStyle(fontSize: 11.5, color: mutedColor),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            MoneyFormatter.format(_goal.balance),
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          Text(
                            isAr ? 'متاح للسحب' : 'Withdrawable',
                            style: TextStyle(fontSize: 10.5, color: mutedColor),
                          ),
                        ],
                      ),
                    ),
                    Container(width: 1, height: 54, color: dividerColor),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            isAr ? 'أصول مرتبطة' : 'Linked assets',
                            style: TextStyle(fontSize: 11.5, color: mutedColor),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            MoneyFormatter.format(linkedBalance),
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          Text(
                            isAr ? 'تغطية فقط' : 'Backing only',
                            style: TextStyle(fontSize: 10.5, color: mutedColor),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (_goal.legacySavingsAccountId != null &&
                  _goalModel != null) ...[
                const SizedBox(height: 8),
                Text(
                  '${isAr ? 'الحساب القديم: ' : 'Legacy account: '}${MoneyFormatter.format(_goalModel!.legacyAccountBalance)}${isAr ? ' · المضاف للهدف: ' : ' · New goal cash: '}${MoneyFormatter.format(_goalModel!.contributedAmount)} ${_goal.currency}',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 10.5, color: mutedColor),
                ),
              ],
              const SizedBox(height: 10),
              Text(
                helperText,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: mutedColor),
              ),
              if (_resolvingGoal)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    isAr ? 'جاري تجهيز الهدف…' : 'Loading goal details…',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11.5, color: mutedColor),
                  ),
                ),
              if (_goalResolutionError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: TextButton.icon(
                    key: const ValueKey('goal_resolution_retry_btn'),
                    onPressed: _loadGoalBreakdown,
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: Text(
                      isAr
                          ? 'تعذّر تحميل الهدف · إعادة المحاولة'
                          : 'Could not load goal · Retry',
                    ),
                  ),
                ),
              if (monthlyRequired != null) ...[
                const SizedBox(height: 3),
                Text(
                  '${isAr ? 'تحتاج ادخار حوالي ' : 'Save about '}${MoneyFormatter.format(monthlyRequired)} ${_goal.currency}${isAr ? ' شهريًا' : ' per month'}',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 10.5, color: mutedColor),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      key: const ValueKey('goal_details_add_money_btn'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        backgroundColor: isDark
                            ? Colors.white
                            : const Color(0xFF111114),
                        foregroundColor: isDark
                            ? const Color(0xFF111114)
                            : Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _busy || _goal.savingsGoalId == null
                          ? null
                          : () => SavingsGoalDetailsModal.showAddMoneySheet(
                              context,
                              goalAccount: _goal,
                              availableAccounts: widget.availableAccounts,
                              savingsGoalRepository:
                                  widget.savingsGoalRepository,
                              onUpdated: (updated) {
                                if (mounted) setState(() => _goal = updated);
                                _loadTransactions();
                                widget.onUpdated?.call();
                              },
                            ),
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: Text(isAr ? 'أضف مالًا' : 'Add money'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const ValueKey('goal_details_back_asset_btn'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        foregroundColor: textColor,
                        side: BorderSide(color: borderColor),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _busy || _goal.savingsGoalId == null
                          ? null
                          : () => SavingsGoalDetailsModal.showAssetBackingSheet(
                              context,
                              goalAccount: _goal,
                              availableAccounts: widget.availableAccounts,
                              certificateRepository:
                                  widget.certificateRepository,
                              savingsGoalRepository:
                                  widget.savingsGoalRepository,
                              onUpdated: (updated) {
                                if (mounted) setState(() => _goal = updated);
                                widget.onUpdated?.call();
                              },
                            ),
                      icon: const Icon(Icons.link_rounded, size: 17),
                      label: Text(isAr ? 'ربط أصل' : 'Link asset'),
                    ),
                  ),
                ],
              ),
              if (_goal.savingsGoalId != null) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const ValueKey('goal_details_withdraw_btn'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(42),
                          backgroundColor: isDark
                              ? const Color(0xFF2C2C2E)
                              : const Color(0xFFF2F2F7),
                          foregroundColor: textColor,
                          side: BorderSide.none,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _busy || _goal.balance <= 0
                            ? null
                            : () => SavingsGoalDetailsModal.showWithdrawSheet(
                                context,
                                goalAccount: _goal,
                                availableAccounts: widget.availableAccounts,
                                onUpdated: (updated) {
                                  if (mounted) setState(() => _goal = updated);
                                  _loadTransactions();
                                  widget.onUpdated?.call();
                                },
                              ),
                        icon: const Icon(Icons.call_received_rounded, size: 17),
                        label: Text(isAr ? 'سحب لحساب' : 'Withdraw'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const ValueKey('goal_details_spend_btn'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(42),
                          backgroundColor: isDark
                              ? const Color(0xFF2C2C2E)
                              : const Color(0xFFF2F2F7),
                          foregroundColor: textColor,
                          side: BorderSide.none,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _busy || _goal.balance <= 0
                            ? null
                            : () => SavingsGoalDetailsModal.showSpendSheet(
                                context,
                                goalAccount: _goal,
                                onUpdated: (updated) {
                                  if (mounted) setState(() => _goal = updated);
                                  _loadTransactions();
                                  widget.onUpdated?.call();
                                },
                              ),
                        icon: const Icon(Icons.shopping_bag_outlined, size: 17),
                        label: Text(isAr ? 'صرف من الهدف' : 'Spend'),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isAr ? 'الأصول الداعمة' : 'Supporting assets',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white : Colors.black,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    key: const ValueKey('goal_link_cert_btn'),
                    onPressed: _busy || _goal.savingsGoalId == null
                        ? null
                        : () => _showLinkCertificateSheet(isAr),
                    icon: const Icon(Icons.link_rounded, size: 16),
                    label: Text(isAr ? 'ربط شهادة' : 'Link certificate'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                key: const ValueKey('goal_linked_certs_section'),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: borderColor),
                ),
                child:
                    (_goal.linkedCertificates.isEmpty &&
                        _goal.linkedGoldAccounts.isEmpty)
                    ? Text(
                        isAr
                            ? 'مافيش أصول مرتبطة بالهدف بعد.'
                            : 'No assets linked to this goal yet.',
                        style: TextStyle(fontSize: 12.5, color: mutedColor),
                      )
                    : Column(
                        children: [
                          ..._goal.linkedGoldAccounts.map((g) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Row(
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? const Color(0xFF2C2C2E)
                                          : const Color(0xFFF2F2F7),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      Icons.diamond_outlined,
                                      size: 18,
                                      color: textColor,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          g.goldAccountName,
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                            color: isDark
                                                ? Colors.white
                                                : Colors.black,
                                          ),
                                        ),
                                        Text(
                                          g.sharedAcrossGoalsCount > 1
                                              ? (isAr
                                                    ? 'حصة الهدف: ${MoneyFormatter.format(g.effectiveContribution)} ${g.currency} (مشترك بين ${g.sharedAcrossGoalsCount} أهداف)'
                                                    : 'Goal share: ${MoneyFormatter.format(g.effectiveContribution)} ${g.currency} (shared across ${g.sharedAcrossGoalsCount} goals)')
                                              : '${MoneyFormatter.format(g.effectiveContribution)} ${g.currency}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: mutedColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    key: ValueKey(
                                      'goal_unlink_gold_btn_${g.goldAccountId}',
                                    ),
                                    onPressed:
                                        _busy || _goal.savingsGoalId == null
                                        ? null
                                        : () async {
                                            setState(() => _busy = true);
                                            try {
                                              final updated =
                                                  await SavingsGoalRepository()
                                                      .unlinkGold(
                                                        goalId: _goal
                                                            .savingsGoalId!,
                                                        goldAccountId:
                                                            g.goldAccountId,
                                                      );
                                              if (mounted) {
                                                setState(
                                                  () => _goal = updated
                                                      .toGoalAccountItem(),
                                                );
                                              }
                                              widget.onUpdated?.call();
                                            } catch (e) {
                                              if (context.mounted) {
                                                MessageService.showError(
                                                  context: context,
                                                  message: e
                                                      .toString()
                                                      .replaceFirst(
                                                        'Exception: ',
                                                        '',
                                                      ),
                                                );
                                              }
                                            } finally {
                                              if (mounted) {
                                                setState(() => _busy = false);
                                              }
                                            }
                                          },
                                    icon: Icon(
                                      Icons.link_off_rounded,
                                      size: 18,
                                      color: mutedColor,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                          ..._goal.linkedCertificates.map((c) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Row(
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? const Color(0xFF2C2C2E)
                                          : const Color(0xFFF2F2F7),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      Icons.verified_outlined,
                                      size: 18,
                                      color: textColor,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          c.certificateName,
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                            color: isDark
                                                ? Colors.white
                                                : Colors.black,
                                          ),
                                        ),
                                        Text(
                                          c.sharedAcrossGoalsCount > 1
                                              ? (isAr
                                                    ? 'حصة الهدف: ${MoneyFormatter.format(c.effectiveContribution)} ${c.currency} (مشتركة بين ${c.sharedAcrossGoalsCount} أهداف)'
                                                    : 'Goal share: ${MoneyFormatter.format(c.effectiveContribution)} ${c.currency} (shared across ${c.sharedAcrossGoalsCount} goals)')
                                              : '${MoneyFormatter.format(c.effectiveContribution)} ${c.currency}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: mutedColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    key: ValueKey(
                                      'goal_unlink_cert_btn_${c.certificateAccountId}',
                                    ),
                                    onPressed: _busy
                                        ? null
                                        : () async {
                                            setState(() => _busy = true);
                                            try {
                                              await widget.certificateRepository
                                                  .unlinkFromGoal(
                                                    accountId: c
                                                        .certificateAccountId
                                                        .toString(),
                                                    goalAccountId:
                                                        _resolvedGoalId,
                                                    targetKind:
                                                        _resolvedTargetKind,
                                                  );
                                              await _refreshFromAccounts();
                                              widget.onUpdated?.call();
                                            } catch (e) {
                                              if (context.mounted) {
                                                MessageService.showError(
                                                  context: context,
                                                  message: e
                                                      .toString()
                                                      .replaceFirst(
                                                        'Exception: ',
                                                        '',
                                                      ),
                                                );
                                              }
                                            } finally {
                                              if (mounted) {
                                                setState(() => _busy = false);
                                              }
                                            }
                                          },
                                    icon: Icon(
                                      Icons.link_off_rounded,
                                      size: 18,
                                      color: mutedColor,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ),
              ),
              if (_goal.savingsGoalId != null) ...[
                const SizedBox(height: 18),
                Text(
                  isAr ? 'آخر الحركات' : 'Recent activity',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : Colors.black,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  key: const ValueKey('goal_transactions_section'),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: borderColor),
                  ),
                  child: _loadingTx
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(8),
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : _txError != null
                      ? Column(
                          key: const ValueKey('goal_tx_error_state'),
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isAr
                                  ? 'تعذّر تحميل سجل الحركات: $_txError'
                                  : 'Could not load transaction history: $_txError',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: Color(0xFFEF4444),
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextButton.icon(
                              key: const ValueKey('goal_tx_retry_btn'),
                              onPressed: _loadTransactions,
                              icon: const Icon(Icons.refresh_rounded, size: 16),
                              label: Text(isAr ? 'إعادة المحاولة' : 'Retry'),
                            ),
                          ],
                        )
                      : _transactions.isEmpty
                      ? Text(
                          isAr
                              ? 'لا توجد حركات مسجلة على هذا الهدف بعد.'
                              : 'No transactions recorded on this goal yet.',
                          style: TextStyle(fontSize: 12.5, color: mutedColor),
                        )
                      : Column(
                          children: _transactions.map((tx) {
                            final isOut =
                                tx.type == 'withdraw' ||
                                tx.type == 'spend' ||
                                tx.type == 'legacy_out';
                            final isLegacy = tx.sourceKind == 'legacy_account';
                            final (title, icon, color) = switch (tx.type) {
                              'top_up' => (
                                tx.sourceAccountName != null
                                    ? (isAr
                                          ? 'إيداع من ${tx.sourceAccountName}'
                                          : 'Top up from ${tx.sourceAccountName}')
                                    : (isAr ? 'إيداع للهدف' : 'Top up'),
                                Icons.arrow_downward_rounded,
                                const Color(0xFF10B981),
                              ),
                              'withdraw' => (
                                tx.sourceAccountName != null
                                    ? (isAr
                                          ? 'سحب إلى ${tx.sourceAccountName}'
                                          : 'Withdraw to ${tx.sourceAccountName}')
                                    : (isAr ? 'سحب من الهدف' : 'Withdraw'),
                                Icons.arrow_upward_rounded,
                                const Color(0xFFF59E0B),
                              ),
                              'spend' => (
                                isAr
                                    ? 'صرف (${tx.categoryNameAr ?? 'مصروف'})'
                                    : 'Spent (${tx.categoryNameEn ?? 'Expense'})',
                                Icons.shopping_bag_outlined,
                                const Color(0xFFEF4444),
                              ),
                              'external_initial' => (
                                isAr
                                    ? 'رصيد مخصّص خارجي'
                                    : 'External existing balance',
                                Icons.account_balance_wallet_outlined,
                                const Color(0xFF3B82F6),
                              ),
                              'legacy_in' => (
                                tx.note ??
                                    (isAr
                                        ? 'وارد لحساب الادخار'
                                        : 'Incoming to savings account'),
                                Icons.history_rounded,
                                const Color(0xFF0EA5E9),
                              ),
                              'legacy_out' => (
                                tx.note ??
                                    (isAr
                                        ? 'صادر من حساب الادخار'
                                        : 'Outgoing from savings account'),
                                Icons.history_rounded,
                                const Color(0xFFF97316),
                              ),
                              _ => (
                                tx.note ?? tx.type,
                                Icons.tune_rounded,
                                mutedColor,
                              ),
                            };

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Row(
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: color.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(icon, size: 17, color: color),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                title,
                                                style: TextStyle(
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: isDark
                                                      ? Colors.white
                                                      : Colors.black,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color:
                                                    (isLegacy
                                                            ? const Color(
                                                                0xFF64748B,
                                                              )
                                                            : const Color(
                                                                0xFF10B981,
                                                              ))
                                                        .withValues(
                                                          alpha: 0.12,
                                                        ),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                isLegacy
                                                    ? (isAr
                                                          ? 'حساب قديم'
                                                          : 'Legacy')
                                                    : (isAr
                                                          ? 'حركة هدف'
                                                          : 'Goal'),
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w700,
                                                  color: isLegacy
                                                      ? const Color(0xFF64748B)
                                                      : const Color(0xFF10B981),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        Text(
                                          '${DateFormat('d MMM yyyy', isAr ? 'ar' : 'en').format(tx.date.toLocal())}${!isLegacy && tx.note != null && tx.note!.isNotEmpty ? ' · ${tx.note}' : (isLegacy ? (isAr ? ' · للعرض فقط' : ' · Read-only') : '')}',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: mutedColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '${isOut ? '-' : '+'}${MoneyFormatter.format(tx.amount)} ${tx.currency}',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: color,
                                    ),
                                  ),
                                  if (tx.isReversible &&
                                      tx.type != 'adjustment')
                                    IconButton(
                                      key: ValueKey(
                                        'goal_reverse_tx_btn_${tx.id}',
                                      ),
                                      tooltip: isAr ? 'عكس الحركة' : 'Reverse',
                                      onPressed: _busy
                                          ? null
                                          : () async {
                                              setState(() => _busy = true);
                                              try {
                                                final updated =
                                                    await SavingsGoalRepository()
                                                        .reverseTransaction(
                                                          goalId: _goal
                                                              .savingsGoalId!,
                                                          transactionId: tx.id,
                                                        );
                                                if (mounted) {
                                                  setState(() {
                                                    _goalModel = updated;
                                                    _goal = updated
                                                        .toGoalAccountItem();
                                                  });
                                                }
                                                await _loadTransactions();
                                                widget.onUpdated?.call();
                                              } catch (e) {
                                                if (context.mounted) {
                                                  MessageService.showError(
                                                    context: context,
                                                    message: e
                                                        .toString()
                                                        .replaceFirst(
                                                          'Exception: ',
                                                          '',
                                                        ),
                                                  );
                                                }
                                              } finally {
                                                if (mounted) {
                                                  setState(() => _busy = false);
                                                }
                                              }
                                            },
                                      icon: Icon(
                                        Icons.undo_rounded,
                                        size: 18,
                                        color: mutedColor,
                                      ),
                                    ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
