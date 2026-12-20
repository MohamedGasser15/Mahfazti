import 'dart:async';
import 'dart:io' show Platform;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:neo_cupertino/neo_cupertino.dart';
import 'package:my_wallet/core/data/request_coordinator.dart';
import 'package:my_wallet/core/data/resource_state.dart';
import 'package:my_wallet/core/services/message_service.dart';
import 'package:my_wallet/core/services/wallet_cache_service.dart';
import 'package:my_wallet/core/services/wallet_data_sync_service.dart';
import 'package:my_wallet/core/utils/money_formatter.dart';
import 'package:my_wallet/core/widgets/app_back_button.dart';
import 'package:my_wallet/features/wallet/data/models/credit_card_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/account_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/bank_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/credit_card_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/add_account_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/bank_picker_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/home_tab.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:my_wallet/core/extensions/context_extensions.dart';

class _AsciiNumericInputFormatter extends TextInputFormatter {
  final bool allowDecimals;
  const _AsciiNumericInputFormatter({this.allowDecimals = false});

  static const _arabic = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  static const _persian = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final buf = StringBuffer();
    var hasDot = false;
    for (final rune in newValue.text.runes) {
      var ch = String.fromCharCode(rune);
      final arIdx = _arabic.indexOf(ch);
      if (arIdx >= 0) ch = '$arIdx';
      final faIdx = _persian.indexOf(ch);
      if (faIdx >= 0) ch = '$faIdx';
      if (ch == '\u066B') ch = '.';

      final code = ch.codeUnitAt(0);
      if (code >= 48 && code <= 57) {
        buf.write(ch);
      } else if (allowDecimals && ch == '.' && !hasDot) {
        hasDot = true;
        buf.write('.');
      }
    }
    final filtered = buf.toString();
    return TextEditingValue(
      text: filtered,
      selection: TextSelection.collapsed(offset: filtered.length),
    );
  }
}

void _disposeControllersAfterTransition(
  List<TextEditingController> controllers,
) {
  Future<void>.delayed(const Duration(milliseconds: 500), () {
    for (final c in controllers) {
      c.dispose();
    }
  });
}

class CreditCardDetailsModal {
  static Future<void> show(
    BuildContext context, {
    required AccountItem cardAccount,
    required List<AccountItem> availableSpendableAccounts,
    CreditCardRepository? repository,
    VoidCallback? onUpdated,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final repo = repository ?? CreditCardRepository();
    if (Platform.isIOS) {
      return GlassModalSheet.show<void>(
        context: context,
        useRootNavigator: true,
        platformViewBackdrop: false,
        halfSize: 0.68,
        fullSize: 0.93,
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
        settings: LiquidGlassSettings(
          thickness: 0,
          blur: 0,
          glassColor: isDark
              ? const Color(0xFF16161A)
              : const Color(0xFFF7F8F8),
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
            child: _CreditCardDetailsSheet(
              cardAccount: cardAccount,
              availableSpendableAccounts: availableSpendableAccounts,
              repository: repo,
              onUpdated: onUpdated,
            ),
          ),
        ),
      );
    }

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: isDark
          ? const Color(0xFF16161A)
          : const Color(0xFFF7F8F8),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _CreditCardDetailsSheet(
        cardAccount: cardAccount,
        availableSpendableAccounts: availableSpendableAccounts,
        repository: repo,
        onUpdated: onUpdated,
      ),
    );
  }

  static Future<T?> _showStackedSheet<T>({
    required BuildContext context,
    required Widget Function(BuildContext sheetCtx) builder,
    double halfSize = 0.66,
    double fullSize = 0.89,
    GlassSheetState initialState = GlassSheetState.half,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isIOS = Platform.isIOS;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    if (isIOS) {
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
        settings: LiquidGlassSettings(
          thickness: 0,
          blur: 0,
          glassColor: isDark
              ? const Color(0xFF16161A)
              : const Color(0xFFF7F8F8),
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
              style: Theme.of(
                sheetCtx,
              ).textTheme.bodyMedium!.copyWith(decoration: TextDecoration.none),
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
      backgroundColor: isDark
          ? const Color(0xFF16161A)
          : const Color(0xFFF7F8F8),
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

  static Widget _buildSheetShell({
    required BuildContext sheetCtx,
    required String title,
    String? subtitle,
    required Widget body,
    String? primaryLabel,
    bool submitting = false,
    VoidCallback? onPrimary,
    Key? primaryKey,
    VoidCallback? onSecondary,
    String? secondaryLabel,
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
              if (isIOS)
                GlassButton(
                  key: const ValueKey('cc_sheet_close_btn'),
                  width: 36,
                  height: 36,
                  shape: const LiquidOval(),
                  useOwnLayer: true,
                  quality: GlassQuality.premium,
                  settings: isDark
                      ? LiquidGlassSettings.ios27Dark
                      : LiquidGlassSettings.ios27Light,
                  onTap: () {
                    if (!submitting) Navigator.pop(sheetCtx);
                  },
                  icon: Icon(
                    CupertinoIcons.xmark,
                    size: 17,
                    color: isDark ? Colors.white : const Color(0xFF09090B),
                  ),
                )
              else
                IconButton(
                  key: const ValueKey('cc_sheet_close_btn'),
                  onPressed: submitting ? null : () => Navigator.pop(sheetCtx),
                  icon: Icon(
                    Icons.close_rounded,
                    color: isDark ? Colors.white : Colors.black,
                  ),
                ),
            ],
          ),
          if (subtitle != null && subtitle.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(subtitle, style: TextStyle(fontSize: 13, color: mutedColor)),
          ],
          const SizedBox(height: 16),
          if (wrapInCard)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(20),
                border: (isIOS && MediaQuery.highContrastOf(sheetCtx))
                  ? Border.all(color: borderColor)
                  : null,
              ),
              child: body,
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
                          backgroundColor: isDark ? Colors.white : Colors.black,
                          foregroundColor: isDark ? Colors.black : Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                        child: submitting
                            ? const CupertinoActivityIndicator()
                            : Text(
                                primaryLabel,
                                style: const TextStyle(
                                  fontSize: 15,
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
                    backgroundColor: isDark ? Colors.white : Colors.black,
                    foregroundColor: isDark ? Colors.black : Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  child: submitting
                      ? const CupertinoActivityIndicator()
                      : Text(
                          primaryLabel,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  static ({DateTime closingDate, DateTime dueDate}) _computeInitialOpeningDates(
    int? billingDay,
    int? dueDay,
  ) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final bDay = (billingDay ?? 25).clamp(1, 31);
    final dDay = (dueDay ?? 15).clamp(1, 31);

    DateTime clampDay(int year, int month, int day) {
      final lastDay = DateTime(year, month + 1, 0).day;
      return DateTime(year, month, day.clamp(1, lastDay));
    }

    var closing = clampDay(today.year, today.month, bDay);
    if (closing.isAfter(today)) {
      final prevMonth = DateTime(today.year, today.month - 1, 1);
      closing = clampDay(prevMonth.year, prevMonth.month, bDay);
    }

    var due = clampDay(closing.year, closing.month, dDay);
    if (due.isBefore(closing)) {
      final nextMonth = DateTime(closing.year, closing.month + 1, 1);
      due = clampDay(nextMonth.year, nextMonth.month, dDay);
    }
    return (closingDate: closing, dueDate: due);
  }

  static EgyptianBank? _resolveBank(AccountItem acc) {
    final allBanks = [
      ...BankRepository().cachedBanks,
      ...kAllEgyptianBanks,
    ];
    final queries = <String>[
      if (acc.provider != null && acc.provider!.trim().isNotEmpty)
        acc.provider!.trim().toLowerCase(),
      if (acc.bankName != null && acc.bankName!.trim().isNotEmpty)
        acc.bankName!.trim().toLowerCase(),
      if (acc.name.trim().isNotEmpty) acc.name.trim().toLowerCase(),
    ];

    for (final q in queries) {
      for (final b in allBanks) {
        final id = b.id.trim().toLowerCase();
        final shortName = b.shortName.trim().toLowerCase();
        final nameEn = b.nameEn.trim().toLowerCase();
        final nameAr = b.nameAr.trim().toLowerCase();
        final cleanEn = b.cleanName(false).trim().toLowerCase();
        final cleanAr = b.cleanName(true).trim().toLowerCase();
        if ((id.isNotEmpty && id == q) ||
            (shortName.isNotEmpty && shortName == q) ||
            (nameEn.isNotEmpty && nameEn == q) ||
            (nameAr.isNotEmpty && nameAr == q) ||
            (cleanEn.isNotEmpty && cleanEn == q) ||
            (cleanAr.isNotEmpty && cleanAr == q)) {
          return b;
        }
      }
      // Safe partial match fallback (e.g. "CIB Credit Card" or "Al Rajhi")
      for (final b in allBanks) {
        final shortName = b.shortName.trim().toLowerCase();
        final cleanEn = b.cleanName(false).trim().toLowerCase();
        final cleanAr = b.cleanName(true).trim().toLowerCase();
        if ((shortName.length >= 2 && q.contains(shortName)) ||
            (cleanEn.length >= 3 &&
                (q.contains(cleanEn) || cleanEn.contains(q))) ||
            (cleanAr.length >= 3 &&
                (q.contains(cleanAr) || cleanAr.contains(q)))) {
          return b;
        }
      }
    }
    return null;
  }

  static Widget _buildBankAvatar({
    required AccountItem account,
    required double size,
    required double radius,
    required bool isIOS,
    required bool isDark,
    required Color fallbackBg,
    Color? fallbackBorderColor,
  }) {
    final bank = _resolveBank(account);
    final fallbackIcon = Icon(
      isIOS ? CupertinoIcons.creditcard_fill : Icons.credit_card_rounded,
      size: size * 0.48,
      color: isDark ? Colors.white : Colors.black,
    );
    final logoUrl = bank?.effectiveLogoUrl.trim() ?? '';
    final logoAsset = bank?.logoAsset.trim() ?? '';

    Widget content = fallbackIcon;
    if (bank != null) {
      final assetFallback = logoAsset.isNotEmpty
          ? Image.asset(
              logoAsset,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => fallbackIcon,
            )
          : fallbackIcon;
      content = logoUrl.isNotEmpty
          ? Image.network(
              logoUrl,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => assetFallback,
            )
          : assetFallback;
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bank != null ? Colors.transparent : fallbackBg,
        borderRadius: BorderRadius.circular(radius),
        border: (bank == null && fallbackBorderColor != null)
            ? Border.all(color: fallbackBorderColor)
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: content,
    );
  }

  static Future<void> showSplitExistingBalanceSheet(
    BuildContext context, {
    required AccountItem cardAccount,
    CreditCardRepository? repository,
    VoidCallback? onCompleted,
    bool isOpeningFlow = false,
    Future<AccountItem> Function(AccountItem draft)? onEnsureCardCreated,
    Future<void> Function(AccountItem partialCard)? onAbandonPartialCard,
    Future<void> Function(AccountItem partialCard, Object error)?
    onPartialCardCleanupFailed,
    void Function(AccountItem finalCard)? onCompletedWithCard,
  }) async {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final repo = repository ?? CreditCardRepository();
    final stmtCtrl = TextEditingController();
    final initialDates = _computeInitialOpeningDates(
      cardAccount.billingDay,
      cardAccount.dueDay,
    );
    DateTime closingDate = initialDates.closingDate;
    DateTime dueDate = initialDates.dueDate;
    bool previousStatementPaid = false;
    bool hasInstallments = false;

    final List<
      ({
        TextEditingController titleCtrl,
        TextEditingController totalCtrl,
        TextEditingController monthsCtrl,
      })
    >
    installmentDrafts = [
      (
        titleCtrl: TextEditingController(),
        totalCtrl: TextEditingController(),
        monthsCtrl: TextEditingController(text: '6'),
      ),
    ];

    bool saving = false;
    bool completed = false;
    AccountItem? persistedCard;
    String? errorMsg;

    await _showStackedSheet<void>(
      context: context,
      halfSize: 0.62,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final isIOS = Platform.isIOS;
          final cardColor = isDark ? const Color(0xFF1F1F23) : Colors.white;
          final borderColor = isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.05);
          final mutedColor = isDark
              ? Colors.grey[400]!
              : const Color(0xFF8E8E93);
          final fill = isDark
              ? const Color(0xFF2C2C2E)
              : const Color(0xFFF2F2F7);
          final fmt = NumberFormat('#,##0.##', 'en_US');
          final dateFmt = DateFormat('d MMM yyyy', context.l10n.enUs);

          final parsedStmt =
              double.tryParse(stmtCtrl.text.trim().replaceAll(',', '')) ?? 0.0;
          final unpaidStmt = (!previousStatementPaid && parsedStmt > 0)
              ? parsedStmt
              : 0.0;

          double parsedInstTotal = 0.0;
          if (hasInstallments) {
            for (final d in installmentDrafts) {
              final amt =
                  double.tryParse(
                    d.totalCtrl.text.trim().replaceAll(',', ''),
                  ) ??
                  0.0;
              if (amt > 0) parsedInstTotal += amt;
            }
          }

          final totalAllocated = unpaidStmt + parsedInstTotal;
          final isOverDebt = totalAllocated > cardAccount.balance + 0.009;
          final remainingGeneral = (cardAccount.balance - totalAllocated).clamp(
            0.0,
            double.infinity,
          );

          Widget staticLabeledInput({
            required String label,
            required TextEditingController controller,
            Key? fieldKey,
            TextInputType? keyboardType,
            List<TextInputFormatter>? inputFormatters,
            String? suffixText,
            String? hintText,
          }) {
            return Column(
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
                const SizedBox(height: 5),
                Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: fill,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: fieldKey,
                          controller: controller,
                          keyboardType: keyboardType,
                          inputFormatters: inputFormatters,
                          textDirection: keyboardType != null
                              ? ui.TextDirection.ltr
                              : null,
                          textAlign: keyboardType != null
                              ? (isAr ? TextAlign.right : TextAlign.left)
                              : TextAlign.start,
                          onChanged: (_) => setModalState(() {
                            errorMsg = null;
                          }),
                          style: TextStyle(
                            fontSize: 14,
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
                              color: mutedColor.withValues(alpha: 0.7),
                            ),
                          ),
                        ),
                      ),
                      if (suffixText != null && suffixText.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        Text(
                          suffixText,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: mutedColor,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            );
          }

          Widget buildSegmentedYesNo({
            required bool value,
            required String yesLabel,
            required String noLabel,
            required ValueChanged<bool> onChanged,
            required Key yesKey,
            required Key noKey,
          }) {
            return Row(
              children: [
                Expanded(
                  child: InkWell(
                    key: yesKey,
                    borderRadius: BorderRadius.circular(12),
                    onTap: saving ? null : () => onChanged(true),
                    child: Container(
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: value
                            ? (isDark ? Colors.white : const Color(0xFF09090B))
                            : fill,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        yesLabel,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: value
                              ? (isDark ? Colors.black : Colors.white)
                              : (isDark ? Colors.white70 : Colors.black87),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: InkWell(
                    key: noKey,
                    borderRadius: BorderRadius.circular(12),
                    onTap: saving ? null : () => onChanged(false),
                    child: Container(
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: !value
                            ? (isDark ? Colors.white : const Color(0xFF09090B))
                            : fill,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        noLabel,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: !value
                              ? (isDark ? Colors.black : Colors.white)
                              : (isDark ? Colors.white70 : Colors.black87),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          }

          Future<void> pickOpeningDate({required bool isClosing}) async {
            final initial = isClosing ? closingDate : dueDate;
            final picked = await showDatePicker(
              context: sheetCtx,
              initialDate: initial,
              firstDate: DateTime(2020),
              lastDate: DateTime.now().add(const Duration(days: 365)),
            );
            if (picked == null) return;
            setModalState(() {
              errorMsg = null;
              if (isClosing) {
                closingDate = picked;
                if (dueDate.isBefore(closingDate)) {
                  dueDate = closingDate.add(const Duration(days: 20));
                }
              } else {
                dueDate = picked;
              }
            });
          }

          Future<void> handleSkip() async {
            if (saving) return;
            setModalState(() {
              saving = true;
              errorMsg = null;
            });
            try {
              var activeCard = persistedCard ?? cardAccount;
              if (persistedCard == null && onEnsureCardCreated != null) {
                activeCard = await onEnsureCardCreated(cardAccount);
                persistedCard = activeCard;
              }
              completed = true;
              if (sheetCtx.mounted) {
                Navigator.pop(sheetCtx);
              }
              onCompletedWithCard?.call(activeCard);
              onCompleted?.call();
            } catch (e) {
              if (sheetCtx.mounted) {
                setModalState(() {
                  saving = false;
                  errorMsg = e.toString().replaceFirst('Exception: ', '');
                });
              }
            }
          }

          Future<void> handleSave() async {
            if (saving) return;
            final rawStmtText = stmtCtrl.text.trim();
            final stmtAmt = MoneyFormatter.parse(rawStmtText);
            if (rawStmtText.isNotEmpty && (stmtAmt == null || stmtAmt < 0)) {
              setModalState(() {
                errorMsg = context.l10n.enterAValidStatementBillAmount;
              });
              return;
            }
            if ((stmtAmt ?? 0) > 0 && dueDate.isBefore(closingDate)) {
              setModalState(() {
                errorMsg = context.l10n.dueDateCannotBeEarlierThan;
              });
              return;
            }

            final plansPayload = <Map<String, dynamic>>[];
            if (hasInstallments) {
              for (final d in installmentDrafts) {
                final title = d.titleCtrl.text.trim();
                final total = MoneyFormatter.parse(d.totalCtrl.text) ?? 0.0;
                final months = int.tryParse(d.monthsCtrl.text.trim()) ?? 0;
                if (title.isEmpty && total <= 0) {
                  continue;
                }
                if (title.isEmpty) {
                  setModalState(() {
                    errorMsg = context.l10n.enterATitleForTheExisting;
                  });
                  return;
                }
                if (total <= 0) {
                  setModalState(() {
                    errorMsg = isAr
                        ? 'أدخل مبلغًا أكبر من صفر للقسط "$title".'
                        : 'Enter an amount greater than zero for "$title".';
                  });
                  return;
                }
                if (months < 1) {
                  setModalState(() {
                    errorMsg = context.l10n.installmentMonthsMustBeAtLeast;
                  });
                  return;
                }
                plansPayload.add({
                  'title': title,
                  'totalAmount': total,
                  'installmentCount': months.clamp(1, 120),
                  'startDate': DateTime.now().toUtc().toIso8601String(),
                  'mode': 'already_included',
                });
              }
            }

            if (isOverDebt) {
              setModalState(() {
                errorMsg = isAr
                    ? 'مجموع الفاتورة غير المدفوعة والأقساط (${fmt.format(totalAllocated)} ${cardAccount.currency}) يتجاوز الدين الحالي (${fmt.format(cardAccount.balance)} ${cardAccount.currency}).'
                    : 'Unpaid bill and installments (${fmt.format(totalAllocated)} ${cardAccount.currency}) exceed current card debt (${fmt.format(cardAccount.balance)} ${cardAccount.currency}).';
              });
              return;
            }

            setModalState(() {
              saving = true;
              errorMsg = null;
            });
            try {
              var activeCard = persistedCard ?? cardAccount;
              if (persistedCard == null && onEnsureCardCreated != null) {
                activeCard = await onEnsureCardCreated(cardAccount);
                persistedCard = activeCard;
              }

              final hasBill = stmtAmt != null && stmtAmt > 0;
              if (hasBill || plansPayload.isNotEmpty) {
                await repo.splitExistingBalance(
                  accountId: activeCard.id,
                  previousStatementAmount: hasBill ? stmtAmt : null,
                  previousStatementPaid: hasBill
                      ? previousStatementPaid
                      : false,
                  closingDate: hasBill ? closingDate : null,
                  dueDate: hasBill ? dueDate : null,
                  installmentPlans: plansPayload.isNotEmpty
                      ? plansPayload
                      : null,
                );
              }

              completed = true;
              if (sheetCtx.mounted) {
                Navigator.pop(sheetCtx);
              }
              onCompletedWithCard?.call(activeCard);
              onCompleted?.call();
            } catch (e) {
              if (sheetCtx.mounted) {
                setModalState(() {
                  saving = false;
                  errorMsg = e.toString().replaceFirst('Exception: ', '');
                });
              }
            }
          }

          return SafeArea(
            top: false,
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                20,
                isIOS ? 12 : 16,
                20,
                20 + MediaQuery.viewInsetsOf(sheetCtx).bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Close button aligned at top-end
                  Stack(
                    alignment: Alignment.topCenter,
                    children: [
                      Column(
                        children: [
                          const SizedBox(height: 8),
                          _buildBankAvatar(
                            account: cardAccount,
                            size: 64,
                            radius: 18,
                            isIOS: isIOS,
                            isDark: isDark,
                            fallbackBg: isDark
                                ? Colors.white.withValues(alpha: 0.10)
                                : Colors.black.withValues(alpha: 0.06),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            isOpeningFlow
                                ? (context.l10n.creditCardOpening)
                                : (context.l10n.splitYourExistingCardBalance),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                              color: isDark ? Colors.white : Colors.black,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isAr
                                ? 'الرصيد الحالي: ${fmt.format(cardAccount.balance)} ${cardAccount.currency}'
                                : 'Current balance: ${fmt.format(cardAccount.balance)} ${cardAccount.currency}',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                              color: mutedColor,
                            ),
                          ),
                        ],
                      ),
                      PositionedDirectional(
                        top: 0,
                        end: 0,
                        child: isIOS
                            ? GlassButton(
                                key: const ValueKey('cc_sheet_close_btn'),
                                width: 36,
                                height: 36,
                                shape: const LiquidOval(),
                                useOwnLayer: true,
                                quality: GlassQuality.premium,
                                settings: isDark
                                    ? LiquidGlassSettings.ios27Dark
                                    : LiquidGlassSettings.ios27Light,
                                onTap: () {
                                  if (saving) return;
                                  if (isOpeningFlow && persistedCard == null) {
                                    unawaited(handleSkip());
                                  } else {
                                    Navigator.pop(sheetCtx);
                                  }
                                },
                                icon: Icon(
                                  CupertinoIcons.xmark,
                                  size: 17,
                                  color: isDark
                                      ? Colors.white
                                      : const Color(0xFF09090B),
                                ),
                              )
                            : IconButton(
                                key: const ValueKey('cc_sheet_close_btn'),
                                onPressed: saving
                                    ? null
                                    : () {
                                        if (isOpeningFlow &&
                                            persistedCard == null) {
                                          unawaited(handleSkip());
                                        } else {
                                          Navigator.pop(sheetCtx);
                                        }
                                      },
                                icon: Icon(
                                  Icons.close_rounded,
                                  color: isDark ? Colors.white : Colors.black,
                                ),
                              ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  if (errorMsg != null) ...[
                    Container(
                      key: const ValueKey('cc_opening_error_banner'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: const Color(0xFFEF4444).withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        errorMsg!,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFEF4444),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // 1. Centered Large Amount Input Card + Live Unallocated Pill
                  Container(
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(22),
                      border: (isIOS && MediaQuery.highContrastOf(context))
                          ? Border.all(color: borderColor)
                          : null,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          context.l10n.lastStatementBillOptional.toUpperCase(),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: isAr ? 0 : 0.6,
                            color: mutedColor,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            IntrinsicWidth(
                              child: TextField(
                                key: const ValueKey('cc_opening_bill_input'),
                                controller: stmtCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                inputFormatters: const [MoneyInputFormatter()],
                                textDirection: ui.TextDirection.ltr,
                                textAlign: TextAlign.center,
                                onChanged: (_) => setModalState(() {
                                  errorMsg = null;
                                }),
                                style: TextStyle(
                                  fontSize: 34,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.8,
                                  color: isDark ? Colors.white : Colors.black,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                                decoration: InputDecoration(
                                  isDense: true,
                                  filled: false,
                                  fillColor: Colors.transparent,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  hintText: '0.00',
                                  hintStyle: TextStyle(
                                    fontSize: 34,
                                    fontWeight: FontWeight.w800,
                                    color: mutedColor.withValues(alpha: 0.45),
                                  ),
                                  contentPadding: EdgeInsets.zero,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              cardAccount.currency,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: mutedColor,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  (isOverDebt
                                          ? const Color(0xFFEF4444)
                                          : const Color(0xFF16A34A))
                                      .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              isOverDebt
                                  ? (isAr
                                        ? 'يتجاوز الدين بـ ${fmt.format(totalAllocated - cardAccount.balance)} ${cardAccount.currency}'
                                        : 'Exceeds debt by ${fmt.format(totalAllocated - cardAccount.balance)} ${cardAccount.currency}')
                                  : (isAr
                                        ? '${fmt.format(remainingGeneral)} ${cardAccount.currency} غير موزّعة'
                                        : '${fmt.format(remainingGeneral)} ${cardAccount.currency} remains unallocated'),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: isOverDebt
                                    ? const Color(0xFFEF4444)
                                    : (isDark
                                          ? const Color(0xFF4ADE80)
                                          : const Color(0xFF16A34A)),
                              ),
                            ),
                          ),
                        ),
                        if (parsedStmt > 0) ...[
                          const SizedBox(height: 16),
                          Divider(
                            height: 0.5,
                            thickness: 0.5,
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.08)
                                : Colors.black.withValues(alpha: 0.08),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            context.l10n.wasThisBillAlreadyPaid,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: mutedColor,
                            ),
                          ),
                          const SizedBox(height: 8),
                          buildSegmentedYesNo(
                            value: previousStatementPaid,
                            yesLabel: context.l10n.yesPaid,
                            noLabel: context.l10n.noUnpaid,
                            yesKey: const ValueKey('cc_opening_paid_yes'),
                            noKey: const ValueKey('cc_opening_paid_no'),
                            onChanged: (v) => setModalState(() {
                              previousStatementPaid = v;
                              errorMsg = null;
                            }),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: InkWell(
                                  key: const ValueKey('cc_opening_closed_on'),
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: saving
                                      ? null
                                      : () => pickOpeningDate(isClosing: true),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: fill,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          context.l10n.closedOn,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: mutedColor,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          dateFmt.format(closingDate),
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: isDark
                                                ? Colors.white
                                                : Colors.black,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                            Expanded(
                              child: InkWell(
                                key: const ValueKey('cc_opening_due_on'),
                                borderRadius: BorderRadius.circular(12),
                                onTap: saving
                                    ? null
                                    : () => pickOpeningDate(isClosing: false),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: fill,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        context.l10n.dueOn,
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: mutedColor,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        dateFmt.format(dueDate),
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: isDark
                                              ? Colors.white
                                              : Colors.black,
                                        ),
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
                const SizedBox(height: 12),

                // 2. Existing Installments Section
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(20),
                    border: (isIOS && MediaQuery.highContrastOf(context))
                  ? Border.all(color: borderColor)
                  : null,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              context.l10n.doYouHaveExistingInstallments,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: isDark ? Colors.white : Colors.black,
                              ),
                            ),
                          ),
                          Switch.adaptive(
                            key: const ValueKey('cc_opening_inst_switch'),
                            value: hasInstallments,
                            onChanged: saving
                                ? null
                                : (v) => setModalState(() {
                                    hasInstallments = v;
                                    errorMsg = null;
                                  }),
                          ),
                        ],
                      ),
                      if (hasInstallments) ...[
                        const SizedBox(height: 10),
                        for (
                          int idx = 0;
                          idx < installmentDrafts.length;
                          idx++
                        ) ...[
                          if (idx > 0) ...[const Divider(height: 20)],
                          Row(
                            children: [
                              Expanded(
                                child: staticLabeledInput(
                                  fieldKey: ValueKey(
                                    'cc_opening_inst_title_$idx',
                                  ),
                                  label: context.l10n.installmentTitle,
                                  hintText: context.l10n.eGMacbookAirPhone,
                                  controller: installmentDrafts[idx].titleCtrl,
                                ),
                              ),
                              if (installmentDrafts.length > 1) ...[
                                const SizedBox(width: 8),
                                IconButton(
                                  onPressed: saving
                                      ? null
                                      : () => setModalState(() {
                                          installmentDrafts.removeAt(idx);
                                        }),
                                  icon: Icon(
                                    Icons.delete_outline_rounded,
                                    color: mutedColor,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: staticLabeledInput(
                                  fieldKey: ValueKey(
                                    'cc_opening_inst_total_$idx',
                                  ),
                                  label: context.l10n.amount2,
                                  hintText: '0.00',
                                  controller: installmentDrafts[idx].totalCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  inputFormatters: const [
                                    MoneyInputFormatter(),
                                  ],
                                  suffixText: cardAccount.currency,
                                ),
                              ),
                              const SizedBox(width: 10),
                              SizedBox(
                                width: 110,
                                child: staticLabeledInput(
                                  fieldKey: ValueKey(
                                    'cc_opening_inst_months_$idx',
                                  ),
                                  label: context.l10n.months2,
                                  hintText: '6',
                                  controller: installmentDrafts[idx].monthsCtrl,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                ),
                              ),
                            ],
                          ),
                          Builder(
                            builder: (_) {
                              final total =
                                  MoneyFormatter.parse(
                                    installmentDrafts[idx].totalCtrl.text,
                                  ) ??
                                  0.0;
                              final months =
                                  int.tryParse(
                                    installmentDrafts[idx].monthsCtrl.text
                                        .trim(),
                                  ) ??
                                  0;
                              if (total <= 0 || months <= 0) {
                                return const SizedBox.shrink();
                              }
                              final perMonth = total / months;
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  isAr
                                      ? 'القسط الشهري: ${fmt.format(perMonth)} ${cardAccount.currency} / شهر'
                                      : '${fmt.format(perMonth)} ${cardAccount.currency} per month',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: mutedColor,
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                        const SizedBox(height: 10),
                        Align(
                          alignment: isAr
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: TextButton.icon(
                            key: const ValueKey('cc_opening_add_inst_btn'),
                            onPressed: saving
                                ? null
                                : () => setModalState(() {
                                    installmentDrafts.add((
                                      titleCtrl: TextEditingController(),
                                      totalCtrl: TextEditingController(),
                                      monthsCtrl: TextEditingController(
                                        text: '6',
                                      ),
                                    ));
                                  }),
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: Text(
                              context.l10n.addInstallment,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                  const SizedBox(height: 18),

                  // 3. Full-width Save & Continue + Skip for now text button
                  SizedBox(
                    height: 52,
                    child: FilledButton(
                      key: const ValueKey('cc_opening_save_btn'),
                      onPressed: saving ? null : handleSave,
                      style: FilledButton.styleFrom(
                        backgroundColor: isDark ? Colors.white : Colors.black,
                        foregroundColor: isDark ? Colors.black : Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(26),
                        ),
                      ),
                      child: saving
                          ? const CupertinoActivityIndicator()
                          : Text(
                              errorMsg != null
                                  ? (context.l10n.retry)
                                  : (isOpeningFlow
                                        ? (context.l10n.saveContinue)
                                        : (context.l10n.saveSplit)),
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: TextButton(
                      key: const ValueKey('cc_opening_skip_btn'),
                      onPressed: saving ? null : handleSkip,
                      style: TextButton.styleFrom(
                        foregroundColor: mutedColor,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 8,
                        ),
                      ),
                      child: Text(
                        context.l10n.skipForNow,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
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

    try {
      if (!completed && persistedCard == null && isOpeningFlow) {
        var activeCard = cardAccount;
        if (onEnsureCardCreated != null) {
          activeCard = await onEnsureCardCreated(cardAccount);
          persistedCard = activeCard;
        }
        completed = true;
        onCompletedWithCard?.call(activeCard);
        onCompleted?.call();
      } else if (!completed &&
          persistedCard != null &&
          onAbandonPartialCard != null) {
        try {
          await onAbandonPartialCard(persistedCard!);
        } catch (error) {
          if (onPartialCardCleanupFailed == null) rethrow;
          await onPartialCardCleanupFailed(persistedCard!, error);
        }
      }
    } finally {
      _disposeControllersAfterTransition([
        stmtCtrl,
        for (final d in installmentDrafts) ...[
          d.titleCtrl,
          d.totalCtrl,
          d.monthsCtrl,
        ],
      ]);
    }
  }

  static Future<({bool picked, AccountItem? account})?> showAccountPickerSheet({
    required BuildContext hostContext,
    required List<AccountItem> wallets,
    required int? selectedAccountId,
    required bool isAr,
    String? title,
    String? subtitle,
    bool includeNoneOption = false,
  }) {
    final isDark = Theme.of(hostContext).brightness == Brightness.dark;
    final isIOS = Platform.isIOS;
    final cardColor = isDark ? const Color(0xFF1F1F23) : Colors.white;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.05);
    final mutedColor = isDark ? Colors.grey[400]! : const Color(0xFF8E8E93);
    final dividerColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.08);
    final fmt = NumberFormat('#,##0.##', 'en_US');

    Widget accountOption({
      required IconData icon,
      required String name,
      String? sub,
      required bool selected,
      required VoidCallback onTap,
    }) {
      return InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF2C2C2E)
                      : const Color(0xFFF2F2F7),
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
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
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: isDark ? Colors.white : Colors.black,
                      ),
                    ),
                    if (sub != null && sub.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: mutedColor,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 23,
                height: 23,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected
                      ? (isDark ? Colors.white : Colors.black)
                      : Colors.transparent,
                  border: Border.all(
                    color: selected
                        ? (isDark ? Colors.white : Colors.black)
                        : mutedColor.withValues(alpha: 0.35),
                    width: 1.6,
                  ),
                ),
                child: selected
                    ? Icon(
                        Icons.check_rounded,
                        size: 16,
                        color: isDark ? Colors.black : Colors.white,
                      )
                    : null,
              ),
            ],
          ),
        ),
      );
    }

    final effectiveSelectedId =
        (selectedAccountId != null &&
            wallets.any((w) => w.id == selectedAccountId.toString()))
        ? selectedAccountId
        : null;

    return _showStackedSheet<({bool picked, AccountItem? account})>(
      context: hostContext,
      halfSize: 0.58,
      builder: (pickCtx) => _buildSheetShell(
        sheetCtx: pickCtx,
        title: title ?? (pickCtx.l10n.selectAccount2),
        subtitle: subtitle,
        wrapInCard: false,
        body: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(20),
            border: isIOS ? Border.all(color: borderColor) : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (includeNoneOption) ...[
                accountOption(
                  icon: isIOS ? CupertinoIcons.nosign : Icons.block_rounded,
                  name: pickCtx.l10n.noAccountLabel,
                  selected: effectiveSelectedId == null,
                  onTap: () =>
                      Navigator.pop(pickCtx, (picked: true, account: null)),
                ),
                if (wallets.isNotEmpty) Divider(height: isIOS ? 0.5 : 1, thickness: isIOS ? 0.5 : null, color: dividerColor),
              ],
              for (int i = 0; i < wallets.length; i++) ...[
                if (i > 0) Divider(height: isIOS ? 0.5 : 1, thickness: isIOS ? 0.5 : null, color: dividerColor),
                accountOption(
                  icon: wallets[i].icon,
                  name: wallets[i].name,
                  sub:
                      '${fmt.format(wallets[i].balance)} ${wallets[i].currency}',
                  selected:
                      effectiveSelectedId != null &&
                      wallets[i].id == effectiveSelectedId.toString(),
                  onTap: () => Navigator.pop(pickCtx, (
                    picked: true,
                    account: wallets[i],
                  )),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CreditCardDetailsSheet extends StatefulWidget {
  final AccountItem cardAccount;
  final List<AccountItem> availableSpendableAccounts;
  final CreditCardRepository repository;
  final VoidCallback? onUpdated;

  const _CreditCardDetailsSheet({
    required this.cardAccount,
    required this.availableSpendableAccounts,
    required this.repository,
    this.onUpdated,
  });

  @override
  State<_CreditCardDetailsSheet> createState() =>
      _CreditCardDetailsSheetState();
}

class _CreditCardDetailsSheetState extends State<_CreditCardDetailsSheet> {
  late AccountItem _account = widget.cardAccount;
  CreditCardDetailsModel? _details;
  bool _loading = true;
  String? _error;
  bool _isOffline = false;
  DateTime? _lastUpdatedAt;
  int _loadSeq = 0;
  String _activeUserScope = WalletCacheService.resolveCurrentUserScope();
  StreamSubscription<ResourceState<CreditCardDetailsModel>>? _swrSub;
  StreamSubscription<void>? _syncSub;

  late final TextEditingController _nameCtrl = TextEditingController(
    text: _account.name,
  );
  late final TextEditingController _limitCtrl = TextEditingController(
    text: (_account.creditLimit ?? 0) > 0
        ? _formatPlainNum(_account.creditLimit!)
        : '',
  );
  late final TextEditingController _dueDayCtrl = TextEditingController(
    text: _account.dueDay != null ? '${_account.dueDay}' : '',
  );
  late final TextEditingController _billDayCtrl = TextEditingController(
    text: _account.billingDay != null ? '${_account.billingDay}' : '',
  );
  late final TextEditingController _minPayCtrl = TextEditingController(
    text: _account.minPaymentPercentage != null
        ? _formatPlainNum(_account.minPaymentPercentage!)
        : '',
  );

  final FocusNode _nameFocus = FocusNode();
  final FocusNode _limitFocus = FocusNode();
  final FocusNode _dueDayFocus = FocusNode();
  final FocusNode _billDayFocus = FocusNode();
  final FocusNode _minPayFocus = FocusNode();
  bool _showingMinPayAlert = false;

  static String _formatPlainNum(double v) =>
      v % 1 == 0 ? v.toInt().toString() : v.toStringAsFixed(2);

  @override
  void initState() {
    super.initState();
    _syncSub = WalletDataSyncService.onDataChanged.listen((_) {
      if (mounted) _load(forceRefresh: true);
    });
    _nameFocus.addListener(() {
      if (!_nameFocus.hasFocus) _commitName();
    });
    _limitFocus.addListener(() {
      if (!_limitFocus.hasFocus && mounted) {
        _commitLimit(Localizations.localeOf(context).languageCode == 'ar');
      }
    });
    _dueDayFocus.addListener(() {
      if (!_dueDayFocus.hasFocus && mounted) {
        _commitDueDay(Localizations.localeOf(context).languageCode == 'ar');
      }
    });
    _billDayFocus.addListener(() {
      if (!_billDayFocus.hasFocus && mounted) {
        _commitBillDay(Localizations.localeOf(context).languageCode == 'ar');
      }
    });
    _minPayFocus.addListener(() {
      if (!_minPayFocus.hasFocus && mounted) {
        _commitMinPay(Localizations.localeOf(context).languageCode == 'ar');
      }
    });
    _load();
    unawaited(
      BankRepository().getBanks().then((_) {
        if (mounted) setState(() {});
      }),
    );
  }

  @override
  void dispose() {
    _swrSub?.cancel();
    _syncSub?.cancel();
    _nameCtrl.dispose();
    _limitCtrl.dispose();
    _dueDayCtrl.dispose();
    _billDayCtrl.dispose();
    _minPayCtrl.dispose();
    _nameFocus.dispose();
    _limitFocus.dispose();
    _dueDayFocus.dispose();
    _billDayFocus.dispose();
    _minPayFocus.dispose();
    super.dispose();
  }

  void _syncDetailControllers(CreditCardDetailsModel d) {
    if (!_nameFocus.hasFocus) _nameCtrl.text = _account.name;
    if (!_limitFocus.hasFocus) {
      final lim = _account.creditLimit ?? d.creditLimit;
      _limitCtrl.text = lim > 0 ? _formatPlainNum(lim) : '';
    }
    if (!_dueDayFocus.hasFocus) {
      final due = _account.dueDay ?? d.dueDay;
      _dueDayCtrl.text = due != null ? '$due' : '';
    }
    if (!_billDayFocus.hasFocus) {
      final bill = _account.billingDay ?? d.billingDay;
      _billDayCtrl.text = bill != null ? '$bill' : '';
    }
    if (!_minPayFocus.hasFocus) {
      final minPay = _account.minPaymentPercentage ?? d.minPaymentPercentage;
      _minPayCtrl.text = minPay != null ? _formatPlainNum(minPay) : '';
    }
  }

  Future<void> _load({bool forceRefresh = false}) async {
    final currentScope = WalletCacheService.resolveCurrentUserScope();
    if (currentScope != _activeUserScope) {
      _activeUserScope = currentScope;
      _details = null;
      _lastUpdatedAt = null;
      _isOffline = false;
    }

    unawaited(_swrSub?.cancel());
    final seq = ++_loadSeq;
    final expectedAccountId = widget.cardAccount.id;

    if (!forceRefresh && _details == null) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    final completer = Completer<void>();
    _swrSub = widget.repository
        .loadDetailsSwr(
          expectedAccountId,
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
              final data = state.data!;
              _account = _account.copyWith(
                balance: data.creditUsed,
                creditLimit: data.creditLimit,
                dueDay: data.dueDay,
                clearDueDay: data.dueDay == null,
                billingDay: data.billingDay,
                clearBillingDay: data.billingDay == null,
                minPaymentPercentage: data.minPaymentPercentage,
                clearMinPaymentPercentage: data.minPaymentPercentage == null,
                defaultPaymentAccountId: data.defaultPaymentAccountId,
                clearDefaultPaymentAccountId:
                    data.defaultPaymentAccountId == null,
              );
              _syncDetailControllers(data);
              setState(() {
                _details = data;
                _loading = false;
                _error = null;
                _isOffline = state.isOffline;
                _lastUpdatedAt = state.updatedAt;
              });
            } else if (!state.isRefreshing) {
              final msg = (state.error?.toString() ?? '')
                  .replaceFirst('Exception: ', '');
              if (msg.toLowerCase().contains('not a credit card')) {
                _notifyParent();
                Navigator.of(context, rootNavigator: true).pop();
                if (!completer.isCompleted) completer.complete();
                return;
              }
              setState(() {
                _isOffline = state.isOffline;
                if (_details == null) {
                  _error = msg;
                }
                _loading = false;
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
                _error = e.toString().replaceFirst('Exception: ', '');
              }
              _loading = false;
            });
            if (!completer.isCompleted) completer.complete();
          },
          onDone: () {
            if (!completer.isCompleted) completer.complete();
          },
        );
    return completer.future;
  }

  void _notifyParent() {
    widget.onUpdated?.call();
  }

  Future<void> _persistAccountUpdate(AccountItem next) async {
    if (_isOffline) {
      MessageService.showError(
        context: context,
        message: context.l10n.cannotUpdateCreditCardWhileOffline,
      );
      return;
    }
    final prev = _account;
    setState(() => _account = next);
    try {
      final saved = await AccountRepository().updateAccount(next);
      if (!mounted) return;
      setState(() => _account = saved);
      await _load();
      _notifyParent();
    } catch (e) {
      if (!mounted) return;
      setState(() => _account = prev);
      MessageService.showError(
        context: context,
        message: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  Future<void> _commitName() async {
    final trimmed = _nameCtrl.text.trim();
    if (trimmed.isEmpty) {
      _nameCtrl.text = _account.name;
      return;
    }
    if (trimmed != _account.name) {
      await _persistAccountUpdate(_account.copyWith(name: trimmed));
    }
  }

  Future<void> _commitLimit(bool isAr) async {
    final raw = _limitCtrl.text.trim().replaceAll(',', '');
    if (raw.isEmpty) return;
    final parsed = double.tryParse(raw);
    if (parsed == null || parsed <= 0) {
      final cur = _account.creditLimit ?? _details?.creditLimit ?? 0;
      _limitCtrl.text = cur > 0 ? _formatPlainNum(cur) : '';
      if (mounted) {
        MessageService.showWarning(
          context: context,
          message: context.l10n.enterAValidCreditLimit,
        );
      }
      return;
    }
    if (parsed != (_account.creditLimit ?? _details?.creditLimit)) {
      await _persistAccountUpdate(_account.copyWith(creditLimit: parsed));
    }
  }

  Future<void> _commitDueDay(bool isAr) async {
    final raw = _dueDayCtrl.text.trim();
    if (raw.isEmpty) return;
    final parsed = int.tryParse(raw);
    if (parsed == null || parsed < 1 || parsed > 31) {
      final cur = _account.dueDay ?? _details?.dueDay;
      _dueDayCtrl.text = cur != null ? '$cur' : '';
      if (mounted) {
        MessageService.showWarning(
          context: context,
          message: context.l10n.enterADayBetween1And,
        );
      }
      return;
    }
    if (parsed != (_account.dueDay ?? _details?.dueDay)) {
      await _persistAccountUpdate(_account.copyWith(dueDay: parsed));
    }
  }

  Future<void> _commitBillDay(bool isAr) async {
    final raw = _billDayCtrl.text.trim();
    if (raw.isEmpty) return;
    final parsed = int.tryParse(raw);
    if (parsed == null || parsed < 1 || parsed > 31) {
      final cur = _account.billingDay ?? _details?.billingDay;
      _billDayCtrl.text = cur != null ? '$cur' : '';
      if (mounted) {
        MessageService.showWarning(
          context: context,
          message: context.l10n.enterADayBetween1And,
        );
      }
      return;
    }
    if (parsed != (_account.billingDay ?? _details?.billingDay)) {
      await _persistAccountUpdate(_account.copyWith(billingDay: parsed));
    }
  }

  static String _normalizeAsciiDigits(String input) {
    const arabic = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    const persian = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
    var out = input.replaceAll(',', '').replaceAll('\u066C', '').replaceAll('\u066B', '.');
    for (var i = 0; i < 10; i++) {
      out = out.replaceAll(arabic[i], '$i').replaceAll(persian[i], '$i');
    }
    return out.trim();
  }

  Future<void> _commitMinPay(bool isAr) async {
    final raw = _normalizeAsciiDigits(_minPayCtrl.text);
    if (raw.isEmpty) return;
    final parsed = double.tryParse(raw);
    if (parsed == null || parsed <= 0 || parsed > 100) {
      final cur = _account.minPaymentPercentage ?? _details?.minPaymentPercentage;
      _minPayCtrl.text = cur != null ? _formatPlainNum(cur) : '';
      if (!mounted || _showingMinPayAlert) return;
      _showingMinPayAlert = true;
      final title = context.l10n.invalidPercent;
      final msg = context.l10n.useAPercentAbove0And;
      try {
        if (Platform.isIOS) {
          await NeoAlertDialog.show(
            context: context,
            title: title,
            message: msg,
            isDark: Theme.of(context).brightness == Brightness.dark,
            actions: [
              NeoDialogAction(
                title: context.l10n.ok,
                role: NeoDialogActionRole.defaultAction,
                onPressed: () {},
              ),
            ],
          );
        } else {
          await showDialog<void>(
            context: context,
            builder: (dlgCtx) => Directionality(
              textDirection: isAr ? ui.TextDirection.rtl : ui.TextDirection.ltr,
              child: AlertDialog(
                title: Text(title),
                content: Text(msg),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dlgCtx),
                    child: Text(context.l10n.ok),
                  ),
                ],
              ),
            ),
          );
        }
      } finally {
        _showingMinPayAlert = false;
      }
      return;
    }
    if (parsed !=
        (_account.minPaymentPercentage ?? _details?.minPaymentPercentage)) {
      await _persistAccountUpdate(
        _account.copyWith(minPaymentPercentage: parsed),
      );
    }
  }

  Future<void> _selectAccountType(bool isAr) async {
    String? selected;
    const otherTypes = ['bank', 'ewallet', 'cash'];
    String typeLabel(String t) {
      switch (t) {
        case 'bank':
          return context.l10n.bankAccount;
        case 'ewallet':
          return context.l10n.eWalletType;
        case 'cash':
        default:
          return context.l10n.cash4;
      }
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (Platform.isIOS) {
      final actions = otherTypes
          .map(
            (t) => NeoDialogAction(
              title: typeLabel(t),
              role: NeoDialogActionRole.standard,
              onPressed: () => selected = t,
            ),
          )
          .toList();
      actions.add(
        NeoDialogAction(
          title: context.l10n.cancel,
          role: NeoDialogActionRole.cancel,
          onPressed: () {},
        ),
      );
      await NeoAlertDialog.show(
        context: context,
        title: context.l10n.accountType,
        isDark: isDark,
        actions: actions,
      );
    } else {
      selected = await showDialog<String>(
        context: context,
        builder: (dlgCtx) => Directionality(
          textDirection: isAr ? ui.TextDirection.rtl : ui.TextDirection.ltr,
          child: SimpleDialog(
            title: Text(context.l10n.accountType),
            children: otherTypes
                .map(
                  (t) => SimpleDialogOption(
                    onPressed: () => Navigator.pop(dlgCtx, t),
                    child: Text(typeLabel(t)),
                  ),
                )
                .toList(),
          ),
        ),
      );
    }

    if (selected == null || !mounted) return;
    var next = _account.copyWith(
      type: selected,
      balance: _details?.creditUsed ?? _account.balance,
      clearProvider: true,
      clearBankName: true,
      clearAccountNumber: true,
      clearCardNumbers: true,
      clearNotificationMethod: true,
      clearCreditLimit: true,
      clearBillingDay: true,
      clearDueDay: true,
      clearMinPaymentPercentage: true,
      clearDefaultPaymentAccountId: true,
      receiveAtmWithdrawals: selected == 'cash',
      autoAddInstapayFee: false,
    );
    try {
      var saved = await AccountRepository().updateAccount(next);
      if (!mounted) return;
      _account = saved;
      if (selected == 'ewallet') {
        final pickedId = await _pickEWalletProvider(isAr);
        if (pickedId != null && mounted) {
          final prov = kEWalletProviders.firstWhere((w) => w.id == pickedId);
          saved = await AccountRepository().updateAccount(
            _account.copyWith(
              provider: pickedId,
              clearBankName: true,
              icon: prov.icon,
            ),
          );
          _account = saved;
        }
      } else if (selected == 'bank') {
        await _pickBank(isAr);
      }
      if (!mounted) return;
      _notifyParent();
      Navigator.of(context, rootNavigator: true).pop();
    } catch (e) {
      if (!mounted) return;
      MessageService.showError(
        context: context,
        message: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  Future<String?> _pickEWalletProvider(bool isAr) async {
    return CreditCardDetailsModal._showStackedSheet<String>(
      context: context,
      halfSize: 0.72,
      fullSize: 0.85,
      initialState: GlassSheetState.full,
      builder: (pickCtx) {
        final isDark = Theme.of(pickCtx).brightness == Brightness.dark;
        final isIOS = Platform.isIOS;
        final cardColor = isDark ? const Color(0xFF1F1F23) : Colors.white;
        final borderColor = isDark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.black.withValues(alpha: 0.05);
        final dividerColor = isDark
            ? Colors.white.withValues(alpha: 0.08)
            : const Color(0xFFF1F3F5);
        return CreditCardDetailsModal._buildSheetShell(
          sheetCtx: pickCtx,
          title: context.l10n.selectEWallet,
          wrapInCard: false,
          body: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(20),
              border: (isIOS && MediaQuery.highContrastOf(context))
                  ? Border.all(color: borderColor)
                  : null,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (int i = 0; i < kEWalletProviders.length; i++) ...[
                  if (i > 0) Divider(height: isIOS ? 0.5 : 1, thickness: isIOS ? 0.5 : null, color: dividerColor),
                  InkWell(
                    onTap: () => Navigator.pop(pickCtx, kEWalletProviders[i].id),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            kEWalletProviders[i].icon,
                            size: 20,
                            color: isDark ? Colors.white : Colors.black,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              isAr
                                  ? kEWalletProviders[i].titleAr
                                  : kEWalletProviders[i].titleEn,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: isDark ? Colors.white : Colors.black,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _pickBank(bool isAr) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final String? bankLabel;
    if (Platform.isIOS) {
      bankLabel = await GlassModalSheet.show<String>(
        context: context,
        useRootNavigator: true,
        platformViewBackdrop: false,
        halfSize: 0.85,
        fullSize: 0.85,
        initialState: GlassSheetState.full,
        detents: const {GlassSheetDetent.large},
        topBorderRadius: 38,
        fullTopBorderRadius: 36,
        bottomBorderRadius: 0,
        fullBottomBorderRadius: 0,
        bottomMargin: 0,
        showDragIndicator: true,
        dragIndicatorColor: isDark
            ? Colors.white.withValues(alpha: 0.35)
            : const Color(0x33000000),
        expandedColor: const Color(0xFFF7F8F8),
        expandedDarkColor: const Color(0xFF16161A),
        quality: GlassQuality.minimal,
        settings: LiquidGlassSettings(
          thickness: 0,
          blur: 0,
          glassColor: isDark
              ? const Color(0xFF16161A)
              : const Color(0xFFF7F8F8),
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
              style: Theme.of(
                sheetCtx,
              ).textTheme.bodyMedium!.copyWith(decoration: TextDecoration.none),
              child: BankPickerScreen(
                initialBank: _account.bankName,
                isModal: true,
              ),
            ),
          ),
        ),
      );
    } else {
      bankLabel = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: isDark
            ? const Color(0xFF16161A)
            : const Color(0xFFF7F8F8),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        builder: (sheetCtx) => SizedBox(
          height: MediaQuery.sizeOf(sheetCtx).height * 0.85,
          child: Directionality(
            textDirection: isAr ? ui.TextDirection.rtl : ui.TextDirection.ltr,
            child: BankPickerScreen(
              initialBank: _account.bankName,
              isModal: true,
            ),
          ),
        ),
      );
    }
    if (bankLabel == null || !mounted) return;
    String? institutionId;
    final allBanks = [
      ...BankRepository().cachedBanks,
      ...kAllEgyptianBanks,
    ];
    for (final bank in allBanks) {
      if (bank.cleanName(true).toLowerCase() == bankLabel.toLowerCase() ||
          bank.cleanName(false).toLowerCase() == bankLabel.toLowerCase() ||
          bank.nameAr.toLowerCase() == bankLabel.toLowerCase() ||
          bank.nameEn.toLowerCase() == bankLabel.toLowerCase() ||
          bank.id.toLowerCase() == bankLabel.toLowerCase()) {
        institutionId = bank.id;
        break;
      }
    }
    await _persistAccountUpdate(
      _account.copyWith(
        bankName: bankLabel,
        provider: institutionId,
        clearProvider: institutionId == null,
      ),
    );
  }

  Future<void> _pickFundingSource(bool isAr, CreditCardDetailsModel d) async {
    final liquid = widget.availableSpendableAccounts
        .where((a) => !a.isAll && a.id != _account.id && a.isLiquidPaymentAccount)
        .toList();
    final res = await CreditCardDetailsModal.showAccountPickerSheet(
      hostContext: context,
      wallets: liquid,
      selectedAccountId: _account.defaultPaymentAccountId,
      isAr: isAr,
      title: context.l10n.fundingSourceLabel,
      subtitle: context.l10n.usualPaymentAccountHint,
      includeNoneOption: true,
    );
    if (res == null || !res.picked || !mounted) return;
    final pickedId =
        res.account != null ? int.tryParse(res.account!.id) : null;
    await _persistAccountUpdate(
      _account.copyWith(
        defaultPaymentAccountId: pickedId,
        clearDefaultPaymentAccountId: pickedId == null,
      ),
    );
  }

  Future<void> _editCardNumbers(bool isAr) async {
    final result = await CreditCardDetailsModal._showStackedSheet<List<String>>(
      context: context,
      halfSize: 0.85,
      fullSize: 0.85,
      initialState: GlassSheetState.full,
      builder: (_) => CardNumbersModalSheet(
        initialCards: _account.cardNumbers ?? const [],
        isDarkMode: Theme.of(context).brightness == Brightness.dark,
        isAr: isAr,
        isGlass: Platform.isIOS,
      ),
    );
    if (result == null || !mounted) return;
    final next = result.isEmpty
        ? _account.copyWith(clearCardNumbers: true)
        : _account.copyWith(cardNumbers: result);
    await _persistAccountUpdate(next);
  }

  Future<void> _editSmsPhrases(bool isAr) async {
    final result = await CreditCardDetailsModal._showStackedSheet<String>(
      context: context,
      halfSize: 0.72,
      fullSize: 0.72,
      initialState: GlassSheetState.full,
      builder: (_) => SmsPhrasesModalSheet(
        initialPhrase: _account.note ?? '',
        isDarkMode: Theme.of(context).brightness == Brightness.dark,
        isAr: isAr,
        isGlass: Platform.isIOS,
      ),
    );
    if (result == null || !mounted) return;
    final trimmed = result.trim();
    final next = _account.copyWith(note: trimmed.isEmpty ? null : trimmed);
    await _persistAccountUpdate(next);
  }

  Future<void> _confirmDeleteAccount(bool isAr) async {
    if (_account.isMain) {
      MessageService.showError(
        context: context,
        message: context.l10n.cannotDeleteTheDefaultAccount,
      );
      return;
    }
    bool confirmed = false;
    if (Platform.isIOS) {
      await NeoAlertDialog.show(
        context: context,
        title: context.l10n.deleteAccount2,
        message: isAr
            ? 'هل أنت متأكد من حذف «${_account.name}»؟'
            : 'Are you sure you want to delete "${_account.name}"?',
        actions: [
          NeoDialogAction(
            title: context.l10n.cancel,
            role: NeoDialogActionRole.cancel,
            onPressed: () {},
          ),
          NeoDialogAction(
            title: context.l10n.delete,
            role: NeoDialogActionRole.destructive,
            onPressed: () => confirmed = true,
          ),
        ],
      );
    } else {
      confirmed =
          await showDialog<bool>(
            context: context,
            builder: (dlgCtx) => AlertDialog(
              title: Text(context.l10n.deleteAccount2),
              content: Text(
                isAr
                    ? 'هل أنت متأكد من حذف «${_account.name}»؟'
                    : 'Are you sure you want to delete "${_account.name}"?',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dlgCtx, false),
                  child: Text(context.l10n.cancel),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(dlgCtx, true),
                  child: Text(
                    context.l10n.delete,
                    style: const TextStyle(color: Color(0xFFEF4444)),
                  ),
                ),
              ],
            ),
          ) ??
          false;
    }
    if (!confirmed || !mounted) return;
    try {
      await AccountRepository().deleteAccount(_account.id);
      if (!mounted) return;
      _notifyParent();
      Navigator.of(context, rootNavigator: true).pop();
    } catch (e) {
      if (!mounted) return;
      MessageService.showError(
        context: context,
        message: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  String _statementStatusLabel(String status, bool isAr) {
    switch (status) {
      case 'paid_in_full':
        return context.l10n.paidInFull;
      case 'partially_paid':
        return context.l10n.partiallyPaid;
      case 'overdue':
        return context.l10n.overdue;
      default:
        return context.l10n.unpaid;
    }
  }

  Color _statementStatusColor(String status) {
    switch (status) {
      case 'paid_in_full':
        return const Color(0xFF10B981);
      case 'partially_paid':
        return const Color(0xFFF59E0B);
      case 'overdue':
        return const Color(0xFFEF4444);
      default:
        return const Color(0xFF6366F1);
    }
  }

  Future<DateTime?> _pickAdaptiveDate(
    BuildContext anchorCtx, {
    required DateTime initialDate,
    required DateTime minimumDate,
    required DateTime maximumDate,
    required bool isAr,
  }) {
    final isDark = Theme.of(anchorCtx).brightness == Brightness.dark;
    if (Platform.isIOS) {
      return HomeTab.showFloatingDatePicker(
        context: anchorCtx,
        initialDate: initialDate,
        isDarkMode: isDark,
        isAr: isAr,
        themeColor: isDark ? Colors.white : Colors.black,
        minimumDate: minimumDate,
        maximumDate: maximumDate,
      );
    }
    return showDatePicker(
      context: anchorCtx,
      initialDate: initialDate,
      firstDate: minimumDate,
      lastDate: maximumDate,
    );
  }

  Widget _buildLabeledInput({
    required BuildContext context,
    required String label,
    required TextEditingController controller,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    String? suffixText,
    String? hintText,
    String? helperText,
    ValueChanged<String>? onChanged,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fill = isDark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7);
    final muted = isDark ? Colors.grey[400]! : const Color(0xFF8E8E93);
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
        const SizedBox(height: 5),
        Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  keyboardType: keyboardType,
                  inputFormatters: inputFormatters,
                  textDirection: keyboardType != null
                      ? ui.TextDirection.ltr
                      : null,
                  textAlign: keyboardType != null
                      ? (Directionality.of(context) == ui.TextDirection.rtl
                            ? TextAlign.right
                            : TextAlign.left)
                      : TextAlign.start,
                  onChanged: onChanged,
                  style: TextStyle(
                    fontSize: 14,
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
                const SizedBox(width: 6),
                Text(
                  suffixText,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: muted,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (helperText != null && helperText.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(helperText, style: TextStyle(fontSize: 11, color: muted)),
        ],
      ],
    );
  }

  Widget _buildSelectorRow({
    required BuildContext context,
    required IconData icon,
    Color? iconBg,
    Color? iconColor,
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fill = isDark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7);
    final muted = isDark ? Colors.grey[400]! : const Color(0xFF8E8E93);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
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
                  color: iconBg ?? fill,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Icon(
                  icon,
                  size: 17,
                  color:
                      iconColor ??
                      (isDark ? Colors.white : const Color(0xFF111111)),
                ),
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
                        color: muted,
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
                        color: isDark ? Colors.white : Colors.black,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(appForwardIconOf(context), size: 15, color: muted),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showAddBillDialog(bool isAr) async {
    final amtCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    DateTime closingDate = DateTime.now();
    DateTime dueDate = DateTime.now().add(const Duration(days: 20));
    bool submitting = false;

    await CreditCardDetailsModal._showStackedSheet<void>(
      context: context,
      halfSize: 0.74,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final isIOS = Platform.isIOS;
          final cardColor = isDark ? const Color(0xFF1F1F23) : Colors.white;
          final borderColor = isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.05);
          final mutedColor = isDark
              ? Colors.grey[400]!
              : const Color(0xFF8E8E93);
          final dividerColor = isDark
              ? Colors.white.withValues(alpha: 0.08)
              : const Color(0xFFF1F3F5);
          final currency = _details?.currency ?? widget.cardAccount.currency;
          final currentDebt = _details?.totalYouOwe ?? 0.0;
          final fmt = NumberFormat('#,##0.##', 'en_US');
          final graceDays = DateTime(dueDate.year, dueDate.month, dueDate.day)
              .difference(
                DateTime(closingDate.year, closingDate.month, closingDate.day),
              )
              .inDays;

          return CreditCardDetailsModal._buildSheetShell(
            sheetCtx: dlgCtx,
            title: context.l10n.addBillAmount,
            subtitle: context.l10n.recordYourCycleStatementBillAnd,
            submitting: submitting,
            wrapInCard: false,
            primaryLabel: context.l10n.save,
            onPrimary: () async {
              final amount = double.tryParse(
                amtCtrl.text.trim().replaceAll(',', ''),
              );
              if (amount == null || amount < 0) {
                MessageService.showError(
                  context: dlgCtx,
                  message: context.l10n.enterAValidStatementAmount,
                );
                return;
              }
              setDlgState(() => submitting = true);
              try {
                await widget.repository.addStatementBill(
                  accountId: widget.cardAccount.id,
                  closingDate: closingDate,
                  dueDate: dueDate,
                  statementAmount: amount,
                  note: noteCtrl.text.trim(),
                );
                if (dlgCtx.mounted) Navigator.pop(dlgCtx);
                await _load();
                _notifyParent();
              } catch (e) {
                if (dlgCtx.mounted) {
                  MessageService.showError(
                    context: dlgCtx,
                    message: e.toString().replaceFirst('Exception: ', ''),
                  );
                }
              } finally {
                if (dlgCtx.mounted) {
                  setDlgState(() => submitting = false);
                }
              }
            },
            body: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Hero Statement Amount Card
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(20),
                    border: (isIOS && MediaQuery.highContrastOf(context))
                  ? Border.all(color: borderColor)
                  : null,
                  ),
                  child: Column(
                    children: [
                      Text(
                        isAr
                            ? 'مبلغ الفاتورة ($currency)'
                            : 'Statement amount ($currency)',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: mutedColor,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: amtCtrl,
                        autofocus: true,
                        textAlign: TextAlign.center,
                        textDirection: ui.TextDirection.ltr,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: const [MoneyInputFormatter()],
                        onChanged: (_) => setDlgState(() {}),
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.8,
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
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 2,
                          ),
                          hintText: '0.00',
                          hintStyle: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            color: mutedColor.withValues(alpha: 0.45),
                          ),
                        ),
                      ),
                      if (currentDebt > 0) ...[
                        const SizedBox(height: 10),
                        GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setDlgState(() {
                              amtCtrl.text = MoneyFormatter.formatForInput(
                                currentDebt,
                              );
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF2C2C34)
                                  : const Color(0xFFF2F2F7),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              isAr
                                  ? 'الدين الحالي · ${fmt.format(currentDebt)}'
                                  : 'Current debt · ${fmt.format(currentDebt)}',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: isDark ? Colors.white : Colors.black,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // 2. Dates & Note Card
                Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(20),
                    border: (isIOS && MediaQuery.highContrastOf(context))
                  ? Border.all(color: borderColor)
                  : null,
                  ),
                  child: Column(
                    children: [
                      Builder(
                        builder: (anchorCtx) => _buildSelectorRow(
                          context: anchorCtx,
                          icon: isIOS
                              ? CupertinoIcons.calendar
                              : Icons.event_outlined,
                          label: context.l10n.closingDate,
                          value: DateFormat('yyyy-MM-dd').format(closingDate),
                          onTap: () async {
                            final picked = await _pickAdaptiveDate(
                              anchorCtx,
                              initialDate: closingDate,
                              minimumDate: DateTime(2020),
                              maximumDate: DateTime(2035),
                              isAr: isAr,
                            );
                            if (picked != null) {
                              setDlgState(() {
                                closingDate = picked;
                                if (dueDate.isBefore(closingDate)) {
                                  dueDate = closingDate.add(
                                    const Duration(days: 20),
                                  );
                                }
                              });
                            }
                          },
                        ),
                      ),
                      Divider(height: isIOS ? 0.5 : 1, thickness: isIOS ? 0.5 : null, color: dividerColor),
                      Builder(
                        builder: (anchorCtx) => Stack(
                          alignment: AlignmentDirectional.centerEnd,
                          children: [
                            _buildSelectorRow(
                              context: anchorCtx,
                              icon: isIOS
                                  ? CupertinoIcons.calendar_badge_plus
                                  : Icons.event_available_outlined,
                              iconBg: const Color(
                                0xFF6366F1,
                              ).withValues(alpha: 0.12),
                              iconColor: const Color(0xFF4F46E5),
                              label: context.l10n.dueDate,
                              value: DateFormat('yyyy-MM-dd').format(dueDate),
                              onTap: () async {
                                final picked = await _pickAdaptiveDate(
                                  anchorCtx,
                                  initialDate: dueDate.isBefore(closingDate)
                                      ? closingDate
                                      : dueDate,
                                  minimumDate: closingDate,
                                  maximumDate: DateTime(2035),
                                  isAr: isAr,
                                );
                                if (picked != null) {
                                  setDlgState(() => dueDate = picked);
                                }
                              },
                            ),
                            if (graceDays >= 0)
                              PositionedDirectional(
                                end: 36,
                                child: IgnorePointer(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(
                                        0xFF16A34A,
                                      ).withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      isAr
                                          ? '$graceDays ي سماح'
                                          : '${graceDays}d grace',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: isDark
                                            ? const Color(0xFF4ADE80)
                                            : const Color(0xFF16A34A),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      Divider(height: isIOS ? 0.5 : 1, thickness: isIOS ? 0.5 : null, color: dividerColor),
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: _buildLabeledInput(
                          context: ctx,
                          label: context.l10n.noteOptional3,
                          hintText: context.l10n.eGDecemberCycleStatement,
                          controller: noteCtrl,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    _disposeControllersAfterTransition([amtCtrl, noteCtrl]);
  }

  Future<void> _showDefaultPaymentAccountDialog(bool isAr) async {
    final details = _details;
    if (details == null) return;

    final wallets =
        widget.availableSpendableAccounts
            .where((a) => a.isLiquidPaymentAccount)
            .toList()
          ..sort((a, b) {
            final aSame =
                a.currency.toUpperCase() == details.currency.toUpperCase();
            final bSame =
                b.currency.toUpperCase() == details.currency.toUpperCase();
            if (aSame != bSame) return aSame ? -1 : 1;
            return a.name.toLowerCase().compareTo(b.name.toLowerCase());
          });

    int? selectedId = details.defaultPaymentAccountValid
        ? details.defaultPaymentAccountId
        : null;
    if (selectedId != null &&
        !wallets.any((w) => w.id == selectedId.toString())) {
      selectedId = null;
    }

    final result = await CreditCardDetailsModal.showAccountPickerSheet(
      hostContext: context,
      wallets: wallets,
      selectedAccountId: selectedId,
      isAr: isAr,
      title: context.l10n.defaultPaymentAccount,
      subtitle: context.l10n.whichAccountDoYouUsuallyPay,
      includeNoneOption: true,
    );
    if (result == null || !result.picked || !mounted) return;

    final nextId = result.account != null
        ? int.tryParse(result.account!.id)
        : null;
    try {
      await widget.repository.setDefaultPaymentAccount(
        accountId: widget.cardAccount.id,
        defaultPaymentAccountId: nextId,
      );
      await _load();
      _notifyParent();
    } catch (e) {
      if (mounted) {
        MessageService.showError(
          context: context,
          message: e.toString().replaceFirst('Exception: ', ''),
        );
      }
    }
  }

  Future<void> _showPayCardDialog(bool isAr) async {
    final details = _details;
    if (details == null || details.totalYouOwe <= 0) {
      MessageService.showError(
        context: context,
        message: context.l10n.noBalanceOwedToPay,
      );
      return;
    }
    final wallets =
        widget.availableSpendableAccounts
            .where((a) => a.isLiquidPaymentAccount)
            .toList()
          ..sort((a, b) {
            final aSame =
                a.currency.toUpperCase() == details.currency.toUpperCase();
            final bSame =
                b.currency.toUpperCase() == details.currency.toUpperCase();
            if (aSame != bSame) return aSame ? -1 : 1;
            return a.name.toLowerCase().compareTo(b.name.toLowerCase());
          });
    if (wallets.isEmpty) {
      MessageService.showError(
        context: context,
        message: context.l10n.addACashBankOrE,
      );
      return;
    }

    final defaultId = details.defaultPaymentAccountId;
    AccountItem? matchedDefault;
    if (defaultId != null && details.defaultPaymentAccountValid) {
      for (final w in wallets) {
        if (w.id == defaultId.toString()) {
          matchedDefault = w;
          break;
        }
      }
    }
    final bool invalidDefaultAccount =
        defaultId != null &&
        (!details.defaultPaymentAccountValid || matchedDefault == null);
    AccountItem selectedWallet = matchedDefault ?? wallets.first;
    final unpaidInstallments =
        <
          ({
            CreditCardInstallmentPlanModel plan,
            CreditCardInstallmentItemModel item,
          })
        >[];
    for (final p in details.installmentPlans) {
      for (final item in p.items) {
        if (item.status != 'paid' && item.remainingAmount > 0) {
          unpaidInstallments.add((plan: p, item: item));
          break;
        }
      }
    }
    int? selectedInstallmentItemId;
    final defaultAmount = details.nextPaymentDueAmount > 0
        ? details.nextPaymentDueAmount
        : details.totalYouOwe;
    final amtCtrl = TextEditingController(
      text: defaultAmount.toStringAsFixed(2),
    );
    final rateCtrl = TextEditingController(text: '1.0');
    bool loadingRate = false;
    bool submitting = false;
    bool initializedCrossCurrencyRate = false;

    Future<void> refreshRate(StateSetter setDlgState) async {
      if (selectedWallet.currency.toUpperCase() ==
          details.currency.toUpperCase()) {
        rateCtrl.text = '1.0';
        return;
      }
      setDlgState(() => loadingRate = true);
      final fetched = await AccountRepository().getExchangeRate(
        details.currency,
        selectedWallet.currency,
      );
      if (fetched != null && fetched > 0) {
        rateCtrl.text = fetched.toStringAsFixed(4);
      }
      setDlgState(() => loadingRate = false);
    }

    await CreditCardDetailsModal._showStackedSheet<void>(
      context: context,
      halfSize: 0.74,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          if (!initializedCrossCurrencyRate) {
            initializedCrossCurrencyRate = true;
            if (selectedWallet.currency.toUpperCase() !=
                details.currency.toUpperCase()) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                refreshRate(setDlgState);
              });
            }
          }
          final isCrossCurrency =
              selectedWallet.currency.toUpperCase() !=
              details.currency.toUpperCase();
          final cardAmt =
              double.tryParse(amtCtrl.text.trim().replaceAll(',', '')) ?? 0.0;
          final rate = double.tryParse(rateCtrl.text.trim()) ?? 1.0;
          final walletDeduction = isCrossCurrency
              ? ((cardAmt * rate * 100).roundToDouble() / 100)
              : cardAmt;

          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final isIOS = Platform.isIOS;
          final cardColor = isDark ? const Color(0xFF1F1F23) : Colors.white;
          final borderColor = isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.05);
          final mutedColor = isDark
              ? Colors.grey[400]!
              : const Color(0xFF8E8E93);
          final chipBg = isDark
              ? const Color(0xFF2C2C34)
              : const Color(0xFFF2F2F7);
          final fmt = NumberFormat('#,##0.##', 'en_US');
          final newBalance = (details.totalYouOwe - cardAmt).clamp(
            0.0,
            double.infinity,
          );
          final newAvailable = (details.creditLimit - newBalance).clamp(
            0.0,
            details.creditLimit,
          );
          final stmtRemaining =
              details.currentStatement?.remainingAmount ?? 0.0;
          final firstInstAmt = unpaidInstallments.isNotEmpty
              ? unpaidInstallments.first.item.remainingAmount
              : 0.0;

          Widget quickChip({
            required String label,
            required bool active,
            required VoidCallback onTap,
          }) {
            return GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                onTap();
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: active
                      ? (isDark ? Colors.white : Colors.black)
                      : chipBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: active
                        ? (isDark ? Colors.black : Colors.white)
                        : (isDark ? Colors.white : Colors.black),
                  ),
                ),
              ),
            );
          }

          return CreditCardDetailsModal._buildSheetShell(
            sheetCtx: dlgCtx,
            title: context.l10n.payCard,
            submitting: submitting,
            wrapInCard: false,
            primaryLabel: context.l10n.confirmPayment,
            onPrimary: () async {
              if (cardAmt <= 0) {
                MessageService.showError(
                  context: dlgCtx,
                  message: context.l10n.enterAPaymentAmountGreaterThan,
                );
                return;
              }
              if (cardAmt > details.totalYouOwe) {
                MessageService.showError(
                  context: dlgCtx,
                  message: isAr
                      ? 'المديونية الحالية ${fmt.format(details.totalYouOwe)} ${details.currency} فقط. لا يمكن سداد أكثر منها، والسداد لا يزيد حد البطاقة.'
                      : 'You currently owe ${fmt.format(details.totalYouOwe)} ${details.currency}. You cannot pay more than that, and a payment does not increase the card limit.',
                );
                return;
              }
              final walletId = int.tryParse(selectedWallet.id);
              if (walletId == null) {
                MessageService.showError(
                  context: dlgCtx,
                  message: context.l10n.selectedWalletMustBeSyncedFirst,
                );
                return;
              }
              setDlgState(() => submitting = true);
              try {
                await widget.repository.payCard(
                  accountId: widget.cardAccount.id,
                  fromAccountId: walletId,
                  amountInCardCurrency: cardAmt,
                  exchangeRate: isCrossCurrency ? rate : null,
                  statementId: selectedInstallmentItemId == null
                      ? details.currentStatement?.id
                      : null,
                  installmentItemId: selectedInstallmentItemId,
                );
                if (dlgCtx.mounted) Navigator.pop(dlgCtx);
                await _load();
                _notifyParent();
              } catch (e) {
                if (dlgCtx.mounted) {
                  MessageService.showError(
                    context: dlgCtx,
                    message: e.toString().replaceFirst('Exception: ', ''),
                  );
                }
              } finally {
                if (dlgCtx.mounted) {
                  setDlgState(() => submitting = false);
                }
              }
            },
            body: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (invalidDefaultAccount) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFF59E0B)),
                    ),
                    child: Text(
                      context.l10n.yourSavedDefaultPaymentAccountWas,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                // 1. Hero Payment Amount Card + Quick Chips
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(20),
                    border: (isIOS && MediaQuery.highContrastOf(context))
                  ? Border.all(color: borderColor)
                  : null,
                  ),
                  child: Column(
                    children: [
                      Text(
                        isAr
                            ? 'مبلغ السداد (${details.currency})'
                            : 'Payment amount (${details.currency})',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: mutedColor,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: amtCtrl,
                        autofocus: true,
                        textAlign: TextAlign.center,
                        textDirection: ui.TextDirection.ltr,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: const [MoneyInputFormatter()],
                        onChanged: (_) => setDlgState(() {}),
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.8,
                          color: isDark ? Colors.white : Colors.black,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          errorBorder: InputBorder.none,
                          focusedErrorBorder: InputBorder.none,
                          disabledBorder: InputBorder.none,
                          filled: false,
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(vertical: 2),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          if (stmtRemaining > 0)
                            quickChip(
                              label: isAr
                                  ? 'الفاتورة · ${fmt.format(stmtRemaining)}'
                                  : 'Bill · ${fmt.format(stmtRemaining)}',
                              active:
                                  selectedInstallmentItemId == null &&
                                  (cardAmt - stmtRemaining).abs() < 0.01,
                              onTap: () => setDlgState(() {
                                selectedInstallmentItemId = null;
                                amtCtrl.text = MoneyFormatter.formatForInput(
                                  stmtRemaining,
                                );
                              }),
                            ),
                          if (firstInstAmt > 0)
                            quickChip(
                              label: isAr
                                  ? 'قسط · ${fmt.format(firstInstAmt)}'
                                  : 'Inst · ${fmt.format(firstInstAmt)}',
                              active:
                                  selectedInstallmentItemId ==
                                  unpaidInstallments.first.item.id,
                              onTap: () => setDlgState(() {
                                selectedInstallmentItemId =
                                    unpaidInstallments.first.item.id;
                                amtCtrl.text = MoneyFormatter.formatForInput(
                                  firstInstAmt,
                                );
                              }),
                            ),
                          quickChip(
                            label: isAr
                                ? 'الكل · ${fmt.format(details.totalYouOwe)}'
                                : 'Full · ${fmt.format(details.totalYouOwe)}',
                            active:
                                selectedInstallmentItemId == null &&
                                (cardAmt - details.totalYouOwe).abs() < 0.01,
                            onTap: () => setDlgState(() {
                              selectedInstallmentItemId = null;
                              amtCtrl.text = MoneyFormatter.formatForInput(
                                details.totalYouOwe,
                              );
                            }),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // 2. Paying toward & From account Card (Clean SVG Rows)
                Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(20),
                    border: (isIOS && MediaQuery.highContrastOf(context))
                  ? Border.all(color: borderColor)
                  : null,
                  ),
                  child: Column(
                    children: [
                      if (unpaidInstallments.isNotEmpty ||
                          details.currentStatement != null) ...[
                        _buildSelectorRow(
                          context: ctx,
                          icon: isIOS
                              ? CupertinoIcons.doc_text
                              : Icons.receipt_long_outlined,
                          label: context.l10n.payingToward,
                          value: selectedInstallmentItemId == null
                              ? (details.currentStatement != null &&
                                        details
                                                .currentStatement!
                                                .remainingAmount >
                                            0
                                    ? (context.l10n.statementBillGeneralBalance)
                                    : (context.l10n.generalBalance))
                              : () {
                                  final match = unpaidInstallments.firstWhere(
                                    (e) =>
                                        e.item.id == selectedInstallmentItemId,
                                  );
                                  return '${match.plan.title} (${match.item.installmentNumber}/${match.plan.installmentCount})';
                                }(),
                          onTap: () async {
                            final picked = await CreditCardDetailsModal._showStackedSheet<int?>(
                              context: dlgCtx,
                              halfSize: 0.45,
                              builder: (pickCtx) => CreditCardDetailsModal._buildSheetShell(
                                sheetCtx: pickCtx,
                                title: context.l10n.payingToward,
                                submitting: false,
                                primaryLabel: context.l10n.close2,
                                onPrimary: () => Navigator.pop(pickCtx),
                                wrapInCard: false,
                                body: Container(
                                  clipBehavior: Clip.antiAlias,
                                  decoration: BoxDecoration(
                                    color: cardColor,
                                    borderRadius: BorderRadius.circular(20),
                                    border: isIOS
                                        ? Border.all(color: borderColor)
                                        : null,
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      ListTile(
                                        title: Text(
                                          details.currentStatement != null &&
                                                  details
                                                          .currentStatement!
                                                          .remainingAmount >
                                                      0
                                              ? (context.l10n.statementBillGeneralBalance)
                                              : (context.l10n.generalBalance),
                                        ),
                                        trailing:
                                            selectedInstallmentItemId == null
                                            ? const Icon(Icons.check_rounded)
                                            : null,
                                        onTap: () {
                                          Navigator.pop(pickCtx);
                                          setDlgState(() {
                                            selectedInstallmentItemId = null;
                                          });
                                        },
                                      ),
                                      for (final entry
                                          in unpaidInstallments) ...[
                                        Divider(
                                          height: 1,
                                          color: isDark
                                              ? Colors.white.withValues(
                                                  alpha: 0.08,
                                                )
                                              : const Color(0xFFF1F3F5),
                                        ),
                                        ListTile(
                                          title: Text(
                                            '${entry.plan.title} (${entry.item.installmentNumber}/${entry.plan.installmentCount})',
                                          ),
                                          subtitle: Text(
                                            '${fmt.format(entry.item.remainingAmount)} ${details.currency}',
                                          ),
                                          trailing:
                                              selectedInstallmentItemId ==
                                                  entry.item.id
                                              ? const Icon(Icons.check_rounded)
                                              : null,
                                          onTap: () {
                                            Navigator.pop(pickCtx);
                                            setDlgState(() {
                                              selectedInstallmentItemId =
                                                  entry.item.id;
                                              amtCtrl.text =
                                                  MoneyFormatter.formatForInput(
                                                    entry.item.remainingAmount,
                                                  );
                                            });
                                          },
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            );
                            if (picked != null) {}
                          },
                        ),
                        Divider(
                          height: 1,
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.08)
                              : const Color(0xFFF1F3F5),
                        ),
                      ],
                      _buildSelectorRow(
                        context: ctx,
                        icon: isIOS
                            ? CupertinoIcons.building_2_fill
                            : Icons.account_balance_wallet_outlined,
                        iconBg: const Color(0xFF16A34A).withValues(alpha: 0.12),
                        iconColor: const Color(0xFF16A34A),
                        label: context.l10n.fromAccount,
                        value:
                            '${selectedWallet.name} (${fmt.format(selectedWallet.balance)} ${selectedWallet.currency})',
                        onTap: () async {
                          final result =
                              await CreditCardDetailsModal.showAccountPickerSheet(
                                hostContext: dlgCtx,
                                wallets: wallets,
                                selectedAccountId: int.tryParse(
                                  selectedWallet.id,
                                ),
                                isAr: isAr,
                              );
                          if (result != null &&
                              result.picked &&
                              result.account != null) {
                            setDlgState(() => selectedWallet = result.account!);
                            await refreshRate(setDlgState);
                          }
                        },
                      ),
                      if (isCrossCurrency) ...[
                        Divider(
                          height: 1,
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.08)
                              : const Color(0xFFF1F3F5),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(14),
                          child: _buildLabeledInput(
                            context: ctx,
                            label:
                                '1 ${details.currency} = ? ${selectedWallet.currency}',
                            controller: rateCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            suffixText: loadingRate ? '...' : null,
                            onChanged: (_) => setDlgState(() {}),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // 3. Green Impact Preview Strip
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF16A34A).withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      Text(
                        isAr
                            ? 'خصم ${fmt.format(walletDeduction)} ${selectedWallet.currency} من ${selectedWallet.name}'
                            : 'Deducts ${fmt.format(walletDeduction)} ${selectedWallet.currency} from ${selectedWallet.name}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? const Color(0xFF86EFAC)
                              : const Color(0xFF15803D),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        isAr
                            ? 'الدين الجديد: ${fmt.format(newBalance)} · المتاح: ${fmt.format(newAvailable)} ${details.currency}'
                            : 'New balance: ${fmt.format(newBalance)} · Available: ${fmt.format(newAvailable)} ${details.currency}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? const Color(0xFF4ADE80)
                              : const Color(0xFF16A34A),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    _disposeControllersAfterTransition([amtCtrl, rateCtrl]);
  }

  Future<void> _showTrackInstallmentDialog(
    bool isAr, {
    CreditCardInstallmentPlanModel? existing,
  }) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final totalCtrl = TextEditingController(
      text: existing != null ? existing.totalAmount.toStringAsFixed(2) : '',
    );
    final monthsCtrl = TextEditingController(
      text: existing != null ? existing.installmentCount.toString() : '6',
    );
    final interestCtrl = TextEditingController(
      text: existing != null ? existing.interestAmount.toStringAsFixed(2) : '0',
    );
    String mode = existing?.mode ?? 'already_included';
    DateTime startDate =
        existing?.startDate ?? DateTime.now().add(const Duration(days: 30));
    bool submitting = false;

    await CreditCardDetailsModal._showStackedSheet<void>(
      context: context,
      halfSize: 0.78,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final isIOS = Platform.isIOS;
          final cardColor = isDark ? const Color(0xFF1F1F23) : Colors.white;
          final borderColor = isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.05);
          final mutedColor = isDark
              ? Colors.grey[400]!
              : const Color(0xFF8E8E93);
          final fmt = NumberFormat('#,##0.##', 'en_US');
          final currency = _details?.currency ?? widget.cardAccount.currency;
          final parsedTotal =
              double.tryParse(totalCtrl.text.trim().replaceAll(',', '')) ?? 0.0;
          final parsedMonths = int.tryParse(monthsCtrl.text.trim()) ?? 0;
          final parsedInterest =
              double.tryParse(interestCtrl.text.trim().replaceAll(',', '')) ??
              0.0;
          final monthlyAmount = (parsedTotal > 0 && parsedMonths > 0)
              ? (parsedTotal + parsedInterest) / parsedMonths
              : 0.0;

          return CreditCardDetailsModal._buildSheetShell(
            sheetCtx: dlgCtx,
            title: existing != null
                ? (context.l10n.editInstallment)
                : (context.l10n.trackAnInstallment),
            subtitle: context.l10n.splitAPurchaseIntoMonthlyPayments,
            submitting: submitting,
            wrapInCard: false,
            primaryLabel: context.l10n.save,
            onPrimary: () async {
              final total = double.tryParse(
                totalCtrl.text.trim().replaceAll(',', ''),
              );
              final months = int.tryParse(monthsCtrl.text.trim());
              final interest =
                  double.tryParse(
                    interestCtrl.text.trim().replaceAll(',', ''),
                  ) ??
                  0.0;
              if (titleCtrl.text.trim().isEmpty ||
                  total == null ||
                  total <= 0 ||
                  months == null ||
                  months < 1) {
                MessageService.showError(
                  context: dlgCtx,
                  message: context.l10n.enterValidInstallmentDetails,
                );
                return;
              }
              setDlgState(() => submitting = true);
              try {
                if (existing != null) {
                  await widget.repository.updateInstallment(
                    accountId: widget.cardAccount.id,
                    planId: existing.id,
                    title: titleCtrl.text.trim(),
                    totalAmount: total,
                    installmentCount: months,
                    interestAmount: interest,
                    startDate: startDate,
                  );
                } else {
                  await widget.repository.trackInstallment(
                    accountId: widget.cardAccount.id,
                    title: titleCtrl.text.trim(),
                    totalAmount: total,
                    installmentCount: months,
                    interestAmount: interest,
                    startDate: startDate,
                    mode: mode,
                  );
                }
                if (dlgCtx.mounted) Navigator.pop(dlgCtx);
                await _load();
                _notifyParent();
              } catch (e) {
                if (dlgCtx.mounted) {
                  MessageService.showError(
                    context: dlgCtx,
                    message: e.toString().replaceFirst('Exception: ', ''),
                  );
                }
              } finally {
                if (dlgCtx.mounted) {
                  setDlgState(() => submitting = false);
                }
              }
            },
            body: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (existing == null) ...[
                  Directionality(
                    key: const ValueKey('cc_installment_mode_direction'),
                    textDirection: isAr
                        ? ui.TextDirection.rtl
                        : ui.TextDirection.ltr,
                    child: isIOS
                        ? GlassSegmentedControl(
                            selectedIndex: mode == 'already_included' ? 0 : 1,
                            onSegmentSelected: (idx) {
                              HapticFeedback.selectionClick();
                              setDlgState(
                                () => mode = idx == 0
                                    ? 'already_included'
                                    : 'add_purchase',
                              );
                            },
                            segments: [
                              GlassSegment(
                                label: context.l10n.alreadyInBalance,
                              ),
                              GlassSegment(
                                label: context.l10n.newPurchase,
                              ),
                            ],
                            height: 40,
                            useOwnLayer: true,
                            backgroundColor: isDark
                                ? const Color(0xFF242428)
                                : Colors.black.withValues(alpha: 0.06),
                            indicatorColor: isDark
                                ? const Color(0xFF3A3A40)
                                : Colors.white,
                            selectedTextStyle: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white : Colors.black,
                              fontFamily: isAr ? 'Cairo' : null,
                            ),
                            unselectedTextStyle: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.6)
                                  : Colors.black.withValues(alpha: 0.55),
                              fontFamily: isAr ? 'Cairo' : null,
                            ),
                          )
                        : SizedBox(
                            width: double.infinity,
                            child: CupertinoSlidingSegmentedControl<String>(
                              groupValue: mode,
                              backgroundColor: isDark
                                  ? const Color(0xFF242428)
                                  : const Color(
                                      0xFFE5E7EB,
                                    ).withValues(alpha: 0.75),
                              thumbColor: isDark
                                  ? const Color(0xFF3A3A40)
                                  : cardColor,
                              padding: const EdgeInsets.all(4),
                              children: {
                                'already_included': Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                  ),
                                  child: Text(
                                    context.l10n.alreadyInBalance,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: mode == 'already_included'
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      color: mode == 'already_included'
                                          ? (isDark
                                                ? Colors.white
                                                : Colors.black)
                                          : mutedColor,
                                    ),
                                  ),
                                ),
                                'add_purchase': Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                  ),
                                  child: Text(
                                    context.l10n.newPurchase,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: mode == 'add_purchase'
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      color: mode == 'add_purchase'
                                          ? (isDark
                                                ? Colors.white
                                                : Colors.black)
                                          : mutedColor,
                                    ),
                                  ),
                                ),
                              },
                              onValueChanged: (val) {
                                if (val == null) return;
                                HapticFeedback.selectionClick();
                                setDlgState(() => mode = val);
                              },
                            ),
                          ),
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      mode == 'already_included'
                          ? (context.l10n.noNewExpenseAddedSplitsPart)
                          : (context.l10n.addsThePurchaseToYourCard),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: mutedColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(20),
                    border: (isIOS && MediaQuery.highContrastOf(context))
                  ? Border.all(color: borderColor)
                  : null,
                  ),
                  child: Column(
                    children: [
                      _buildLabeledInput(
                        context: ctx,
                        label: context.l10n.title3,
                        hintText: context.l10n.eGIphone16ProLaptop,
                        controller: titleCtrl,
                      ),
                      const SizedBox(height: 12),
                      _buildLabeledInput(
                        context: ctx,
                        label: context.l10n.totalAmount2,
                        hintText: '0.00',
                        controller: totalCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: const [MoneyInputFormatter()],
                        suffixText: currency,
                        onChanged: (_) => setDlgState(() {}),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _buildLabeledInput(
                              context: ctx,
                              label: context.l10n.months3,
                              hintText: '6',
                              controller: monthsCtrl,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => setDlgState(() {}),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _buildLabeledInput(
                              context: ctx,
                              label: context.l10n.interest,
                              hintText: '0',
                              helperText: context.l10n.totalInterestOverPlan,
                              controller: interestCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              inputFormatters: const [MoneyInputFormatter()],
                              suffixText: currency,
                              onChanged: (_) => setDlgState(() {}),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Divider(
                        height: 1,
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : const Color(0xFFF1F3F5),
                      ),
                      Builder(
                        builder: (anchorCtx) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            context.l10n.firstInstallmentDate,
                          ),
                          subtitle: Text(
                            DateFormat('yyyy-MM-dd').format(startDate),
                          ),
                          trailing: Icon(appForwardIconOf(anchorCtx), size: 16),
                          onTap: () async {
                            final picked = await _pickAdaptiveDate(
                              anchorCtx,
                              initialDate: startDate,
                              minimumDate: DateTime(2020),
                              maximumDate: DateTime(2035),
                              isAr: isAr,
                            );
                            if (picked != null) {
                              setDlgState(() => startDate = picked);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                if (monthlyAmount > 0) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF6366F1).withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      isAr
                          ? 'القسط الشهري: ${fmt.format(monthlyAmount)} $currency / شهر × $parsedMonths'
                          : 'Monthly payment: ${fmt.format(monthlyAmount)} $currency / mo × $parsedMonths',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? const Color(0xFFA5B4FC)
                            : const Color(0xFF4F46E5),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
    _disposeControllersAfterTransition([
      titleCtrl,
      totalCtrl,
      monthsCtrl,
      interestCtrl,
    ]);
  }

  Future<void> _showUpdateAvailableDialog(bool isAr) async {
    final details = _details;
    if (details == null) return;
    final ctrl = TextEditingController(
      text: details.availableCredit.toStringAsFixed(2),
    );
    final noteCtrl = TextEditingController();
    bool submitting = false;

    await CreditCardDetailsModal._showStackedSheet<void>(
      context: context,
      halfSize: 0.66,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final isIOS = Platform.isIOS;
          final cardColor = isDark ? const Color(0xFF1F1F23) : Colors.white;
          final borderColor = isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.05);
          final mutedColor = isDark
              ? Colors.grey[400]!
              : const Color(0xFF8E8E93);
          final fmt = NumberFormat('#,##0.##', 'en_US');
          final parsedAvail =
              double.tryParse(ctrl.text.trim().replaceAll(',', '')) ??
              details.availableCredit;
          final clampedAvail = parsedAvail.clamp(0.0, details.creditLimit);
          final newDebt = (details.creditLimit - clampedAvail).clamp(
            0.0,
            details.creditLimit,
          );
          final diff = parsedAvail - details.availableCredit;

          return CreditCardDetailsModal._buildSheetShell(
            sheetCtx: dlgCtx,
            title: context.l10n.updateAvailableCreditLabel,
            subtitle: context.l10n.syncYourRealCardLimitAnd,
            submitting: submitting,
            wrapInCard: false,
            primaryLabel: context.l10n.updateRecord,
            onPrimary: () async {
              final nextAvail = double.tryParse(
                ctrl.text.trim().replaceAll(',', ''),
              );
              if (nextAvail == null ||
                  nextAvail < 0 ||
                  nextAvail > details.creditLimit) {
                MessageService.showError(
                  context: dlgCtx,
                  message: context.l10n.availableCreditMustBeBetween0,
                );
                return;
              }
              setDlgState(() => submitting = true);
              try {
                await widget.repository.updateAvailableCredit(
                  accountId: widget.cardAccount.id,
                  newAvailableCredit: nextAvail,
                  note: noteCtrl.text.trim(),
                );
                if (dlgCtx.mounted) Navigator.pop(dlgCtx);
                await _load();
                _notifyParent();
              } catch (e) {
                if (dlgCtx.mounted) {
                  MessageService.showError(
                    context: dlgCtx,
                    message: e.toString().replaceFirst('Exception: ', ''),
                  );
                }
              } finally {
                if (dlgCtx.mounted) {
                  setDlgState(() => submitting = false);
                }
              }
            },
            body: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Hero Available Credit Card
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(20),
                    border: (isIOS && MediaQuery.highContrastOf(context))
                  ? Border.all(color: borderColor)
                  : null,
                  ),
                  child: Column(
                    children: [
                      Text(
                        isAr
                            ? 'الرصيد المتاح (${details.currency})'
                            : 'Available credit (${details.currency})',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: mutedColor,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: ctrl,
                        autofocus: true,
                        textAlign: TextAlign.center,
                        textDirection: ui.TextDirection.ltr,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: const [MoneyInputFormatter()],
                        onChanged: (_) => setDlgState(() {}),
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.8,
                          color: isDark ? Colors.white : Colors.black,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          errorBorder: InputBorder.none,
                          focusedErrorBorder: InputBorder.none,
                          disabledBorder: InputBorder.none,
                          filled: false,
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(vertical: 2),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF2C2C34)
                              : const Color(0xFFF2F2F7),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          isAr
                              ? 'الحد ${fmt.format(details.creditLimit)} · الدين الجديد ${fmt.format(newDebt)}'
                              : 'Limit ${fmt.format(details.creditLimit)} · New debt ${fmt.format(newDebt)}',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: isDark ? Colors.white : Colors.black,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // 2. Reason Card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(20),
                    border: (isIOS && MediaQuery.highContrastOf(context))
                  ? Border.all(color: borderColor)
                  : null,
                  ),
                  child: _buildLabeledInput(
                    context: ctx,
                    label: context.l10n.reasonOptional,
                    hintText: context.l10n.eGBankFeeCashbackAdjustment,
                    controller: noteCtrl,
                  ),
                ),
                if (diff.abs() >= 0.01) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color:
                          (diff >= 0
                                  ? const Color(0xFF16A34A)
                                  : const Color(0xFFD97706))
                              .withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      isAr
                          ? 'تسوية: ${diff >= 0 ? '+' : ''}${fmt.format(diff)} ${details.currency} تُسجل في السجل'
                          : 'Adjustment: ${diff >= 0 ? '+' : ''}${fmt.format(diff)} ${details.currency} recorded in history',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: diff >= 0
                            ? (isDark
                                  ? const Color(0xFF4ADE80)
                                  : const Color(0xFF16A34A))
                            : (isDark
                                  ? const Color(0xFFFBBF24)
                                  : const Color(0xFFB45309)),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
    _disposeControllersAfterTransition([ctrl, noteCtrl]);
  }

  @override
  Widget build(BuildContext context) {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fmt = NumberFormat('#,##0.##', 'en_US');
    final isIOS = Platform.isIOS;
    final sheetBg = isDark ? const Color(0xFF16161A) : const Color(0xFFF7F8F8);

    if (isIOS) {
      final sheetController = ScrollControllerProvider.of(context)?.controller;
      return Directionality(
        textDirection: isAr ? ui.TextDirection.rtl : ui.TextDirection.ltr,
        child: Stack(
          children: [
            Positioned.fill(
              child: _loading
                  ? const Center(child: CupertinoActivityIndicator())
                  : _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _error!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.red),
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton(
                              onPressed: _load,
                              child: Text(context.l10n.retry),
                            ),
                          ],
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: _buildBody(
                        context,
                        sheetController,
                        _details!,
                        fmt,
                        isAr,
                        isDark,
                      ),
                    ),
            ),
            PositionedDirectional(
              top: 12,
              start: 14,
              child: GlassButton(
                width: 44,
                height: 44,
                shape: const LiquidOval(),
                useOwnLayer: true,
                quality: GlassQuality.premium,
                settings: isDark
                    ? LiquidGlassSettings.ios27Dark
                    : LiquidGlassSettings.ios27Light,
                onTap: () => Navigator.of(context).pop(),
                icon: Icon(
                  CupertinoIcons.xmark,
                  size: 20,
                  color: isDark ? Colors.white : const Color(0xFF09090B),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Directionality(
      textDirection: isAr ? ui.TextDirection.rtl : ui.TextDirection.ltr,
      child: SafeArea(
        bottom: false,
        child: DraggableScrollableSheet(
          initialChildSize: 0.90,
          minChildSize: 0.55,
          maxChildSize: 0.96,
          expand: false,
          builder: (_, scrollCtrl) => Material(
            color: sheetBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                Positioned.fill(
                  child: _loading
                      ? const Center(child: CircularProgressIndicator())
                      : _error != null
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(_error!),
                              const SizedBox(height: 10),
                              OutlinedButton(
                                onPressed: _load,
                                child: Text(context.l10n.retry),
                              ),
                            ],
                          ),
                        )
                      : _buildBody(
                          context,
                          scrollCtrl,
                          _details!,
                          fmt,
                          isAr,
                          isDark,
                        ),
                ),
                PositionedDirectional(
                  top: 12,
                  start: 14,
                  child: IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    ScrollController? scrollCtrl,
    CreditCardDetailsModel d,
    NumberFormat fmt,
    bool isAr,
    bool isDark,
  ) {
    final isIOS = Platform.isIOS;
    final cardColor = isDark ? const Color(0xFF1F1F23) : Colors.white;
    final cardBorderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.05);
    final dividerColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.08);
    final mutedColor = isDark ? Colors.grey[400]! : const Color(0xFF8E8E93);
    final fieldFill = isDark
        ? const Color(0xFF2C2C2E)
        : const Color(0xFFF2F2F7);

    final stmt = d.currentStatement;
    final usedPct = d.creditLimit > 0
        ? (d.creditUsed / d.creditLimit).clamp(0.0, 1.0)
        : 0.0;
    final usedPctInt = (usedPct * 100).round();
    final usedColor = usedPct >= 0.85
        ? const Color(0xFFDC2626)
        : usedPct >= 0.60
        ? const Color(0xFFD97706)
        : (isDark ? Colors.white : const Color(0xFF111111));

    final nowDate = DateTime.now();
    final today = DateTime(nowDate.year, nowDate.month, nowDate.day);
    final dueDate = d.nextPaymentDueDate;
    final dueDays = dueDate == null
        ? null
        : DateTime(
            dueDate.year,
            dueDate.month,
            dueDate.day,
          ).difference(today).inDays;
    final dueInLabel = dueDays == null
        ? '—'
        : dueDays < 0
        ? (context.l10n.overdue2)
        : dueDays == 0
        ? (context.l10n.today)
        : (isAr ? '$dueDays ي' : '${dueDays}d');
    final dueInColor = dueDays == null
        ? mutedColor
        : dueDays < 0
        ? const Color(0xFFDC2626)
        : dueDays <= 3
        ? const Color(0xFFD97706)
        : (isDark ? Colors.white : const Color(0xFF111111));

    final hasSavedId = d.defaultPaymentAccountId != null;
    final isValidDefault = hasSavedId && d.defaultPaymentAccountValid;
    final isInvalidDefault = hasSavedId && !d.defaultPaymentAccountValid;

    Widget infoRow({
      required IconData icon,
      required String title,
      String? subtitle,
      required String value,
      Color? valueColor,
      Color? iconColor,
      VoidCallback? onTap,
      Key? key,
      Key? valueKey,
    }) {
      return Material(
        key: key,
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: fieldFill,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    icon,
                    size: 17,
                    color:
                        iconColor ??
                        (isDark ? Colors.white : const Color(0xFF111111)),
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
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white : Colors.black,
                        ),
                      ),
                      if (subtitle != null && subtitle.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: mutedColor),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (value.isNotEmpty)
                  Text(
                    value,
                    key: valueKey,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color:
                          valueColor ?? (isDark ? Colors.white : Colors.black),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                if (onTap != null) ...[
                  const SizedBox(width: 4),
                  Icon(appForwardIconOf(context), size: 15, color: mutedColor),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusScope.of(context).unfocus(),
      child: ListView(
        controller: scrollCtrl,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(
          16,
          isIOS ? 22 : 18,
          16,
          MediaQuery.paddingOf(context).bottom +
              MediaQuery.viewInsetsOf(context).bottom +
              28,
        ),
        children: [
        if (_isOffline)
          Container(
            key: const ValueKey('credit_card_offline_notice'),
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: cardBorderColor),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.cloud_off_rounded,
                  size: 16,
                  color: isDark ? Colors.amber[300] : Colors.amber[800],
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    () {
                      final ts = _lastUpdatedAt?.toLocal();
                      final label = ts != null
                          ? DateFormat('d MMM, h:mm a', context.l10n.en)
                              .format(ts)
                          : (context.l10n.unknownLabel);
                      return isAr
                          ? 'وضع عدم الاتصال · آخر تحديث: $label'
                          : 'Offline · Last updated: $label';
                    }(),
                    style: TextStyle(
                      color: mutedColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        // Centered Card Identity (Exact Portfolio Details Rhythm)
        Center(
          child: CreditCardDetailsModal._buildBankAvatar(
            account: _account,
            size: 64,
            radius: 18,
            isIOS: isIOS,
            isDark: isDark,
            fallbackBg: cardColor,
            fallbackBorderColor: (isIOS && MediaQuery.highContrastOf(context))
                ? cardBorderColor
                : null,
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: Text(
            '${_account.name} · ${context.l10n.limit} ${fmt.format(d.creditLimit)} ${d.currency}',
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: mutedColor,
            ),
          ),
        ),
        const SizedBox(height: 6),

        // Hero Balance
        Text(
          '${fmt.format(d.totalYouOwe)} ${d.currency}',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 36,
            fontWeight: FontWeight.w800,
            letterSpacing: -1.1,
            color: isDark ? Colors.white : Colors.black,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFF16A34A).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '${context.l10n.available2}: ${fmt.format(d.availableCredit)} ${d.currency}',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: isDark
                    ? const Color(0xFF4ADE80)
                    : const Color(0xFF16A34A),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Mini 3-Stat Strip (Apple Wallet Style)
        Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(18),
            border: isIOS ? Border.all(color: cardBorderColor) : null,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    Text(
                      context.l10n.used,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: mutedColor,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$usedPctInt%',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: usedColor,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              Container(width: 1, height: 28, color: dividerColor),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      context.l10n.statement,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: mutedColor,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      stmt == null ? '—' : fmt.format(stmt.remainingAmount),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: stmt == null
                            ? mutedColor
                            : stmt.remainingAmount > 0
                            ? const Color(0xFFD97706)
                            : const Color(0xFF16A34A),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              Container(width: 1, height: 28, color: dividerColor),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      context.l10n.dueIn,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: mutedColor,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      dueInLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: dueInColor,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 2 Sleek Pill Actions (Exact Portfolio Details Style)
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 44,
                child: Material(
                  color: isDark ? Colors.white : Colors.black,
                  borderRadius: BorderRadius.circular(22),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(22),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      _showPayCardDialog(isAr);
                    },
                    child: Center(
                      child: Text(
                        context.l10n.payCard,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.black : Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SizedBox(
                height: 44,
                child: Material(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(22),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(22),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      _showTrackInstallmentDialog(isAr);
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        border: isIOS
                            ? Border.all(color: cardBorderColor)
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        context.l10n.trackAnInstallment,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white : Colors.black,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),

        if (!d.creditBalanceConfirmed) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.45),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.confirmLegacyCardBalance,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : Colors.black,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  context.l10n.confirmYourCurrentAvailableCreditBefore,
                  style: TextStyle(fontSize: 12.5, color: mutedColor),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    FilledButton.tonal(
                      onPressed: () => _showUpdateAvailableDialog(isAr),
                      child: Text(
                        context.l10n.updateAvailableCredit,
                      ),
                    ),
                    OutlinedButton(
                      onPressed: () async {
                        await widget.repository.updateAvailableCredit(
                          accountId: widget.cardAccount.id,
                          newAvailableCredit: d.availableCredit,
                          confirmOnly: true,
                        );
                        await _load();
                        _notifyParent();
                      },
                      child: Text(context.l10n.confirmCurrent),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
        ],

        // Section 1: Statement & Cycle
        Padding(
          padding: const EdgeInsets.only(left: 4, right: 4, bottom: 8),
          child: Text(
            context.l10n.statementCycle,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : Colors.black,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(20),
            border: isIOS ? Border.all(color: cardBorderColor) : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              infoRow(
                icon: isIOS
                    ? CupertinoIcons.doc_text
                    : Icons.receipt_long_outlined,
                title: context.l10n.statementBill,
                subtitle: stmt == null
                    ? (context.l10n.noBillAdded)
                    : '${context.l10n.left} ${fmt.format(stmt.remainingAmount)} ${d.currency}',
                value: stmt == null
                    ? '—'
                    : '${fmt.format(stmt.statementAmount)} ${d.currency} (${_statementStatusLabel(stmt.status, isAr)})',
                valueColor: stmt != null
                    ? _statementStatusColor(stmt.status)
                    : null,
                onTap: () => _showAddBillDialog(isAr),
              ),
              Divider(height: isIOS ? 0.5 : 1, thickness: isIOS ? 0.5 : null, color: dividerColor),
              infoRow(
                icon: isIOS ? CupertinoIcons.calendar : Icons.event_outlined,
                title: context.l10n.nextPaymentDue,
                subtitle: d.nextPaymentDueDate != null
                    ? DateFormat('yyyy-MM-dd').format(d.nextPaymentDueDate!)
                    : (context.l10n.none2),
                value: d.nextPaymentDueDate != null
                    ? '${fmt.format(d.nextPaymentDueAmount)} ${d.currency}'
                    : '—',
              ),
              Divider(height: isIOS ? 0.5 : 1, thickness: isIOS ? 0.5 : null, color: dividerColor),
              infoRow(
                icon: isIOS ? CupertinoIcons.bag : Icons.shopping_bag_outlined,
                title: context.l10n.purchasesCurrentCycle,
                value: '${fmt.format(d.currentCyclePurchases)} ${d.currency}',
              ),
              Divider(height: isIOS ? 0.5 : 1, thickness: isIOS ? 0.5 : null, color: dividerColor),
              infoRow(
                icon: isIOS ? CupertinoIcons.clock : Icons.schedule_rounded,
                title: context.l10n.futureInstallments,
                subtitle: d.dueFromInstallments > 0
                    ? '${context.l10n.dueNow}: ${fmt.format(d.dueFromInstallments)} ${d.currency}'
                    : null,
                value: '${fmt.format(d.futureInstallmentsTotal)} ${d.currency}',
              ),
              Divider(height: isIOS ? 0.5 : 1, thickness: isIOS ? 0.5 : null, color: dividerColor),
              infoRow(
                key: const ValueKey('cc_default_payment_card'),
                icon: isInvalidDefault
                    ? Icons.warning_amber_rounded
                    : (isIOS
                          ? CupertinoIcons.building_2_fill
                          : Icons.account_balance_wallet_outlined),
                iconColor: isInvalidDefault ? const Color(0xFFF59E0B) : null,
                title: context.l10n.defaultPaymentAccount,
                subtitle: isValidDefault
                    ? '${d.defaultPaymentAccountName ?? ''} (${d.defaultPaymentAccountCurrency ?? ''})'
                    : isInvalidDefault
                    ? (context.l10n.savedAccountDeletedOrInvalidChoose)
                    : (context.l10n.notSet2),
                value: isValidDefault
                    ? (context.l10n.change)
                    : (context.l10n.choose),
                valueKey: const ValueKey('cc_change_default_payment_btn'),
                valueColor: mutedColor,
                onTap: () => _showDefaultPaymentAccountDialog(isAr),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Section 2: Installment Plans
        Padding(
          padding: const EdgeInsets.only(left: 4, right: 4, bottom: 8),
          child: Text(
            '${context.l10n.installmentPlans}${d.installmentPlans.isNotEmpty ? ' (${d.installmentPlans.length})' : ''}',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : Colors.black,
            ),
          ),
        ),
        if (d.installmentPlans.isEmpty)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(20),
              border: isIOS ? Border.all(color: cardBorderColor) : null,
            ),
            child: Text(
              context.l10n.noInstallmentPlans,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.5, color: mutedColor),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(20),
              border: isIOS ? Border.all(color: cardBorderColor) : null,
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < d.installmentPlans.length; i++) ...[
                  if (i > 0) Divider(height: isIOS ? 0.5 : 1, thickness: isIOS ? 0.5 : null, color: dividerColor),
                  Builder(
                    builder: (_) {
                      final plan = d.installmentPlans[i];
                      return Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () =>
                              _showTrackInstallmentDialog(isAr, existing: plan),
                          onLongPress: () async {
                            HapticFeedback.mediumImpact();
                            bool confirmed = false;
                            if (isIOS) {
                              await NeoAlertDialog.show(
                                context: context,
                                title: context.l10n.deleteInstallment,
                                message: isAr
                                    ? 'هل تريد حذف خطة قسط "${plan.title}"؟'
                                    : 'Delete installment plan "${plan.title}"?',
                                isDark: isDark,
                                actions: [
                                  NeoDialogAction(
                                    title: context.l10n.delete,
                                    role: NeoDialogActionRole.destructive,
                                    onPressed: () => confirmed = true,
                                  ),
                                  NeoDialogAction(
                                    title: context.l10n.cancel,
                                    role: NeoDialogActionRole.cancel,
                                    onPressed: () {},
                                  ),
                                ],
                              );
                            } else {
                              final res = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: Text(
                                    context.l10n.deleteInstallment,
                                  ),
                                  content: Text(
                                    isAr
                                        ? 'هل تريد حذف خطة قسط "${plan.title}"؟'
                                        : 'Delete installment plan "${plan.title}"?',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(ctx, false),
                                      child: Text(context.l10n.cancel),
                                    ),
                                    FilledButton(
                                      onPressed: () => Navigator.pop(ctx, true),
                                      child: Text(context.l10n.delete),
                                    ),
                                  ],
                                ),
                              );
                              confirmed = res == true;
                            }
                            if (!confirmed || !context.mounted) return;
                            try {
                              await widget.repository.deleteInstallment(
                                accountId: widget.cardAccount.id,
                                planId: plan.id,
                              );
                              await _load();
                              _notifyParent();
                            } catch (e) {
                              if (context.mounted) {
                                MessageService.showError(
                                  context: context,
                                  message: e.toString().replaceFirst(
                                    'Exception: ',
                                    '',
                                  ),
                                );
                              }
                            }
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 13,
                            ),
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
                                  child: Text(
                                    '${plan.remainingCount}/${plan.installmentCount}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: isDark
                                          ? Colors.white
                                          : const Color(0xFF111111),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        plan.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w700,
                                          color: isDark
                                              ? Colors.white
                                              : Colors.black,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${context.l10n.left} ${plan.remainingCount}/${plan.installmentCount} · ${fmt.format(plan.totalAmount)} ${d.currency}',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: mutedColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${fmt.format(plan.monthlyAmount)} ${d.currency}',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: isDark ? Colors.white : Colors.black,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  appForwardIconOf(context),
                                  size: 15,
                                  color: mutedColor,
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: 16),

        // Section 3: Manage Card
        Padding(
          padding: const EdgeInsets.only(left: 4, right: 4, bottom: 8),
          child: Text(
            context.l10n.manage2,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : Colors.black,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(20),
            border: isIOS ? Border.all(color: cardBorderColor) : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              infoRow(
                icon: isIOS
                    ? CupertinoIcons.calendar
                    : Icons.calendar_today_outlined,
                title: context.l10n.trackAnInstallment,
                value: '',
                onTap: () => _showTrackInstallmentDialog(isAr),
              ),
              Divider(height: isIOS ? 0.5 : 1, thickness: isIOS ? 0.5 : null, color: dividerColor),
              infoRow(
                icon: isIOS
                    ? CupertinoIcons.doc_append
                    : Icons.receipt_long_outlined,
                title: context.l10n.addBillAmount,
                subtitle: context.l10n.setCurrentStatementBillAmount,
                value: '',
                onTap: () => _showAddBillDialog(isAr),
              ),
              Divider(height: isIOS ? 0.5 : 1, thickness: isIOS ? 0.5 : null, color: dividerColor),
              infoRow(
                icon: isIOS
                    ? CupertinoIcons.slider_horizontal_3
                    : Icons.tune_rounded,
                title: context.l10n.updateAvailableCreditLabel,
                subtitle: context.l10n.adjustAvailableCreditManually,
                value: '',
                onTap: () => _showUpdateAvailableDialog(isAr),
              ),
              Divider(height: isIOS ? 0.5 : 1, thickness: isIOS ? 0.5 : null, color: dividerColor),
              infoRow(
                icon: isIOS
                    ? CupertinoIcons.square_split_2x1
                    : Icons.call_split_rounded,
                title: context.l10n.splitExistingBalance,
                subtitle: context.l10n.splitBalanceBetweenBillInstallments,
                value: '',
                onTap: () =>
                    CreditCardDetailsModal.showSplitExistingBalanceSheet(
                      context,
                      cardAccount: widget.cardAccount,
                      repository: widget.repository,
                      onCompleted: () {
                        _load();
                        _notifyParent();
                      },
                    ),
              ),
              Divider(height: isIOS ? 0.5 : 1, thickness: isIOS ? 0.5 : null, color: dividerColor),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => _confirmDeleteAccount(isAr),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFFEF4444,
                            ).withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            isIOS ? CupertinoIcons.trash : Icons.delete_outline,
                            size: 17,
                            color: const Color(0xFFFF3B30),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          context.l10n.delete,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFFF3B30),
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
        const SizedBox(height: 22),

        // Section 4: Details (matching Cash Account Details rhythm)
        Padding(
          padding: const EdgeInsets.only(left: 4, right: 4, bottom: 8),
          child: Text(
            context.l10n.details,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : Colors.black,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(20),
            border: isIOS ? Border.all(color: cardBorderColor) : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              _creditDetailInputRow(
                title: context.l10n.accountName,
                controller: _nameCtrl,
                focusNode: _nameFocus,
                placeholder: context.l10n.accountName,
                isDark: isDark,
                isAr: isAr,
                mutedColor: mutedColor,
                onCommit: _commitName,
              ),
              Divider(height: isIOS ? 0.5 : 1, thickness: isIOS ? 0.5 : null, color: dividerColor),
              _creditDetailTextRow(
                title: context.l10n.accountType,
                value: context.l10n.creditCard,
                isDark: isDark,
                mutedColor: mutedColor,
                mutedValue: true,
                showChevron: true,
                onTap: () => _selectAccountType(isAr),
              ),
              Divider(height: isIOS ? 0.5 : 1, thickness: isIOS ? 0.5 : null, color: dividerColor),
              _creditDetailTextRow(
                title: context.l10n.bankOrApp,
                value: _account.bankName ??
                    _account.provider ??
                    (context.l10n.none),
                isDark: isDark,
                mutedColor: mutedColor,
                mutedValue:
                    _account.bankName == null && _account.provider == null,
                showChevron: true,
                onTap: () => _pickBank(isAr),
              ),
              Divider(height: isIOS ? 0.5 : 1, thickness: isIOS ? 0.5 : null, color: dividerColor),
              _creditDetailTextRow(
                title: context.l10n.currency,
                value: d.currency,
                isDark: isDark,
                mutedColor: mutedColor,
              ),
              Divider(height: isIOS ? 0.5 : 1, thickness: isIOS ? 0.5 : null, color: dividerColor),
              _creditDetailInputRow(
                title: context.l10n.creditLimitLabel,
                controller: _limitCtrl,
                focusNode: _limitFocus,
                placeholder: '0',
                numeric: true,
                allowDecimals: true,
                isDark: isDark,
                isAr: isAr,
                mutedColor: mutedColor,
                onCommit: () => _commitLimit(isAr),
              ),
              Divider(height: isIOS ? 0.5 : 1, thickness: isIOS ? 0.5 : null, color: dividerColor),
              _creditDetailInputRow(
                title: context.l10n.paymentDueLabel,
                controller: _dueDayCtrl,
                focusNode: _dueDayFocus,
                placeholder: '1–31',
                numeric: true,
                maxLength: 2,
                isDark: isDark,
                isAr: isAr,
                mutedColor: mutedColor,
                onCommit: () => _commitDueDay(isAr),
              ),
              Divider(height: isIOS ? 0.5 : 1, thickness: isIOS ? 0.5 : null, color: dividerColor),
              _creditDetailInputRow(
                title: context.l10n.billDayLabel,
                controller: _billDayCtrl,
                focusNode: _billDayFocus,
                placeholder: '1–31',
                numeric: true,
                maxLength: 2,
                isDark: isDark,
                isAr: isAr,
                mutedColor: mutedColor,
                onCommit: () => _commitBillDay(isAr),
              ),
              Divider(height: isIOS ? 0.5 : 1, thickness: isIOS ? 0.5 : null, color: dividerColor),
              _creditDetailInputRow(
                title: context.l10n.minimumPaymentPct,
                controller: _minPayCtrl,
                focusNode: _minPayFocus,
                placeholder: context.l10n.none,
                numeric: true,
                allowDecimals: true,
                isDark: isDark,
                isAr: isAr,
                mutedColor: mutedColor,
                onCommit: () => _commitMinPay(isAr),
              ),
              Divider(height: isIOS ? 0.5 : 1, thickness: isIOS ? 0.5 : null, color: dividerColor),
              _creditDetailTextRow(
                title: context.l10n.cardNumbers2,
                value: (_account.cardNumbers ?? []).isEmpty
                    ? (context.l10n.none)
                    : _account.cardNumbers!.join(', '),
                isDark: isDark,
                mutedColor: mutedColor,
                mutedValue: (_account.cardNumbers ?? []).isEmpty,
                showChevron: true,
                onTap: () => _editCardNumbers(isAr),
              ),
              Divider(height: isIOS ? 0.5 : 1, thickness: isIOS ? 0.5 : null, color: dividerColor),
              _creditDetailTextRow(
                title: context.l10n.smsPhrases2,
                value: (_account.note?.isNotEmpty ?? false)
                    ? _account.note!
                    : (context.l10n.none),
                isDark: isDark,
                mutedColor: mutedColor,
                mutedValue: _account.note == null || _account.note!.isEmpty,
                showChevron: true,
                onTap: () => _editSmsPhrases(isAr),
              ),
              Divider(height: isIOS ? 0.5 : 1, thickness: isIOS ? 0.5 : null, color: dividerColor),
              _creditDetailTextRow(
                title: context.l10n.fundingSourceLabel,
                value: _account.defaultPaymentAccountId != null
                    ? (d.defaultPaymentAccountName ??
                          (context.l10n.noAccountLabel))
                    : (context.l10n.noAccountLabel),
                isDark: isDark,
                mutedColor: mutedColor,
                mutedValue: _account.defaultPaymentAccountId == null,
                trailingIcon: CupertinoIcons.chevron_down,
                onTap: () => _pickFundingSource(isAr, d),
              ),
              Divider(height: isIOS ? 0.5 : 1, thickness: isIOS ? 0.5 : null, color: dividerColor),
              _creditDetailSwitchRow(
                title: context.l10n.countedInTotals2,
                value: !_account.excludeFromTotal,
                isDark: isDark,
                isIOS: isIOS,
                isAr: isAr,
                mutedColor: mutedColor,
                onChanged: (val) => _persistAccountUpdate(
                  _account.copyWith(excludeFromTotal: !val),
                ),
              ),
              Divider(height: isIOS ? 0.5 : 1, thickness: isIOS ? 0.5 : null, color: dividerColor),
              _creditDetailSwitchRow(
                title: context.l10n.defaultAccount,
                value: _account.isMain,
                isDark: isDark,
                isIOS: isIOS,
                isAr: isAr,
                mutedColor: mutedColor,
                onChanged: (val) {
                  if (val) {
                    _persistAccountUpdate(_account.copyWith(isMain: true));
                  }
                },
              ),
            ],
          ),
        ),
      ],
      ),
    );
  }

  Widget _creditDetailInputRow({
    required String title,
    required TextEditingController controller,
    required FocusNode focusNode,
    required String placeholder,
    required bool isDark,
    required bool isAr,
    required Color mutedColor,
    required VoidCallback onCommit,
    bool numeric = false,
    bool allowDecimals = false,
    int? maxLength,
  }) {
    final fg = isDark ? Colors.white : Colors.black;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => focusNode.requestFocus(),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: mutedColor,
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 150,
              child: CupertinoTextField(
                controller: controller,
                focusNode: focusNode,
                textAlign: TextAlign.end,
                textDirection: numeric
                    ? ui.TextDirection.ltr
                    : (isAr ? ui.TextDirection.rtl : ui.TextDirection.ltr),
                padding: EdgeInsets.zero,
                keyboardType: numeric
                    ? TextInputType.numberWithOptions(decimal: allowDecimals)
                    : TextInputType.text,
                inputFormatters: [
                  if (numeric)
                    _AsciiNumericInputFormatter(allowDecimals: allowDecimals),
                  if (maxLength != null)
                    LengthLimitingTextInputFormatter(maxLength),
                ],
                style: TextStyle(
                  color: fg,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
                decoration: null,
                cursorColor: fg,
                placeholder: placeholder,
                placeholderStyle: TextStyle(
                  color: mutedColor.withValues(alpha: 0.55),
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
                onSubmitted: (_) {
                  focusNode.unfocus();
                },
                onTapOutside: (_) {
                  if (focusNode.hasFocus) {
                    focusNode.unfocus();
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _creditDetailTextRow({
    required String title,
    required String value,
    required bool isDark,
    required Color mutedColor,
    bool mutedValue = false,
    bool showChevron = false,
    IconData? trailingIcon,
    VoidCallback? onTap,
  }) {
    final fg = isDark ? Colors.white : Colors.black;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: mutedColor,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: mutedValue ? FontWeight.w500 : FontWeight.w700,
                    color: mutedValue
                        ? mutedColor.withValues(alpha: 0.75)
                        : fg,
                  ),
                ),
              ),
              if (trailingIcon != null) ...[
                const SizedBox(width: 4),
                Icon(
                  trailingIcon,
                  size: 14,
                  color: mutedColor.withValues(alpha: 0.7),
                ),
              ] else if (showChevron) ...[
                const SizedBox(width: 4),
                Icon(
                  appForwardIconOf(context),
                  size: 15,
                  color: mutedColor.withValues(alpha: 0.6),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _creditDetailSwitchRow({
    required String title,
    required bool value,
    required bool isDark,
    required bool isIOS,
    required bool isAr,
    required Color mutedColor,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: mutedColor,
              ),
            ),
          ),
          const SizedBox(width: 12),
          if (isIOS)
            Directionality(
              textDirection: ui.TextDirection.ltr,
              child: Transform.flip(
                flipX: isAr,
                child: GlassSwitch(
                  value: value,
                  useOwnLayer: true,
                  width: 70.0,
                  height: 32.0,
                  activeColor: const Color(0xFF34C759),
                  inactiveColor: isDark
                      ? Colors.white.withValues(alpha: 0.18)
                      : Colors.black.withValues(alpha: 0.10),
                  thumbColor: Colors.white,
                  settings: LiquidGlassSettings(
                    thickness: 24,
                    blur: 16,
                    glassColor: isDark
                        ? Colors.white.withValues(alpha: 0.25)
                        : Colors.white.withValues(alpha: 0.38),
                  ),
                  onChanged: (val) {
                    HapticFeedback.selectionClick();
                    onChanged(val);
                  },
                ),
              ),
            )
          else
            CupertinoSwitch(
              value: value,
              onChanged: onChanged,
              activeTrackColor: const Color(0xFF34C759),
            ),
        ],
      ),
    );
  }
}
