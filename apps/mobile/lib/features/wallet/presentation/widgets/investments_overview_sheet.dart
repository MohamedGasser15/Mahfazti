import 'dart:io' show Platform;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:my_wallet/core/utils/money_formatter.dart';
import 'package:my_wallet/core/widgets/app_back_button.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:neo_cupertino/neo_cupertino.dart';

class InvestmentsOverviewSheet {
  static Future<void> show(
    BuildContext context, {
    required List<AccountItem> ownedItems,
    required String currencyCode,
    Map<String, double> exchangeRatesToBase = const {},
    required VoidCallback onAddOwned,
    ValueChanged<AccountItem>? onTapItem,
  }) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final parentDirection = Directionality.of(context);

    Widget buildBody() => _InvestmentsOverviewContent(
      ownedItems: ownedItems,
      currencyCode: currencyCode,
      exchangeRatesToBase: exchangeRatesToBase,
      onAddOwned: onAddOwned,
      onTapItem: onTapItem,
    );

    if (Platform.isIOS) {
      return GlassModalSheet.show<void>(
        context: context,
        useRootNavigator: true,
        platformViewBackdrop: false,
        halfSize: 0.68,
        fullSize: 0.90,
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
          textDirection: parentDirection,
          child: Material(
            type: MaterialType.transparency,
            child: DefaultTextStyle(
              style: Theme.of(sheetCtx)
                  .textTheme
                  .bodyMedium!
                  .copyWith(decoration: TextDecoration.none),
              child: buildBody(),
            ),
          ),
        ),
      );
    }

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Directionality(
        textDirection: parentDirection,
        child: buildBody(),
      ),
    );
  }
}

class _InvestmentsOverviewContent extends StatelessWidget {
  final List<AccountItem> ownedItems;
  final String currencyCode;
  final Map<String, double> exchangeRatesToBase;
  final VoidCallback onAddOwned;
  final ValueChanged<AccountItem>? onTapItem;

  const _InvestmentsOverviewContent({
    required this.ownedItems,
    required this.currencyCode,
    this.exchangeRatesToBase = const {},
    required this.onAddOwned,
    this.onTapItem,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isRtl = Directionality.of(context) == TextDirection.rtl || isAr;
    final isIOS = Platform.isIOS;
    final scrollProvider = ScrollControllerProvider.of(context);

    final sheetBg = isDark ? const Color(0xFF16161A) : const Color(0xFFF7F8F8);
    final cardBg = isDark ? const Color(0xFF1C1C1E) : Colors.white;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : const Color(0xFFE5E7EB);
    final mutedColor = isDark ? Colors.grey[400]! : const Color(0xFF71717A);
    final primaryBg = isDark ? Colors.white : const Color(0xFF09090B);
    final primaryFg = isDark ? const Color(0xFF09090B) : Colors.white;

    final headerRow = Row(
      children: [
        Expanded(
          child: Text(
            isAr ? 'الاستثمارات' : 'Investments',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
              color: isDark ? Colors.white : Colors.black,
            ),
          ),
        ),
        if (isIOS)
          const SizedBox(width: 52)
        else
          IconButton(
            key: const ValueKey('investments_add_top_btn'),
            onPressed: () {
              Navigator.of(context).pop();
              onAddOwned();
            },
            style: IconButton.styleFrom(
              backgroundColor: (isDark ? Colors.white : Colors.black)
                  .withValues(alpha: 0.06),
              minimumSize: const Size(36, 36),
              padding: EdgeInsets.zero,
            ),
            icon: Icon(
              Icons.add_rounded,
              size: 20,
              color: isDark ? Colors.white : Colors.black,
            ),
          ),
      ],
    );

    final content = CustomScrollView(
      controller: scrollProvider?.controller,
      physics: scrollProvider?.physics ?? const BouncingScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            20,
            isIOS ? 22 : 16,
            20,
            28 + (isIOS ? MediaQuery.paddingOf(context).bottom : 0),
          ),
          sliver: ownedItems.isEmpty
              ? SliverFillRemaining(
                  hasScrollBody: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      headerRow,
                      const Spacer(flex: 2),
                      Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.trending_up_rounded,
                              size: 36,
                              color: Color(0xFF10B981),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              isAr
                                  ? 'لا توجد أصول أو استثمارات بعد'
                                  : 'Nothing you own is here yet',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: isDark ? Colors.white : Colors.black,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              child: Text(
                                isAr
                                    ? 'أموالك المستثمرة تُحسب في صافي الثروة ولا تدخل ضمن المصروفات'
                                    : 'Money that is working, counted in net worth and not in spending',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  height: 1.4,
                                  color: mutedColor,
                                ),
                              ),
                            ),
                            const SizedBox(height: 24),
                            FilledButton(
                              key: const ValueKey('investments_empty_add_btn'),
                              onPressed: () {
                                HapticFeedback.selectionClick();
                                Navigator.of(context).pop();
                                onAddOwned();
                              },
                              style: FilledButton.styleFrom(
                                backgroundColor: primaryBg,
                                foregroundColor: primaryFg,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 24,
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: Text(
                                isAr
                                    ? 'أضف أصلًا أو استثمارًا'
                                    : 'Add something you own',
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(flex: 3),
                    ],
                  ),
                )
              : SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      headerRow,
                  const SizedBox(height: 16),
                  Builder(
                    builder: (context) {
                      final summary = computeInvestmentsSummary(
                        items: ownedItems,
                        baseCurrency: currencyCode,
                        exchangeRatesToBase: exchangeRatesToBase,
                      );
                      final totalValue = summary.convertedTotal;
                      final hasBasis = summary.hasGainBasis;
                      final gain = summary.totalGain;
                      final gainPct = summary.totalGainPct;
                      final gainColor = gain >= 0
                          ? const Color(0xFF16A34A)
                          : const Color(0xFFEF4444);

                      return Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isAr ? 'المستثمر' : 'Invested',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: mutedColor,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '$currencyCode ${MoneyFormatter.format(totalValue)}',
                              textDirection: TextDirection.ltr,
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.6,
                                color: isDark ? Colors.white : Colors.black,
                              ),
                            ),
                            if (summary.hasUnconvertedItems) ...[
                              const SizedBox(height: 6),
                              Text(
                                isAr
                                    ? 'الإجمالي غير مكتمل (لا يشمل: ${summary.unconvertedCurrencies.join('، ')})'
                                    : 'Incomplete total (excludes: ${summary.unconvertedCurrencies.join(', ')})',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFFD97706),
                                ),
                              ),
                            ],
                            if (hasBasis) ...[
                              const SizedBox(height: 6),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    gain >= 0
                                        ? Icons.trending_up_rounded
                                        : Icons.trending_down_rounded,
                                    size: 15,
                                    color: gainColor,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${gain >= 0 ? '+' : ''}$currencyCode ${MoneyFormatter.format(gain)}  ${gain >= 0 ? '+' : ''}${gainPct.toStringAsFixed(1)}%',
                                    textDirection: TextDirection.ltr,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: gainColor,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  Container(
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(20),
                      border: (!isIOS || MediaQuery.highContrastOf(context))
                          ? Border.all(color: borderColor)
                          : null,
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        for (int i = 0; i < ownedItems.length; i++) ...[
                          if (i > 0)
                            Divider(
                              height: isIOS ? 0.5 : 1,
                              thickness: isIOS ? 0.5 : null,
                              indent: isRtl ? 0 : 62,
                              endIndent: isRtl ? 62 : 0,
                              color: isIOS
                                  ? (isDark
                                        ? Colors.white.withValues(alpha: 0.08)
                                        : Colors.black.withValues(alpha: 0.08))
                                  : borderColor.withValues(alpha: 0.7),
                            ),
                          Builder(
                            builder: (context) {
                              final item = ownedItems[i];
                              final cost = item.purchasePrice;
                              final hasItemGain = cost != null && cost > 0;
                              final itemGain =
                                  hasItemGain ? item.balance - cost : 0.0;
                              final itemPct = hasItemGain
                                  ? (itemGain / cost) * 100
                                  : 0.0;
                              final itemColor = itemGain >= 0
                                  ? const Color(0xFF16A34A)
                                  : const Color(0xFFEF4444);

                              return InkWell(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  Navigator.of(context).pop();
                                  onTapItem?.call(item);
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 13,
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 38,
                                        height: 38,
                                        decoration: BoxDecoration(
                                          color: (isDark
                                                  ? Colors.white
                                                  : Colors.black)
                                              .withValues(alpha: 0.06),
                                          borderRadius: BorderRadius.circular(
                                            11,
                                          ),
                                        ),
                                        child: Icon(
                                          item.icon,
                                          size: 19,
                                          color: isDark
                                              ? Colors.white70
                                              : const Color(0xFF18181B),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w700,
                                                color: isDark
                                                    ? Colors.white
                                                    : Colors.black,
                                              ),
                                            ),
                                            if (hasItemGain) ...[
                                              const SizedBox(height: 2),
                                              Text(
                                                '${itemGain >= 0 ? '+' : ''}${MoneyFormatter.format(itemGain)} · ${itemGain >= 0 ? '+' : ''}${itemPct.toStringAsFixed(1)}%',
                                                textDirection:
                                                    TextDirection.ltr,
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                  color: itemColor,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        item.currency.trim().toUpperCase() !=
                                                currencyCode
                                                    .trim()
                                                    .toUpperCase()
                                            ? '${MoneyFormatter.format(item.balance)} ${item.currency}'
                                            : MoneyFormatter.format(
                                                item.balance,
                                              ),
                                        textDirection: TextDirection.ltr,
                                        style: TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w800,
                                          color: isDark
                                              ? Colors.white
                                              : Colors.black,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Icon(
                                        appForwardIcon(
                                          isIOS: isIOS,
                                          isRtl: isRtl,
                                        ),
                                        size: 17,
                                        color: mutedColor,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ),
      ],
    );

    if (isIOS) {
      return MediaQuery.removePadding(
        context: context,
        removeBottom: true,
        child: Container(
          color: sheetBg,
          child: Stack(
            children: [
              content,
              PositionedDirectional(
                top: 12,
                end: 16,
                child: GlassButton(
                  key: const ValueKey('investments_add_top_btn'),
                  width: 44,
                  height: 44,
                  shape: const LiquidOval(),
                  useOwnLayer: true,
                  quality: GlassQuality.premium,
                  settings: isDark
                      ? LiquidGlassSettings.ios27Dark
                      : LiquidGlassSettings.ios27Light,
                  onTap: () {
                    Navigator.of(context).pop();
                    onAddOwned();
                  },
                  icon: Icon(
                    CupertinoIcons.plus,
                    size: 20,
                    color: isDark ? Colors.white : const Color(0xFF09090B),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: sheetBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.78,
          child: content,
        ),
      ),
    );
  }
}
