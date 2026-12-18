part of '../screens/home_tab.dart';

// ignore_for_file: annotate_overrides

mixin _HomeTabWidgets on _HomeTabState {
  Widget _buildAssetHowDoingSection(
    AccountItem account,
    bool isDarkMode,
    HideBalanceService hideService,
  ) {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final ink = isDarkMode ? Colors.white : const Color(0xFF161619);
    final muted = isDarkMode
        ? const Color(0xFFA1A1AA)
        : const Color(0xFF71717A);
    final surface = isDarkMode ? const Color(0xFF18181B) : Colors.white;
    final border = isDarkMode
        ? const Color(0xFF303036)
        : const Color(0xFFE8E8EB);
    final green = isDarkMode
        ? const Color(0xFF10B981)
        : const Color(0xFF059669);
    const red = Color(0xFFEF4444);

    Widget amount(
      double value,
      TextStyle style, {
      bool signed = false,
      bool includeCurrency = true,
    }) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (signed && value != 0 && !hideService.isHidden)
              Text(value > 0 ? '+' : '−', style: style),
            _buildBlurrableNumber(
              value.abs(),
              style,
              hideService.isHidden,
              currencyCode: includeCurrency ? account.currency : null,
            ),
          ],
        ),
      );
    }

    String percentage(double value, double basis) {
      if (hideService.isHidden) return '••%';
      final pct = basis > 0 ? value / basis * 100 : 0.0;
      final sign = pct > 0
          ? '+'
          : pct < 0
          ? '−'
          : '';
      return '$sign${pct.abs().toStringAsFixed(1)}%';
    }

    Widget tile(Widget child) => Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: border),
      ),
      child: child,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.howItsDoing,
            style: TextStyle(
              color: ink,
              fontSize: 23,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 14),
          FutureBuilder<AssetAccountDetailsModel>(
            key: ValueKey('asset_how_doing_${account.id}'),
            future: _getAssetSummary(account),
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                if (snapshot.hasError) {
                  return tile(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAr
                              ? 'تعذر تحميل أداء الأصل'
                              : 'Could not load asset performance',
                          style: TextStyle(color: muted),
                        ),
                        TextButton(
                          onPressed: () => setState(_invalidateAssetSummary),
                          child: Text(context.l10n.tryAgain),
                        ),
                      ],
                    ),
                  );
                }
                return tile(
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 34),
                      child: AppProgressIndicator(),
                    ),
                  ),
                );
              }

              final details = snapshot.data!;
              final basis = details.totalInvestedCapital > 0
                  ? details.totalInvestedCapital
                  : (details.purchasePrice ?? 0);
              final hasBasis = basis > 0;
              final current = details.currentValue;
              final difference = current - basis;
              final isFund = account.propertyCategory?.toLowerCase() == 'fund';
              final operatingProfit = details.netOperatingProfit;
              final totalReturn = difference + (isFund ? 0 : operatingProfit);
              final differenceColor = difference > 0
                  ? green
                  : difference < 0
                  ? red
                  : ink;
              final operatingColor = operatingProfit > 0
                  ? green
                  : operatingProfit < 0
                  ? red
                  : ink;
              final returnColor = totalReturn > 0
                  ? green
                  : totalReturn < 0
                  ? red
                  : muted;
              final formattedBasis = hideService.isHidden
                  ? '••••'
                  : '${NumberFormat('#,##0.##', 'en_US').format(basis)} ${account.currency}';
              final lastValLabel = details.lastValuationDate == null
                  ? (context.l10n.noValuationYet)
                  : (isAr
                        ? 'آخر تقييم: ${DateFormat('d MMM yyyy', 'ar').format(details.lastValuationDate!)}'
                        : 'Last valuation: ${DateFormat('d MMM yyyy', 'en').format(details.lastValuationDate!)}');

              Widget insetRow({
                required String title,
                required String subtitle,
                required Widget trailing,
              }) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: TextStyle(
                                color: ink,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: muted,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      trailing,
                    ],
                  ),
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Light Summary Card
                  tile(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                isFund
                                    ? (isAr
                                          ? 'العائد على الأصل'
                                          : 'Asset return')
                                    : (isAr
                                          ? 'صافي أداء الأصل'
                                          : 'Net asset return'),
                                style: TextStyle(
                                  color: muted,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (hasBasis)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: returnColor.withValues(
                                    alpha: isDarkMode ? 0.18 : 0.12,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  percentage(totalReturn, basis),
                                  style: TextStyle(
                                    color: returnColor,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        amount(
                          hasBasis ? totalReturn : current,
                          TextStyle(
                            color: ink,
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.5,
                          ),
                          signed: hasBasis,
                        ),
                        if (hasBasis) ...[
                          const SizedBox(height: 6),
                          Text(
                            isAr
                                ? 'من أصل تكلفة $formattedBasis'
                                : 'From $formattedBasis invested',
                            style: TextStyle(
                              color: muted,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // 2. Grouped Inset Details Card
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: border),
                    ),
                    child: Column(
                      children: [
                        insetRow(
                          title: context.l10n.currentValueLabel,
                          subtitle: lastValLabel,
                          trailing: amount(
                            current,
                            TextStyle(
                              color: ink,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (hasBasis) ...[
                          Divider(height: 1, color: border),
                          insetRow(
                            title: context.l10n.marketChangeLabel,
                            subtitle: isAr
                                ? 'الفرق عن رأس المال (${percentage(difference, basis)})'
                                : 'vs invested capital (${percentage(difference, basis)})',
                            trailing: amount(
                              difference,
                              TextStyle(
                                color: differenceColor,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                              ),
                              signed: true,
                            ),
                          ),
                        ],
                        Divider(height: 1, color: border),
                        if (isFund)
                          insetRow(
                            title: context.l10n.estYield,
                            subtitle: isAr
                                ? 'العائد السنوي المتوقع'
                                : 'Estimated annual yield',
                            trailing: Text(
                              hideService.isHidden
                                  ? '••%'
                                  : (account.annualYieldRate == null
                                        ? (isAr
                                              ? 'العائد التقديري غير محدد'
                                              : 'Estimated yield not set')
                                        : '${account.annualYieldRate!.toStringAsFixed(1)}%'),
                              style: TextStyle(
                                color: account.annualYieldRate == null
                                    ? (isDarkMode
                                          ? Colors.white54
                                          : Colors.black54)
                                    : green,
                                fontSize: account.annualYieldRate == null
                                    ? 13
                                    : 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          )
                        else
                          insetRow(
                            title: context.l10n.netOperatingLabel,
                            subtitle: hideService.isHidden
                                ? (isAr
                                      ? 'إيراد ••• · مصروف •••'
                                      : 'In ••• · Out •••')
                                : (isAr
                                      ? 'إيراد ${NumberFormat('#,##0.##', 'en_US').format(details.totalRevenues)} · مصروف ${NumberFormat('#,##0.##', 'en_US').format(details.totalExpenses)}'
                                      : 'In ${NumberFormat('#,##0.##', 'en_US').format(details.totalRevenues)} · Out ${NumberFormat('#,##0.##', 'en_US').format(details.totalExpenses)}'),
                            trailing: amount(
                              operatingProfit,
                              TextStyle(
                                color: operatingColor,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                              ),
                              signed: true,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (!isFund) ...[
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        details.lastValuationDate == null
                            ? (isAr
                                  ? 'لم تسجل قيمة محدثة لهذا الأصل بعد'
                                  : 'No updated value recorded for this asset yet')
                            : (isAr ? 'آخر تقييم: ' : 'Last valuation: ') +
                                  DateFormat(
                                    'd MMM yyyy',
                                    isAr ? 'ar' : 'en',
                                  ).format(details.lastValuationDate!),
                        style: TextStyle(color: muted, fontSize: 12),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  /// Home "Recent Transactions" styling:
  /// iOS → one grouped card (B, inset-grouped list).
  /// Android → separate cards (A, Material).
  bool get _useGroupedRecentTransactions => Platform.isIOS;

  /// Long-press on an Insights card → confirm removing it from Home.
  void _askRemoveInsight(String id, String label) {
    final title = context.l10n.removeWidget;
    final message = context.l10n.itemWillBeRemovedFromHome(label);

    if (Platform.isIOS) {
      NeoAlertDialog.show(
        context: context,
        title: title,
        message: message,
        actions: [
          NeoDialogAction(
            title: context.l10n.cancel,
            role: NeoDialogActionRole.cancel,
            onPressed: () {},
          ),
          NeoDialogAction(
            title: context.l10n.remove,
            role: NeoDialogActionRole.destructive,
            onPressed: () {
              HapticFeedback.mediumImpact();
              setState(() => _hiddenInsights.add(id));
              _saveHiddenInsights();
            },
          ),
        ],
      );
      return;
    }

    showDialog(
      context: context,
      builder: (dialogContext) {
        final isDarkMode =
            Theme.of(dialogContext).brightness == Brightness.dark;
        return AlertDialog(
          backgroundColor: isDarkMode ? const Color(0xFF18181B) : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            title,
            style: TextStyle(
              color: isDarkMode ? Colors.white : Colors.black,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: Text(
            message,
            style: TextStyle(
              color: isDarkMode ? Colors.grey[300] : Colors.grey[700],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(
                context.l10n.cancel,
                style: TextStyle(
                  color: isDarkMode ? Colors.grey[300] : Colors.grey[700],
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                HapticFeedback.mediumImpact();
                setState(() => _hiddenInsights.add(id));
                _saveHiddenInsights();
              },
              child: Text(
                context.l10n.remove,
                style: const TextStyle(
                  color: Color(0xFFF43F5E),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  //#region Skeleton Loading (Say Style)
  Widget _buildSkeletonLoading(bool isDarkMode) {
    return Shimmer.fromColors(
      baseColor: isDarkMode ? const Color(0xFF18181B) : const Color(0xFFE4E4E7),
      highlightColor: isDarkMode
          ? const Color(0xFF27272A)
          : const Color(0xFFF4F4F5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_dismissedGetStartedCards.length < 3) ...[
            _buildSkeletonSectionHeader(titleWidth: 98, trailingWidth: 42),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5),
              child: _buildSkeletonSurface(
                height: 138,
                radius: 18,
                isDarkMode: isDarkMode,
              ),
            ),
            const SizedBox(height: 20),
          ],
          _buildSkeletonSectionHeader(titleWidth: 82, trailingWidth: 54),
          const SizedBox(height: 4),
          SizedBox(
            height: 104,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              scrollDirection: Axis.horizontal,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: 4,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) => _buildSkeletonSurface(
                width: index == 3 ? 60 : 156,
                radius: 16,
                isDarkMode: isDarkMode,
              ),
            ),
          ),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSkeletonSectionHeader(
                  titleWidth: 148,
                  trailingWidth: 48,
                  inset: 0,
                ),
                const SizedBox(height: 12),
                if (_useGroupedRecentTransactions)
                  _buildSkeletonGroupedTransactions(isDarkMode)
                else
                  ...List.generate(
                    5,
                    (index) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _buildSkeletonSurface(
                        radius: 18,
                        isDarkMode: isDarkMode,
                        child: _buildSkeletonTransactionRow(),
                      ),
                    ),
                  ),
                const SizedBox(height: 24),
                for (var section = 0; section < 3; section++) ...[
                  _buildSkeletonSectionHeader(
                    titleWidth: section == 1 ? 142 : 92,
                    trailingWidth: section == 0 ? 48 : 0,
                    inset: 0,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildSkeletonSurface(
                          height: 190,
                          radius: 18,
                          isDarkMode: isDarkMode,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildSkeletonSurface(
                          height: 190,
                          radius: 18,
                          isDarkMode: isDarkMode,
                        ),
                      ),
                    ],
                  ),
                  if (section < 2) const SizedBox(height: 30),
                ],
              ],
            ),
          ),
          const SizedBox(height: 120),
        ],
      ),
    );
  }

  /* Kept for the expanded Insights skeleton layout.
  Widget _buildSkeletonInsightsGrid(bool isDarkMode) {
    Widget tile(double height) => _buildSkeletonSurface(
      height: height,
      radius: 20,
      isDarkMode: isDarkMode,
    );
    return Column(
      children: [
        if (!_hiddenInsights.contains('top_spending')) ...[
          tile(193),
          const SizedBox(height: 12),
        ],
        if (!_hiddenInsights.contains('budget') ||
            !_hiddenInsights.contains('money_flow')) ...[
          _buildSkeletonInsightRow(['budget', 'money_flow'], tile),
          const SizedBox(height: 12),
        ],
        if (!_hiddenInsights.contains('income_breakdown') ||
            !_hiddenInsights.contains('accounts')) ...[
          _buildSkeletonInsightRow(['income_breakdown', 'accounts'], tile),
          const SizedBox(height: 12),
        ],
        if (!_hiddenInsights.contains('subscriptions')) ...[
          _buildSkeletonSurface(width: 150, height: 18, radius: 8),
          const SizedBox(height: 12),
        ],
        tile(62),
      ],
    );
  }
  */

  Widget _buildSkeletonSectionHeader({
    required double titleWidth,
    required double trailingWidth,
    double inset = 20,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: inset),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _buildSkeletonSurface(width: titleWidth, height: 17, radius: 8),
          _buildSkeletonSurface(width: trailingWidth, height: 13, radius: 7),
        ],
      ),
    );
  }

  Widget _buildSkeletonGroupedTransactions(bool isDarkMode) {
    return _buildSkeletonSurface(
      radius: 20,
      isDarkMode: isDarkMode,
      child: Column(
        children: List.generate(
          5,
          (index) =>
              _buildSkeletonTransactionRow(grouped: true, isLast: index == 4),
        ),
      ),
    );
  }

  Widget _buildSkeletonTransactionRow({
    bool grouped = false,
    bool isLast = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: Column(
        children: [
          Row(
            children: [
              _buildSkeletonSurface(width: 42, height: 42, radius: 21),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSkeletonSurface(width: 118, height: 13, radius: 7),
                    const SizedBox(height: 8),
                    _buildSkeletonSurface(width: 76, height: 10, radius: 6),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _buildSkeletonSurface(width: 64, height: 13, radius: 7),
            ],
          ),
          if (grouped && !isLast)
            const Padding(
              padding: EdgeInsets.only(left: 56, top: 13),
              child: Divider(height: 1),
            ),
        ],
      ),
    );
  }

  Widget _buildSkeletonSurface({
    double? width,
    double? height,
    double radius = 12,
    bool isDarkMode = false,
    Widget? child,
  }) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF222228) : const Color(0xFFF4F4F5),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: child,
    );
  }
  //#endregion

  //#region Atmospheric Hero Section (Say Style with Black Gradient Shadow in Light Mode)
  Widget _buildSayHeroSection(bool isDarkMode, HideBalanceService hideService) {
    final topPadding = MediaQuery.of(context).padding.top;
    const lightHeroTint = Color(0xFF141418);
    const lightHeroBase = Colors.white;
    final lightHeroColors = [1.0, 0.99, 0.96, 0.91, 0.83, 0.72, 0.56, 0.36, 0.0]
        .map((opacity) => Color.lerp(lightHeroBase, lightHeroTint, opacity)!)
        .toList();

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDarkMode
              ? const [
                  Color(0xFF16161B), // Elegant deep graphite at status bar
                  Color(0xFF202026), // Soft natural lift into top bar
                  Color(
                    0xFF2A2A33,
                  ), // Rising luminous tone approaching spent label
                  Color(
                    0xFF33333F,
                  ), // Peak luminous aura centered across the price number
                  Color(
                    0xFF2A2A34,
                  ), // Soft glow continuing through account selector
                  Color(0xFF1F1F26), // Gentle decay above action buttons
                  Color(0xFF15151A), // Soft ambient depth at buttons
                  Color(0xFF0E0E12), // Deep shadow below buttons
                  Color(0xFF09090B), // Flawless blend into page background
                ]
              : lightHeroColors,
          stops: isDarkMode
              ? const [0.0, 0.16, 0.30, 0.44, 0.58, 0.70, 0.82, 0.92, 1.0]
              : const [0.0, 0.15, 0.30, 0.45, 0.60, 0.72, 0.82, 0.91, 1.0],
        ),
      ),
      padding: EdgeInsets.only(
        top: topPadding > 0 ? topPadding : 12,
        bottom: isDarkMode ? 40 : 60,
      ),
      child: Column(
        children: [
          _buildSayTopBar(isDarkMode, hideService),
          const SizedBox(height: 6),
          _buildSayHeroHeader(isDarkMode, hideService),
          const SizedBox(height: 30),
          _buildSayActionRow(isDarkMode),
        ],
      ),
    );
  }
  //#endregion

  //#region Top App Bar (Say Style)
  Widget _buildSayTopBar(bool isDarkMode, HideBalanceService hideService) {
    final isIOS = Platform.isIOS;

    final topBarGlassSettings = LiquidGlassSettings(
      thickness: 14,
      blur: 10,
      glassColor: isDarkMode
          ? Colors.white.withValues(alpha: 0.12)
          : Colors.white.withValues(alpha: 0.20),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          // Left: User Profile Avatar
          isIOS
              ? GlassButton(
                  width: 38,
                  height: 38,
                  shape: const LiquidOval(),
                  useOwnLayer: true,
                  settings: topBarGlassSettings,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) =>
                            SettingsScreen(onLocaleChanged: (locale) {}),
                      ),
                    );
                  },
                  icon: const Icon(
                    Icons.person_rounded,
                    size: 19,
                    color: Colors.white,
                  ),
                )
              : Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) =>
                            SettingsScreen(onLocaleChanged: (locale) {}),
                      ),
                    ),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.25),
                          width: 1,
                        ),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.person_rounded,
                          size: 20,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),

          const SizedBox(width: 10),
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: isIOS
                  ? IosSingleTapContextMenu(
                      actions: [
                        IosContextMenuAction(
                          id: 'this_month',
                          title: context.l10n.thisMonth,
                          iconSystemName: 'calendar',
                        ),
                        IosContextMenuAction(
                          id: 'last_month',
                          title: context.l10n.lastMonth,
                          iconSystemName: 'clock.arrow.circlepath',
                        ),
                        const IosContextMenuDivider(),
                        IosContextMenuAction(
                          id: 'by_month',
                          title: context.l10n.byMonth,
                          iconSystemName: 'calendar.day.timeline.left',
                        ),
                        IosContextMenuAction(
                          id: 'custom_range',
                          title: context.l10n.customRangeDots,
                          iconSystemName: 'calendar.badge.clock',
                        ),
                      ],
                      onSelected: (id) async {
                        final now = DateTime.now();
                        if (id == 'this_month') {
                          setState(() {
                            _startDate = DateTime(now.year, now.month, 1);
                            _endDate = DateTime(now.year, now.month + 1, 0);
                          });
                          _refreshHeroSpend();
                        } else if (id == 'last_month') {
                          setState(() {
                            _startDate = DateTime(now.year, now.month - 1, 1);
                            _endDate = DateTime(now.year, now.month, 0);
                          });
                          _refreshHeroSpend();
                        } else if (id == 'by_month') {
                          // Let the iOS context-menu dismissal finish before
                          // pushing the glass sheet onto the same navigator.
                          await Future<void>.delayed(
                            const Duration(milliseconds: 250),
                          );
                          if (!mounted) return;
                          await _pickMonthPicker(context);
                        } else if (id == 'custom_range') {
                          await Future<void>.delayed(
                            const Duration(milliseconds: 250),
                          );
                          if (!mounted) return;
                          await _pickCustomDateRange(context);
                        }
                      },
                      child: SizedBox(
                        height: 42,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              Localizations.localeOf(context).languageCode ==
                                      'ar'
                                  ? 'الفترة'
                                  : 'PERIOD',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                                color: Colors.white.withValues(alpha: 0.68),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _formattedDateRange,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                                const SizedBox(width: 3),
                                Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 16,
                                  color: Colors.white.withValues(alpha: 0.9),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    )
                  : Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () =>
                            _showDateRangeModalSheetAndroid(isDarkMode),
                        borderRadius: BorderRadius.circular(19),
                        child: SizedBox(
                          height: 42,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                Localizations.localeOf(context).languageCode ==
                                        'ar'
                                    ? 'الفترة'
                                    : 'PERIOD',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white.withValues(alpha: 0.68),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      _formattedDateRange,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                        letterSpacing: -0.2,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 3),
                                  Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    size: 16,
                                    color: Colors.white.withValues(alpha: 0.88),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
            ),
          ),

          // Right: Analytics Chart Icon
          isIOS
              ? GlassButton(
                  width: 38,
                  height: 38,
                  shape: const LiquidOval(),
                  useOwnLayer: true,
                  settings: topBarGlassSettings,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const FinancialAnalyticsScreen(),
                      ),
                    );
                  },
                  icon: const Icon(
                    Icons.auto_graph_rounded,
                    size: 19,
                    color: Colors.white,
                  ),
                )
              : Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const FinancialAnalyticsScreen(),
                      ),
                    ),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.25),
                          width: 1,
                        ),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.auto_graph_rounded,
                          size: 19,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
        ],
      ),
    );
  }

  void _showDateRangeModalSheetAndroid(bool isDarkMode) {
    HapticFeedback.selectionClick();
    final now = DateTime.now();
    final isThisMonth =
        _startDate.year == now.year &&
        _startDate.month == now.month &&
        _startDate.day == 1 &&
        _endDate.day == DateTime(now.year, now.month + 1, 0).day;
    final prevMonthDate = DateTime(now.year, now.month - 1, 1);
    final isLastMonth =
        _startDate.year == prevMonthDate.year &&
        _startDate.month == prevMonthDate.month &&
        _startDate.day == 1 &&
        _endDate.day == DateTime(now.year, now.month, 0).day;
    final isByMonth =
        !isThisMonth &&
        !isLastMonth &&
        _startDate.day == 1 &&
        _endDate.day == DateTime(_startDate.year, _startDate.month + 1, 0).day;
    final isCustom = !isThisMonth && !isLastMonth && !isByMonth;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          decoration: BoxDecoration(
            color: isDarkMode ? const Color(0xFF18181B) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(
              color: isDarkMode
                  ? const Color(0xFF27272A)
                  : const Color(0xFFE4E4E7),
              width: 1,
            ),
          ),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  height: 4,
                  width: 36,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: isDarkMode ? Colors.grey[800] : Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    context.l10n.selectDateRange,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: isDarkMode ? Colors.white : Colors.black,
                      letterSpacing: -0.3,
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                    ),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _buildDateRangeSheetItem(
                ctx: ctx,
                title: context.l10n.thisMonth,
                icon: Icons.calendar_today_rounded,
                isSelected: isThisMonth,
                isDarkMode: isDarkMode,
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() {
                    _startDate = DateTime(now.year, now.month, 1);
                    _endDate = DateTime(now.year, now.month + 1, 0);
                  });
                  _refreshHeroSpend();
                },
              ),
              const SizedBox(height: 8),
              _buildDateRangeSheetItem(
                ctx: ctx,
                title: context.l10n.lastMonth,
                icon: Icons.history_rounded,
                isSelected: isLastMonth,
                isDarkMode: isDarkMode,
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() {
                    _startDate = DateTime(now.year, now.month - 1, 1);
                    _endDate = DateTime(now.year, now.month, 0);
                  });
                  _refreshHeroSpend();
                },
              ),
              const SizedBox(height: 8),
              _buildDateRangeSheetItem(
                ctx: ctx,
                title: context.l10n.byMonth,
                icon: Icons.calendar_month_rounded,
                isSelected: isByMonth,
                isDarkMode: isDarkMode,
                onTap: () async {
                  Navigator.pop(ctx);
                  await _pickMonthPicker(context);
                },
              ),
              const SizedBox(height: 8),
              _buildDateRangeSheetItem(
                ctx: ctx,
                title: context.l10n.customRangeDots,
                icon: Icons.date_range_rounded,
                isSelected: isCustom,
                isDarkMode: isDarkMode,
                onTap: () async {
                  Navigator.pop(ctx);
                  await _pickCustomDateRange(context);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDateRangeSheetItem({
    required BuildContext ctx,
    required String title,
    required IconData icon,
    required bool isDarkMode,
    required VoidCallback onTap,
    bool isSelected = false,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: isSelected
                ? (isDarkMode
                      ? Colors.white.withValues(alpha: 0.12)
                      : Colors.black.withValues(alpha: 0.06))
                : (isDarkMode
                      ? const Color(0xFF27272A).withValues(alpha: 0.45)
                      : const Color(0xFFF4F4F5)),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected
                  ? (isDarkMode ? Colors.white : Colors.black)
                  : Colors.transparent,
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: isSelected
                    ? (isDarkMode ? Colors.white : Colors.black)
                    : (isDarkMode ? Colors.grey[400] : Colors.grey[600]),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                    color: isDarkMode ? Colors.white : Colors.black,
                  ),
                ),
              ),
              if (isSelected)
                Icon(
                  Icons.check_circle_rounded,
                  size: 18,
                  color: isDarkMode ? Colors.white : Colors.black,
                ),
            ],
          ),
        ),
      ),
    );
  }
  //#endregion

  //#region Hero Header (Say Style - Spent & Balance)
  Widget _buildSayHeroHeader(bool isDarkMode, HideBalanceService hideService) {
    final isRtl = Directionality.of(context) == ui.TextDirection.rtl;
    final isIOS = Platform.isIOS;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isAsset = _selectedAccount.isAsset;
    final assetPurchasePrice = _selectedAccount.purchasePrice;
    final hasAssetCostBasis =
        isAsset &&
        _selectedAccount.hasExplicitPurchasePrice &&
        assetPurchasePrice != null &&
        assetPurchasePrice > 0;
    final assetCostBasis =
        (_selectedAccount.propertyCategory == 'fund' ||
                _selectedAccount.propertyCategory == 'business') &&
            (_selectedAccount.totalInvestedAmount ?? 0) > 0
        ? _selectedAccount.totalInvestedAmount!
        : (assetPurchasePrice ?? 0);
    final assetValueChange = _selectedAccount.balance - assetCostBasis;
    final lastAssetValuation = _selectedAccount.lastValuationDate;
    final isOldAssetValuation =
        lastAssetValuation == null ||
        DateTime.now().difference(lastAssetValuation).inDays > 30;

    String heroTitle;
    if (isAsset) {
      if (isOldAssetValuation) {
        heroTitle = context.l10n.recordedValue;
      } else {
        final cat = _selectedAccount.propertyCategory?.toLowerCase();
        switch (cat) {
          case 'car':
            heroTitle = context.l10n.currentCarValue;
            break;
          case 'apartment':
            heroTitle = context.l10n.currentPropertyValue;
            break;
          case 'business':
            heroTitle = context.l10n.currentBusinessValue;
            break;
          case 'fund':
            heroTitle = context.l10n.currentFundValue;
            break;
          default:
            heroTitle = context.l10n.currentAssetValue;
            break;
        }
      }
    } else {
      heroTitle = context.l10n.monthlySpent;
    }

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: (_) => _heroDragDistance = 0,
      onHorizontalDragUpdate: (details) =>
          _heroDragDistance += details.primaryDelta ?? 0,
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        final isSwipeLeft = velocity < -120 || _heroDragDistance < -35;
        final isSwipeRight = velocity > 120 || _heroDragDistance > 35;

        if (isRtl) {
          // RTL (Arabic): Swiping right advances to next wallet, swiping left goes to previous
          if (isSwipeRight) {
            _switchToNextAccount(isRtl: true);
          } else if (isSwipeLeft) {
            _switchToPreviousAccount(isRtl: true);
          }
        } else {
          // LTR (English): Swiping left advances to next wallet, swiping right goes to previous
          if (isSwipeLeft) {
            _switchToNextAccount(isRtl: false);
          } else if (isSwipeRight) {
            _switchToPreviousAccount(isRtl: false);
          }
        }
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isAsset)
              _buildAssetHeroValueLayout(
                heroTitle: heroTitle,
                isDarkMode: isDarkMode,
                isAr: isAr,
                isRtl: isRtl,
                hideService: hideService,
                hasCostBasis: hasAssetCostBasis,
                costBasis: assetCostBasis,
                valueChange: assetValueChange,
                lastValuation: lastAssetValuation,
              )
            else ...[
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  HapticFeedback.lightImpact();
                  hideService.toggle();
                },
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            heroTitle,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Colors.white.withValues(alpha: 0.78),
                            ),
                          ),
                          if (_homeData == null && _isLoading && !isAsset) ...[
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 12,
                              height: 12,
                              child: CircularProgressIndicator(
                                strokeWidth: 1.6,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.white.withValues(alpha: 0.7),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 5),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        transitionBuilder: (child, animation) {
                          final offsetTween = Tween<Offset>(
                            begin: Offset(_heroSlideFromLeft ? -0.18 : 0.18, 0),
                            end: Offset.zero,
                          );
                          return FadeTransition(
                            opacity: animation,
                            child: SlideTransition(
                              position: offsetTween.animate(
                                CurvedAnimation(
                                  parent: animation,
                                  curve: Curves.easeOutCubic,
                                ),
                              ),
                              child: child,
                            ),
                          );
                        },
                        child: KeyedSubtree(
                          key: ValueKey('spent_hero_$_selectedAccountId'),
                          child: (!isAsset && _homeData == null)
                              ? Text(
                                  hideService.isHidden ? '••••' : '—',
                                  style: const TextStyle(
                                    fontSize: 44,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: -1.1,
                                    color: Colors.white,
                                  ),
                                )
                              : _buildBlurrableNumber(
                                  isAsset
                                      ? _selectedAccount.balance
                                      : _heroPeriodSpent,
                                  const TextStyle(
                                    fontSize: 44,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: -1.1,
                                    color: Colors.white,
                                  ),
                                  hideService.isHidden,
                                  currencyCode: _selectedAccount.isAll
                                      ? (_currencyCode ?? _selectedAccount.currency)
                                      : _selectedAccount.currency,
                                ),
                        ),
                      ),
                      if (isAsset) ...[
                        const SizedBox(height: 4),
                        if (lastAssetValuation != null)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.history_toggle_off_rounded,
                                size: 13,
                                color: Colors.white.withValues(alpha: 0.7),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${context.l10n.lastValuation2} ${DateFormat('d MMM yyyy', isAr ? 'ar' : 'en').format(lastAssetValuation)}',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.white.withValues(alpha: 0.76),
                                ),
                              ),
                            ],
                          ),
                        if (hasAssetCostBasis) ...[
                          const SizedBox(height: 5),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${context.l10n.sincePurchase}  ',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.white.withValues(alpha: 0.76),
                                ),
                              ),
                              Flexible(
                                child: Text(
                                  hideService.isHidden
                                      ? '••••'
                                      : '${assetValueChange > 0
                                            ? '+'
                                            : assetValueChange < 0
                                            ? '−'
                                            : ''}${NumberFormat('#,##0.##', 'en_US').format(assetValueChange.abs())} ${getCurrencySymbol(_selectedAccount.currency, isAr: isAr)} (${assetValueChange > 0
                                            ? '+'
                                            : assetValueChange < 0
                                            ? '−'
                                            : ''}${(assetValueChange.abs() / assetCostBasis * 100).toStringAsFixed(1)}%)',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: hideService.isHidden
                                        ? Colors.white
                                        : assetValueChange > 0
                                        ? const Color(0xFF10B981)
                                        : assetValueChange < 0
                                        ? const Color(0xFFFF6B6B)
                                        : Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ] else if (_heroPeriodIncludesToday) ...[
                        const SizedBox(height: 4),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          textDirection: isRtl
                              ? ui.TextDirection.rtl
                              : ui.TextDirection.ltr,
                          children: [
                            Text(
                              context.l10n.today,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: Colors.white.withValues(alpha: 0.76),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '·',
                              style: TextStyle(
                                fontSize: 15,
                                color: Colors.white.withValues(alpha: 0.62),
                              ),
                            ),
                            const SizedBox(width: 6),
                            if (_homeData == null)
                              Text(
                                hideService.isHidden ? '••••' : '—',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white.withValues(alpha: 0.90),
                                ),
                              )
                            else
                              _buildBlurrableNumber(
                                _heroTodaySpent,
                                TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white.withValues(alpha: 0.90),
                                ),
                                hideService.isHidden,
                                currencyCode: _selectedAccount.isAll
                                    ? (_currencyCode ?? _selectedAccount.currency)
                                    : _selectedAccount.currency,
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 14),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.10),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Transform.translate(
                      offset: const Offset(6, 0),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 200),
                                  transitionBuilder: (child, animation) =>
                                      FadeTransition(
                                        opacity: animation,
                                        child: child,
                                      ),
                                  child: KeyedSubtree(
                                    key: ValueKey(
                                      'account_switcher_$_selectedAccountId',
                                    ),
                                    child: isIOS
                                        ? IosSingleTapContextMenu(
                                            actions:
                                                buildHeroAccountMenuActions(
                                                  accounts: _heroAccounts,
                                                  selectedAccountId:
                                                      _selectedAccountId,
                                                  allAccountsTitle:
                                                      context.l10n.allAccounts,
                                                  isAr: isAr,
                                                ),
                                            onSelected: (id) {
                                              if (id.startsWith('acc_')) {
                                                final accId = id.substring(4);
                                                final targetAcc = _heroAccounts
                                                    .firstWhere(
                                                      (a) => a.id == accId,
                                                      orElse: () =>
                                                          _heroAccounts.first,
                                                    );
                                                final curIdx = _heroAccounts
                                                    .indexWhere(
                                                      (a) =>
                                                          a.id ==
                                                          _selectedAccountId,
                                                    );
                                                final targetIdx = _heroAccounts
                                                    .indexWhere(
                                                      (a) => a.id == accId,
                                                    );
                                                final isMovingForward =
                                                    targetIdx > curIdx;
                                                setState(() {
                                                  _heroSlideFromLeft = isRtl
                                                      ? isMovingForward
                                                      : !isMovingForward;
                                                  _selectedAccountId =
                                                      targetAcc.id;
                                                });
                                                _refreshHeroSpend();
                                                _syncWalletsCarouselToSelected();
                                              } else if (id == 'add_account') {
                                                _showAddAccountModal();
                                              } else if (id ==
                                                  'manage_accounts') {
                                                _showManageAccountsModal();
                                              }
                                            },
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    vertical: 2,
                                                  ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    isAsset
                                                        ? context
                                                              .l10n
                                                              .assetLabel
                                                        : (isRtl
                                                              ? 'الحساب'
                                                              : 'ACCOUNT'),
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: Colors.white
                                                          .withValues(
                                                            alpha: 0.90,
                                                          ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 2),
                                                  Icon(
                                                    Icons
                                                        .keyboard_arrow_down_rounded,
                                                    size: 15,
                                                    color: Colors.white
                                                        .withValues(
                                                          alpha: 0.90,
                                                        ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          )
                                        : Material(
                                            color: Colors.transparent,
                                            child: InkWell(
                                              onTap: () {
                                                HapticFeedback.selectionClick();
                                                _showAccountSwitcherModal();
                                              },
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      vertical: 2,
                                                    ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Text(
                                                      isAsset
                                                          ? context
                                                                .l10n
                                                                .assetLabel
                                                          : (isRtl
                                                                ? 'الحساب'
                                                                : 'ACCOUNT'),
                                                      style: TextStyle(
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: Colors.white
                                                            .withValues(
                                                              alpha: 0.90,
                                                            ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 2),
                                                    Icon(
                                                      Icons
                                                          .keyboard_arrow_down_rounded,
                                                      size: 15,
                                                      color: Colors.white
                                                          .withValues(
                                                            alpha: 0.90,
                                                          ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Align(
                                        alignment:
                                            AlignmentDirectional.centerStart,
                                        child: Text(
                                          _selectedAccount.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          if (!isAsset) ...[
                            const SizedBox(width: 10),
                            Container(
                              width: 1,
                              height: 38,
                              color: Colors.white.withValues(alpha: 0.16),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  HapticFeedback.lightImpact();
                                  hideService.toggle();
                                },
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _selectedAccount.isCreditCard
                                          ? (_selectedAccount.computedAvailableCredit != null
                                              ? (context.l10n.availableCreditUpper)
                                              : (context.l10n.youOweUpper))
                                          : (context.l10n.balance),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: isRtl ? 0 : 0.4,
                                        color: Colors.white.withValues(
                                          alpha: 0.68,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    if (_selectedAccount.isAll &&
                                        !_allAccountsDisplay.isConvertedComplete &&
                                        _allAccountsDisplay.hasAmount)
                                      Text(
                                        hideService.isHidden
                                            ? '••••••'
                                            : _allAccountsDisplay
                                                  .amountsByCurrency
                                                  .entries
                                                  .map(
                                                    (e) =>
                                                        '${NumberFormat('#,##0.##', 'en_US').format(e.value)} ${e.key}',
                                                  )
                                                  .join(' + '),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -0.3,
                                          color: Colors.white,
                                        ),
                                      )
                                    else if (_selectedAccount.isAll &&
                                        _customAccounts.isEmpty &&
                                        _homeData == null)
                                      Text(
                                        hideService.isHidden ? '••••' : '—',
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -0.3,
                                          color: Colors.white,
                                        ),
                                      )
                                    else
                                      _buildBlurrableNumber(
                                        _selectedAccount.isCreditCard
                                            ? (_selectedAccount.computedAvailableCredit ??
                                                _selectedAccount.balance)
                                            : _selectedAccount.balance,
                                        const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -0.3,
                                          color: Colors.white,
                                        ),
                                        hideService.isHidden,
                                        currencyCode: _selectedAccount.isAll
                                            ? (_allAccountsDisplay.baseCurrency)
                                            : _selectedAccount.currency,
                                      ),
                                    if (_selectedAccount.isAll &&
                                        _creditDebtSummary.hasDebt) ...[
                                      const SizedBox(height: 4),
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            context.l10n.youOwePrefix,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.white.withValues(
                                                alpha: 0.72,
                                              ),
                                            ),
                                          ),
                                          if (_creditDebtSummary
                                                  .isConvertedComplete &&
                                              _creditDebtSummary
                                                      .convertedTotal !=
                                                  null)
                                            Flexible(
                                              child: _buildBlurrableNumber(
                                                _creditDebtSummary
                                                    .convertedTotal!,
                                                TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  color: Colors.white
                                                      .withValues(alpha: 0.9),
                                                ),
                                                hideService.isHidden,
                                                currencyCode: _creditDebtSummary
                                                    .baseCurrency,
                                              ),
                                            )
                                          else
                                            Flexible(
                                              child: Text(
                                                hideService.isHidden
                                                    ? '••••••'
                                                    : _creditDebtSummary
                                                          .debtsByCurrency
                                                          .entries
                                                          .map(
                                                            (e) =>
                                                                '${NumberFormat('#,##0.##', 'en_US').format(e.value)} ${e.key}',
                                                          )
                                                          .join(' + '),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  color: Colors.white
                                                      .withValues(alpha: 0.9),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ] else if (_selectedAccount.isCreditCard &&
                                        _selectedAccount.computedAvailableCredit !=
                                            null) ...[
                                      const SizedBox(height: 4),
                                      GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () {
                                          HapticFeedback.lightImpact();
                                          CreditCardDetailsModal.show(
                                            context,
                                            cardAccount: _selectedAccount,
                                            availableSpendableAccounts:
                                                _customAccounts,
                                            onUpdated: () =>
                                                _loadHomeData(forceRefresh: true),
                                          );
                                        },
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              context.l10n.youOwePrefix,
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                color: Colors.white.withValues(
                                                  alpha: 0.72,
                                                ),
                                              ),
                                            ),
                                            Flexible(
                                              child: _buildBlurrableNumber(
                                                _selectedAccount.balance,
                                                TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  color: Colors.white.withValues(
                                                    alpha: 0.9,
                                                  ),
                                                ),
                                                hideService.isHidden,
                                                currencyCode:
                                                    _selectedAccount.currency,
                                              ),
                                            ),
                                            const SizedBox(width: 2),
                                            Icon(
                                              Icons.chevron_right_rounded,
                                              size: 14,
                                              color: Colors.white.withValues(
                                                alpha: 0.75,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAssetHeroValueLayout({
    required String heroTitle,
    required bool isDarkMode,
    required bool isAr,
    required bool isRtl,
    required HideBalanceService hideService,
    required bool hasCostBasis,
    required double costBasis,
    required double valueChange,
    required DateTime? lastValuation,
  }) {
    final changeColor = hideService.isHidden
        ? Colors.white
        : valueChange > 0
        ? const Color(0xFF10B981)
        : valueChange < 0
        ? const Color(0xFFEF4444)
        : Colors.white;
    final changeSign = valueChange > 0
        ? '+'
        : valueChange < 0
        ? '−'
        : '';
    final changePercent = costBasis > 0
        ? '$changeSign${(valueChange.abs() / costBasis * 100).toStringAsFixed(1)}%'
        : '';
    final valuationDate = lastValuation == null
        ? null
        : DateFormat(
            'd MMM yyyy',
            isAr ? 'ar' : 'en',
          ).format(lastValuation.toLocal());

    void selectAccount(String id) {
      final targetIndex = _heroAccounts.indexWhere((account) => account.id == id);
      if (targetIndex < 0) return;
      final currentIndex = _heroAccounts.indexWhere(
        (account) => account.id == _selectedAccountId,
      );
      final isMovingForward = targetIndex > currentIndex;
      setState(() {
        _heroSlideFromLeft = isRtl ? isMovingForward : !isMovingForward;
        _selectedAccountId = id;
      });
      _refreshHeroSpend();
      _syncWalletsCarouselToSelected();
    }

    final accountPicker = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * 0.60,
          ),
          child: Text(
            _selectedAccount.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 2),
        const Icon(
          Icons.keyboard_arrow_down_rounded,
          size: 16,
          color: Colors.white,
        ),
      ],
    );

    final accountControl = Platform.isIOS
        ? IosSingleTapContextMenu(
            actions: buildHeroAccountMenuActions(
              accounts: _heroAccounts,
              selectedAccountId: _selectedAccountId,
              allAccountsTitle: context.l10n.allAccounts,
              isAr: Localizations.localeOf(context).languageCode == 'ar',
            ),
            onSelected: (id) {
              if (id.startsWith('acc_')) {
                selectAccount(id.substring(4));
              } else if (id == 'add_account') {
                _showAddAccountModal();
              } else if (id == 'manage_accounts') {
                _showManageAccountsModal();
              }
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: accountPicker,
            ),
          )
        : Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                _showAccountSwitcherModal();
              },
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: accountPicker,
              ),
            ),
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.lightImpact();
            hideService.toggle();
          },
          child: SizedBox(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  heroTitle,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.78),
                  ),
                ),
                const SizedBox(height: 15),
                SizedBox(
                  width: double.infinity,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: isRtl
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: KeyedSubtree(
                        key: ValueKey('asset_hero_$_selectedAccountId'),
                        child: _buildBlurrableNumber(
                          _selectedAccount.balance,
                          const TextStyle(
                            fontSize: 46,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -1.1,
                            color: Colors.white,
                          ),
                          hideService.isHidden,
                          currencyCode: _selectedAccount.currency,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: accountControl,
        ),
        if (hasCostBasis || valuationDate != null) ...[
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: isDarkMode ? 0.08 : 0.10),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (hasCostBasis)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.l10n.valueDifference,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.white.withValues(alpha: 0.72),
                          ),
                        ),
                        const SizedBox(height: 7),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: _buildBlurrableNumber(
                            valueChange,
                            TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: changeColor,
                            ),
                            hideService.isHidden,
                            prefix: valueChange > 0 ? '+' : '',
                            currencyCode: _selectedAccount.currency,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          hideService.isHidden ? '••%' : changePercent,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: changeColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (hasCostBasis && valuationDate != null) ...[
                  const SizedBox(width: 13),
                  Container(
                    width: 1,
                    height: 55,
                    color: Colors.white.withValues(alpha: 0.19),
                  ),
                  const SizedBox(width: 13),
                ],
                if (valuationDate != null)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.l10n.lastValuation2,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.white.withValues(alpha: 0.72),
                          ),
                        ),
                        const SizedBox(height: 7),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            valuationDate,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
  //#endregion

  //#region 4 Circular Action Buttons (Say Style: Add, Voice, Receipt, More)
  Widget _buildSayActionRow(bool isDarkMode) {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';

    if (_selectedAccount.isAsset) {
      return _buildAssetSayActionRow(isDarkMode, isAr);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          // Primary action: visually distinct from the secondary quick actions.
          Transform.translate(
            offset: const Offset(0, -11),
            child: Platform.isIOS
                ? GlassButton.custom(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      _showUnifiedAddModal();
                    },
                    width: 172,
                    height: 52,
                    shape: const LiquidRoundedRectangle(borderRadius: 30),
                    useOwnLayer: false,
                    useSystemGlassStyle: false,
                    persistPressOnDrag: false,
                    interactionScale: 0.96,
                    stretch: 0,
                    settings: LiquidGlassSettings(
                      thickness: 16,
                      blur: 10,
                      glassColor: Colors.white.withValues(alpha: 0.20),
                    ),
                    child: Center(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            AppIcons.add(isIOS: true),
                            size: 16,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              context.l10n.addTransaction,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        _showUnifiedAddModal();
                      },
                      borderRadius: BorderRadius.circular(30),
                      child: Container(
                        width: 172,
                        height: 54,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.22),
                          ),
                        ),
                        child: Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                AppIcons.add(isIOS: false),
                                size: 16,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  context.l10n.addTransaction,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
          ),

          const SizedBox(width: 10),

          // 2. Voice (🎙️)
          VoiceExpenseButton(
            isDarkMode: isDarkMode,
            isCircular: true,
            isInHero: true,
            onResult: (result) {
              if (result.isSuccess) {
                _showUnifiedAddModal(prefillFromVoice: result);
              } else {
                MessageService.showError(
                  context: context,
                  message:
                      result.errorMessage ?? context.l10n.voiceAnalysisFailed,
                );
              }
            },
          ),

          const SizedBox(width: 10),

          // 3. Receipt Scanner (🧾)
          _buildCircularActionItem(
            icon: AppIcons.scan(isIOS: Platform.isIOS),
            label: context.l10n.receipt,
            isDarkMode: isDarkMode,
            onTap: () => _showReceiptScannerModal(isDarkMode, isAr),
          ),

          const SizedBox(width: 10),

          // 4. More (••• with Native iOS Popover Menu via CNPopupMenuButton)
          _buildMoreActionButton(isDarkMode),
        ],
        ),
      ),
    );
  }

  Widget _buildAssetSayActionRow(bool isDarkMode, bool isAr) {
    final cat = _selectedAccount.propertyCategory?.toLowerCase();
    final isFourAsset =
        cat == 'car' ||
        cat == 'apartment' ||
        cat == 'business' ||
        cat == 'other' ||
        cat == 'somethingelse';

    final List<({String id, String label, IconData icon})> actions;

    if (cat == 'fund') {
      actions = [
        (id: 'topup', label: context.l10n.topUp4, icon: Icons.add_rounded),
        (
          id: 'withdraw',
          label: context.l10n.withdraw3,
          icon: Icons.remove_rounded,
        ),
        (
          id: 'valuation',
          label: context.l10n.update2,
          icon: Icons.show_chart_rounded,
        ),
        (id: 'more', label: context.l10n.more, icon: Icons.more_horiz_rounded),
      ];
    } else if (isFourAsset) {
      // Car, Apartment, Business, Something else you own:
      // 1. Add Transaction -> 2. Capital -> 3. Record value -> 4. More
      actions = [
        (
          id: 'add_transaction',
          label: context.l10n.addTransaction,
          icon: AppIcons.add(isIOS: Platform.isIOS),
        ),
        (
          id: 'capital',
          label: context.l10n.capitalLabel,
          icon: Icons.swap_vert_rounded,
        ),
        (
          id: 'valuation',
          label: context.l10n.recordValue,
          icon: Icons.show_chart_rounded,
        ),
        (id: 'more', label: context.l10n.more, icon: Icons.more_horiz_rounded),
      ];
    } else {
      // Stocks & Crypto or other non-four-asset categories: keep original 4-button layout
      actions = [
        (
          id: 'income',
          label: context.l10n.income2,
          icon: Icons.arrow_downward_rounded,
        ),
        (
          id: 'expense',
          label: context.l10n.expense2,
          icon: Icons.arrow_upward_rounded,
        ),
        (
          id: 'valuation',
          label: context.l10n.update2,
          icon: Icons.show_chart_rounded,
        ),
        (id: 'more', label: context.l10n.more, icon: Icons.more_horiz_rounded),
      ];
    }

    void openOperatingSheet({bool initialIsIncome = true}) {
      HapticFeedback.lightImpact();
      AssetAccountDetailsModal.showOperatingTransactionSheet(
        context,
        account: _selectedAccount,
        availableFinancialAccounts: _customAccounts
            .where((account) => account.isLiquidPaymentAccount)
            .toList(),
        initialIsIncome: initialIsIncome,
        onAccountUpdated: _refreshAfterAssetMutation,
      );
    }

    final actionWidgets = actions.asMap().entries.map((entry) {
      final act = entry.value;
      if (act.id == 'more') {
        return _buildMoreActionButton(
          isDarkMode,
          assetAccount: _selectedAccount,
        );
      }
      return _buildCircularActionItem(
        icon: act.icon,
        label: act.label,
        isDarkMode: isDarkMode,
        iconColor: Colors.white,
        assetStyle: true,
        emphasized: entry.key == 0,
        onTap: () {
          if (act.id == 'add_transaction' ||
              act.id == 'income' ||
              act.id == 'expense') {
            openOperatingSheet(initialIsIncome: act.id != 'expense');
            return;
          }
          HapticFeedback.lightImpact();
          if (act.id == 'capital' && isFourAsset) {
            AssetAccountDetailsModal.showCapitalSheet(
              context,
              account: _selectedAccount,
              availableFinancialAccounts: _customAccounts
                  .where((account) => account.isLiquidPaymentAccount)
                  .toList(),
              isTopUp: true,
              showModePicker: true,
              onAccountUpdated: _refreshAfterAssetMutation,
            );
            return;
          }
          if (act.id == 'valuation') {
            _showDirectAssetValuation(_selectedAccount);
            return;
          }
          _showAssetAccountDetailsModal(
            _selectedAccount,
            initialAction: act.id,
          );
        },
      );
    }).toList();

    if (isFourAsset) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final availableWidth = constraints.maxWidth - 40;
          // Match the cash hero's 172px primary action while keeping room
          // for the three 52px circular actions on narrower screens.
          final pillWidth = (availableWidth - 3 * 54.0).clamp(0.0, 172.0);
          final compact = availableWidth < 315;

          final primaryAction = Transform.translate(
            offset: const Offset(0, -11),
            child: Platform.isIOS
                ? GlassButton.custom(
                    onTap: openOperatingSheet,
                    width: pillWidth,
                    height: 52,
                    shape: const LiquidRoundedRectangle(borderRadius: 30),
                    useOwnLayer: false,
                    useSystemGlassStyle: false,
                    persistPressOnDrag: false,
                    interactionScale: 0.96,
                    stretch: 0,
                    settings: LiquidGlassSettings(
                      thickness: 16,
                      blur: 10,
                      glassColor: Colors.white.withValues(alpha: 0.20),
                    ),
                    child: Center(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            AppIcons.add(isIOS: true),
                            size: 16,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              context.l10n.addTransaction,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: compact ? 12 : 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: openOperatingSheet,
                      borderRadius: BorderRadius.circular(30),
                      child: Container(
                        width: pillWidth,
                        height: 54,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.22),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              AppIcons.add(isIOS: false),
                              size: 16,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                context.l10n.addTransaction,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: compact ? 12 : 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
          );

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                primaryAction,
                for (final entry in actionWidgets.asMap().entries.skip(1))
                  Expanded(
                    child: Center(
                      child: actions[entry.key].id == 'valuation'
                          ? Transform.translate(
                              offset: const Offset(0, 6),
                              child: entry.value,
                            )
                          : entry.value,
                    ),
                  ),
              ],
            ),
          );
        },
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: actionWidgets,
      ),
    );
  }

  void _showReceiptScannerModal(bool isDarkMode, bool isAr) {
    HapticFeedback.selectionClick();

    _showAdaptiveBottomSheet(
      showDragHandle: true,
      builder: (ctx, isGlass, _) {
        return Container(
          padding: EdgeInsets.fromLTRB(24, isGlass ? 8 : 16, 24, 28),
          decoration: isGlass
              ? const BoxDecoration(color: Colors.transparent)
              : BoxDecoration(
                  color: isDarkMode ? const Color(0xFF15151A) : Colors.white,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                  border: Border.all(
                    color: isDarkMode
                        ? const Color(0xFF27272A)
                        : const Color(0xFFE4E4E7),
                    width: 1.2,
                  ),
                ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!isGlass)
                Container(
                  width: 40,
                  height: 4.5,
                  decoration: BoxDecoration(
                    color: isDarkMode ? Colors.grey[700] : Colors.grey[300],
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              if (isGlass) const SizedBox(height: 12),
              const SizedBox(height: 22),
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: const Color(0xFF10B981).withValues(alpha: 0.25),
                    width: 1.5,
                  ),
                ),
                child: const Icon(
                  Icons.document_scanner_rounded,
                  size: 32,
                  color: Color(0xFF10B981),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                context.l10n.aiReceiptScanner,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: isDarkMode ? Colors.white : Colors.black,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                context.l10n.aiReceiptScannerDesc,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _showUnifiedAddModal();
                      },
                      icon: const Icon(Icons.edit_note_rounded, size: 18),
                      label: Text(
                        context.l10n.manual,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        foregroundColor: isDarkMode
                            ? Colors.white
                            : Colors.black,
                        side: BorderSide(
                          color: isDarkMode
                              ? const Color(0xFF27272A)
                              : const Color(0xFFE4E4E7),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        MessageService.showSuccess(
                          context: context,
                          message: context.l10n.aiCameraComingSoon,
                        );
                      },
                      icon: Icon(
                        Icons.camera_alt_rounded,
                        size: 18,
                        color: isDarkMode ? Colors.black : Colors.white,
                      ),
                      label: Text(
                        context.l10n.camera,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          color: isDarkMode ? Colors.black : Colors.white,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        backgroundColor: isDarkMode
                            ? Colors.white
                            : Colors.black,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
            ],
          ),
        );
      },
    );
  }

  void _showDirectAssetValuation(AccountItem account) {
    AssetAccountDetailsModal.showValuationSheet(
      context,
      account: account,
      onAccountUpdated: () async {
        if (!mounted) return;
        _invalidateAssetSummary();
        await _loadAccountOverrides();
        await _loadHomeData(forceRefresh: true);
        if (mounted) {
          setState(_invalidateAssetSummary);
        }
      },
    );
  }

  void _handleAssetMoreAction(String id, AccountItem account, bool isDarkMode) {
    switch (id) {
      case 'edit':
        _showAssetAccountDetailsModal(account);
        break;
      case 'record_value':
        _showDirectAssetValuation(account);
        break;
      case 'add_account':
        _showAddAccountModal();
        break;
      case 'arrange_tiles':
        _showArrangeAccountsSheet(isDarkMode);
        break;
    }
  }

  Widget _buildMoreActionButton(bool isDarkMode, {AccountItem? assetAccount}) {
    final isIOS = Platform.isIOS;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isAssetMenu = assetAccount != null;
    final isAllSelected = !isAssetMenu && _selectedAccount.isAll;

    if (isIOS) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GlassContainer(
            width: 52,
            height: 52,
            shape: const LiquidOval(),
            useOwnLayer: false,
            platformViewBackdrop: true,
            settings: LiquidGlassSettings(
              thickness: 16,
              blur: 10,
              glassColor: isAssetMenu
                  ? Colors.white.withValues(alpha: 0.12)
                  : isDarkMode
                  ? Colors.white.withValues(alpha: 0.18)
                  : Colors.white.withValues(alpha: 0.22),
            ),
            child: IosSingleTapContextMenu(
              actions: isAssetMenu
                  ? [
                      IosContextMenuAction(
                        id: 'edit',
                        title: context.l10n.edit,
                        iconSystemName: 'pencil',
                      ),
                      IosContextMenuAction(
                        id: 'record_value',
                        title: context.l10n.recordValue,
                        iconSystemName: 'chart.line.uptrend.xyaxis',
                      ),
                      const IosContextMenuDivider(),
                      IosContextMenuAction(
                        id: 'add_account',
                        title: context.l10n.addAccount,
                        iconSystemName: 'plus',
                      ),
                      IosContextMenuAction(
                        id: 'arrange_tiles',
                        title: context.l10n.arrangeAccounts,
                        iconSystemName: 'line.3.horizontal.decrease',
                      ),
                    ]
                  : isAllSelected
                  ? [
                      IosContextMenuAction(
                        id: 'add_account',
                        title: context.l10n.addAccount,
                        iconSystemName: 'plus',
                      ),
                      IosContextMenuAction(
                        id: 'manage_accounts',
                        title: context.l10n.manageAccounts,
                        iconSystemName: 'slider.horizontal.3',
                      ),
                      IosContextMenuAction(
                        id: 'arrange_tiles',
                        title: context.l10n.arrangeAccounts,
                        iconSystemName: 'line.3.horizontal.decrease',
                      ),
                    ]
                  : [
                      if (_selectedAccount.isCreditCard)
                        IosContextMenuAction(
                          id: 'credit_card_details',
                          title: isAr
                              ? 'تفاصيل البطاقة والفاتورة'
                              : 'Card details & bills',
                          iconSystemName: 'creditcard',
                        ),
                      IosContextMenuAction(
                        id: 'edit_account',
                        title: context.l10n.editAccount,
                        iconSystemName: 'pencil',
                      ),
                      IosContextMenuAction(
                        id: 'adjust_balance',
                        title: context.l10n.adjustBalance,
                        iconSystemName: 'slider.horizontal.3',
                      ),
                      const IosContextMenuDivider(),
                      IosContextMenuAction(
                        id: 'add_account',
                        title: context.l10n.addAccount,
                        iconSystemName: 'plus',
                      ),
                      IosContextMenuAction(
                        id: 'arrange_tiles',
                        title: context.l10n.arrangeAccounts,
                        iconSystemName: 'line.3.horizontal.decrease',
                      ),
                    ],
              onSelected: (id) {
                if (assetAccount != null) {
                  _handleAssetMoreAction(id, assetAccount, isDarkMode);
                  return;
                }
                switch (id) {
                  case 'credit_card_details':
                    CreditCardDetailsModal.show(
                      context,
                      cardAccount: _selectedAccount,
                      availableSpendableAccounts: _customAccounts,
                      onUpdated: () => _loadHomeData(forceRefresh: true),
                    );
                    break;
                  case 'edit_account':
                    _showEditAccountModal(_selectedAccount, isDarkMode, isAr);
                    break;
                  case 'adjust_balance':
                    _showAdjustBalanceModal(_selectedAccount, isDarkMode, isAr);
                    break;
                  case 'add_account':
                    _showAddAccountModal();
                    break;
                  case 'manage_accounts':
                    _showManageAccountsModal();
                    break;
                  case 'arrange_tiles':
                    _showArrangeAccountsSheet(isDarkMode);
                    break;
                }
              },
              child: const SizedBox(
                width: 52,
                height: 52,
                child: Center(
                  child: Icon(
                    CupertinoIcons.ellipsis,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            context.l10n.more,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Colors.white,
              shadows: isDarkMode
                  ? null
                  : [
                      Shadow(
                        color: Colors.black.withValues(alpha: 0.60),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
            ),
          ),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GlassContainer(
          width: 52,
          height: 52,
          shape: const LiquidOval(),
          useOwnLayer: false,
          settings: LiquidGlassSettings(
            thickness: 16,
            blur: 10,
            glassColor: isAssetMenu
                ? Colors.white.withValues(alpha: 0.12)
                : isDarkMode
                ? Colors.white.withValues(alpha: 0.18)
                : Colors.white.withValues(alpha: 0.22),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _showMoreActionsModalAndroid(
                isDarkMode,
                assetAccount: assetAccount,
              ),
              borderRadius: BorderRadius.circular(26),
              child: const Center(
                child: Icon(
                  Icons.more_horiz_rounded,
                  size: 22,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          context.l10n.more,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Colors.white,
            shadows: isDarkMode
                ? null
                : [
                    Shadow(
                      color: Colors.black.withValues(alpha: 0.60),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ],
          ),
        ),
      ],
    );
  }

  void _showMoreActionsModalAndroid(
    bool isDarkMode, {
    AccountItem? assetAccount,
  }) {
    HapticFeedback.selectionClick();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          decoration: BoxDecoration(
            color: isDarkMode ? const Color(0xFF18181B) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(
              color: isDarkMode
                  ? const Color(0xFF27272A)
                  : const Color(0xFFE4E4E7),
              width: 1,
            ),
          ),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  height: 4,
                  width: 36,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: isDarkMode ? Colors.grey[800] : Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    context.l10n.more,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: isDarkMode ? Colors.white : Colors.black,
                      letterSpacing: -0.3,
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                    ),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (assetAccount != null) ...[
                _buildDateRangeSheetItem(
                  ctx: ctx,
                  title: context.l10n.edit,
                  icon: Icons.edit_rounded,
                  isDarkMode: isDarkMode,
                  onTap: () {
                    Navigator.pop(ctx);
                    _handleAssetMoreAction('edit', assetAccount, isDarkMode);
                  },
                ),
                const SizedBox(height: 8),
                _buildDateRangeSheetItem(
                  ctx: ctx,
                  title: context.l10n.recordValue,
                  icon: Icons.show_chart_rounded,
                  isDarkMode: isDarkMode,
                  onTap: () {
                    Navigator.pop(ctx);
                    _handleAssetMoreAction(
                      'record_value',
                      assetAccount,
                      isDarkMode,
                    );
                  },
                ),
                const SizedBox(height: 8),
                _buildDateRangeSheetItem(
                  ctx: ctx,
                  title: context.l10n.addAccount,
                  icon: Icons.add_card_rounded,
                  isDarkMode: isDarkMode,
                  onTap: () {
                    Navigator.pop(ctx);
                    _handleAssetMoreAction(
                      'add_account',
                      assetAccount,
                      isDarkMode,
                    );
                  },
                ),
                const SizedBox(height: 8),
                _buildDateRangeSheetItem(
                  ctx: ctx,
                  title: context.l10n.arrangeAccounts,
                  icon: Icons.swap_vert_rounded,
                  isDarkMode: isDarkMode,
                  onTap: () {
                    Navigator.pop(ctx);
                    _handleAssetMoreAction(
                      'arrange_tiles',
                      assetAccount,
                      isDarkMode,
                    );
                  },
                ),
              ] else if (_selectedAccount.isAll) ...[
                _buildDateRangeSheetItem(
                  ctx: ctx,
                  title: context.l10n.addAccount,
                  icon: Icons.add_card_rounded,
                  isDarkMode: isDarkMode,
                  onTap: () {
                    Navigator.pop(ctx);
                    _showAddAccountModal();
                  },
                ),
                const SizedBox(height: 8),
                _buildDateRangeSheetItem(
                  ctx: ctx,
                  title: context.l10n.manageAccounts,
                  icon: Icons.tune_rounded,
                  isDarkMode: isDarkMode,
                  onTap: () {
                    Navigator.pop(ctx);
                    _showManageAccountsModal();
                  },
                ),
                const SizedBox(height: 8),
                _buildDateRangeSheetItem(
                  ctx: ctx,
                  title: context.l10n.arrangeAccounts,
                  icon: Icons.swap_vert_rounded,
                  isDarkMode: isDarkMode,
                  onTap: () {
                    Navigator.pop(ctx);
                    _showArrangeAccountsSheet(isDarkMode);
                  },
                ),
              ] else ...[
                _buildDateRangeSheetItem(
                  ctx: ctx,
                  title: context.l10n.editAccount,
                  icon: Icons.edit_rounded,
                  isDarkMode: isDarkMode,
                  onTap: () {
                    Navigator.pop(ctx);
                    _showEditAccountModal(
                      _selectedAccount,
                      isDarkMode,
                      Localizations.localeOf(context).languageCode == 'ar',
                    );
                  },
                ),
                const SizedBox(height: 8),
                _buildDateRangeSheetItem(
                  ctx: ctx,
                  title: context.l10n.adjustBalance,
                  icon: Icons.tune_rounded,
                  isDarkMode: isDarkMode,
                  onTap: () {
                    Navigator.pop(ctx);
                    _showAdjustBalanceModal(
                      _selectedAccount,
                      isDarkMode,
                      Localizations.localeOf(context).languageCode == 'ar',
                    );
                  },
                ),
                const SizedBox(height: 8),
                _buildDateRangeSheetItem(
                  ctx: ctx,
                  title: context.l10n.addAccount,
                  icon: Icons.add_card_rounded,
                  isDarkMode: isDarkMode,
                  onTap: () {
                    Navigator.pop(ctx);
                    _showAddAccountModal();
                  },
                ),
                const SizedBox(height: 8),
                _buildDateRangeSheetItem(
                  ctx: ctx,
                  title: context.l10n.arrangeAccounts,
                  icon: Icons.swap_vert_rounded,
                  isDarkMode: isDarkMode,
                  onTap: () {
                    Navigator.pop(ctx);
                    _showArrangeAccountsSheet(isDarkMode);
                  },
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickCustomDateRange(BuildContext context) async {
    final isIOS =
        Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    if (isIOS) {
      return _pickCustomDateRangeIOS(context);
    } else {
      return _pickCustomDateRangeAndroid(context);
    }
  }

  Future<void> _pickMonthPicker(BuildContext context) async {
    final isIOS =
        Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    if (isIOS) {
      return _pickMonthPickerIOS(context);
    } else {
      return _pickMonthPickerAndroid(context);
    }
  }

  //#region iOS Pickers (Concept 1: Cupertino Wheels & cupertino_calendar_picker)
  Future<void> _pickCustomDateRangeIOS(BuildContext context) async {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final borderColor = isDarkMode
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.08);
    final textPrimary = isDarkMode ? Colors.white : const Color(0xFF09090B);
    final textSecondary = isDarkMode
        ? const Color(0xFFA1A1AA)
        : const Color(0xFF71717A);

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    DateTime tempStart = _startDate.isAfter(today) ? today : _startDate;
    DateTime tempEnd = _endDate.isAfter(today) ? today : _endDate;

    final GlobalKey fromCardKey = GlobalKey();
    final GlobalKey toCardKey = GlobalKey();
    final sheetController = GlassModalSheetController();
    var initialHalfPositionScheduled = false;

    String formatDatePill(DateTime d) {
      return DateFormat('d MMM yyyy', isAr ? 'ar' : 'en').format(d);
    }

    await showGlassModalSheet<void>(
      context: context,
      controller: sheetController,
      initialState: GlassSheetState.half,
      halfSize: 0.50,
      fullSize: 0.80,
      bottomMargin: 0,
      bottomBorderRadius: 24,
      enableDrag: false,
      showDragIndicator: false,
      interactionScale: 1.0,
      stretch: 0,
      enableInteractionGlow: false,
      enableSaturationGlow: false,
      builder: (ctx) {
        if (!initialHalfPositionScheduled) {
          initialHalfPositionScheduled = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            sheetController.snapToState(GlassSheetState.half, animate: false);
          });
        }
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final dayCount = tempEnd.difference(tempStart).inDays + 1;

            void applyDaysPreset(int days) {
              HapticFeedback.selectionClick();
              setSheetState(() {
                tempEnd = today;
                tempStart = today.subtract(Duration(days: days - 1));
              });
            }

            void applyThisMonthPreset() {
              HapticFeedback.selectionClick();
              setSheetState(() {
                tempStart = DateTime(today.year, today.month, 1);
                tempEnd = today;
              });
            }

            Future<void> openCupertinoCalendar(bool isFrom) async {
              HapticFeedback.selectionClick();
              final key = isFrom ? fromCardKey : toCardKey;
              final renderBox =
                  key.currentContext?.findRenderObject() as RenderBox?;

              final picked = await showCupertinoCalendarPicker(
                ctx,
                widgetRenderBox: renderBox,
                minimumDate: isFrom ? DateTime(2020) : tempStart,
                maximumDate: today,
                initialDate: isFrom
                    ? tempStart
                    : (tempEnd.isBefore(tempStart) ? tempStart : tempEnd),
                currentDate: today,
                mainColor: isDarkMode ? Colors.white : const Color(0xFF09090B),
              );

              if (picked != null) {
                // Ensure picked date is never in the future
                final clampedPicked = picked.isAfter(today) ? today : picked;
                setSheetState(() {
                  if (isFrom) {
                    tempStart = clampedPicked;
                    if (tempEnd.isBefore(tempStart)) {
                      tempEnd = tempStart;
                    }
                  } else {
                    tempEnd = clampedPicked;
                  }
                });
              }
            }

            return SafeArea(
              top: false,
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Header
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            context.l10n.customRange,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                              color: textPrimary,
                              decoration: TextDecoration.none,
                              decorationColor: Colors.transparent,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: isDarkMode
                                  ? Colors.white.withValues(alpha: 0.08)
                                  : Colors.black.withValues(alpha: 0.04),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: borderColor,
                                width: 0.8,
                              ),
                            ),
                            child: Text(
                              context.l10n.daysCount(dayCount),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: textPrimary,
                                decoration: TextDecoration.none,
                                decorationColor: Colors.transparent,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Quick Presets Chips
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _buildPresetChip(
                              label: context.l10n.last7Days,
                              isDarkMode: isDarkMode,
                              borderColor: borderColor,
                              textPrimary: textPrimary,
                              textSecondary: textSecondary,
                              onTap: () => applyDaysPreset(7),
                            ),
                            const SizedBox(width: 8),
                            _buildPresetChip(
                              label: context.l10n.last30Days,
                              isDarkMode: isDarkMode,
                              borderColor: borderColor,
                              textPrimary: textPrimary,
                              textSecondary: textSecondary,
                              onTap: () => applyDaysPreset(30),
                            ),
                            const SizedBox(width: 8),
                            _buildPresetChip(
                              label: context.l10n.thisMonth,
                              isDarkMode: isDarkMode,
                              borderColor: borderColor,
                              textPrimary: textPrimary,
                              textSecondary: textSecondary,
                              onTap: applyThisMonthPreset,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Dual From & To Cards
                      Row(
                        children: [
                          // "From" Card
                          Expanded(
                            child: Material(
                              key: fromCardKey,
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: () => openCupertinoCalendar(true),
                                borderRadius: BorderRadius.circular(16),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isDarkMode
                                        ? Colors.white.withValues(alpha: 0.06)
                                        : Colors.white.withValues(alpha: 0.68),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: borderColor,
                                      width: 0.9,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            context.l10n.from,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: textSecondary,
                                            ),
                                          ),
                                          Icon(
                                            Icons.calendar_month_rounded,
                                            size: 15,
                                            color: textPrimary,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        formatDatePill(tempStart),
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -0.2,
                                          color: textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          // "To" Card
                          Expanded(
                            child: Material(
                              key: toCardKey,
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: () => openCupertinoCalendar(false),
                                borderRadius: BorderRadius.circular(16),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isDarkMode
                                        ? Colors.white.withValues(alpha: 0.06)
                                        : Colors.white.withValues(alpha: 0.68),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: borderColor,
                                      width: 0.9,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            context.l10n.to,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: textSecondary,
                                            ),
                                          ),
                                          Icon(
                                            Icons.calendar_month_rounded,
                                            size: 15,
                                            color: textPrimary,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        formatDatePill(tempEnd),
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -0.2,
                                          color: textPrimary,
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
                      const SizedBox(height: 24),

                      // Confirm Button
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton(
                          onPressed: () {
                            HapticFeedback.mediumImpact();
                            setState(() {
                              _startDate = tempStart;
                              _endDate = DateTime(
                                tempEnd.year,
                                tempEnd.month,
                                tempEnd.day,
                                23,
                                59,
                                59,
                              );
                            });
                            Navigator.pop(ctx);
                            _refreshHeroSpend();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isDarkMode
                                ? Colors.white
                                : const Color(0xFF09090B),
                            foregroundColor: isDarkMode
                                ? const Color(0xFF09090B)
                                : Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            elevation: 0,
                          ),
                          child: Text(
                            context.l10n.confirm,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                            ),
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
      },
    );
  }

  Future<void> _pickMonthPickerIOS(BuildContext context) async {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final borderColor = isDarkMode
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.08);
    final textPrimary = isDarkMode ? Colors.white : const Color(0xFF09090B);

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    int selectedYear = _startDate.year.clamp(2020, now.year).toInt();
    int selectedMonth = _startDate.month.clamp(
      1,
      selectedYear == now.year ? now.month : 12,
    );

    final monthNamesAr = [
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'مايو',
      'يونيو',
      'يوليو',
      'أغسطس',
      'سبتمبر',
      'أكتوبر',
      'نوفمبر',
      'ديسمبر',
    ];
    final monthNamesEn = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final monthNames = isAr ? monthNamesAr : monthNamesEn;
    final years = List.generate(now.year - 2020 + 1, (index) => 2020 + index);

    final sheetController = GlassModalSheetController();
    var initialHalfPositionScheduled = false;

    await showGlassModalSheet<void>(
      context: context,
      controller: sheetController,
      initialState: GlassSheetState.half,
      halfSize: 0.50,
      fullSize: 0.80,
      bottomMargin: 0,
      bottomBorderRadius: 24,
      enableDrag: false,
      showDragIndicator: false,
      interactionScale: 1.0,
      stretch: 0,
      enableInteractionGlow: false,
      enableSaturationGlow: false,
      builder: (ctx) {
        if (!initialHalfPositionScheduled) {
          initialHalfPositionScheduled = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            sheetController.snapToState(GlassSheetState.half, animate: false);
          });
        }
        return Directionality(
          textDirection: isAr ? ui.TextDirection.rtl : ui.TextDirection.ltr,
          child: StatefulBuilder(
            builder: (ctx, setSheetState) {
              return SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Header with selection pill
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            context.l10n.selectMonth,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                              color: textPrimary,
                              decoration: TextDecoration.none,
                              decorationColor: Colors.transparent,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: isDarkMode
                                  ? Colors.white.withValues(alpha: 0.08)
                                  : Colors.black.withValues(alpha: 0.04),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: borderColor,
                                width: 0.8,
                              ),
                            ),
                            child: Text(
                              '${monthNames[selectedMonth - 1]} $selectedYear',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: textPrimary,
                                decoration: TextDecoration.none,
                                decorationColor: Colors.transparent,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      Container(
                        height: 210,
                        decoration: BoxDecoration(
                          color: isDarkMode
                              ? Colors.white.withValues(alpha: 0.06)
                              : Colors.white.withValues(alpha: 0.68),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: borderColor, width: 0.8),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: Builder(
                                builder: (context) {
                                  final availableMonthsCount =
                                      selectedYear == now.year ? now.month : 12;
                                  final clampedIndex = (selectedMonth - 1)
                                      .clamp(0, availableMonthsCount - 1);
                                  return CupertinoPicker(
                                    key: ValueKey(
                                      'month-picker-$selectedYear-$availableMonthsCount',
                                    ),
                                    scrollController:
                                        FixedExtentScrollController(
                                          initialItem: clampedIndex,
                                        ),
                                    itemExtent: 48,
                                    diameterRatio: 1.25,
                                    useMagnifier: true,
                                    magnification: 1.12,
                                    selectionOverlay: Container(
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            (isDarkMode
                                                    ? Colors.white
                                                    : Colors.black)
                                                .withValues(alpha: 0.08),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    onSelectedItemChanged: (index) {
                                      HapticFeedback.selectionClick();
                                      setSheetState(
                                        () => selectedMonth = index + 1,
                                      );
                                    },
                                    children: List.generate(
                                      availableMonthsCount,
                                      (index) => Center(
                                        child: Text(
                                          monthNames[index],
                                          style: TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w700,
                                            color: textPrimary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 140,
                              color: borderColor,
                            ),
                            Expanded(
                              flex: 2,
                              child: CupertinoPicker(
                                scrollController: FixedExtentScrollController(
                                  initialItem: years.indexOf(selectedYear),
                                ),
                                itemExtent: 48,
                                diameterRatio: 1.25,
                                useMagnifier: true,
                                magnification: 1.12,
                                selectionOverlay: Container(
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        (isDarkMode
                                                ? Colors.white
                                                : Colors.black)
                                            .withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                onSelectedItemChanged: (index) {
                                  HapticFeedback.selectionClick();
                                  setSheetState(() {
                                    selectedYear = years[index];
                                    if (selectedYear == now.year &&
                                        selectedMonth > now.month) {
                                      selectedMonth = now.month;
                                    }
                                  });
                                },
                                children: years
                                    .map(
                                      (year) => Center(
                                        child: Text(
                                          '$year',
                                          style: TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w700,
                                            color: textPrimary,
                                          ),
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Confirm Button
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton(
                          onPressed: () {
                            HapticFeedback.mediumImpact();
                            setState(() {
                              _startDate = DateTime(
                                selectedYear,
                                selectedMonth,
                                1,
                              );
                              final endDay = DateTime(
                                selectedYear,
                                selectedMonth + 1,
                                0,
                              );
                              _endDate = endDay.isAfter(today)
                                  ? DateTime(
                                      today.year,
                                      today.month,
                                      today.day,
                                      23,
                                      59,
                                      59,
                                    )
                                  : DateTime(
                                      endDay.year,
                                      endDay.month,
                                      endDay.day,
                                      23,
                                      59,
                                      59,
                                    );
                            });
                            Navigator.pop(ctx);
                            _refreshHeroSpend();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isDarkMode
                                ? Colors.white
                                : const Color(0xFF09090B),
                            foregroundColor: isDarkMode
                                ? const Color(0xFF09090B)
                                : Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            elevation: 0,
                          ),
                          child: Text(
                            context.l10n.confirm,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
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
      },
    );
  }

  Widget _buildPresetChip({
    required String label,
    required bool isDarkMode,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: isDarkMode
                ? const Color(0xFF1E1E24)
                : const Color(0xFFF4F4F6),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor, width: 0.8),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: textPrimary,
            ),
          ),
        ),
      ),
    );
  }
  //#endregion

  //#region Android Pickers (Concept 2: Bento Squircle & Connected Ribbon)
  Future<void> _pickCustomDateRangeAndroid(BuildContext context) async {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final sheetBg = isDarkMode ? const Color(0xFF141418) : Colors.white;
    final borderColor = isDarkMode
        ? const Color(0xFF27272A)
        : const Color(0xFFE4E4E7);
    final textPrimary = isDarkMode ? Colors.white : const Color(0xFF09090B);
    final textSecondary = isDarkMode
        ? const Color(0xFFA1A1AA)
        : const Color(0xFF71717A);

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    DateTime tempStart = _startDate.isAfter(today) ? today : _startDate;
    DateTime tempEnd = _endDate.isAfter(today) ? today : _endDate;
    DateTime viewingMonth = DateTime(tempStart.year, tempStart.month, 1);

    final monthNamesAr = [
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'مايو',
      'يونيو',
      'يوليو',
      'أغسطس',
      'سبتمبر',
      'أكتوبر',
      'نوفمبر',
      'ديسمبر',
    ];
    final monthNamesEn = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    final weekDayNamesAr = ['ح', 'ن', 'ث', 'ر', 'خ', 'ج', 'س'];
    final weekDayNamesEn = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final monthTitle = isAr
                ? '${monthNamesAr[viewingMonth.month - 1]} ${viewingMonth.year}'
                : '${monthNamesEn[viewingMonth.month - 1]} ${viewingMonth.year}';
            final weekDays = isAr ? weekDayNamesAr : weekDayNamesEn;

            final firstDayOfMonth = DateTime(
              viewingMonth.year,
              viewingMonth.month,
              1,
            );
            final daysInMonth = DateTime(
              viewingMonth.year,
              viewingMonth.month + 1,
              0,
            ).day;
            final leadingEmptyDays = firstDayOfMonth.weekday % 7; // Sunday = 0

            String formatDatePill(DateTime d) {
              return DateFormat('d MMM yyyy', isAr ? 'ar' : 'en').format(d);
            }

            final dayCount = tempEnd.difference(tempStart).inDays + 1;
            final canGoNextMonth =
                viewingMonth.year < now.year ||
                (viewingMonth.year == now.year &&
                    viewingMonth.month < now.month);

            void applyDaysPreset(int days) {
              HapticFeedback.selectionClick();
              setSheetState(() {
                tempEnd = today;
                tempStart = today.subtract(Duration(days: days - 1));
                viewingMonth = DateTime(tempStart.year, tempStart.month, 1);
              });
            }

            void applyThisMonthPreset() {
              HapticFeedback.selectionClick();
              setSheetState(() {
                tempStart = DateTime(today.year, today.month, 1);
                tempEnd = today;
                viewingMonth = DateTime(today.year, today.month, 1);
              });
            }

            return Container(
              decoration: BoxDecoration(
                color: sheetBg,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                border: Border(top: BorderSide(color: borderColor, width: 1)),
              ),
              padding: EdgeInsets.fromLTRB(
                20,
                14,
                20,
                MediaQuery.of(ctx).padding.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Handle
                  Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDarkMode
                          ? const Color(0xFF3F3F46)
                          : const Color(0xFFE4E4E7),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Header with Month Switcher
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        context.l10n.customRange,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          color: textPrimary,
                        ),
                      ),
                      // Month Stepper Pill
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: isDarkMode
                              ? const Color(0xFF27272A)
                              : const Color(0xFFF4F4F6),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: borderColor, width: 0.8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 28,
                                minHeight: 28,
                              ),
                              icon: Icon(
                                appStepperIconOf(context, forward: false),
                                size: 20,
                                color: textPrimary,
                              ),
                              onPressed: () {
                                setSheetState(() {
                                  viewingMonth = DateTime(
                                    viewingMonth.year,
                                    viewingMonth.month - 1,
                                    1,
                                  );
                                });
                              },
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                              child: Text(
                                monthTitle,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: textPrimary,
                                ),
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 28,
                                minHeight: 28,
                              ),
                              icon: Icon(
                                appStepperIconOf(context, forward: true),
                                size: 20,
                                color: canGoNextMonth
                                    ? textPrimary
                                    : textSecondary.withValues(alpha: 0.3),
                              ),
                              onPressed: canGoNextMonth
                                  ? () {
                                      setSheetState(() {
                                        viewingMonth = DateTime(
                                          viewingMonth.year,
                                          viewingMonth.month + 1,
                                          1,
                                        );
                                      });
                                    }
                                  : null,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Quick Presets Chips Row
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildPresetChip(
                          label: context.l10n.last7Days,
                          isDarkMode: isDarkMode,
                          borderColor: borderColor,
                          textPrimary: textPrimary,
                          textSecondary: textSecondary,
                          onTap: () => applyDaysPreset(7),
                        ),
                        const SizedBox(width: 8),
                        _buildPresetChip(
                          label: context.l10n.last30Days,
                          isDarkMode: isDarkMode,
                          borderColor: borderColor,
                          textPrimary: textPrimary,
                          textSecondary: textSecondary,
                          onTap: () => applyDaysPreset(30),
                        ),
                        const SizedBox(width: 8),
                        _buildPresetChip(
                          label: context.l10n.thisMonth,
                          isDarkMode: isDarkMode,
                          borderColor: borderColor,
                          textPrimary: textPrimary,
                          textSecondary: textSecondary,
                          onTap: applyThisMonthPreset,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Selected Range Badge
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: isDarkMode
                          ? const Color(0xFF1E1E24)
                          : const Color(0xFFF4F4F6),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: borderColor, width: 0.8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.calendar_today_rounded,
                          size: 14,
                          color: textSecondary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${formatDatePill(tempStart)}  ←  ${formatDatePill(tempEnd)}',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                            color: textPrimary,
                          ),
                        ),
                        if (dayCount > 1) ...[
                          const SizedBox(width: 8),
                          Text(
                            context.l10n.daysCountInParens(dayCount),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Weekday Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      for (final w in weekDays)
                        SizedBox(
                          width: 38,
                          child: Center(
                            child: Text(
                              w,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: textSecondary,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),

                  // Calendar Days Grid with Connected Ribbon
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: leadingEmptyDays + daysInMonth,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 7,
                          mainAxisSpacing: 3,
                          crossAxisSpacing: 0,
                          childAspectRatio: 1.15,
                        ),
                    itemBuilder: (context, index) {
                      if (index < leadingEmptyDays) {
                        return const SizedBox.shrink();
                      }
                      final dayNum = index - leadingEmptyDays + 1;
                      final dayDate = DateTime(
                        viewingMonth.year,
                        viewingMonth.month,
                        dayNum,
                      );
                      final isFuture = dayDate.isAfter(today);

                      final isStart =
                          dayDate.year == tempStart.year &&
                          dayDate.month == tempStart.month &&
                          dayDate.day == tempStart.day;
                      final isEnd =
                          dayDate.year == tempEnd.year &&
                          dayDate.month == tempEnd.month &&
                          dayDate.day == tempEnd.day;
                      final isSameDay =
                          tempStart.year == tempEnd.year &&
                          tempStart.month == tempEnd.month &&
                          tempStart.day == tempEnd.day;
                      final isInBetween =
                          dayDate.isAfter(tempStart) &&
                          dayDate.isBefore(tempEnd);

                      final ribbonBg = isDarkMode
                          ? Colors.white.withValues(alpha: 0.14)
                          : const Color(0xFFE4E4E7);
                      final endpointBg = isDarkMode
                          ? Colors.white
                          : const Color(0xFF09090B);
                      final endpointFg = isDarkMode
                          ? const Color(0xFF09090B)
                          : Colors.white;

                      return Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: isFuture
                              ? null
                              : () {
                                  HapticFeedback.selectionClick();
                                  setSheetState(() {
                                    if (dayDate.isBefore(tempStart)) {
                                      tempStart = dayDate;
                                    } else if (isStart && !isEnd) {
                                      tempStart = dayDate;
                                    } else if (isSameDay) {
                                      tempEnd = dayDate;
                                    } else {
                                      tempStart = dayDate;
                                      tempEnd = dayDate;
                                    }
                                  });
                                },
                          borderRadius: BorderRadius.circular(16),
                          child: Stack(
                            fit: StackFit.expand,
                            alignment: Alignment.center,
                            children: [
                              // Ribbon connector background
                              if (!isFuture) ...[
                                if (isInBetween)
                                  Positioned.fill(
                                    top: 3,
                                    bottom: 3,
                                    child: Container(color: ribbonBg),
                                  )
                                else if (isStart && !isEnd)
                                  Positioned.fill(
                                    top: 3,
                                    bottom: 3,
                                    child: Row(
                                      children: [
                                        const Expanded(
                                          child: SizedBox.shrink(),
                                        ),
                                        Expanded(
                                          child: Container(color: ribbonBg),
                                        ),
                                      ],
                                    ),
                                  )
                                else if (isEnd && !isStart)
                                  Positioned.fill(
                                    top: 3,
                                    bottom: 3,
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Container(color: ribbonBg),
                                        ),
                                        const Expanded(
                                          child: SizedBox.shrink(),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],

                              // Day circle & text
                              Center(
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: (!isFuture && (isStart || isEnd))
                                        ? endpointBg
                                        : Colors.transparent,
                                  ),
                                  child: Center(
                                    child: Text(
                                      '$dayNum',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight:
                                            (!isFuture && (isStart || isEnd))
                                            ? FontWeight.w800
                                            : ((!isFuture && isInBetween)
                                                  ? FontWeight.w700
                                                  : FontWeight.w500),
                                        color: isFuture
                                            ? textSecondary.withValues(
                                                alpha: 0.25,
                                              )
                                            : ((isStart || isEnd)
                                                  ? endpointFg
                                                  : (isInBetween
                                                        ? textPrimary
                                                        : textSecondary)),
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
                  ),
                  const SizedBox(height: 20),

                  // Confirm Button
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: () {
                        HapticFeedback.mediumImpact();
                        setState(() {
                          _startDate = tempStart;
                          _endDate = DateTime(
                            tempEnd.year,
                            tempEnd.month,
                            tempEnd.day,
                            23,
                            59,
                            59,
                          );
                        });
                        Navigator.pop(ctx);
                        _refreshHeroSpend();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isDarkMode
                            ? Colors.white
                            : const Color(0xFF09090B),
                        foregroundColor: isDarkMode
                            ? const Color(0xFF09090B)
                            : Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 0,
                      ),
                      child: Text(
                        context.l10n.confirm,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                        ),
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

  Future<void> _pickMonthPickerAndroid(BuildContext context) async {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final sheetBg = isDarkMode ? const Color(0xFF141418) : Colors.white;
    final borderColor = isDarkMode
        ? const Color(0xFF27272A)
        : const Color(0xFFE4E4E7);
    final textPrimary = isDarkMode ? Colors.white : const Color(0xFF09090B);
    final textSecondary = isDarkMode
        ? const Color(0xFFA1A1AA)
        : const Color(0xFF71717A);

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    int selectedYear = _startDate.year > now.year ? now.year : _startDate.year;
    int selectedMonth =
        (selectedYear == now.year && _startDate.month > now.month)
        ? now.month
        : _startDate.month;

    final monthNamesAr = [
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'مايو',
      'يونيو',
      'يوليو',
      'أغسطس',
      'سبتمبر',
      'أكتوبر',
      'نوفمبر',
      'ديسمبر',
    ];
    final monthNamesEn = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final monthNames = isAr ? monthNamesAr : monthNamesEn;
            final canGoNextYear = selectedYear < now.year;

            return Container(
              decoration: BoxDecoration(
                color: sheetBg,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                border: Border(top: BorderSide(color: borderColor, width: 1)),
              ),
              padding: EdgeInsets.fromLTRB(
                20,
                14,
                20,
                MediaQuery.of(ctx).padding.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Handle
                  Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDarkMode
                          ? const Color(0xFF3F3F46)
                          : const Color(0xFFE4E4E7),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Header with Year Switcher
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        context.l10n.selectMonth,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          color: textPrimary,
                        ),
                      ),
                      // Year stepper pill
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: isDarkMode
                              ? const Color(0xFF27272A)
                              : const Color(0xFFF4F4F6),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: borderColor, width: 0.8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 28,
                                minHeight: 28,
                              ),
                              icon: Icon(
                                appStepperIconOf(context, forward: false),
                                size: 20,
                                color: textPrimary,
                              ),
                              onPressed: selectedYear > 2020
                                  ? () => setSheetState(() => selectedYear--)
                                  : null,
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                              child: Text(
                                '$selectedYear',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: textPrimary,
                                ),
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 28,
                                minHeight: 28,
                              ),
                              icon: Icon(
                                appStepperIconOf(context, forward: true),
                                size: 20,
                                color: canGoNextYear
                                    ? textPrimary
                                    : textSecondary.withValues(alpha: 0.3),
                              ),
                              onPressed: canGoNextYear
                                  ? () {
                                      setSheetState(() {
                                        selectedYear++;
                                        if (selectedYear == now.year &&
                                            selectedMonth > now.month) {
                                          selectedMonth = now.month;
                                        }
                                      });
                                    }
                                  : null,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Months Bento Squircle Cards Grid (Only shows months up to current month in current year)
                  Builder(
                    builder: (context) {
                      final displayedMonthsCount = selectedYear == now.year
                          ? now.month
                          : 12;
                      return GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              mainAxisSpacing: 10,
                              crossAxisSpacing: 10,
                              childAspectRatio: 1.55,
                            ),
                        itemCount: displayedMonthsCount,
                        itemBuilder: (context, idx) {
                          final monthNum = idx + 1;
                          final isSelected = selectedMonth == monthNum;
                          final numStr = monthNum < 10
                              ? '0$monthNum'
                              : '$monthNum';

                          return Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setSheetState(() => selectedMonth = monthNum);
                              },
                              borderRadius: BorderRadius.circular(16),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? (isDarkMode
                                            ? Colors.white
                                            : const Color(0xFF09090B))
                                      : (isDarkMode
                                            ? const Color(0xFF1B1B20)
                                            : const Color(0xFFF4F4F6)),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: isSelected
                                        ? (isDarkMode
                                              ? Colors.white
                                              : const Color(0xFF09090B))
                                        : borderColor,
                                    width: isSelected ? 1.4 : 0.8,
                                  ),
                                  boxShadow: isSelected
                                      ? [
                                          BoxShadow(
                                            color:
                                                (isDarkMode
                                                        ? Colors.white
                                                        : Colors.black)
                                                    .withValues(alpha: 0.12),
                                            blurRadius: 10,
                                            offset: const Offset(0, 3),
                                          ),
                                        ]
                                      : null,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          numStr,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 0.5,
                                            fontFamily: 'monospace',
                                            color: isSelected
                                                ? (isDarkMode
                                                      ? const Color(
                                                          0xFF09090B,
                                                        ).withValues(alpha: 0.6)
                                                      : Colors.white.withValues(
                                                          alpha: 0.7,
                                                        ))
                                                : textSecondary,
                                          ),
                                        ),
                                        if (isSelected)
                                          Container(
                                            width: 5,
                                            height: 5,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: isDarkMode
                                                  ? const Color(0xFF09090B)
                                                  : Colors.white,
                                            ),
                                          ),
                                      ],
                                    ),
                                    Text(
                                      monthNames[idx],
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: isSelected
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        letterSpacing: -0.2,
                                        color: isSelected
                                            ? (isDarkMode
                                                  ? const Color(0xFF09090B)
                                                  : Colors.white)
                                            : textPrimary,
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
                  ),
                  const SizedBox(height: 22),

                  // Confirm Button
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: () {
                        HapticFeedback.mediumImpact();
                        setState(() {
                          _startDate = DateTime(selectedYear, selectedMonth, 1);
                          final endDay = DateTime(
                            selectedYear,
                            selectedMonth + 1,
                            0,
                          );
                          _endDate = endDay.isAfter(today)
                              ? DateTime(
                                  today.year,
                                  today.month,
                                  today.day,
                                  23,
                                  59,
                                  59,
                                )
                              : DateTime(
                                  endDay.year,
                                  endDay.month,
                                  endDay.day,
                                  23,
                                  59,
                                  59,
                                );
                        });
                        Navigator.pop(ctx);
                        _refreshHeroSpend();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isDarkMode
                            ? Colors.white
                            : const Color(0xFF09090B),
                        foregroundColor: isDarkMode
                            ? const Color(0xFF09090B)
                            : Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 0,
                      ),
                      child: Text(
                        context.l10n.confirm,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                        ),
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
  //#endregion

  Widget _buildCircularActionItem({
    required IconData icon,
    required String label,
    required bool isDarkMode,
    required VoidCallback onTap,
    Color? iconColor,
    bool assetStyle = false,
    bool emphasized = false,
  }) {
    final effectiveColor = iconColor ?? Colors.white;
    final isIOS = Platform.isIOS;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isIOS)
          GlassButton(
            onTap: onTap,
            width: 52,
            height: 52,
            shape: const LiquidOval(),
            useOwnLayer: true,
            settings: LiquidGlassSettings(
              thickness: 16,
              blur: 10,
              glassColor: assetStyle
                  ? Colors.white.withValues(alpha: emphasized ? 0.28 : 0.12)
                  : isDarkMode
                  ? Colors.white.withValues(alpha: 0.18)
                  : Colors.white.withValues(alpha: 0.22),
            ),
            icon: Icon(icon, size: 22, color: effectiveColor),
          )
        else
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(26),
              child: Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: assetStyle
                      ? Colors.white.withValues(alpha: emphasized ? 0.24 : 0.12)
                      : isDarkMode
                      ? Colors.white.withValues(alpha: 0.16)
                      : Colors.white.withValues(alpha: 0.20),
                  border: Border.all(
                    color: Colors.white.withValues(
                      alpha: assetStyle ? (emphasized ? 0.34 : 0.17) : 0.25,
                    ),
                    width: 1,
                  ),
                ),
                child: Center(
                  child: Icon(icon, size: 22, color: effectiveColor),
                ),
              ),
            ),
          ),
        const SizedBox(height: 6),
        Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Colors.white,
            shadows: isDarkMode
                ? null
                : [
                    Shadow(
                      color: Colors.black.withValues(alpha: 0.60),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ],
          ),
        ),
      ],
    );
  }
  //#endregion

  //#region Get Started Carousel
  bool get _hasAnyTransaction =>
      (_homeData?.totalTransactionCount ?? 0) > 0 ||
      (_homeData?.recentTransactions.isNotEmpty ?? false);

  bool get _hasMonthlyBudget => (_budgetData?.monthlyBudget ?? 0) > 0;

  List<String> get _visibleGetStartedCardIds => resolveVisibleGetStartedCardIds(
    hasAnyTransaction: _hasAnyTransaction,
    hasMonthlyBudget: _hasMonthlyBudget,
    hasExploredInsights: _hasExploredInsights,
    dismissedCardIds: _dismissedGetStartedCards,
  );

  @override
  bool get _hasVisibleGetStartedCards => _visibleGetStartedCardIds.isNotEmpty;

  Future<void> _scrollToInsightsSection() async {
    final ctx = _insightsSectionKey.currentContext;
    if (ctx == null) return;
    await Scrollable.ensureVisible(
      ctx,
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeInOutCubic,
      alignment: 0.05,
    );
  }

  Future<void> _handleExploreInsightsTap() async {
    await SharedPrefs.setGetStartedInsightsExplored(true);
    if (!mounted) return;
    setState(() {
      _hasExploredInsights = true;
      if (_selectedAccount.isAsset) {
        _selectedAccountId = 'all';
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _scrollToInsightsSection();
      }
    });
  }

  Future<void> _dismissGetStartedCard(
    String cardId,
    int cardIndex,
    int totalCards,
  ) async {
    if (_isDismissingCard) return;

    setState(() {
      _isDismissingCard = true;
      _animatingDismissCardId = cardId;
    });

    if (totalCards <= 1) {
      // Last remaining card: wait for scale & fade out
      await Future.delayed(const Duration(milliseconds: 240));
      if (!mounted) return;
      _dismissedGetStartedCards.add(cardId);
      await SharedPrefs.setDismissedGetStartedCards(_dismissedGetStartedCards);
      if (!mounted) return;
      setState(() {
        _animatingDismissCardId = null;
        _isDismissingCard = false;
      });
      return;
    }

    if (cardIndex < totalCards - 1) {
      // Smoothly glide forward to next card while this one vanishes
      if (_getStartedPageController.hasClients) {
        await _getStartedPageController.animateToPage(
          cardIndex + 1,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        );
      } else {
        await Future.delayed(const Duration(milliseconds: 280));
      }
      if (!mounted) return;
      _getStartedPageController.dispose();
      _getStartedPageController = PageController(
        viewportFraction: 0.90,
        initialPage: cardIndex,
      );
      _dismissedGetStartedCards.add(cardId);
      await SharedPrefs.setDismissedGetStartedCards(_dismissedGetStartedCards);
      if (!mounted) return;
      setState(() {
        _getStartedCardIndex = cardIndex;
        _animatingDismissCardId = null;
        _isDismissingCard = false;
      });
    } else {
      // Last card in carousel: glide back to previous card
      if (_getStartedPageController.hasClients) {
        await _getStartedPageController.animateToPage(
          cardIndex - 1,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        );
      } else {
        await Future.delayed(const Duration(milliseconds: 280));
      }
      if (!mounted) return;
      _getStartedPageController.dispose();
      _getStartedPageController = PageController(
        viewportFraction: 0.90,
        initialPage: cardIndex - 1,
      );
      _dismissedGetStartedCards.add(cardId);
      await SharedPrefs.setDismissedGetStartedCards(_dismissedGetStartedCards);
      if (!mounted) return;
      setState(() {
        _getStartedCardIndex = cardIndex - 1;
        _animatingDismissCardId = null;
        _isDismissingCard = false;
      });
    }
  }

  //#region Compact Wallets Bar
  Widget _buildWalletsCarousel(
    bool isDarkMode,
    HideBalanceService hideService,
  ) {
    final isRtl = Directionality.of(context) == ui.TextDirection.rtl;
    final isAr = isRtl || Localizations.localeOf(context).languageCode == 'ar';
    final wallets = _walletsCarouselList;

    if (wallets.isEmpty) return const SizedBox.shrink();
    final needsExtraCardHeight = wallets.any((account) =>
        (account.isPortfolio && account.portfolioValuationStatus == 'partial') ||
        account.isCertificateMatured ||
        (account.type.toLowerCase() == 'savings' &&
            account.linkedCertificatesBalance > 0));
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final carouselHeight = (needsExtraCardHeight ? 116.0 : 104.0) +
        ((textScale - 1.0).clamp(0.0, 1.0) * 28.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section Header: Matches Recent Transactions with "View all" / "عرض الكل"
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                context.l10n.accounts,
                style: TextStyle(
                  color: isDarkMode ? Colors.white : Colors.black,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: _showManageAccountsModal,
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        child: Row(
                          children: [
                            Text(
                              context.l10n.viewAll,
                              style: TextStyle(
                                color: isDarkMode
                                    ? Colors.grey[400]
                                    : Colors.grey[600],
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 3),
                            Icon(
                              appForwardIconOf(context),
                              size: 11,
                              color: isDarkMode
                                  ? Colors.grey[400]
                                  : Colors.grey[600],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        // Compact account cards; the active card is lifted by a soft shadow.
        SizedBox(
          height: carouselHeight,
          child: ListView.separated(
            controller: _walletsScrollController,
            clipBehavior: Clip.none,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: wallets.length + 1,
            separatorBuilder: (context, index) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              if (index == wallets.length) {
                // Sleek "+ Add" Card
                return Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _showAddAccountModal,
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      width: 60,
                      decoration: BoxDecoration(
                        color: isDarkMode
                            ? const Color(0xFF131317)
                            : const Color(0xFFF8F9FB),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isDarkMode
                              ? const Color(0xFF222228)
                              : const Color(0xFFE5E7EB),
                          width: 1,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: (isDarkMode ? Colors.white : Colors.black)
                                  .withValues(alpha: 0.08),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.add_rounded,
                              size: 16,
                              color: isDarkMode ? Colors.white : Colors.black,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            context.l10n.add,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: isDarkMode
                                  ? Colors.grey[400]
                                  : Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }

              final acc = wallets[index];
              final isSelected = acc.id == _selectedAccountId;
              final isMetalAccount = acc.type == 'gold' || acc.type == 'silver';

              final accountCard = AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                width: 156,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? (isDarkMode ? const Color(0xFF25252D) : Colors.white)
                      : (isDarkMode
                            ? const Color(0xFF131317)
                            : const Color(0xFFF9FAFC)),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isSelected
                        ? (isDarkMode
                              ? const Color(0xFF34343D)
                              : const Color(0xFFF3F3F5))
                        : (isDarkMode
                              ? const Color(0xFF222228)
                              : const Color(0xFFEBECEF)),
                  ),
                  boxShadow: isSelected
                      ? isDarkMode
                            ? [
                                BoxShadow(
                                  color: const Color(
                                    0xFF8A8A96,
                                  ).withValues(alpha: 0.22),
                                  blurRadius: 22,
                                  spreadRadius: -1,
                                  offset: const Offset(0, 4),
                                ),
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.42),
                                  blurRadius: 16,
                                  offset: const Offset(0, 9),
                                ),
                              ]
                            : [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.14),
                                  blurRadius: 22,
                                  offset: const Offset(0, 9),
                                ),
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.045),
                                  blurRadius: 5,
                                  offset: const Offset(0, 2),
                                ),
                              ]
                      : [
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha: isDarkMode ? 0.12 : 0.025,
                            ),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Top Row: Icon + Title next to it
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(7),
                          child: SizedBox(
                            width: 26,
                            height: 26,
                            child: _buildAccountLogo(acc, isDarkMode, size: 26),
                          ),
                        ),
                        const SizedBox(width: 7),
                        Flexible(
                          fit: FlexFit.loose,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                acc.name,
                                maxLines: acc.isCreditCard ||
                                        isMetalAccount ||
                                        (acc.isCertificateMatured &&
                                            !acc.certificateMaturityAcknowledged) ||
                                        (acc.type.toLowerCase() == 'savings' &&
                                            acc.linkedCertificatesBalance > 0)
                                    ? 1
                                    : 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                  color: isDarkMode
                                      ? (isSelected
                                            ? Colors.white
                                            : Colors.grey[300])
                                      : (isSelected
                                            ? Colors.black
                                            : Colors.grey[800]),
                                ),
                              ),
                              if (acc.isCreditCard &&
                                  acc.computedAvailableCredit != null)
                                Text(
                                  context.l10n.availableCreditLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: isDarkMode
                                        ? Colors.white54
                                        : Colors.black54,
                                  ),
                                ),
                              if (isMetalAccount &&
                                  acc.metalWeightGrams != null)
                                Text(
                                  '${NumberFormat('#,##0.###', 'en_US').format(acc.metalWeightGrams)} ${context.l10n.g}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: isDarkMode
                                        ? Colors.grey[400]
                                        : Colors.grey[600],
                                  ),
                                ),
                              if (acc.isCertificateMatured &&
                                  !acc.certificateMaturityAcknowledged)
                                Text(
                                  isAr
                                      ? 'انتهت المدة — اتخذ قرارًا'
                                      : 'Matured — Action needed',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF6366F1),
                                  ),
                                ),
                              if (acc.type.toLowerCase() == 'savings' &&
                                  acc.linkedCertificatesBalance > 0)
                                Text(
                                  isAr
                                      ? 'تغطية شهادات: +${NumberFormat('#,##0.##', 'en_US').format(acc.linkedCertificatesBalance)}'
                                      : 'Backed: +${NumberFormat('#,##0.##', 'en_US').format(acc.linkedCertificatesBalance)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF10B981),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (isSelected && !acc.isAll) ...[
                          const SizedBox(width: 3),
                          Icon(
                            appForwardIconOf(context),
                            size: 13,
                            color: isDarkMode
                                ? Colors.white.withValues(alpha: 0.72)
                                : const Color(0xFF666974),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    // Bottom: Balance & Currency under the icon
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Flexible(
                          child: (acc.isPortfolio &&
                                  acc.portfolioValuationStatus == 'partial')
                              ? Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      isAr
                                          ? '-- · تقييم غير مكتمل'
                                          : '-- · Incomplete',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: isDarkMode
                                            ? Colors.amber[300]
                                            : Colors.orange[800],
                                      ),
                                    ),
                                    Text(
                                      isAr
                                          ? 'المعروف فقط: ${NumberFormat('#,##0.##', 'en_US').format(acc.balance)} ${acc.currency}'
                                          : 'Known only: ${NumberFormat('#,##0.##', 'en_US').format(acc.balance)} ${acc.currency}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w600,
                                        color: isDarkMode
                                            ? Colors.grey[400]
                                            : Colors.grey[600],
                                      ),
                                    ),
                                  ],
                                )
                              : FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: isAr
                                      ? Alignment.centerRight
                                      : Alignment.centerLeft,
                                  child: _buildBlurrableNumber(
                                    acc.isCreditCard
                                        ? (acc.computedAvailableCredit ?? acc.balance)
                                        : acc.balance,
                                    TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w900,
                                      color: isDarkMode
                                          ? Colors.white
                                          : Colors.black,
                                      letterSpacing: -0.3,
                                    ),
                                    hideService.isHidden,
                                    currencyCode: acc.isAll
                                        ? (_currencyCode ?? acc.currency)
                                        : acc.currency,
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ],
                ),
              );

              if (acc.isAll) {
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    if (_selectedAccountId != acc.id) {
                      setState(() {
                        _heroSlideFromLeft = false;
                        _selectedAccountId = acc.id;
                      });
                      _refreshHeroSpend();
                      return;
                    }
                    if (widget.onNavigateToTab != null) {
                      widget.onNavigateToTab!(1);
                    } else {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const AnalyticsScreen(),
                        ),
                      );
                    }
                  },
                  child: accountCard,
                );
              }

              final isMetal = acc.type == 'gold' || acc.type == 'silver';
              if (isMetal) {
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    _showMetalAccountDetailsModal(acc);
                  },
                  onLongPress:
                      null, // Long-press on metal card in Home does nothing
                  child: accountCard,
                );
              }

              if (acc.isCertificate) {
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    CertificateDetailsModal.show(
                      context,
                      certificateAccount: acc,
                      availableAccounts: _customAccounts,
                      onUpdated: () => _loadHomeData(forceRefresh: true),
                    );
                  },
                  child: accountCard,
                );
              }

              if (acc.isSavingsGoal) {
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    SavingsGoalDetailsModal.show(
                      context,
                      goalAccount: acc,
                      availableAccounts: _customAccounts,
                      onUpdated: () => _loadHomeData(forceRefresh: true),
                    );
                  },
                  child: accountCard,
                );
              }

              final isAsset = acc.isAsset;
              if (isAsset) {
                final cat = acc.propertyCategory?.toLowerCase();
                final isIOS = Platform.isIOS;

                void handleTap() {
                  HapticFeedback.selectionClick();
                  if (_selectedAccountId == acc.id) {
                    _showAssetAccountDetailsModal(acc);
                    return;
                  }
                  setState(() {
                    _heroSlideFromLeft = false;
                    _selectedAccountId = acc.id;
                  });
                  _refreshHeroSpend();
                }

                if (isIOS) {
                  List<IosContextMenuAction> assetActions;
                  if (cat == 'fund') {
                    assetActions = [
                      IosContextMenuAction(
                        id: 'details',
                        title: context.l10n.viewDetails,
                        iconSystemName: 'doc.text',
                      ),
                      IosContextMenuAction(
                        id: 'topup',
                        title: context.l10n.topUp5,
                        iconSystemName: 'plus.circle',
                      ),
                      IosContextMenuAction(
                        id: 'withdraw',
                        title: context.l10n.withdraw4,
                        iconSystemName: 'minus.circle',
                      ),
                      IosContextMenuAction(
                        id: 'valuation',
                        title: context.l10n.updateValuation,
                        iconSystemName: 'chart.line.uptrend.xyaxis',
                      ),
                    ];
                  } else if (cat == 'business' || cat == 'other') {
                    assetActions = [
                      IosContextMenuAction(
                        id: 'details',
                        title: context.l10n.viewDetails,
                        iconSystemName: 'doc.text',
                      ),
                      IosContextMenuAction(
                        id: 'income',
                        title: context.l10n.recordIncome2,
                        iconSystemName: 'arrow.down.circle',
                      ),
                      IosContextMenuAction(
                        id: 'expense',
                        title: context.l10n.recordExpense2,
                        iconSystemName: 'arrow.up.circle',
                      ),
                      IosContextMenuAction(
                        id: 'valuation',
                        title: context.l10n.updateValuation,
                        iconSystemName: 'chart.line.uptrend.xyaxis',
                      ),
                      IosContextMenuAction(
                        id: 'capital',
                        title: context.l10n.addCapital,
                        iconSystemName: 'plus.circle',
                      ),
                    ];
                  } else {
                    assetActions = [
                      IosContextMenuAction(
                        id: 'details',
                        title: context.l10n.viewDetails,
                        iconSystemName: 'doc.text',
                      ),
                      IosContextMenuAction(
                        id: 'valuation',
                        title: context.l10n.updateValuation,
                        iconSystemName: 'chart.line.uptrend.xyaxis',
                      ),
                      IosContextMenuAction(
                        id: 'income',
                        title: context.l10n.recordIncome2,
                        iconSystemName: 'arrow.down.circle',
                      ),
                      IosContextMenuAction(
                        id: 'expense',
                        title: context.l10n.recordExpense2,
                        iconSystemName: 'arrow.up.circle',
                      ),
                    ];
                  }

                  return IosHoldContextMenu(
                    borderRadius: BorderRadius.circular(16),
                    onTap: handleTap,
                    actions: assetActions,
                    onSelected: (actionId) {
                      _showAssetAccountDetailsModal(
                        acc,
                        initialAction: actionId == 'details' ? null : actionId,
                      );
                    },
                    child: accountCard,
                  );
                } else {
                  return Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: handleTap,
                      onLongPress: () {
                        _showAndroidAssetActionsSheet(acc, isDarkMode, isAr);
                      },
                      child: accountCard,
                    ),
                  );
                }
              }

              return IosHoldContextMenu(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  HapticFeedback.selectionClick();
                  if (_selectedAccountId == acc.id && acc.isCreditCard) {
                    CreditCardDetailsModal.show(
                      context,
                      cardAccount: acc,
                      availableSpendableAccounts: _customAccounts,
                      onUpdated: () => _loadHomeData(forceRefresh: true),
                    );
                    return;
                  }
                  if (acc.type.toLowerCase() == 'portfolio') {
                    InvestmentPortfolioDetailsModal.show(
                      context,
                      portfolioAccountId: int.tryParse(acc.id) ?? 0,
                      allAccounts: _customAccounts,
                      onChanged: () => _loadHomeData(forceRefresh: true),
                    );
                    return;
                  }
                  if (_selectedAccountId == acc.id) {
                    _showEditAccountModal(acc, isDarkMode, isAr);
                    return;
                  }
                  setState(() {
                    _heroSlideFromLeft = false;
                    _selectedAccountId = acc.id;
                  });
                  _refreshHeroSpend();
                },
                actions: [
                  if (acc.isCreditCard)
                    IosContextMenuAction(
                      id: 'credit_card_details',
                      title: isAr
                          ? 'تفاصيل البطاقة والفاتورة'
                          : 'Card details & bills',
                      iconSystemName: 'creditcard',
                    ),
                  IosContextMenuAction(
                    id: 'transfer',
                    title: context.l10n.transfer,
                    iconSystemName: 'arrow.left.arrow.right',
                  ),
                  IosContextMenuAction(
                    id: 'adjust_balance',
                    title: context.l10n.adjustBalance,
                    iconSystemName: 'slider.horizontal.3',
                  ),
                  IosContextMenuAction(
                    id: 'edit_account',
                    title: context.l10n.editAccount,
                    iconSystemName: 'pencil',
                  ),
                ],
                onSelected: (actionId) {
                  switch (actionId) {
                    case 'credit_card_details':
                      CreditCardDetailsModal.show(
                        context,
                        cardAccount: acc,
                        availableSpendableAccounts: _customAccounts,
                        onUpdated: () => _loadHomeData(forceRefresh: true),
                      );
                      break;
                    case 'transfer':
                      _showUnifiedAddModal(
                        initialType: TransactionType.transfer,
                        initialAccountId: acc.id,
                      );
                      break;
                    case 'adjust_balance':
                      _showAdjustBalanceModal(acc, isDarkMode, isAr);
                      break;
                    case 'edit_account':
                      _showEditAccountModal(acc, isDarkMode, isAr);
                      break;
                  }
                },
                child: accountCard,
              );
            },
          ),
        ),
      ],
    );
  }

  void _showAndroidAssetActionsSheet(
    AccountItem acc,
    bool isDarkMode,
    bool isAr,
  ) {
    HapticFeedback.mediumImpact();
    final cat = acc.propertyCategory?.toLowerCase();

    String catLabel;
    switch (cat) {
      case 'car':
        catLabel = context.l10n.car;
        break;
      case 'apartment':
        catLabel = context.l10n.realEstate;
        break;
      case 'business':
        catLabel = context.l10n.business;
        break;
      case 'fund':
        catLabel = context.l10n.moneyMarketFund;
        break;
      default:
        catLabel = context.l10n.personalAsset;
    }

    final numberFormat = NumberFormat('#,##0.##', 'en_US');
    final formattedValue = numberFormat.format(acc.balance);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final sheetBg = isDarkMode
            ? (Platform.isIOS ? const Color(0xFF16161A) : const Color(0xFF1B1B22))
            : Colors.white;
        final textColor = isDarkMode ? Colors.white : Colors.black;
        final headerCardBg = isDarkMode
            ? (Platform.isIOS ? const Color(0xFF242428) : const Color(0xFF24242C))
            : const Color(0xFFF3F4F6);

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: BoxDecoration(
            color: sheetBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: isDarkMode ? Colors.white24 : Colors.black12,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                // Asset Header Summary Card
                Container(
                  padding: const EdgeInsets.all(14),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: headerCardBg,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isDarkMode ? Colors.white12 : Colors.black12,
                        ),
                        child: Icon(acc.icon, size: 22, color: textColor),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              acc.name,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: textColor,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              catLabel,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: isDarkMode
                                    ? Colors.grey[400]
                                    : Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            formattedValue,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: textColor,
                            ),
                          ),
                          Text(
                            acc.currency,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: isDarkMode
                                  ? Colors.grey[400]
                                  : Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // View Details
                ListTile(
                  leading: Icon(
                    Icons.info_outline_rounded,
                    color: isDarkMode ? Colors.white70 : Colors.black87,
                  ),
                  title: Text(
                    context.l10n.viewAssetDetails,
                    style: TextStyle(
                      color: textColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _showAssetAccountDetailsModal(acc);
                  },
                ),

                // Update Valuation
                ListTile(
                  leading: Icon(
                    Icons.show_chart_rounded,
                    color: isDarkMode ? Colors.white70 : Colors.black87,
                  ),
                  title: Text(
                    context.l10n.updateValuation,
                    style: TextStyle(
                      color: textColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _showAssetAccountDetailsModal(
                      acc,
                      initialAction: 'valuation',
                    );
                  },
                ),

                if (cat == 'fund') ...[
                  ListTile(
                    leading: Icon(
                      Icons.add_circle_outline_rounded,
                      color: isDarkMode
                          ? const Color(0xFF10B981)
                          : const Color(0xFF059669),
                    ),
                    title: Text(
                      context.l10n.topUpFund2,
                      style: TextStyle(
                        color: textColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      _showAssetAccountDetailsModal(
                        acc,
                        initialAction: 'topup',
                      );
                    },
                  ),
                  ListTile(
                    leading: const Icon(
                      Icons.remove_circle_outline_rounded,
                      color: Color(0xFFEF4444),
                    ),
                    title: Text(
                      context.l10n.withdrawFromFund2,
                      style: TextStyle(
                        color: textColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      _showAssetAccountDetailsModal(
                        acc,
                        initialAction: 'withdraw',
                      );
                    },
                  ),
                ] else ...[
                  ListTile(
                    leading: Icon(
                      Icons.arrow_downward_rounded,
                      color: isDarkMode
                          ? const Color(0xFF10B981)
                          : const Color(0xFF059669),
                    ),
                    title: Text(
                      context.l10n.recordIncome2,
                      style: TextStyle(
                        color: textColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      _showAssetAccountDetailsModal(
                        acc,
                        initialAction: 'income',
                      );
                    },
                  ),
                  ListTile(
                    leading: const Icon(
                      Icons.arrow_upward_rounded,
                      color: Color(0xFFEF4444),
                    ),
                    title: Text(
                      context.l10n.recordExpense2,
                      style: TextStyle(
                        color: textColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      _showAssetAccountDetailsModal(
                        acc,
                        initialAction: 'expense',
                      );
                    },
                  ),
                  if (cat == 'business' || cat == 'other') ...[
                    ListTile(
                      leading: Icon(
                        Icons.account_balance_wallet_rounded,
                        color: isDarkMode
                            ? const Color(0xFF10B981)
                            : const Color(0xFF059669),
                      ),
                      title: Text(
                        context.l10n.addCapital,
                        style: TextStyle(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onTap: () {
                        Navigator.pop(ctx);
                        _showAssetAccountDetailsModal(
                          acc,
                          initialAction: 'addcapital',
                        );
                      },
                    ),
                    ListTile(
                      leading: const Icon(
                        Icons.move_down_rounded,
                        color: Color(0xFFEF4444),
                      ),
                      title: Text(
                        context.l10n.withdrawCapital2,
                        style: TextStyle(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onTap: () {
                        Navigator.pop(ctx);
                        _showAssetAccountDetailsModal(
                          acc,
                          initialAction: 'withdrawcapital',
                        );
                      },
                    ),
                  ],
                ],
              ],
            ),
          ),
        );
      },
    );
  }
  //#endregion

  Widget _buildAutoTrackingBanner(bool isDarkMode) {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final cardHeight = math.max(
      138.0,
      138.0 * MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.25),
    );

    final visibleIds = _visibleGetStartedCardIds;
    final cards =
        <
          ({
            String id,
            IconData icon,
            String title,
            String subtitle,
            String actionText,
            VoidCallback onTap,
          })
        >[
          for (final id in visibleIds)
            switch (id) {
              GetStartedCardId.recordTransaction => (
                id: GetStartedCardId.recordTransaction,
                icon: Icons.receipt_long_rounded,
                title: context.l10n.getStartedRecordTxTitle,
                subtitle: context.l10n.getStartedRecordTxSubtitle,
                actionText: context.l10n.getStartedRecordTxAction,
                onTap: () async {
                  await _showUnifiedAddModal(
                    initialType: TransactionType.expense,
                  );
                  if (mounted) {
                    await _loadHomeData(forceRefresh: true);
                  }
                },
              ),
              GetStartedCardId.setBudget => (
                id: GetStartedCardId.setBudget,
                icon: Icons.pie_chart_rounded,
                title: context.l10n.setMonthlyBudgetPromptTitle,
                subtitle: context.l10n.setMonthlyBudgetPromptSubtitle,
                actionText: context.l10n.setBudget,
                onTap: () {
                  if (widget.onOpenMonthlyBudgetSetup != null) {
                    widget.onOpenMonthlyBudgetSetup!();
                  } else {
                    widget.onNavigateToTab?.call(2);
                  }
                },
              ),
              GetStartedCardId.exploreInsights => (
                id: GetStartedCardId.exploreInsights,
                icon: Icons.insights_rounded,
                title: context.l10n.getStartedExploreInsightsTitle,
                subtitle: context.l10n.getStartedExploreInsightsSubtitle,
                actionText: context.l10n.getStartedExploreInsightsAction,
                onTap: _handleExploreInsightsTap,
              ),
              _ => throw StateError('Unknown Get Started card id: $id'),
            },
        ];

    if (cards.isEmpty) {
      return const SizedBox.shrink();
    }

    final activeIndex = _getStartedCardIndex.clamp(0, cards.length - 1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section Header: "Get started" title + Dynamic Dots
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                context.l10n.getStarted,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: isDarkMode ? Colors.white : Colors.black,
                  letterSpacing: -0.3,
                ),
              ),
              if (cards.length > 1)
                Row(
                  children: List.generate(cards.length, (idx) {
                    final isActive = activeIndex == idx;
                    return GestureDetector(
                      onTap: () {
                        _getStartedPageController.animateToPage(
                          idx,
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeInOut,
                        );
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: const EdgeInsets.symmetric(horizontal: 2.5),
                        height: 5,
                        width: isActive ? 14 : 5,
                        decoration: BoxDecoration(
                          color: isActive
                              ? (isDarkMode ? Colors.white : Colors.black)
                              : (isDarkMode
                                    ? Colors.grey[800]
                                    : Colors.grey[300]),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    );
                  }),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Horizontal Swipeable Cards
        SizedBox(
          height: cardHeight,
          child: PageView.builder(
            key: ValueKey('get_started_${cards.map((c) => c.id).join('_')}'),
            controller: _getStartedPageController,
            itemCount: cards.length,
            onPageChanged: (idx) {
              if (_isDismissingCard) return;
              setState(() => _getStartedCardIndex = idx);
            },
            itemBuilder: (context, index) {
              final card = cards[index];
              final isDismissing = _animatingDismissCardId == card.id;

              return AnimatedScale(
                scale: isDismissing ? 0.85 : 1.0,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                child: AnimatedOpacity(
                  opacity: isDismissing ? 0.0 : 1.0,
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOut,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: Container(
                      key: ValueKey(card.id),
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: isDarkMode
                            ? const Color(0xFF16161B)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: isDarkMode
                              ? const Color(0xFF26262E)
                              : const Color(0xFFE8EAEE),
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha: isDarkMode ? 0.40 : 0.06,
                            ),
                            blurRadius: 12,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Stack(
                        children: [
                          // Subtle background watermark icon at the trailing bottom edge
                          PositionedDirectional(
                            end: -10,
                            bottom: -12,
                            child: IgnorePointer(
                              child: Opacity(
                                opacity: isDarkMode ? 0.05 : 0.035,
                                child: Icon(
                                  card.icon,
                                  size: 100,
                                  color: isDarkMode
                                      ? Colors.white
                                      : Colors.black,
                                ),
                              ),
                            ),
                          ),

                          // Main Card Content
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                // Top area: Header + Subtitle
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Top Row: Icon badge + Title + Close button
                                    Row(
                                      children: [
                                        Container(
                                          width: 30,
                                          height: 30,
                                          decoration: BoxDecoration(
                                            color:
                                                (isDarkMode
                                                        ? Colors.white
                                                        : Colors.black)
                                                    .withValues(alpha: 0.07),
                                            borderRadius: BorderRadius.circular(
                                              9,
                                            ),
                                            border: Border.all(
                                              color:
                                                  (isDarkMode
                                                          ? Colors.white
                                                          : Colors.black)
                                                      .withValues(alpha: 0.07),
                                              width: 1,
                                            ),
                                          ),
                                          child: Icon(
                                            card.icon,
                                            color: isDarkMode
                                                ? Colors.white
                                                : Colors.black,
                                            size: 16,
                                          ),
                                        ),
                                        const SizedBox(width: 9),
                                        Expanded(
                                          child: Text(
                                            card.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w800,
                                              color: isDarkMode
                                                  ? Colors.white
                                                  : Colors.black,
                                              letterSpacing: -0.2,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        InkWell(
                                          onTap: () => _dismissGetStartedCard(
                                            card.id,
                                            index,
                                            cards.length,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          child: Padding(
                                            padding: const EdgeInsets.all(4),
                                            child: Icon(
                                              Icons.close_rounded,
                                              size: 16,
                                              color: isDarkMode
                                                  ? Colors.grey[500]
                                                  : Colors.grey[400],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 5),
                                    // Subtitle
                                    Text(
                                      card.subtitle,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        height: 1.3,
                                        color: isDarkMode
                                            ? Colors.grey[400]
                                            : Colors.grey[600],
                                      ),
                                    ),
                                  ],
                                ),

                                // Bottom: Slightly larger Action Pill near the border
                                Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      onTap: card.onTap,
                                      borderRadius: BorderRadius.circular(9),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 7,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isDarkMode
                                              ? Colors.white
                                              : Colors.black,
                                          borderRadius: BorderRadius.circular(
                                            9,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Flexible(
                                              child: Text(
                                                card.actionText,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w800,
                                                  color: isDarkMode
                                                      ? Colors.black
                                                      : Colors.white,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 5),
                                            Icon(
                                              Platform.isIOS
                                                  ? (isAr
                                                        ? CupertinoIcons
                                                              .arrow_left
                                                        : CupertinoIcons
                                                              .arrow_right)
                                                  : (isAr
                                                        ? Icons.arrow_back
                                                        : Icons.arrow_forward),
                                              size: 13,
                                              color: isDarkMode
                                                  ? Colors.black
                                                  : Colors.white,
                                            ),
                                          ],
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
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
  //#endregion

  //#region Recent Transactions Section (Say Style)
  Widget _buildRecentTransactionsSection(bool isDarkMode) {
    if (_selectedAccount.isAsset) {
      return _buildAssetRecentTransactionsSection(_selectedAccount, isDarkMode);
    }
    final transactions = _filteredTransactions;
    final visibleTransactions = transactions.take(5).toList();

    // One shared container for the 5 rows: single border, hairline dividers.
    final groupBorder = AppSurfaces.border(isDarkMode);

    final Widget listContent;
    if (_homeData == null) {
      listContent = Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        decoration: AppSurfaces.cardDecoration(
          isDarkMode: isDarkMode,
          radius: 20,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '—',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
              ),
            ),
            if (_isLoading)
              SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 1.8,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    isDarkMode ? Colors.grey[400]! : Colors.grey[600]!,
                  ),
                ),
              ),
          ],
        ),
      );
    } else if (visibleTransactions.isEmpty) {
      listContent = _buildEmptyState(isDarkMode);
    } else if (_useGroupedRecentTransactions) {
      listContent = SlidableAutoCloseBehavior(
        closeWhenOpened: true,
        closeWhenTapped: true,
        child: Container(
          decoration: AppSurfaces.cardDecoration(
            isDarkMode: isDarkMode,
            radius: 20,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < visibleTransactions.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    thickness: 1,
                    // Starts after the icon so it reads as a list.
                    indent: 72,
                    endIndent: 14,
                    color: groupBorder,
                  ),
                _buildTransactionCard(
                  visibleTransactions[i],
                  isDarkMode,
                  grouped: true,
                ),
              ],
            ],
          ),
        ),
      );
    } else {
      listContent = SlidableAutoCloseBehavior(
        closeWhenOpened: true,
        closeWhenTapped: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: visibleTransactions
              .map((t) => _buildTransactionCard(t, isDarkMode))
              .toList(),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  context.l10n.recentTransactions,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isDarkMode ? Colors.white : Colors.black,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    _showAllTransactionsModal(
                      _filteredTransactions.isNotEmpty
                          ? _filteredTransactions
                          : null,
                    );
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    child: Row(
                      children: [
                        Text(
                          context.l10n.viewAll,
                          style: TextStyle(
                            color: isDarkMode
                                ? Colors.grey[400]
                                : Colors.grey[600],
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (transactions.isNotEmpty) ...[
                          const SizedBox(width: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: isDarkMode
                                  ? Colors.white.withValues(alpha: 0.12)
                                  : Colors.black.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${transactions.length}',
                              style: TextStyle(
                                color: isDarkMode
                                    ? const Color(0xFFA1A1AA)
                                    : const Color(0xFF71717A),
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(width: 4),
                        Icon(
                          appForwardIconOf(context),
                          size: 11,
                          color: isDarkMode
                              ? Colors.grey[400]
                              : Colors.grey[600],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: KeyedSubtree(
              key: ValueKey('tx_list_$_selectedAccountId'),
              child: listContent,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAssetRecentTransactionsSection(
    AccountItem account,
    bool isDarkMode,
  ) {
    final isAr = context.isArabic;
    final groupBorder = AppSurfaces.border(isDarkMode);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: FutureBuilder<AssetAccountDetailsModel>(
        key: ValueKey('asset_txs_${account.id}'),
        future: _getAssetSummary(account),
        builder: (context, snapshot) {
          final txs =
              snapshot.data?.transactions ?? const <AssetTransactionItem>[];
          final visible = txs.take(5).toList();

          final Widget listContent;
          if (!snapshot.hasData &&
              snapshot.connectionState == ConnectionState.waiting) {
            listContent = Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 28),
              decoration: AppSurfaces.cardDecoration(
                isDarkMode: isDarkMode,
                radius: 20,
              ),
              child: const Center(child: AppProgressIndicator()),
            );
          } else if (visible.isEmpty) {
            listContent = _buildEmptyState(isDarkMode);
          } else if (_useGroupedRecentTransactions) {
            listContent = SlidableAutoCloseBehavior(
              closeWhenOpened: true,
              closeWhenTapped: true,
              child: Container(
                decoration: AppSurfaces.cardDecoration(
                  isDarkMode: isDarkMode,
                  radius: 20,
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (var i = 0; i < visible.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 1,
                          thickness: 1,
                          indent: 72,
                          endIndent: 14,
                          color: groupBorder,
                        ),
                      _buildAssetTransactionCard(
                        account,
                        visible[i],
                        isDarkMode,
                        isAr,
                        grouped: true,
                      ),
                    ],
                  ],
                ),
              ),
            );
          } else {
            listContent = SlidableAutoCloseBehavior(
              closeWhenOpened: true,
              closeWhenTapped: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: visible
                    .map(
                      (tx) => _buildAssetTransactionCard(
                        account,
                        tx,
                        isDarkMode,
                        isAr,
                      ),
                    )
                    .toList(),
              ),
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    context.l10n.recentTransactions,
                    style: TextStyle(
                      color: isDarkMode ? Colors.white : Colors.black,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  if (txs.isNotEmpty)
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          _showAllAssetTransactionsModal(
                            account,
                            txs,
                            isDarkMode,
                            isAr,
                          );
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                          child: Row(
                            children: [
                              Text(
                                context.l10n.viewAll,
                                style: TextStyle(
                                  color: isDarkMode
                                      ? Colors.grey[400]
                                      : Colors.grey[600],
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color: isDarkMode
                                      ? Colors.white.withValues(alpha: 0.12)
                                      : Colors.black.withValues(alpha: 0.06),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${txs.length}',
                                  style: TextStyle(
                                    color: isDarkMode
                                        ? const Color(0xFFA1A1AA)
                                        : const Color(0xFF71717A),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                appForwardIconOf(context),
                                size: 11,
                                color: isDarkMode
                                    ? Colors.grey[400]
                                    : Colors.grey[600],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              listContent,
            ],
          );
        },
      ),
    );
  }

  Widget _buildAssetTransactionCard(
    AccountItem account,
    AssetTransactionItem tx,
    bool isDarkMode,
    bool isAr, {
    bool grouped = false,
  }) {
    final tType = tx.type.toLowerCase();
    IconData icon;
    Color iconColor;
    String typeLabel;
    String prefix = '';
    double displayAmount = tx.amount;
    String? customTitle;
    String? customSubtitle;
    final isHidden = HideBalanceService().isHidden;

    final positiveGreen = isDarkMode
        ? const Color(0xFF10B981)
        : const Color(0xFF059669);
    final negativeRed = isDarkMode
        ? const Color(0xFFEF4444)
        : const Color(0xFFDC2626);

    switch (tType) {
      case 'valuation':
        if (tx.oldValue != null) {
          final diff = tx.amount - tx.oldValue!;
          if (diff > 0) {
            icon = Icons.trending_up_rounded;
            iconColor = positiveGreen;
            typeLabel = context.l10n.valueGain;
            prefix = '+ ';
            displayAmount = diff;
            customTitle = typeLabel;
            customSubtitle = context.l10n.recordedValue;
          } else if (diff < 0) {
            icon = Icons.trending_down_rounded;
            iconColor = negativeRed;
            typeLabel = context.l10n.valueLoss;
            prefix = '- ';
            displayAmount = diff.abs();
            customTitle = typeLabel;
            customSubtitle = context.l10n.recordedValue;
          } else {
            icon = Icons.price_change_rounded;
            iconColor = isDarkMode ? Colors.white70 : Colors.black54;
            typeLabel = context.l10n.unchangedValuation;
            displayAmount = 0;
            customTitle = typeLabel;
            customSubtitle = context.l10n.recordedValue;
          }
        } else {
          icon = Icons.price_change_rounded;
          iconColor = isDarkMode ? Colors.white : const Color(0xFF111111);
          typeLabel = context.l10n.valuation;
        }
        break;
      case 'income':
        icon = Icons.arrow_downward_rounded;
        iconColor = positiveGreen;
        typeLabel = context.l10n.income3;
        prefix = '+ ';
        break;
      case 'expense':
        icon = Icons.arrow_upward_rounded;
        iconColor = negativeRed;
        typeLabel = context.l10n.expense3;
        prefix = '- ';
        break;
      case 'topup':
        icon = Icons.add_circle_outline_rounded;
        iconColor = positiveGreen;
        typeLabel = context.l10n.topUp2;
        prefix = '+ ';
        break;
      case 'withdraw':
        icon = Icons.remove_circle_outline_rounded;
        iconColor = negativeRed;
        typeLabel = context.l10n.withdraw2;
        prefix = '- ';
        break;
      case 'addcapital':
        icon = Icons.account_balance_wallet_rounded;
        iconColor = positiveGreen;
        typeLabel = context.l10n.addCapital2;
        prefix = '+ ';
        break;
      case 'withdrawcapital':
        icon = Icons.move_down_rounded;
        iconColor = negativeRed;
        typeLabel = context.l10n.withdrawCapital;
        prefix = '- ';
        break;
      case 'buy':
        icon = Icons.shopping_bag_rounded;
        iconColor = positiveGreen;
        typeLabel = context.l10n.assetPurchase;
        break;
      case 'sell':
        icon = Icons.sell_rounded;
        iconColor = isDarkMode ? Colors.white : const Color(0xFF111111);
        typeLabel = context.l10n.assetSale;
        break;
      default:
        icon = Icons.receipt_rounded;
        iconColor = isDarkMode ? Colors.white70 : Colors.black54;
        typeLabel = tx.type;
    }

    final resolvedTitle =
        customTitle ?? (tx.title.isNotEmpty ? tx.title : typeLabel);
    final resolvedSubtitle =
        customSubtitle ??
        (tx.financialAccountName != null && tx.financialAccountName!.isNotEmpty
            ? tx.financialAccountName!
            : (resolvedTitle != typeLabel ? typeLabel : null));

    final amountText = isHidden
        ? '••••'
        : _formatAmount(
            displayAmount,
            currencyCode: tx.currency,
            prefix: prefix,
          );

    final row = Container(
      margin: grouped ? EdgeInsets.zero : const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: grouped
          ? null
          : AppSurfaces.cardDecoration(isDarkMode: isDarkMode, radius: 18),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, size: 20, color: iconColor),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  resolvedTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                    color: isDarkMode ? Colors.white : Colors.black,
                  ),
                ),
                if (resolvedSubtitle != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    resolvedSubtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                amountText,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: iconColor,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                _formatDate(tx.transactionDate),
                style: TextStyle(
                  color: Colors.grey[500],
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );

    return Slidable(
      key: ValueKey('asset_tx_${tx.id}'),
      useTextDirection: false,
      endActionPane: ActionPane(
        motion: const StretchMotion(),
        extentRatio: 0.20,
        dismissible: DismissiblePane(
          dismissThreshold: 0.55,
          closeOnCancel: true,
          confirmDismiss: () async {
            HapticFeedback.lightImpact();
            unawaited(_confirmDeleteAssetTransactionFromHome(account, tx));
            return false;
          },
          onDismissed: () {},
        ),
        children: [
          CustomSlidableAction(
            onPressed: (actionContext) {
              Slidable.of(actionContext)?.close();
              HapticFeedback.selectionClick();
              _confirmDeleteAssetTransactionFromHome(account, tx);
            },
            backgroundColor: Colors.transparent,
            padding: EdgeInsets.zero,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFFEF3F34),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(
                CupertinoIcons.trash_fill,
                color: Colors.white,
                size: 20,
                semanticLabel: context.l10n.delete,
              ),
            ),
          ),
        ],
      ),
      child: row,
    );
  }

  Future<void> _confirmDeleteAssetTransactionFromHome(
    AccountItem account,
    AssetTransactionItem tx,
  ) async {
    bool? confirmed;
    if (Platform.isIOS) {
      bool iosConfirmed = false;
      await NeoAlertDialog.show(
        context: context,
        title: context.l10n.confirmDelete,
        message: context.l10n.areYouSureYouWantTo2,
        isDark: Theme.of(context).brightness == Brightness.dark,
        actions: [
          DialogAction(
            title: context.l10n.cancel,
            role: DialogActionRole.cancel,
            onPressed: () {},
          ),
          DialogAction(
            title: context.l10n.delete,
            role: DialogActionRole.destructive,
            onPressed: () => iosConfirmed = true,
          ),
        ],
      );
      confirmed = iosConfirmed;
    } else {
      confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(context.l10n.confirmDelete),
          content: Text(context.l10n.areYouSureYouWantTo2),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(context.l10n.cancel),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(context.l10n.delete),
            ),
          ],
        ),
      );
    }
    if (confirmed != true || !mounted) return;
    try {
      await AccountRepository().deleteAssetTransaction(account.id, tx.id);
      if (!mounted) return;
      _invalidateAssetSummary();
      await _loadAccountOverrides();
      await _loadHomeData(forceRefresh: true);
      if (mounted) {
        setState(_invalidateAssetSummary);
        MessageService.showSuccess(
          context: context,
          message: context.l10n.transactionDeleted,
        );
      }
    } catch (e) {
      if (mounted) {
        MessageService.showError(context: context, message: e.toString());
      }
    }
  }

  void _showAllAssetTransactionsModal(
    AccountItem account,
    List<AssetTransactionItem> txs,
    bool isDarkMode,
    bool isAr,
  ) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final bg = isDarkMode
            ? (Platform.isIOS ? const Color(0xFF16161A) : const Color(0xFF141418))
            : Colors.white;
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
          ),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            child: Column(
              children: [
                Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(top: 12, bottom: 12),
                  decoration: BoxDecoration(
                    color: isDarkMode ? Colors.white24 : Colors.black12,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        context.l10n.historyTransactions,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: isDarkMode ? Colors.white : Colors.black,
                        ),
                      ),
                      Text(
                        '${txs.length} ${context.l10n.records}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: isDarkMode
                              ? Colors.grey[400]
                              : Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                    itemCount: txs.length,
                    itemBuilder: (_, index) => _buildAssetTransactionCard(
                      account,
                      txs[index],
                      isDarkMode,
                      isAr,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
  //#endregion

  /* Current expanded Insights layout, kept commented for reference.
  Widget _buildInsightCardRow(List<Widget> cards) {
    if (cards.length == 1) return cards.first;
    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth < 330
          ? Column(children: [cards[0], const SizedBox(height: 12), cards[1]])
          : Row(
              children: [
                Expanded(child: cards[0]),
                const SizedBox(width: 12),
                Expanded(child: cards[1]),
              ],
            ),
    );
  }

  //#region Financial Insights Overview
  String _insightTitle(String id, bool isAr) => switch (id) {
    'top_spending' => context.l10n.spendingThisMonth,
    'category_changes' => context.l10n.categoryChangesTitle,
    'payday' => context.l10n.paydayTitle,
    'budget' => context.l10n.budgetLeft,
    'money_flow' => context.l10n.moneyFlow,
    'income_breakdown' => context.l10n.incomeBreakdown,
    'accounts' => context.l10n.accounts2,
    _ => id,
  };

  IconData _insightIcon(String id) => switch (id) {
    'top_spending' => Icons.show_chart_rounded,
    'category_changes' => Icons.swap_vert_rounded,
    'payday' => Icons.payments_outlined,
    'budget' => Icons.donut_small_rounded,
    'money_flow' => Icons.swap_horiz_rounded,
    'income_breakdown' => Icons.pie_chart_outline_rounded,
    'accounts' => Icons.account_balance_wallet_outlined,
    _ => Icons.widgets_outlined,
  };

  void _showCustomizeInsightsSheet(bool isDarkMode) {
    HapticFeedback.selectionClick();
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    const ids = [
      'top_spending',
      'budget',
      'money_flow',
      'income_breakdown',
      'accounts',
      'subscriptions',
    ];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * .82,
          ),
          decoration: BoxDecoration(
            color: isDarkMode
                ? (Platform.isIOS ? const Color(0xFF16161A) : const Color(0xFF1C1C20))
                : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: isDarkMode ? Colors.white24 : Colors.black26,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    context.l10n.customizeInsights,
                    style: TextStyle(
                      color: isDarkMode
                          ? Colors.white
                          : const Color(0xFF18191D),
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    context.l10n.chooseWhatAppearsOnYourHome,
                    style: TextStyle(
                      color: isDarkMode
                          ? const Color(0xFFA1A1AA)
                          : const Color(0xFF777A84),
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 18),
                  for (final id in ids)
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      leading: Icon(
                        id == 'subscriptions'
                            ? Icons.autorenew_rounded
                            : _insightIcon(id),
                        color: isDarkMode
                            ? Colors.white
                            : const Color(0xFF18191D),
                      ),
                      title: Text(
                        id == 'subscriptions'
                            ? (context.l10n.subscriptions)
                            : _insightTitle(id, isAr),
                        style: TextStyle(
                          color: isDarkMode
                              ? Colors.white
                              : const Color(0xFF18191D),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      trailing: Icon(
                        _hiddenInsights.contains(id)
                            ? Icons.add_circle_outline_rounded
                            : Icons.check_circle_rounded,
                        color: _hiddenInsights.contains(id)
                            ? (isDarkMode ? Colors.white54 : Colors.black45)
                            : (isDarkMode
                                  ? Colors.white
                                  : const Color(0xFF292A31)),
                      ),
                      onTap: () {
                        setState(() {
                          if (!_hiddenInsights.add(id)) {
                            _hiddenInsights.remove(id);
                          }
                        });
                        setSheetState(() {});
                        _saveHiddenInsights();
                      },
                    ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => Navigator.pop(sheetContext),
                      child: Text(context.l10n.done),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ignore: unused_element
  Widget _buildInsightsGridSection(
    bool isDarkMode,
    HideBalanceService hideService,
  ) {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final balance = _homeData?.balance;
    final spent = balance?.totalWithdrawals ?? 0.0;
    final income = balance?.totalDeposits ?? 0.0;
    final flowIncome = _moneyFlowSummary?.totalIncome ?? 0.0;
    final flowSpent = _moneyFlowSummary?.totalExpenses ?? 0.0;
    final netFlow = flowIncome - flowSpent;
    final budget = _budgetData?.monthlyBudget ?? 0.0;
    final budgetSpent = _budgetData?.currentSpending ?? 0.0;
    final budgetRemaining = math.max(0.0, budget - budgetSpent);
    final budgetRatio = budget > 0
        ? (budgetSpent / budget).clamp(0.0, 1.0)
        : 0.0;
    final categories =
        _budgetData?.categoryBudgets ?? const <CategoryBudgetDto>[];
    final topCategories =
        categories.where((category) => category.spent > 0).toList()
          ..sort((a, b) => b.spent.compareTo(a.spent));
    final topCategory = topCategories.isEmpty ? null : topCategories.first;
    final topCategoryName = topCategory == null
        ? (context.l10n.noCategoryYet)
        : (isAr ? topCategory.categoryNameAr : topCategory.categoryNameEn);
    final topCategoryPercent = topCategory != null && spent > 0
        ? (topCategory.spent / spent * 100).round().clamp(0, 100)
        : null;

    final now = DateTime.now();
    final recentSpending = List<double>.filled(7, 0);
    final recentFlow = List<double>.filled(7, 0);
    for (final transaction in _filteredTransactions) {
      if ((!transaction.isWithdrawal && !transaction.isDeposit) ||
          transaction.amount <= 0) {
        continue;
      }
      final date = transaction.transactionDate;
      final daysAgo = DateTime(
        now.year,
        now.month,
        now.day,
      ).difference(DateTime(date.year, date.month, date.day)).inDays;
      if (daysAgo >= 0 && daysAgo < 7) {
        if (transaction.isWithdrawal) {
          recentSpending[6 - daysAgo] += transaction.amount;
        }
        recentFlow[6 - daysAgo] += transaction.isDeposit
            ? transaction.amount
            : -transaction.amount;
      }
    }
    final hasRecentSpending = recentSpending.any((amount) => amount > 0);
    final hasRecentFlow = recentFlow.any((amount) => amount != 0);
    final accounts = _accounts.where((account) => !account.isAll).toList();
    final accountsBalance = accounts.fold<double>(
      0,
      (sum, account) => sum + account.spendableContribution,
    );
    final savingsRate = income > 0
        ? (math.max(0.0, netFlow) / income * 100).round().clamp(0, 100)
        : 0;

    final titleColor = isDarkMode ? Colors.white : const Color(0xFF18191D);
    final mutedColor = isDarkMode
        ? const Color(0xFFA1A1AA)
        : const Color(0xFF777A84);
    final surfaceColor = AppSurfaces.card(isDarkMode);
    final borderColor = AppSurfaces.border(isDarkMode);
    final surfaceDecoration = BoxDecoration(
      color: surfaceColor,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: borderColor),
    );

    void openAnalytics() {
      HapticFeedback.selectionClick();
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const FinancialAnalyticsScreen()),
      );
    }

    void openWealth() {
      HapticFeedback.selectionClick();
      if (widget.onNavigateToTab != null) {
        widget.onNavigateToTab!(1);
      } else {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AnalyticsScreen()),
        );
      }
    }

    Widget amountText(
      double amount, {
      Color? color,
      String prefix = '',
      double fontSize = 20,
    }) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          hideService.isHidden
              ? '••••••'
              : _formatAmount(amount, prefix: prefix),
          maxLines: 1,
          textDirection: ui.TextDirection.ltr,
          style: TextStyle(
            color: color ?? titleColor,
            fontSize: fontSize,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
      );
    }

    Widget activityChart(
      List<double> values,
      bool hasActivity,
      Color lineColor,
      double height,
    ) {
      if (hideService.isHidden || !hasActivity) {
        return Center(
          child: Text(
            context.l10n.noRecentActivity,
            style: TextStyle(color: mutedColor, fontSize: 10.5),
          ),
        );
      }
      return IgnorePointer(
        child: WealthSplineChart(
          points: values,
          isDark: isDarkMode,
          height: height,
          minY: math.min(0.0, values.reduce(math.min)),
          maxY: values.reduce(math.max),
          lineColor: lineColor,
          glowColor: lineColor,
        ),
      );
    }

    Widget budgetBar() => Center(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(5),
        child: LinearProgressIndicator(
          value: budgetRatio,
          minHeight: 8,
          backgroundColor: isDarkMode
              ? const Color(0xFF35353C)
              : const Color(0xFFE9EAED),
          valueColor: AlwaysStoppedAnimation<Color>(
            isDarkMode ? const Color(0xFFD9DAE0) : const Color(0xFF30313A),
          ),
        ),
      ),
    );

    Widget buildCard(String id, {required bool isWide}) {
      final title = _insightTitle(id, isAr);
      final positiveColor = isDarkMode
          ? const Color(0xFF76D2A6)
          : const Color(0xFF168B5E);
      final flowColor = netFlow >= 0 ? positiveColor : const Color(0xFFEF4444);
      late Widget value;
      late Widget graphic;
      late String caption;
      late VoidCallback onTap;

      switch (id) {
        case 'top_spending':
          value = amountText(spent, fontSize: isWide ? 27 : 20);
          graphic = activityChart(
            recentSpending,
            hasRecentSpending,
            isDarkMode ? const Color(0xFFE0E0E5) : const Color(0xFF42434C),
            isWide ? 56 : 28,
          );
          caption = topCategoryPercent == null
              ? topCategoryName
              : '$topCategoryName · $topCategoryPercent%';
          onTap = () {
            HapticFeedback.selectionClick();
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    SpendingBreakdownScreen(
                      currency: _currencyCode ?? 'EGP',
                      initialAccountId: int.tryParse(_selectedAccountId),
                      useAllAccountsWhenNull: true,
                      initialDate: _startDate,
                      onEditTransaction: (transaction) {
                        _showEditTransactionDialog(transaction);
                      },
                    ),
              ),
            );
          };
        case 'budget':
          value = budget > 0
              ? amountText(budgetRemaining, fontSize: isWide ? 27 : 20)
              : Text(
                  context.l10n.setABudget,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: titleColor,
                    fontSize: isWide ? 22 : 17,
                    fontWeight: FontWeight.w800,
                  ),
                );
          graphic = budgetBar();
          caption = budget > 0
              ? context.l10n.percentUsed((budgetSpent / budget * 100).round())
              : (context.l10n.tapToGetStarted);
          onTap = openAnalytics;
        case 'money_flow':
          value = !_hasMoneyFlowLoaded && _moneyFlowSummary == null
              ? Text(
                  '...',
                  style: TextStyle(
                    color: mutedColor,
                    fontSize: isWide ? 27 : 20,
                    fontWeight: FontWeight.w800,
                  ),
                )
              : amountText(
                  netFlow.abs(),
                  prefix: netFlow >= 0 ? '+' : '-',
                  color: flowColor,
                  fontSize: isWide ? 27 : 20,
                );
          graphic = activityChart(
            recentFlow,
            hasRecentFlow,
            flowColor,
            isWide ? 56 : 28,
          );
          caption = context.l10n.incomeMinusExpenses;
          onTap = () {
            HapticFeedback.selectionClick();
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => MoneyFlowScreen(
                  currency:
                      _moneyFlowSummary?.baseCurrency ?? _currencyCode ?? 'EGP',
                  initialDate: _startDate,
                  initialAccountId: _selectedAccountId == 'all'
                      ? null
                      : int.tryParse(_selectedAccountId),
                  accountLabel: _selectedAccountLabel(isAr),
                  onEditTransaction: (tx) => _showEditTransactionDialog(tx),
                ),
              ),
            );
          };
        case 'income_breakdown':
          value = Text(
            hideService.isHidden ? '••••' : '$savingsRate%',
            style: TextStyle(
              color: titleColor,
              fontSize: isWide ? 27 : 20,
              fontWeight: FontWeight.w800,
            ),
          );
          graphic = activityChart(
            recentFlow,
            hasRecentFlow,
            positiveColor,
            isWide ? 56 : 28,
          );
          caption = context.l10n.savingsRate2;
          onTap = openAnalytics;
        case 'accounts':
          value = amountText(accountsBalance, fontSize: isWide ? 27 : 20);
          graphic = Align(
            alignment: AlignmentDirectional.centerStart,
            child: Icon(
              Icons.account_balance_wallet_outlined,
              color: mutedColor,
              size: isWide ? 28 : 22,
            ),
          );
          caption = context.l10n.accountsCountLabel(accounts.length);
          onTap = openWealth;
        default:
          return const SizedBox.shrink();
      }

      final card = _PressableCard(
        decoration: surfaceDecoration,
        onTap: onTap,
        onLongPress: () => _askRemoveInsight(id, title),
        child: SizedBox(
          height: isWide ? 193 : 151,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isWide)
                  Row(
                    children: [
                      Container(
                        width: 31,
                        height: 31,
                        decoration: BoxDecoration(
                          color: isDarkMode
                              ? const Color(0xFF2B2B32)
                              : const Color(0xFFF0F0F3),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          _insightIcon(id),
                          size: 18,
                          color: titleColor,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: titleColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: mutedColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                SizedBox(height: isWide ? 12 : 10),
                SizedBox(height: isWide ? 34 : 28, child: value),
                const Spacer(),
                SizedBox(height: isWide ? 56 : 28, child: graphic),
                const SizedBox(height: 7),
                Text(
                  hideService.isHidden && id == 'top_spending'
                      ? '••••'
                      : caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: mutedColor,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      return card;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                context.l10n.insights2,
                style: TextStyle(
                  color: titleColor,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
              InkWell(
                onTap: openAnalytics,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  child: Text(
                    context.l10n.analytics2,
                    style: TextStyle(
                      color: mutedColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (!_hiddenInsights.contains('top_spending')) ...[
            buildCard('top_spending', isWide: true),
            const SizedBox(height: 12),
          ],
          if (!_hiddenInsights.contains('budget') ||
              !_hiddenInsights.contains('money_flow')) ...[
            _buildInsightCardRow([
              if (!_hiddenInsights.contains('budget'))
                buildCard('budget', isWide: false),
              if (!_hiddenInsights.contains('money_flow'))
                buildCard('money_flow', isWide: false),
            ]),
            const SizedBox(height: 12),
          ],
          if (!_hiddenInsights.contains('income_breakdown') ||
              !_hiddenInsights.contains('accounts')) ...[
            _buildInsightCardRow([
              if (!_hiddenInsights.contains('income_breakdown'))
                buildCard('income_breakdown', isWide: false),
              if (!_hiddenInsights.contains('accounts'))
                buildCard('accounts', isWide: false),
            ]),
            const SizedBox(height: 12),
          ],
          if (!_hiddenInsights.contains('subscriptions')) ...[
            InkWell(
              onTap: () => SubscriptionsTab.show(context),
              onLongPress: () => _askRemoveInsight(
                'subscriptions',
                context.l10n.subscriptions,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.autorenew_rounded, size: 16, color: mutedColor),
                    const SizedBox(width: 7),
                    Text(
                      context.l10n.subscriptions2,
                      style: TextStyle(
                        color: mutedColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          CustomPaint(
            painter: _DashedInsightBorderPainter(
              color: isDarkMode
                  ? const Color(0xFF4B4B55)
                  : const Color(0xFFC8CAD0),
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _showCustomizeInsightsSheet(isDarkMode),
                borderRadius: BorderRadius.circular(20),
                child: SizedBox(
                  width: double.infinity,
                  height: 62,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_rounded, size: 20, color: mutedColor),
                      const SizedBox(width: 6),
                      Text(
                        context.l10n.add,
                        style: TextStyle(
                          color: mutedColor,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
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
    );
  }
  //#endregion
  */

  void _presentInsightsSheet(
    WidgetBuilder builder, {
    GlassSheetState initialState = GlassSheetState.half,
  }) {
    _showAdaptiveBottomSheet<void>(
      useOpaqueSurface: true,
      isScrollControlled: true,
      showDragHandle: true,
      dismissible: true,
      enableDrag: true,
      initialState: initialState,
      detents: const {GlassSheetDetent.medium, GlassSheetDetent.large},
      halfSize: 0.69,
      fullSize: 0.93,
      topBorderRadius: 44,
      fullTopBorderRadius: 40,
      bottomBorderRadius: 0,
      fullBottomBorderRadius: 0,
      horizontalMargin: 0,
      bottomMargin: 0,
      builder: (sheetContext, isGlass, _) {
        final content = Material(
          type: MaterialType.transparency,
          child: DefaultTextStyle(
            style: Theme.of(
              sheetContext,
            ).textTheme.bodyMedium!.copyWith(decoration: TextDecoration.none),
            child: builder(sheetContext),
          ),
        );
        if (isGlass) return content;
        final isDarkMode = Theme.of(sheetContext).brightness == Brightness.dark;
        final maxHeightFactor =
            initialState == GlassSheetState.full ? 0.93 : 0.88;
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetContext).size.height * maxHeightFactor,
          ),
          decoration: BoxDecoration(
            color: isDarkMode ? const Color(0xFF18181B) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: content,
        );
      },
    );
  }

  void _showAddInsightSheet(bool isDarkMode) {
    final groupById = <String, ({String title, List<String> ids})>{
      'spending': (
        title: context.l10n.spending,
        ids: ['top_spending', 'daily_average', 'category_changes'],
      ),
      'money_flow': (
        title: context.l10n.moneyInOut,
        ids: ['money_flow', 'income_breakdown', 'payday'],
      ),
      'plans': (
        title: context.l10n.plans,
        ids: ['subscriptions', 'budget', 'goals'],
      ),
      'wealth': (title: context.l10n.wealth, ids: ['accounts', 'investments']),
    };
    final groups = _insightGroupOrder.map((id) => groupById[id]!).toList();
    final hidden = _insightOrder.where(_hiddenInsights.contains).toList();
    final openLargeSheet = hidden.length >= 4;

    _presentInsightsSheet(
      initialState: openLargeSheet
          ? GlassSheetState.full
          : GlassSheetState.half,
      (sheetContext) {
      return Builder(
        builder: (scrollContext) {
          final scrollProvider = ScrollControllerProvider.of(scrollContext);
          final scrollView = CustomScrollView(
            controller: scrollProvider?.controller,
            physics: scrollProvider?.physics ?? const BouncingScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.addWidget,
                        style: TextStyle(
                          color: isDarkMode
                              ? Colors.white
                              : const Color(0xFF171717),
                          fontSize: 27,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.6,
                        ),
                      ),
                      if (hidden.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          context.l10n.chooseWhatAppearsOnYourHome2,
                          style: TextStyle(
                            color: isDarkMode
                                ? Colors.white60
                                : const Color(0xFF747474),
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 22),
                      ] else ...[
                        Padding(
                          padding: const EdgeInsets.only(
                            top: 72,
                            left: 20,
                            right: 20,
                          ),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.check_circle_rounded,
                                  color: Color(0xFF16A34A),
                                  size: 44,
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  Localizations.localeOf(context).languageCode ==
                                          'ar'
                                      ? 'لقد أضفتها جميعًا'
                                      : "You've added them all",
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: isDarkMode
                                        ? Colors.white
                                        : const Color(0xFF171717),
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  Localizations.localeOf(context).languageCode ==
                                          'ar'
                                      ? 'اضغط مطولًا على أي ويدجت في محفظتك لإزالتها.'
                                      : 'Touch and hold a widget on your wallet to remove it.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: isDarkMode
                                        ? Colors.white60
                                        : const Color(0xFF747474),
                                    fontSize: 13.5,
                                    height: 1.35,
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
              ),
              for (final group in groups)
                if (group.ids.any(_hiddenInsights.contains))
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Text(
                              group.title,
                              style: TextStyle(
                                color: isDarkMode
                                    ? const Color(0xFF9B9BA1)
                                    : const Color(0xFF77777D),
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.7,
                              ),
                            ),
                          ),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final cardWidth = (constraints.maxWidth - 12) / 2;
                              final ids = group.ids
                                  .where(_hiddenInsights.contains)
                                  .toList();
                              return Wrap(
                                spacing: 12,
                                runSpacing: 12,
                                children: [
                                  for (final id in ids)
                                    SizedBox(
                                      width: cardWidth,
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () {
                                          HapticFeedback.selectionClick();
                                          setState(
                                            () => _hiddenInsights.remove(id),
                                          );
                                          _saveHiddenInsights();
                                          Navigator.of(
                                            sheetContext,
                                            rootNavigator: true,
                                          ).pop();
                                        },
                                        child: IgnorePointer(
                                          child: _buildInsightsGridSection(
                                            isDarkMode,
                                            Provider.of<HideBalanceService>(
                                              sheetContext,
                                              listen: false,
                                            ),
                                            previewId: id,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: MediaQuery.viewPaddingOf(scrollContext).bottom + 28,
                ),
              ),
            ],
          );

          if (Platform.isIOS) {
            return MediaQuery.removePadding(
              context: scrollContext,
              removeBottom: true,
              child: SizedBox.expand(child: scrollView),
            );
          }
          return SafeArea(
            top: false,
            child: SizedBox(
              height:
                  MediaQuery.sizeOf(scrollContext).height *
                  (openLargeSheet ? 0.93 : 0.69),
              child: scrollView,
            ),
          );
        },
      );
    });
  }

  void _showArrangeAccountsSheet(bool isDarkMode) {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final ordered = _accounts.where((a) => !a.isAll).toList();
    final screenHeight = MediaQuery.sizeOf(context).height;
    final targetFraction = ((150.0 + ordered.length * 74.0) / screenHeight)
        .clamp(0.50, 0.90);

    _showAdaptiveBottomSheet<void>(
      useOpaqueSurface: true,
      isScrollControlled: true,
      showDragHandle: true,
      dismissible: true,
      enableDrag: false,
      initialState: GlassSheetState.half,
      detents: const {GlassSheetDetent.medium},
      halfSize: targetFraction,
      fullSize: targetFraction,
      topBorderRadius: 44,
      fullTopBorderRadius: 40,
      bottomBorderRadius: 0,
      fullBottomBorderRadius: 0,
      horizontalMargin: 0,
      bottomMargin: 0,
      builder: (sheetContext, isGlass, _) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            return Container(
              height: isGlass
                  ? null
                  : MediaQuery.sizeOf(sheetContext).height * targetFraction,
              decoration: isGlass
                  ? const BoxDecoration(color: Colors.transparent)
                  : BoxDecoration(
                      color: isDarkMode
                          ? const Color(0xFF18181B)
                          : Colors.white,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(28),
                      ),
                    ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!isGlass)
                    Center(
                      child: Container(
                        height: 4,
                        width: 36,
                        margin: const EdgeInsets.only(top: 10, bottom: 6),
                        decoration: BoxDecoration(
                          color: isDarkMode
                              ? Colors.grey[800]
                              : Colors.grey[300],
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  if (isGlass) const SizedBox(height: 10),

                  // Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
                    child: Row(
                      children: [
                        const SizedBox(width: 38),
                        Expanded(
                          child: Text(
                            context.l10n.arrangeAccounts,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 17.5,
                              fontWeight: FontWeight.w800,
                              color: isDarkMode ? Colors.white : Colors.black,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ),
                        if (isGlass)
                          GlassButton(
                            width: 38,
                            height: 38,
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
                              color: isDarkMode
                                  ? Colors.white
                                  : const Color(0xFF18181B),
                            ),
                          )
                        else
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                Navigator.pop(sheetContext);
                              },
                              borderRadius: BorderRadius.circular(19),
                              child: Container(
                                height: 36,
                                width: 36,
                                decoration: BoxDecoration(
                                  color: isDarkMode
                                      ? const Color(0xFF27272A)
                                      : const Color(0xFFF4F4F5),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 19,
                                  color: isDarkMode
                                      ? Colors.white70
                                      : Colors.black87,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),

                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    child: Text(
                      isAr
                          ? 'اسحب الحساب للأعلى أو للأسفل لتحديد ترتيب ظهوره في الرئيسية.'
                          : 'Drag accounts up or down to customize their order on Home.',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: isDarkMode ? Colors.white54 : Colors.black54,
                      ),
                    ),
                  ),

                  Expanded(
                    child: ordered.isEmpty
                        ? Center(
                            child: Text(
                              isAr
                                  ? 'لا توجد حسابات نشطة'
                                  : 'No active accounts',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: isDarkMode
                                    ? Colors.white54
                                    : Colors.black54,
                              ),
                            ),
                          )
                        : ReorderableListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                            physics: const ClampingScrollPhysics(),
                            buildDefaultDragHandles: false,
                            itemCount: ordered.length,
                            onReorderItem: (oldIndex, newIndex) async {
                              HapticFeedback.mediumImpact();
                              setSheetState(() {
                                final item = ordered.removeAt(oldIndex);
                                ordered.insert(newIndex, item);
                              });
                              final ids = ordered.map((a) => a.id).toList();
                              await AccountRepository.saveAccountOrder(ids);
                              if (!mounted) return;
                              setState(() {
                                _hasCustomAccountOrder = true;
                                _customAccounts
                                  ..clear()
                                  ..addAll(ordered);
                              });
                              _syncWalletsCarouselToSelected();
                            },
                            proxyDecorator: (child, index, animation) {
                              return Material(
                                color: Colors.transparent,
                                elevation: 6,
                                shadowColor: Colors.black.withValues(
                                  alpha: 0.22,
                                ),
                                borderRadius: BorderRadius.circular(18),
                                child: child,
                              );
                            },
                            itemBuilder: (context, index) {
                              final acc = ordered[index];
                              return Padding(
                                key: ValueKey('arrange_acc_${acc.id}'),
                                padding: const EdgeInsets.only(bottom: 10),
                                child: ReorderableDragStartListener(
                                  index: index,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isDarkMode
                                          ? Colors.white.withValues(alpha: 0.06)
                                          : const Color(0xFFF6F7F9),
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(
                                        color: isDarkMode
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
                                        Container(
                                          width: 24,
                                          height: 24,
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            color: isDarkMode
                                                ? Colors.white.withValues(
                                                    alpha: 0.08,
                                                  )
                                                : Colors.black.withValues(
                                                    alpha: 0.05,
                                                  ),
                                            borderRadius: BorderRadius.circular(
                                              7,
                                            ),
                                          ),
                                          child: Text(
                                            '${index + 1}',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w800,
                                              color: isDarkMode
                                                  ? Colors.white70
                                                  : Colors.black87,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        _buildAccountLogo(
                                          acc,
                                          isDarkMode,
                                          size: 38,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Flexible(
                                                    child: Text(
                                                      acc.name,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 14.5,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: isDarkMode
                                                            ? Colors.white
                                                            : Colors.black,
                                                      ),
                                                    ),
                                                  ),
                                                  if (acc.isMain) ...[
                                                    const SizedBox(width: 6),
                                                    Text(
                                                      '★ ${context.l10n.mainAcc}',
                                                      style: TextStyle(
                                                        fontSize: 10.5,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: isDarkMode
                                                            ? const Color(
                                                                0xFF34D399,
                                                              )
                                                            : const Color(
                                                                0xFF059669,
                                                              ),
                                                      ),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                _formatAmount(
                                                  acc.balance,
                                                  currencyCode: acc.currency,
                                                ),
                                                textDirection:
                                                    ui.TextDirection.ltr,
                                                style: TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w500,
                                                  color: isDarkMode
                                                      ? Colors.white54
                                                      : Colors.black54,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Icon(
                                          Icons.drag_handle_rounded,
                                          size: 22,
                                          color: isDarkMode
                                              ? Colors.white38
                                              : Colors.black38,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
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

  void _showArrangeInsightsSheet(bool isDarkMode) {
    final groupIds = <String, List<String>>{
      'spending': ['top_spending', 'daily_average', 'category_changes'],
      'money_flow': ['money_flow', 'income_breakdown', 'payday'],
      'plans': ['subscriptions', 'budget', 'goals'],
      'wealth': ['accounts', 'investments'],
    };
    final arranged = _insightGroupOrder
        .where(
          (groupId) => groupIds[groupId]!.any(
            (insightId) => !_hiddenInsights.contains(insightId),
          ),
        )
        .toList();

    String groupTitle(String id) => switch (id) {
      'spending' => context.l10n.spending2,
      'money_flow' => context.l10n.moneyInOut2,
      'plans' => context.l10n.plans2,
      'wealth' => context.l10n.analytics,
      _ => id,
    };

    String groupSubtitle(String id) => switch (id) {
      'spending' => context.l10n.topSpendingDailyAverage,
      'money_flow' => context.l10n.moneyFlowSavingsRate,
      'plans' => context.l10n.subscriptionsBudget,
      'wealth' => context.l10n.accountsInvestments,
      _ => '',
    };

    IconData groupIcon(String id) => switch (id) {
      'spending' => Icons.pie_chart_outline_rounded,
      'money_flow' => Icons.swap_horiz_rounded,
      'plans' => Icons.event_note_rounded,
      'wealth' => Icons.account_balance_wallet_outlined,
      _ => Icons.widgets_outlined,
    };

    Color groupAccent(String id) => switch (id) {
      'spending' =>
        isDarkMode ? const Color(0xFFC4B5FD) : const Color(0xFF6D4CCF),
      'money_flow' =>
        isDarkMode ? const Color(0xFF67E8F9) : const Color(0xFF087D98),
      'plans' => isDarkMode ? const Color(0xFFFDBA74) : const Color(0xFFC76A18),
      'wealth' =>
        isDarkMode ? const Color(0xFFA5B4FC) : const Color(0xFF4E5BA6),
      _ => isDarkMode ? Colors.white70 : const Color(0xFF424242),
    };

    final screenHeight = MediaQuery.sizeOf(context).height;
    final targetFraction = ((165.0 + arranged.length * 80.0) / screenHeight)
        .clamp(0.42, 0.85);

    _showAdaptiveBottomSheet<void>(
      useOpaqueSurface: true,
      isScrollControlled: true,
      showDragHandle: true,
      dismissible: true,
      enableDrag: false,
      initialState: GlassSheetState.half,
      detents: const {GlassSheetDetent.medium},
      halfSize: targetFraction,
      fullSize: targetFraction,
      topBorderRadius: 44,
      fullTopBorderRadius: 40,
      bottomBorderRadius: 0,
      fullBottomBorderRadius: 0,
      horizontalMargin: 0,
      bottomMargin: 0,
      builder: (sheetContext, isGlass, _) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            return Container(
              height: isGlass
                  ? null
                  : MediaQuery.sizeOf(sheetContext).height * targetFraction,
              decoration: isGlass
                  ? const BoxDecoration(color: Colors.transparent)
                  : BoxDecoration(
                      color: isDarkMode
                          ? const Color(0xFF18181B)
                          : Colors.white,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(28),
                      ),
                    ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!isGlass)
                    Center(
                      child: Container(
                        height: 4,
                        width: 36,
                        margin: const EdgeInsets.only(top: 10, bottom: 6),
                        decoration: BoxDecoration(
                          color: isDarkMode
                              ? Colors.grey[800]
                              : Colors.grey[300],
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  if (isGlass) const SizedBox(height: 10),

                  // Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
                    child: Row(
                      children: [
                        const SizedBox(width: 38),
                        Expanded(
                          child: Text(
                            context.l10n.arrangeSections,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 17.5,
                              fontWeight: FontWeight.w800,
                              color: isDarkMode ? Colors.white : Colors.black,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ),
                        if (isGlass)
                          GlassButton(
                            width: 38,
                            height: 38,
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
                              color: isDarkMode
                                  ? Colors.white
                                  : const Color(0xFF18181B),
                            ),
                          )
                        else
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                Navigator.pop(sheetContext);
                              },
                              borderRadius: BorderRadius.circular(19),
                              child: Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: isDarkMode
                                      ? Colors.white.withValues(alpha: 0.08)
                                      : const Color(0xFFF3F4F6),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: isDarkMode
                                      ? Colors.white70
                                      : Colors.black87,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),

                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                    child: Center(
                      child: Text(
                        context.l10n.dragToChangeTheirOrderOn,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: isDarkMode
                              ? Colors.white60
                              : const Color(0xFF77777D),
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),

                  Expanded(
                    child: ReorderableListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                      physics: const ClampingScrollPhysics(),
                      buildDefaultDragHandles: false,
                      itemCount: arranged.length,
                      onReorderItem: (oldIndex, newIndex) {
                        HapticFeedback.mediumImpact();
                        final id = arranged.removeAt(oldIndex);
                        arranged.insert(newIndex, id);
                        setState(() {
                          final inactiveGroups = _insightGroupOrder
                              .where((groupId) => !arranged.contains(groupId))
                              .toList();
                          _insightGroupOrder
                            ..clear()
                            ..addAll(arranged)
                            ..addAll(inactiveGroups);
                        });
                        setSheetState(() {});
                        _saveInsightGroupOrder();
                      },
                      proxyDecorator: (child, index, animation) {
                        return Material(
                          color: Colors.transparent,
                          elevation: 6,
                          shadowColor: Colors.black.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(18),
                          child: child,
                        );
                      },
                      itemBuilder: (context, index) {
                        final id = arranged[index];
                        final accent = groupAccent(id);
                        return Padding(
                          key: ValueKey('arrange_sec_$id'),
                          padding: const EdgeInsets.only(bottom: 10),
                          child: ReorderableDragStartListener(
                            index: index,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: isDarkMode
                                    ? Colors.white.withValues(alpha: 0.06)
                                    : const Color(0xFFF6F7F9),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: isDarkMode
                                      ? Colors.white.withValues(alpha: 0.08)
                                      : Colors.black.withValues(alpha: 0.06),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: accent.withValues(
                                        alpha: isDarkMode ? 0.16 : 0.11,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      groupIcon(id),
                                      size: 20,
                                      color: accent,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          groupTitle(id),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: isDarkMode
                                                ? Colors.white
                                                : const Color(0xFF171717),
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          groupSubtitle(id),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: isDarkMode
                                                ? Colors.white54
                                                : const Color(0xFF77777D),
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Icon(
                                    Icons.drag_handle_rounded,
                                    color: isDarkMode
                                        ? Colors.white38
                                        : Colors.black38,
                                    size: 22,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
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

  //#region Financial Insights 2x2 Bento Grid (Realistic Data & App Theme)
  Widget _buildInsightsGridSection(
    bool isDarkMode,
    HideBalanceService hideService, {
    String? previewId,
  }) {
    final isRtl = Directionality.of(context) == ui.TextDirection.rtl;
    final isAr = isRtl || Localizations.localeOf(context).languageCode == 'ar';
    final isIOS = Platform.isIOS;

    final effectiveBudget = _budgetData ?? BudgetDto.defaultSeed();
    final rawBalance = _homeData?.balance;
    final totalIncome = rawBalance?.totalDeposits ?? 0.0;
    final totalExpense = rawBalance?.totalWithdrawals ?? 0.0;
    final totalSpent = effectiveBudget.currentSpending > 0
        ? effectiveBudget.currentSpending
        : totalExpense;
    final monthlyBudget = effectiveBudget.monthlyBudget;
    final remaining = (monthlyBudget - totalSpent).clamp(0.0, double.infinity);
    final ratio = monthlyBudget > 0
        ? (totalSpent / monthlyBudget).clamp(0.0, 1.0)
        : 0.0;
    final percentage = (ratio * 100).toInt();
    final isOverBudget = monthlyBudget > 0 && totalSpent > monthlyBudget;
    final hasBudget = monthlyBudget > 0;

    final effectiveSubscriptions = _subscriptions;
    final now = DateTime.now();

    // Daily safe spend calculation
    final lastDayOfMonth = DateTime(now.year, now.month + 1, 0).day;
    final daysLeft = (lastDayOfMonth - now.day + 1).clamp(1, 31);
    final dailySafeSpend = remaining / daysLeft;

    // Real Money Flow & Savings Rate (scoped to selected account & period)
    final flowIncome = _moneyFlowSummary?.totalIncome ?? 0.0;
    final flowExpense = _moneyFlowSummary?.totalExpenses ?? 0.0;
    final netCashFlow = flowIncome - flowExpense;
    final isPositiveFlow = netCashFlow >= 0;
    final savingsRate = flowIncome > 0
        ? ((netCashFlow.clamp(0.0, double.infinity) / flowIncome) * 100)
              .toInt()
              .clamp(0, 100)
        : 0;
    // Use the same full-month categories as Spending Breakdown.
    IconData getCatIcon(int catId, String name) {
      final lower = name.toLowerCase();
      if (catId == 1 ||
          lower.contains('food') ||
          lower.contains('طعام') ||
          lower.contains('مطاعم')) {
        return Icons.restaurant_rounded;
      }
      if (catId == 2 ||
          lower.contains('shop') ||
          lower.contains('تسوق') ||
          lower.contains('مستلزمات')) {
        return Icons.shopping_cart_rounded;
      }
      if (catId == 3 ||
          lower.contains('bill') ||
          lower.contains('فواتير') ||
          lower.contains('خدمات')) {
        return Icons.receipt_long_rounded;
      }
      if (lower.contains('trans') ||
          lower.contains('مواصلات') ||
          lower.contains('سيارة')) {
        return Icons.directions_car_rounded;
      }
      if (lower.contains('health') ||
          lower.contains('صحة') ||
          lower.contains('طبي')) {
        return Icons.medical_services_rounded;
      }
      if (lower.contains('entertain') ||
          lower.contains('ترفيه') ||
          lower.contains('سينما')) {
        return Icons.movie_rounded;
      }
      return Icons.category_rounded;
    }

    final expenseCats = (_moneyFlowSummary?.expensesByCategory ??
            const <CategorySummary>[])
        .where((c) => c.total > 0)
        .toList();
    expenseCats.sort((a, b) => b.total.compareTo(a.total));
    final topCat = expenseCats.isNotEmpty ? expenseCats.first : null;
    final topCatSpent = topCat?.total ?? 0.0;
    final finalTopCatName = topCat == null
        ? (context.l10n.noCategoryData)
        : (isAr ? topCat.categoryNameAr : topCat.categoryNameEn);
    final finalTopCatIcon = topCat == null
        ? Icons.category_rounded
        : getCatIcon(topCat.categoryId, finalTopCatName);
    final summaryExpense = _moneyFlowSummary?.totalExpenses ?? 0.0;
    final topCatRatio = summaryExpense > 0
        ? (topCatSpent / summaryExpense).clamp(0.0, 1.0)
        : 0.0;
    final topCatPct = topCatSpent > 0 && topCatRatio < 0.01
        ? '<1%'
        : '${(topCatRatio * 100).round()}%';

    // Spendable Financial Accounts only for All Accounts sheet (exclude portfolio & certificate)
    final accountsList = _accounts
        .where((a) => !a.isAll && a.isSpendableAccount)
        .toList();
    accountsList.sort((a, b) => b.balance.compareTo(a.balance));
    final totalAccBalance = accountsList.fold<double>(
      0.0,
      (sum, account) =>
          sum + (account.excludeFromTotal ? 0.0 : account.spendableContribution),
    );

    // Unified Mahfazti Obsidian Card Decoration
    final cardDecoration = BoxDecoration(
      color: isDarkMode ? const Color(0xFF141418) : Colors.white,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(
        color: isDarkMode ? const Color(0xFF27272A) : const Color(0xFFE4E4E7),
        width: 1,
      ),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: isDarkMode ? 0.25 : 0.03),
          blurRadius: 14,
          offset: const Offset(0, 4),
        ),
      ],
    );
    final neutralInk = isDarkMode
        ? const Color(0xFFF1F1F3)
        : const Color(0xFF27272A);
    final positiveInk = isDarkMode
        ? const Color(0xFF4ADE80)
        : const Color(0xFF168B5E);
    final negativeInk = isDarkMode
        ? const Color(0xFFFF6B6B)
        : const Color(0xFFD64545);
    Color iconTint(Color color) =>
        color.withValues(alpha: isDarkMode ? 0.14 : 0.09);

    Widget buildCardHeader({
      required IconData icon,
      required String title,
      required Color iconColor,
      required Color iconBgColor,
    }) {
      return Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: iconBgColor,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 14.5, color: iconColor),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: isDarkMode ? Colors.white : const Color(0xFF18181B),
                letterSpacing: -0.2,
              ),
            ),
          ),
        ],
      );
    }

    Widget buildCardValue(String text, {Color? color, bool isNumeric = true}) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        alignment: isAr ? Alignment.centerRight : Alignment.centerLeft,
        child: Text(
          hideService.isHidden ? '••••••' : text,
          textDirection: isNumeric
              ? ui.TextDirection.ltr
              : Directionality.of(context),
          style: TextStyle(
            fontSize: 18.5,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.4,
            color: color ?? (isDarkMode ? Colors.white : Colors.black),
          ),
        ),
      );
    }

    Widget buildBaseCard({
      required VoidCallback onTap,
      required Widget child,
      VoidCallback? onLongPress,
    }) {
      return Expanded(
        child: RepaintBoundary(
          child: _PressableCard(
            decoration: cardDecoration,
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            onLongPress: onLongPress == null
                ? null
                : () {
                    HapticFeedback.mediumImpact();
                    onLongPress();
                  },
            child: SizedBox(
              height: 190,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 13,
                ),
                child: child,
              ),
            ),
          ),
        ),
      );
    }

    // 1. Top Spending Card
    Widget buildTopSpendingCard() {
      final iconInk = isDarkMode
          ? const Color(0xFFC4B5FD)
          : const Color(0xFF6D4CCF);
      final List<double> topSpendingSlices = [];
      final List<Color> topSpendingColors = [];

      final slicePalette = isDarkMode
          ? const [
              Color(0xFFFB923C),
              Color(0xFF14B8A6),
              Color(0xFF22C55E),
              Color(0xFF818CF8),
              Color(0xFFA855F7),
            ]
          : const [
              Color(0xFFEA580C),
              Color(0xFF0D9488),
              Color(0xFF16A34A),
              Color(0xFF4F46E5),
              Color(0xFF9333EA),
            ];

      if (expenseCats.isNotEmpty) {
        for (int i = 0; i < expenseCats.length; i++) {
          if (expenseCats[i].total > 0) {
            topSpendingSlices.add(expenseCats[i].total);
            topSpendingColors.add(
              slicePalette[topSpendingColors.length % slicePalette.length],
            );
          }
        }
      }

      if (topSpendingSlices.isEmpty && topCatSpent > 0) {
        topSpendingSlices.add(topCatSpent);
        topSpendingColors.add(slicePalette.first);
      }

      return buildBaseCard(
        onTap: () {
          HapticFeedback.selectionClick();
          final currency = _currencyCode ?? 'EGP';
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => SpendingBreakdownScreen(
                currency: currency,
                initialAccountId: int.tryParse(_selectedAccountId),
                useAllAccountsWhenNull: true,
                initialDate: _startDate,
                onEditTransaction: (transaction) {
                  _showEditTransactionDialog(transaction);
                },
              ),
            ),
          );
        },
        onLongPress: () =>
            _askRemoveInsight('top_spending', context.l10n.topSpending),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            buildCardHeader(
              icon: AppIcons.clock(isIOS: isIOS),
              title: context.l10n.topSpending,
              iconColor: iconInk,
              iconBgColor: iconTint(iconInk),
            ),
            const SizedBox(height: 6),
            buildCardValue(_moneyFlowSummary == null
                ? '—'
                : _formatAmount(topCatSpent,
                    currencyCode: _moneyFlowSummary!.baseCurrency)),
            const SizedBox(height: 6),
            Expanded(
              child: Center(
                child: _MiniDonutChart(
                  values: topSpendingSlices,
                  colors: topSpendingColors,
                  size: 54,
                  strokeWidth: 7.0,
                  centerChild: Text(
                    topCatPct,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: isDarkMode ? Colors.white : Colors.black,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(
                  finalTopCatIcon,
                  size: 13,
                  color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    finalTopCatName.isNotEmpty
                        ? finalTopCatName
                        : (context.l10n.noCategoryData),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    // 2. Subscriptions Card
    Widget buildSubscriptionsCard() {
      final iconInk = isDarkMode
          ? const Color(0xFF7DD3FC)
          : const Color(0xFF287FA6);
      final hasSubscriptions = effectiveSubscriptions.isNotEmpty;

      final monthlyTotal = effectiveSubscriptions.fold<double>(
        0.0,
        (s, e) => s + (e.billingCycle == 'yearly' ? e.amount / 12 : e.amount),
      );
      final subDateFmt = DateFormat('MMM d', isAr ? 'ar' : 'en_US');
      DateTime nextRenewalFor(int renewalDay) {
        final safeThisMonth = renewalDay.clamp(
          1,
          DateTime(now.year, now.month + 1, 0).day,
        );
        var candidate = DateTime(now.year, now.month, safeThisMonth);
        if (candidate.isBefore(DateTime(now.year, now.month, now.day))) {
          final nextMonth = now.month == 12 ? 1 : now.month + 1;
          final nextYear = now.month == 12 ? now.year + 1 : now.year;
          final safeNext = renewalDay.clamp(
            1,
            DateTime(nextYear, nextMonth + 1, 0).day,
          );
          candidate = DateTime(nextYear, nextMonth, safeNext);
        }
        return candidate;
      }

      Widget buildSubRow(SubscriptionItem sub) {
        final normalized = sub.title.trim().toLowerCase();
        SubscriptionServicePreset? preset;
        for (final item in kSubscriptionServiceCatalog) {
          if (item.name.toLowerCase() == normalized) {
            preset = item;
            break;
          }
        }
        final dateLabel = subDateFmt.format(nextRenewalFor(sub.renewalDay));
        return Row(
          children: [
            if (preset != null)
              SubscriptionServiceLogo(
                preset: preset,
                isDark: isDarkMode,
                size: 22,
              )
            else
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: (isDarkMode ? Colors.white : Colors.black)
                      .withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(
                  sub.icon,
                  size: 12,
                  color: isDarkMode ? Colors.white : Colors.black,
                ),
              ),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                sub.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: isDarkMode ? Colors.white : const Color(0xFF18181B),
                ),
              ),
            ),
            const SizedBox(width: 4),
            Text(
              hideService.isHidden ? '••••' : dateLabel,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: iconInk,
              ),
            ),
          ],
        );
      }

      return buildBaseCard(
        onTap: () async {
          await SubscriptionsTab.show(context);
          if (mounted) _loadHomeData(forceRefresh: true);
        },
        onLongPress: () =>
            _askRemoveInsight('subscriptions', context.l10n.subscriptions),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            buildCardHeader(
              icon: AppIcons.sync(isIOS: isIOS),
              title: context.l10n.subscriptions,
              iconColor: iconInk,
              iconBgColor: iconTint(iconInk),
            ),
            const SizedBox(height: 6),
            buildCardValue(
              !hasSubscriptions
                  ? context.l10n.nothingDue
                  : _formatAmount(monthlyTotal),
              isNumeric: hasSubscriptions,
              color: !hasSubscriptions
                  ? (isDarkMode
                        ? const Color(0xFF71717A)
                        : const Color(0xFF929298))
                  : null,
            ),
            const SizedBox(height: 6),
            Expanded(
              child: Center(
                child: hasSubscriptions
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          buildSubRow(effectiveSubscriptions.first),
                          if (effectiveSubscriptions.length > 1) ...[
                            const SizedBox(height: 7),
                            buildSubRow(effectiveSubscriptions[1]),
                          ],
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(
                          3,
                          (i) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                Container(
                                  width: 13,
                                  height: 13,
                                  decoration: BoxDecoration(
                                    color:
                                        (isDarkMode
                                                ? Colors.white
                                                : Colors.black)
                                            .withValues(
                                              alpha: isDarkMode ? 0.12 : 0.08,
                                            ),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  width: 48,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color:
                                        (isDarkMode
                                                ? Colors.white
                                                : Colors.black)
                                            .withValues(
                                              alpha: isDarkMode ? 0.08 : 0.06,
                                            ),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                ),
                                const Spacer(),
                                Container(
                                  width: 28,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color:
                                        (isDarkMode
                                                ? Colors.white
                                                : Colors.black)
                                            .withValues(
                                              alpha: isDarkMode ? 0.08 : 0.06,
                                            ),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              hasSubscriptions
                  ? (isAr
                        ? '${effectiveSubscriptions.length} نشط'
                        : '${effectiveSubscriptions.length} active')
                  : (context.l10n.noSubscriptionsYet),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
              ),
            ),
          ],
        ),
      );
    }

    // 3. Budget Card
    Widget buildBudgetCard() {
      final iconInk = isDarkMode
          ? const Color(0xFFFDBA74)
          : const Color(0xFFC76A18);
      return buildBaseCard(
        onTap: () {
          if (widget.onNavigateToTab != null) {
            widget.onNavigateToTab!(2); // Budgets Tab
          }
        },
        onLongPress: () => _askRemoveInsight('budget', context.l10n.budget),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            buildCardHeader(
              icon: AppIcons.gauge(isIOS: isIOS),
              title: context.l10n.budget,
              iconColor: iconInk,
              iconBgColor: iconTint(iconInk),
            ),
            const SizedBox(height: 6),
            buildCardValue(
              _homeData == null
                  ? '—'
                  : (hasBudget
                      ? _formatAmount(remaining)
                      : (context.l10n.setBudget2)),
              color: _homeData == null || !hasBudget
                  ? (isDarkMode ? Colors.grey[300] : Colors.grey[700])
                  : (isOverBudget ? negativeInk : null),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: Center(
                child: hasBudget
                    ? _MiniDonutChart(
                        values: [
                          totalSpent.clamp(0.0, monthlyBudget),
                          remaining,
                        ],
                        colors: [
                          isOverBudget ? negativeInk : neutralInk,
                          isDarkMode
                              ? const Color(0xFF27272A)
                              : const Color(0xFFE4E4E7),
                        ],
                        size: 52,
                        strokeWidth: 6.5,
                        centerChild: Text(
                          '$percentage%',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                            color: isOverBudget ? negativeInk : neutralInk,
                          ),
                        ),
                      )
                    : Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: (isDarkMode ? Colors.white : Colors.black)
                                .withValues(alpha: 0.10),
                            width: 2,
                          ),
                        ),
                        child: Icon(
                          Icons.speed_rounded,
                          size: 20,
                          color: (isDarkMode ? Colors.white : Colors.black)
                              .withValues(alpha: 0.35),
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              hasBudget
                  ? (isOverBudget
                        ? (context.l10n.overLimit2)
                        : '~${hideService.isHidden ? '••••' : _formatAmount(dailySafeSpend)} / ${context.l10n.day}')
                  : (context.l10n.tapToSetMonthlyBudget2),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: isOverBudget && hasBudget
                    ? negativeInk
                    : (isDarkMode ? Colors.grey[400] : Colors.grey[600]),
              ),
            ),
          ],
        ),
      );
    }

    // Helper for double progress bars (Money Flow & Income breakdown)
    Widget buildDoubleBar({
      required String label1,
      required double value1,
      required Color color1,
      required String label2,
      required double value2,
      required Color color2,
    }) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              SizedBox(
                width: 28,
                child: Text(
                  label1,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: SizedBox(
                    height: 8.5,
                    child: LinearProgressIndicator(
                      value: value1,
                      backgroundColor: isDarkMode
                          ? const Color(0xFF27272A)
                          : const Color(0xFFE4E4E7),
                      valueColor: AlwaysStoppedAnimation<Color>(color1),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              SizedBox(
                width: 28,
                child: Text(
                  label2,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: SizedBox(
                    height: 8.5,
                    child: LinearProgressIndicator(
                      value: value2,
                      backgroundColor: isDarkMode
                          ? const Color(0xFF27272A)
                          : const Color(0xFFE4E4E7),
                      valueColor: AlwaysStoppedAnimation<Color>(color2),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      );
    }

    // 4. Money Flow Card
    Widget buildMoneyFlowCard() {
      final iconInk = isPositiveFlow ? positiveInk : negativeInk;
      final maxFlow = math.max(flowIncome, flowExpense);
      final safeMaxFlow = maxFlow > 0 ? maxFlow : 1.0;
      final inRatio = flowIncome > 0
          ? (flowIncome / safeMaxFlow).clamp(0.05, 1.0)
          : 0.0;
      final outRatio = flowExpense > 0
          ? (flowExpense / safeMaxFlow).clamp(0.05, 1.0)
          : 0.0;

      return buildBaseCard(
        onTap: () {
          HapticFeedback.selectionClick();
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => MoneyFlowScreen(
                currency:
                    _moneyFlowSummary?.baseCurrency ?? _currencyCode ?? 'EGP',
                initialDate: _startDate,
                initialAccountId: _selectedAccountId == 'all'
                    ? null
                    : int.tryParse(_selectedAccountId),
                accountLabel: _selectedAccountLabel(isAr),
                onEditTransaction: (tx) => _showEditTransactionDialog(tx),
              ),
            ),
          );
        },
        onLongPress: () =>
            _askRemoveInsight('money_flow', context.l10n.moneyFlow2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            buildCardHeader(
              icon: AppIcons.swap(isIOS: isIOS),
              title: context.l10n.moneyFlow2,
              iconColor: iconInk,
              iconBgColor: iconTint(iconInk),
            ),
            const SizedBox(height: 6),
            buildCardValue(
              (_homeData == null ||
                      (!_hasMoneyFlowLoaded && _moneyFlowSummary == null))
                  ? '—'
                  : _formatAmount(
                      netCashFlow.abs(),
                      prefix: isPositiveFlow ? '+ ' : '- ',
                    ),
              color: (!_hasMoneyFlowLoaded && _moneyFlowSummary == null)
                  ? (isDarkMode
                        ? const Color(0xFFA1A1AA)
                        : const Color(0xFF777A84))
                  : (isPositiveFlow ? positiveInk : negativeInk),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: Center(
                child: buildDoubleBar(
                  label1: 'IN',
                  value1: inRatio,
                  color1: positiveInk,
                  label2: 'OUT',
                  value2: outRatio,
                  color2: const Color(0xFF06B6D4),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: isPositiveFlow ? positiveInk : negativeInk,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  isPositiveFlow
                      ? (context.l10n.leftOver)
                      : (context.l10n.deficit2),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isPositiveFlow ? positiveInk : negativeInk,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    // 5. Savings Rate Card
    Widget buildIncomeBreakdownCard() {
      final iconInk = positiveInk;
      final inRatio5 = totalIncome > 0 ? 1.0 : 0.0;
      final outRatio5 = totalIncome > 0
          ? (totalExpense / totalIncome).clamp(0.0, 1.0)
          : 0.0;

      return buildBaseCard(
        onTap: () {
          HapticFeedback.selectionClick();
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => IncomeBreakdownScreen(
                currency: _currencyCode ?? 'EGP',
                initialAccountId: int.tryParse(_selectedAccountId),
                onEditTransaction: (tx) => _showEditTransactionDialog(tx),
              ),
            ),
          );
        },
        onLongPress: () =>
            _askRemoveInsight('income_breakdown', context.l10n.savingsRate2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            buildCardHeader(
              icon: AppIcons.trendUp(isIOS: isIOS),
              title: context.l10n.savingsRate2,
              iconColor: iconInk,
              iconBgColor: iconTint(iconInk),
            ),
            const SizedBox(height: 6),
            buildCardValue('$savingsRate%'),
            const SizedBox(height: 6),
            Expanded(
              child: Center(
                child: buildDoubleBar(
                  label1: 'IN',
                  value1: inRatio5,
                  color1: positiveInk,
                  label2: 'OUT',
                  value2: outRatio5,
                  color2: const Color(0xFFF59E0B),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: positiveInk,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    context.l10n.keptOfTotalIncome(_formatAmount(totalIncome)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    // 6. Accounts Card
    Widget buildAccountsCard() {
      final iconInk = isDarkMode
          ? const Color(0xFFA5B4FC)
          : const Color(0xFF4E5BA6);
      return buildBaseCard(
        onTap: () {
          HapticFeedback.selectionClick();
          if (widget.onNavigateToTab != null) {
            widget.onNavigateToTab!(1);
          } else {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AnalyticsScreen()),
            );
          }
        },
        onLongPress: () =>
            _askRemoveInsight('accounts', context.l10n.accounts2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            buildCardHeader(
              icon: AppIcons.wallet(isIOS: isIOS),
              title: context.l10n.accounts2,
              iconColor: iconInk,
              iconBgColor: iconTint(iconInk),
            ),
            const SizedBox(height: 6),
            buildCardValue(_formatAmount(totalAccBalance)),
            const SizedBox(height: 6),
            Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (accountsList.length == 1) ...[
                      Divider(
                        height: 12,
                        thickness: 0.7,
                        color: isDarkMode
                            ? const Color(0xFF303035)
                            : const Color(0xFFE7E7EA),
                      ),
                      Text(
                        context.l10n.accountBalance,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: isDarkMode
                              ? Colors.grey[400]
                              : Colors.grey[600],
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    if (accountsList.isNotEmpty)
                      Row(
                        children: [
                          _buildAccountLogo(
                            accountsList[0],
                            isDarkMode,
                            size: 16,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              accountsList[0].name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: isDarkMode
                                    ? Colors.white
                                    : const Color(0xFF18181B),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            hideService.isHidden
                                ? '••••'
                                : _formatAmount(
                                    accountsList[0].balance,
                                    currencyCode:
                                        _currencyCode ??
                                        accountsList[0].currency,
                                  ),
                            textDirection: ui.TextDirection.ltr,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: isDarkMode
                                  ? Colors.grey[300]
                                  : Colors.grey[800],
                            ),
                          ),
                        ],
                      ),
                    if (accountsList.length > 1) ...[
                      const SizedBox(height: 7),
                      Row(
                        children: [
                          _buildAccountLogo(
                            accountsList[1],
                            isDarkMode,
                            size: 16,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              accountsList[1].name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: isDarkMode
                                    ? Colors.white
                                    : const Color(0xFF18181B),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            hideService.isHidden
                                ? '••••'
                                : _formatAmount(
                                    accountsList[1].balance,
                                    currencyCode:
                                        _currencyCode ??
                                        accountsList[1].currency,
                                  ),
                            textDirection: ui.TextDirection.ltr,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: isDarkMode
                                  ? Colors.grey[300]
                                  : Colors.grey[800],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              accountsList.length == 1
                  ? (context.l10n.v1Account)
                  : context.l10n.acrossAccountsCount(accountsList.length),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
              ),
            ),
          ],
        ),
      );
    }

    Widget buildDailyAverageCard() {
      final effectiveEnd = now;
      final endDay = DateTime(
        effectiveEnd.year,
        effectiveEnd.month,
        effectiveEnd.day,
      );
      final monthStart = DateTime(endDay.year, endDay.month, 1);
      final dayCount = endDay.day;
      final monthTotals = _hasDailyPaceLoaded
          ? DailySpendingMath.dailyNetTotals(
              _dailyPaceTransactions,
              month: monthStart,
              throughDay: dayCount,
              accountId: _selectedAccountId == 'all'
                  ? null
                  : int.tryParse(_selectedAccountId),
            )
          : List<double>.filled(dayCount, 0);
      final average = _hasDailyPaceLoaded
          ? DailySpendingMath.sum(monthTotals) / dayCount
          : 0.0;

      final visibleDays = math.min(7, dayCount);
      final sevenDayDates = List<DateTime>.generate(
        visibleDays,
        (i) => endDay.subtract(Duration(days: visibleDays - 1 - i)),
      );
      final sevenDayTotals = monthTotals.sublist(dayCount - visibleDays);
      final usualBaseline = (_dailyPaceUsualDaily != null && _dailyPaceUsualDaily! > 0)
          ? _dailyPaceUsualDaily!
          : average;
      final maxBar = math.max(
        usualBaseline * 1.25,
        sevenDayTotals.reduce(math.max),
      );
      final safeMaxBar = maxBar > 0 ? maxBar : 1.0;
      const barAreaHeight = 36.0;
      final avgLineBottom = usualBaseline > 0
          ? (((usualBaseline / safeMaxBar).clamp(0.0, 1.0)) * barAreaHeight)
                .clamp(12.0, barAreaHeight - 6.0)
          : 0.0;

      final vsUsualPct = (_hasDailyPaceLoaded && _dailyPaceUsualDaily != null && _dailyPaceUsualDaily! > 0)
          ? (((average - _dailyPaceUsualDaily!) / _dailyPaceUsualDaily!) * 100)
                .round()
          : 0;
      final accentInk = isDarkMode
          ? const Color(0xFF2DD4BF)
          : const Color(0xFF0D9488);
      final mutedBarColor = isDarkMode
          ? const Color(0xFF27272A)
          : const Color(0xFFE2E8F0);
      final isArLocale = Localizations.localeOf(context).languageCode == 'ar';

      String dayLetter(DateTime d) {
        if (isArLocale) {
          const arLetters = ['ن', 'ث', 'ر', 'خ', 'ج', 'س', 'ح'];
          return arLetters[(d.weekday - 1).clamp(0, 6)];
        }
        const enLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
        return enLetters[(d.weekday - 1).clamp(0, 6)];
      }

      return buildBaseCard(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => DailySpendingScreen(
              currency: 'EGP',
              initialAccountId: int.tryParse(_selectedAccountId),
              initialAllAccounts: _selectedAccountId == 'all',
              initialDate: monthStart,
            ),
          ),
        ),
        onLongPress: () =>
            _askRemoveInsight('daily_average', context.l10n.dailyAverage2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            buildCardHeader(
              icon: Icons.calendar_today_rounded,
              title: context.l10n.dailyAverage3,
              iconColor: accentInk,
              iconBgColor: iconTint(accentInk),
            ),
            const SizedBox(height: 6),
            buildCardValue(
              _hasDailyPaceLoaded
                  ? _formatAmount(average, currencyCode: 'EGP')
                  : '—',
            ),
            const Spacer(),
            SizedBox(
              height: barAreaHeight,
              child: Stack(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (int i = 0; i < visibleDays; i++) ...[
                        if (i > 0) const SizedBox(width: 4),
                        Expanded(
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: Container(
                              height: _hasDailyPaceLoaded && sevenDayTotals[i] > 0
                                  ? ((sevenDayTotals[i] / safeMaxBar)
                                      .clamp(0.18, 1.0)) * barAreaHeight
                                  : 4.5,
                              decoration: BoxDecoration(
                                color: i == visibleDays - 1
                                    ? accentInk
                                    : mutedBarColor,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (_hasDailyPaceLoaded && usualBaseline > 0)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: avgLineBottom,
                      child: IgnorePointer(
                        child: CustomPaint(
                          size: const Size(double.infinity, 2),
                          painter: _DailyCardDashedPainter(
                            color: isDarkMode
                                ? Colors.white.withValues(alpha: 0.45)
                                : const Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 5),
            Row(
              children: [
                for (int i = 0; i < visibleDays; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      dayLetter(sevenDayDates[i]),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: i == visibleDays - 1 ? FontWeight.w800 : FontWeight.w600,
                        color: i == visibleDays - 1
                            ? accentInk
                            : (isDarkMode
                                  ? Colors.grey[400]
                                  : Colors.grey[600]),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const Spacer(),
            if (vsUsualPct != 0)
              Row(
                children: [
                  Icon(
                    vsUsualPct > 0
                        ? Icons.arrow_drop_up_rounded
                        : Icons.arrow_drop_down_rounded,
                    size: 16,
                    color: isDarkMode
                        ? (vsUsualPct > 0
                              ? const Color(0xFFF87171)
                              : const Color(0xFF34D399))
                        : (vsUsualPct > 0
                              ? const Color(0xFFDC2626)
                              : const Color(0xFF059669)),
                  ),
                  Text(
                    '${vsUsualPct.abs()}%',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: isDarkMode
                          ? (vsUsualPct > 0
                                ? const Color(0xFFF87171)
                                : const Color(0xFF34D399))
                          : (vsUsualPct > 0
                                ? const Color(0xFFDC2626)
                                : const Color(0xFF059669)),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      isArLocale ? 'عن المعتاد' : 'vs usual',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                      ),
                    ),
                  ),
                ],
              )
            else
              Text(
                _hasDailyPaceLoaded
                    ? (isArLocale ? 'في اليوم، آخر 7 أيام' : 'per day, last 7 days')
                    : (isArLocale ? 'جارٍ تحميل المصروفات' : 'Loading spending'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
      );
    }

    Widget buildInvestmentsCard() {
      final baseCurrency = _currencyCode ?? 'EGP';
      final rawInvestments = _accounts.where(
        (account) =>
            !account.isAll &&
            !account.isArchived &&
            (account.isAsset ||
                account.isPortfolio ||
                account.isMetal ||
                account.isCertificate),
      );
      final summary = computeInvestmentsSummary(
        items: rawInvestments,
        baseCurrency: baseCurrency,
        exchangeRatesToBase: _foreignRatesToBase,
      );
      final investments = summary.sortedItems;
      final balance = summary.convertedTotal;
      final hasGainBasis = summary.hasGainBasis;
      final totalGain = summary.totalGain;
      final totalGainPct = summary.totalGainPct;
      final firstVal = investments.isNotEmpty
          ? (summary.convertedBalances[investments.first.id] ??
              investments.first.balance)
          : 1.0;
      final maxItemBalance = firstVal > 0 ? firstVal : 1.0;

      final iconInk = isDarkMode
          ? const Color(0xFFA5B4FC)
          : const Color(0xFF4E5BA6);
      return buildBaseCard(
        onTap: () {
          InvestmentsOverviewSheet.show(
            context,
            ownedItems: investments,
            currencyCode: baseCurrency,
            exchangeRatesToBase: _foreignRatesToBase,
            onAddOwned: () async {
              await Navigator.push<AccountItem>(
                context,
                Platform.isIOS
                    ? CupertinoPageRoute(
                        builder: (_) => AddAccountScreen(
                          currencyCode: _currencyCode ?? 'EGP',
                          thingsYouOwnFirst: true,
                        ),
                      )
                    : MaterialPageRoute(
                        builder: (_) => AddAccountScreen(
                          currencyCode: _currencyCode ?? 'EGP',
                          thingsYouOwnFirst: true,
                        ),
                      ),
              );
              if (mounted) _loadHomeData(forceRefresh: true);
            },
            onTapItem: (item) {
              if (item.isPortfolio) {
                InvestmentPortfolioDetailsModal.show(
                  context,
                  portfolioAccountId: int.tryParse(item.id) ?? 0,
                  allAccounts: _customAccounts,
                  onChanged: () => _loadHomeData(forceRefresh: true),
                );
                return;
              }
              if (item.isMetal) {
                _showMetalAccountDetailsModal(item);
                return;
              }
              if (item.isCertificate) {
                CertificateDetailsModal.show(
                  context,
                  certificateAccount: item,
                  availableAccounts: _customAccounts,
                  onUpdated: () => _loadHomeData(forceRefresh: true),
                );
                return;
              }
              if (item.isAsset) {
                _showAssetAccountDetailsModal(item);
                return;
              }
              _showManageAccountsModal();
            },
          );
        },
        onLongPress: () =>
            _askRemoveInsight('investments', context.l10n.investments),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            buildCardHeader(
              icon: Icons.trending_up_rounded,
              title: context.l10n.investments,
              iconColor: iconInk,
              iconBgColor: iconTint(iconInk),
            ),
            const SizedBox(height: 6),
            buildCardValue(
              investments.isEmpty
                  ? (context.l10n.addOne)
                  : (summary.hasUnconvertedItems
                        ? '${_formatAmount(balance)} +'
                        : _formatAmount(balance)),
              isNumeric: investments.isNotEmpty,
              color: investments.isEmpty
                  ? (isDarkMode ? Colors.grey[300] : Colors.grey[700])
                  : null,
            ),
            if (summary.hasUnconvertedItems) ...[
              const SizedBox(height: 2),
              Text(
                Localizations.localeOf(context).languageCode == 'ar'
                    ? 'غير مكتمل (${summary.unconvertedCurrencies.join('، ')})'
                    : 'Incomplete (${summary.unconvertedCurrencies.join(', ')})',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFD97706),
                ),
              ),
            ],
            const SizedBox(height: 6),
            Expanded(
              child: Center(
                child: investments.isEmpty
                    ? Icon(
                        Icons.add_chart_rounded,
                        size: 44,
                        color: iconInk.withValues(alpha: 0.45),
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (
                            int i = 0;
                            i < investments.length && i < 2;
                            i++
                          ) ...[
                            if (i > 0) const SizedBox(height: 8),
                            Builder(
                              builder: (context) {
                                final item = investments[i];
                                final itemConverted =
                                    summary.convertedBalances[item.id] ??
                                    item.balance;
                                final ratio =
                                    (itemConverted / maxItemBalance).clamp(
                                      0.12,
                                      1.0,
                                    );
                                return Row(
                                  children: [
                                    SizedBox(
                                      width: 44,
                                      child: Text(
                                        item.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: isDarkMode
                                              ? Colors.white
                                              : const Color(0xFF18181B),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Align(
                                        alignment:
                                            AlignmentDirectional.centerStart,
                                        child: FractionallySizedBox(
                                          widthFactor: ratio,
                                          child: Container(
                                            height: 11,
                                            decoration: BoxDecoration(
                                              color: iconInk,
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      hideService.isHidden
                                          ? '••••'
                                          : (item.currency
                                                      .trim()
                                                      .toUpperCase() !=
                                                  baseCurrency
                                                      .trim()
                                                      .toUpperCase()
                                              ? '${MoneyFormatter.format(item.balance)} ${item.currency}'
                                              : MoneyFormatter.format(
                                                  item.balance,
                                                )),
                                      textDirection: ui.TextDirection.ltr,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        color: iconInk,
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ],
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              investments.isEmpty
                  ? (context.l10n.trackYourInvestmentsHere)
                  : (hasGainBasis && !hideService.isHidden
                        ? '${totalGain >= 0 ? '+' : ''}${MoneyFormatter.format(totalGain)} · ${totalGainPct.toStringAsFixed(1)}%'
                        : context.l10n.investmentsCountLabel(
                            investments.length,
                          )),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textDirection: hasGainBasis && investments.isNotEmpty
                  ? ui.TextDirection.ltr
                  : null,
              style: TextStyle(
                color: hasGainBasis && investments.isNotEmpty
                    ? (totalGain >= 0 ? positiveInk : negativeInk)
                    : (isDarkMode ? Colors.grey[400] : Colors.grey[600]),
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
    }

    Widget buildCategoryChangesCard() {
      final iconInk = isDarkMode
          ? const Color(0xFFFDA4AF)
          : const Color(0xFFE11D48);
      final hasPrev =
          _prevMoneyFlowSummary != null &&
          (_prevMoneyFlowSummary!.expensesByCategory.isNotEmpty ||
              _prevMoneyFlowSummary!.totalExpenses > 0);

      CategorySummary? topCat;
      double prevVal = 0.0;
      double currVal = 0.0;
      double topDiff = 0.0;
      if (hasPrev) {
        final prevMap = <int, CategorySummary>{
          for (final c in _prevMoneyFlowSummary!.expensesByCategory)
            c.categoryId: c,
        };
        final currMap = <int, CategorySummary>{
          for (final c in (_moneyFlowSummary?.expensesByCategory ??
              const <CategorySummary>[]))
            c.categoryId: c,
        };
        final allIds = {...prevMap.keys, ...currMap.keys};
        for (final id in allIds) {
          final p = prevMap[id]?.total ?? 0.0;
          final c = currMap[id]?.total ?? 0.0;
          final diff = (c - p).abs();
          if (diff >= topDiff) {
            topDiff = diff;
            prevVal = p;
            currVal = c;
            topCat = currMap[id] ?? prevMap[id];
          }
        }
      }

      final isUp = currVal > prevVal;
      final maxBar = math.max(prevVal, currVal);
      final safeMax = maxBar > 0 ? maxBar : 1.0;
      final hasChangeData = hasPrev && topCat != null;
      final topMeta = hasChangeData
          ? CategoryIconHelper.getMeta(topCat.categoryId, topCat.categoryNameEn)
          : null;

      return buildBaseCard(
        onTap: () {
          HapticFeedback.selectionClick();
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => WhatChangedScreen(
                currency:
                    _moneyFlowSummary?.baseCurrency ?? _currencyCode ?? 'EGP',
                initialDate: _startDate,
                initialAccountId: _selectedAccountId == 'all'
                    ? null
                    : int.tryParse(_selectedAccountId),
                accountLabel: _selectedAccountLabel(isAr),
                onEditTransaction: (tx) => _showEditTransactionDialog(tx),
              ),
            ),
          );
        },
        onLongPress: () => _askRemoveInsight(
          'category_changes',
          context.l10n.categoryChangesTitle,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            buildCardHeader(
              icon: hasChangeData ? topMeta!.icon : Icons.swap_vert_rounded,
              title: hasChangeData
                  ? (isAr ? topCat.categoryNameAr : topCat.categoryNameEn)
                  : (context.l10n.categoryChangesTitle),
              iconColor: hasChangeData ? topMeta!.color : iconInk,
              iconBgColor: iconTint(hasChangeData ? topMeta!.color : iconInk),
            ),
            const SizedBox(height: 6),
            buildCardValue(
              hasChangeData
                  ? _formatAmount(topDiff)
                  : (context.l10n.notYetLabel),
              isNumeric: hasChangeData,
              color: hasChangeData
                  ? null
                  : (isDarkMode
                        ? const Color(0xFF71717A)
                        : const Color(0xFF929298)),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: Center(
                child: hasChangeData
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              SizedBox(
                                width: 32,
                                child: Text(
                                  context.l10n.wasUpper,
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.4,
                                    color: isDarkMode
                                        ? Colors.grey[400]
                                        : const Color(0xFF6B7280),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: LayoutBuilder(
                                  builder: (context, constraints) {
                                    final maxW = constraints.maxWidth;
                                    final barW = prevVal > 0
                                        ? math.max(16.0, maxW * (prevVal / safeMax))
                                        : 14.0;
                                    return Stack(
                                      children: [
                                        Container(
                                          width: maxW,
                                          height: 10,
                                          decoration: BoxDecoration(
                                            color: isDarkMode
                                                ? const Color(0xFF222228)
                                                : const Color(0xFFEEF0F3),
                                            borderRadius: BorderRadius.circular(5),
                                          ),
                                        ),
                                        Container(
                                          width: barW,
                                          height: 10,
                                          decoration: BoxDecoration(
                                            color: isDarkMode
                                                ? const Color(0xFF64748B)
                                                : const Color(0xFF9BA8B8),
                                            borderRadius: BorderRadius.circular(5),
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              SizedBox(
                                width: 32,
                                child: Text(
                                  context.l10n.nowUpper,
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.4,
                                    color: isDarkMode
                                        ? Colors.grey[400]
                                        : const Color(0xFF6B7280),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: LayoutBuilder(
                                  builder: (context, constraints) {
                                    final maxW = constraints.maxWidth;
                                    final barW = currVal > 0
                                        ? math.max(16.0, maxW * (currVal / safeMax))
                                        : 16.0;
                                    return Stack(
                                      children: [
                                        Container(
                                          width: maxW,
                                          height: 10,
                                          decoration: BoxDecoration(
                                            color: isDarkMode
                                                ? const Color(0xFF222228)
                                                : const Color(0xFFEEF0F3),
                                            borderRadius: BorderRadius.circular(5),
                                          ),
                                        ),
                                        Container(
                                          width: barW,
                                          height: 10,
                                          decoration: BoxDecoration(
                                            color: isUp ? negativeInk : positiveInk,
                                            borderRadius: BorderRadius.circular(5),
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ],
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: List.generate(
                          2,
                          (i) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                Container(
                                  width: 24,
                                  height: 9,
                                  decoration: BoxDecoration(
                                    color:
                                        (isDarkMode
                                                ? Colors.white
                                                : Colors.black)
                                            .withValues(
                                              alpha: isDarkMode ? 0.12 : 0.08,
                                            ),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Container(
                                    height: 9,
                                    decoration: BoxDecoration(
                                      color:
                                          (isDarkMode
                                                  ? Colors.white
                                                  : Colors.black)
                                              .withValues(
                                                alpha: isDarkMode ? 0.08 : 0.06,
                                              ),
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              hasChangeData
                  ? (isUp
                        ? (context.l10n.moreThanLastMonth)
                        : (context.l10n.lessThanLastMonth))
                  : (isAr
                        ? 'يحتاج فترة سابقة للمقارنة'
                        : 'Needs last period to compare with'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: hasChangeData
                    ? (isUp ? negativeInk : positiveInk)
                    : (isDarkMode ? Colors.grey[400] : Colors.grey[600]),
              ),
            ),
          ],
        ),
      );
    }

    Widget buildPaydayCard() {
      final iconInk = isDarkMode
          ? const Color(0xFF34D399)
          : const Color(0xFF059669);
      final sources =
          _recurringIncomeOverview?.sources ?? const <RecurringIncomeSource>[];
      final activeSources = sources.where((s) => s.isActive).toList();
      final displaySources = List<RecurringIncomeSource>.from(
        activeSources.isNotEmpty ? activeSources : sources,
      )..sort((a, b) => a.nextExpectedDate.compareTo(b.nextExpectedDate));
      final hasSources = displaySources.isNotEmpty;
      final expectedMonthly = _recurringIncomeOverview?.expectedEachMonth ?? 0.0;
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final int? daysUntil = hasSources
          ? DateTime(
              displaySources.first.nextExpectedDate.year,
              displaySources.first.nextExpectedDate.month,
              displaySources.first.nextExpectedDate.day,
            ).difference(today).inDays
          : null;
      final rowBadgeBg = isDarkMode
          ? const Color(0xFFF59E0B).withValues(alpha: 0.16)
          : const Color(0xFFFEF3C7);
      final rowBadgeInk = isDarkMode
          ? const Color(0xFFFBBF24)
          : const Color(0xFFD97706);

      String buildPaydayFooter() {
        if (!hasSources) {
          return isAr
              ? 'أضف راتبك وأي دخل منتظم آخر...'
              : 'Add your salary and anything else that arri...';
        }
        if (daysUntil == null) {
          return isAr
              ? '${displaySources.length} مصادر متكررة'
              : '${displaySources.length} recurring sources';
        }
        if (daysUntil == 0) {
          return context.l10n.paydayToday;
        }
        if (daysUntil == 1) {
          return context.l10n.paydayTomorrow;
        }
        if (daysUntil < 0) {
          return isAr
              ? 'متأخر ${daysUntil.abs()} يوم'
              : 'Overdue by ${daysUntil.abs()} days';
        }
        return isAr
            ? 'موعد الراتب خلال $daysUntil يوم'
            : 'Payday in $daysUntil days';
      }

      return buildBaseCard(
        onTap: () {
          HapticFeedback.selectionClick();
          final currency =
              _moneyFlowSummary?.baseCurrency ?? _currencyCode ?? 'EGP';
          final selectedAccId = _selectedAccountId == 'all'
              ? null
              : int.tryParse(_selectedAccountId);
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => RecurringIncomeScreen(
                currency: currency,
                cycleDate: _startDate,
                accountId: selectedAccId,
                accountLabel: _selectedAccountLabel(isAr),
                accounts: _customAccounts,
                initialOverview: _recurringIncomeOverview,
                onAddBankCertificate: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AddAccountScreen(
                        currencyCode: currency,
                        initialTypeId: 'certificate',
                        initialAccounts: _customAccounts,
                      ),
                    ),
                  );
                },
              ),
            ),
          );
        },
        onLongPress: () => _askRemoveInsight(
          'payday',
          context.l10n.paydayTitle,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            buildCardHeader(
              icon: Icons.payments_outlined,
              title: context.l10n.paydayTitle,
              iconColor: iconInk,
              iconBgColor: iconTint(iconInk),
            ),
            const SizedBox(height: 6),
            buildCardValue(
              hasSources
                  ? _formatAmount(expectedMonthly)
                  : (context.l10n.addIncomeShort),
              isNumeric: hasSources,
              color: hasSources
                  ? null
                  : (isDarkMode
                        ? const Color(0xFF71717A)
                        : const Color(0xFF929298)),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: Center(
                child: hasSources
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (int i = 0; i < math.min(2, displaySources.length); i++) ...[
                            if (i > 0) const SizedBox(height: 6),
                            Row(
                              children: [
                                Container(
                                  width: 20,
                                  height: 20,
                                  decoration: BoxDecoration(
                                    color: rowBadgeBg,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  alignment: Alignment.center,
                                  child: Icon(
                                    Icons.payments_outlined,
                                    size: 12,
                                    color: rowBadgeInk,
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: Text(
                                    displaySources[i].name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: isDarkMode
                                          ? const Color(0xFFD4D4D8)
                                          : const Color(0xFF52525B),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  DateFormat(
                                    'MMM d',
                                    isAr ? 'ar' : 'en_US',
                                  ).format(displaySources[i].nextExpectedDate),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: iconInk,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(
                          3,
                          (i) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                Container(
                                  width: 13,
                                  height: 13,
                                  decoration: BoxDecoration(
                                    color:
                                        (isDarkMode
                                                ? Colors.white
                                                : Colors.black)
                                            .withValues(
                                              alpha: isDarkMode ? 0.12 : 0.08,
                                            ),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  width: 48,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color:
                                        (isDarkMode
                                                ? Colors.white
                                                : Colors.black)
                                            .withValues(
                                              alpha: isDarkMode ? 0.08 : 0.06,
                                            ),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                ),
                                const Spacer(),
                                Container(
                                  width: 28,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color:
                                        (isDarkMode
                                                ? Colors.white
                                                : Colors.black)
                                            .withValues(
                                              alpha: isDarkMode ? 0.08 : 0.06,
                                            ),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              buildPaydayFooter(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    Widget buildGoalsCard() {
      final iconInk = isDarkMode
          ? const Color(0xFFFCD34D)
          : const Color(0xFFA16207);
      final goalsList = _accounts
          .where((a) => !a.isAll && a.isSavingsGoal && !a.isArchived)
          .toList();
      double goalSaved(AccountItem g) =>
          g.balance + g.linkedCertificatesBalance + g.linkedGoldBalance;
      goalsList.sort((a, b) => goalSaved(b).compareTo(goalSaved(a)));
      final hasGoals = goalsList.isNotEmpty;
      final totalGoalsSaved = goalsList.fold<double>(
        0.0,
        (sum, g) => sum + goalSaved(g),
      );
      final goalCurrencies = goalsList
          .map((g) => g.currency.trim().toUpperCase())
          .where((c) => c.isNotEmpty)
          .toSet();
      final displayGoalCurrency = goalCurrencies.length == 1
          ? goalCurrencies.first
          : (_currencyCode ?? 'EGP');
      final totalGoalsTarget = goalsList.fold<double>(
        0.0,
        (sum, g) => sum + (g.targetSavingsGoal ?? 0.0),
      );
      final totalGoalPct = totalGoalsTarget > 0
          ? ((totalGoalsSaved / totalGoalsTarget) * 100).clamp(0, 999).round()
          : 0;

      return buildBaseCard(
        onTap: () {
          GoalsOverviewSheet.show(
            context,
            availableAccounts: _customAccounts,
            onCreateGoal: () async {
              final created = await Navigator.push<AccountItem>(
                context,
                Platform.isIOS
                    ? CupertinoPageRoute(
                        builder: (_) => AddAccountScreen(
                          currencyCode: _currencyCode ?? 'EGP',
                          initialTypeId: 'savings',
                        ),
                      )
                    : MaterialPageRoute(
                        builder: (_) => AddAccountScreen(
                          currencyCode: _currencyCode ?? 'EGP',
                          initialTypeId: 'savings',
                        ),
                      ),
              );
              if (created != null && mounted) {
                await _loadHomeData(forceRefresh: true);
              }
            },
            onUpdated: () => _loadHomeData(forceRefresh: true),
          );
        },
        onLongPress: () =>
            _askRemoveInsight('goals', context.l10n.goalsTitle),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            buildCardHeader(
              icon: Icons.flag_outlined,
              title: context.l10n.goalsTitle,
              iconColor: iconInk,
              iconBgColor: iconTint(iconInk),
            ),
            const SizedBox(height: 6),
            buildCardValue(
              !hasGoals
                  ? (context.l10n.startOneLabel)
                  : _formatAmount(
                      totalGoalsSaved,
                      currencyCode: displayGoalCurrency,
                    ),
              isNumeric: hasGoals,
              color: !hasGoals
                  ? (isDarkMode
                        ? const Color(0xFF71717A)
                        : const Color(0xFF929298))
                  : null,
            ),
            const SizedBox(height: 6),
            Expanded(
              child: Center(
                child: hasGoals
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (int i = 0; i < goalsList.length && i < 2; i++) ...[
                            if (i > 0) const SizedBox(height: 8),
                            Builder(
                              builder: (context) {
                                final goal = goalsList[i];
                                final saved = goalSaved(goal);
                                final target = goal.targetSavingsGoal ?? 0.0;
                                final ratio = target > 0
                                    ? (saved / target).clamp(0.0, 1.0)
                                    : 0.0;
                                final pct = target > 0
                                    ? ((saved / target) * 100)
                                          .clamp(0, 999)
                                          .round()
                                    : 0;
                                return Row(
                                  children: [
                                    Container(
                                      width: 20,
                                      height: 20,
                                      decoration: BoxDecoration(
                                        color: iconInk.withValues(
                                          alpha: isDarkMode ? 0.16 : 0.12,
                                        ),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Icon(
                                        Icons.flag_rounded,
                                        size: 11,
                                        color: iconInk,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        goal.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: isDarkMode
                                              ? Colors.white
                                              : const Color(0xFF18181B),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      width: 30,
                                      height: 5,
                                      decoration: BoxDecoration(
                                        color:
                                            (isDarkMode
                                                    ? Colors.white
                                                    : Colors.black)
                                                .withValues(
                                                  alpha: isDarkMode
                                                      ? 0.12
                                                      : 0.09,
                                                ),
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      child: Align(
                                        alignment:
                                            AlignmentDirectional.centerStart,
                                        child: FractionallySizedBox(
                                          widthFactor: ratio,
                                          child: Container(
                                            decoration: BoxDecoration(
                                              color: ratio >= 1.0
                                                  ? const Color(0xFF16A34A)
                                                  : iconInk,
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      hideService.isHidden ? '••%' : '$pct%',
                                      textDirection: ui.TextDirection.ltr,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: isDarkMode
                                            ? Colors.white
                                            : const Color(0xFF18181B),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ],
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(
                          3,
                          (_) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                Container(
                                  width: 13,
                                  height: 13,
                                  decoration: BoxDecoration(
                                    color:
                                        (isDarkMode
                                                ? Colors.white
                                                : Colors.black)
                                            .withValues(
                                              alpha: isDarkMode ? 0.12 : 0.08,
                                            ),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  width: 48,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color:
                                        (isDarkMode
                                                ? Colors.white
                                                : Colors.black)
                                            .withValues(
                                              alpha: isDarkMode ? 0.08 : 0.06,
                                            ),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                ),
                                const Spacer(),
                                Container(
                                  width: 28,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color:
                                        (isDarkMode
                                                ? Colors.white
                                                : Colors.black)
                                            .withValues(
                                              alpha: isDarkMode ? 0.08 : 0.06,
                                            ),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              hasGoals
                  ? ((goalCurrencies.length <= 1 &&
                            totalGoalsTarget > 0 &&
                            !hideService.isHidden)
                        ? (isAr
                              ? '$totalGoalPct% من ${_formatAmount(totalGoalsTarget, currencyCode: displayGoalCurrency)}'
                              : '$totalGoalPct% of ${_formatAmount(totalGoalsTarget, currencyCode: displayGoalCurrency)}')
                        : (isAr
                              ? '${goalsList.length} ${goalsList.length == 1 ? 'هدف نشط' : 'أهداف نشطة'}'
                              : '${goalsList.length} active ${goalsList.length == 1 ? 'goal' : 'goals'}'))
                  : (isAr
                        ? 'تابع ما تدخره لشيء مهم'
                        : "Track what you're putting aside for something"),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
              ),
            ),
          ],
        ),
      );
    }

    final cardBuilders = <String, Widget Function()>{
      'top_spending': buildTopSpendingCard,
      'category_changes': buildCategoryChangesCard,
      'subscriptions': buildSubscriptionsCard,
      'budget': buildBudgetCard,
      'goals': buildGoalsCard,
      'money_flow': buildMoneyFlowCard,
      'income_breakdown': buildIncomeBreakdownCard,
      'payday': buildPaydayCard,
      'accounts': buildAccountsCard,
      'daily_average': buildDailyAverageCard,
      'investments': buildInvestmentsCard,
    };
    if (previewId != null) {
      final preview = cardBuilders[previewId];
      return preview == null
          ? const SizedBox.shrink()
          : Row(children: [preview()]);
    }

    List<Widget> buildInsightRows(List<String> ids) {
      final cards = _insightOrder
          .where(ids.contains)
          .where((id) => !_hiddenInsights.contains(id))
          .map((id) => cardBuilders[id]!())
          .toList();
      final rows = <Widget>[];
      for (var i = 0; i < cards.length; i += 2) {
        rows.add(
          Row(
            children: [
              cards[i],
              const SizedBox(width: 12),
              if (i + 1 < cards.length)
                cards[i + 1]
              else
                const Expanded(child: SizedBox.shrink()),
            ],
          ),
        );
        if (i + 2 < cards.length) rows.add(const SizedBox(height: 12));
      }
      return rows;
    }

    Widget buildActionCard({
      required IconData icon,
      required String title,
      required VoidCallback onTap,
    }) {
      final foreground = isDarkMode
          ? const Color(0xFFF5F5F5)
          : const Color(0xFF171717);
      return Expanded(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            borderRadius: BorderRadius.circular(22),
            child: Ink(
              height: 154,
              decoration: BoxDecoration(
                color: isDarkMode
                    ? const Color(0xFF1B1B20)
                    : const Color(0xFFF1F2F4),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: isDarkMode
                      ? const Color(0xFF29292F)
                      : const Color(0xFFEDEEF1),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: isDarkMode
                            ? Colors.white.withValues(alpha: 0.09)
                            : Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        icon,
                        size: 23,
                        color: isDarkMode
                            ? Colors.white
                            : const Color(0xFF171717),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: foreground,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        height: 1.18,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    Widget buildSectionHeader({
      required String title,
      bool showAnalytics = false,
    }) {
      return Row(
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.5,
                color: isDarkMode ? Colors.white : const Color(0xFF18181B),
              ),
            ),
          ),
          if (showAnalytics)
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const FinancialAnalyticsScreen(),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 5,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        context.l10n.analytics3,
                        style: TextStyle(
                          color: isDarkMode
                              ? Colors.grey[400]
                              : Colors.grey[600],
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 3),
                      Icon(
                        appForwardIconOf(context),
                        size: 11,
                        color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    }

    Widget buildInsightGroup({
      required String title,
      required List<String> ids,
      bool showAnalytics = false,
    }) {
      final rows = buildInsightRows(ids);
      if (rows.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            buildSectionHeader(title: title, showAnalytics: showAnalytics),
            const SizedBox(height: 12),
            ...rows,
          ],
        ),
      );
    }

    final groupBuilders = <String, Widget Function()>{
      'spending': () => buildInsightGroup(
        title: context.l10n.spending2,
        ids: const ['top_spending', 'daily_average', 'category_changes'],
        showAnalytics: true,
      ),
      'money_flow': () => buildInsightGroup(
        title: context.l10n.moneyInOut2,
        ids: const ['money_flow', 'income_breakdown', 'payday'],
      ),
      'plans': () => buildInsightGroup(
        title: context.l10n.plans2,
        ids: const ['subscriptions', 'budget', 'goals'],
      ),
      'wealth': () => buildInsightGroup(
        title: context.l10n.analytics,
        ids: const ['accounts', 'investments'],
      ),
    };
    final hasVisibleInsights = cardBuilders.keys.any(
      (id) => !_hiddenInsights.contains(id),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!hasVisibleInsights) ...[
            buildSectionHeader(
              title: context.l10n.insights2,
              showAnalytics: true,
            ),
            const SizedBox(height: 12),
          ],
          for (final groupId in _insightGroupOrder) groupBuilders[groupId]!(),
          Row(
            children: [
              buildActionCard(
                icon: Icons.add_rounded,
                title: context.l10n.addWidget,
                onTap: () => _showAddInsightSheet(isDarkMode),
              ),
              const SizedBox(width: 12),
              if (hasVisibleInsights)
                buildActionCard(
                  icon: Icons.swap_vert_rounded,
                  title: context.l10n.arrangeSections,
                  onTap: () => _showArrangeInsightsSheet(isDarkMode),
                )
              else
                const Expanded(child: SizedBox.shrink()),
            ],
          ),
        ],
      ),
    );
  }
  //#endregion

  //#region Say-Style Transaction Item Card
  Widget _buildTransactionCard(
    WalletTransaction transaction,
    bool isDarkMode, {
    bool grouped = false,
  }) {
    final isAdjustment = transaction.isBalanceAdjustment;
    final isIncomingTransfer = transaction.isTransfer &&
        transaction.toAccountId?.toString() == _selectedAccountId;
    final isIncome = transaction.isDeposit || isIncomingTransfer;
    final hideService = Provider.of<HideBalanceService>(context, listen: true);
    final locale = Localizations.localeOf(context).languageCode;
    final l10n = context.l10n;
    final visibleTitle = transaction.localizedDisplayTitle(l10n, locale);
    final amountColor = isAdjustment
        ? (isDarkMode ? const Color(0xFFB794F6) : const Color(0xFF7C3AED))
        : isIncome
            ? (isDarkMode ? const Color(0xFF10B981) : const Color(0xFF059669))
            : (isDarkMode ? const Color(0xFFEF4444) : const Color(0xFFDC2626));
    final categoryName = transaction.localizedCategoryName(l10n, locale);
    final showCategorySubtitle = transaction.shouldShowCategorySubtitle(
      l10n,
      locale,
    );
    AccountItem? transactionAccount;
    for (final account in _accounts) {
      if (account.id == transaction.accountId?.toString()) {
        transactionAccount = account;
        break;
      }
    }
    final assetIdMatch = RegExp(
      r'asset_id:(\d+)',
    ).firstMatch(transaction.tags ?? '');
    final linkedAssetId = assetIdMatch?.group(1);
    final isAssetSaleTx =
        linkedAssetId != null &&
        ((transaction.tags?.contains('asset_sale') ?? false) ||
            (transaction.tags?.contains('asset_liquidation') ?? false));
    final isGoalTransaction = (transaction.tags ?? '')
        .split(';')
        .any((tag) => tag.trim().toLowerCase().startsWith('goal:'));

    void handlePrimaryTap() {
      HapticFeedback.selectionClick();
      if (isAssetSaleTx) {
        _openAssetDetailsById(linkedAssetId);
      } else if (!isGoalTransaction) {
        _showEditTransactionDialog(transaction);
      }
    }

    return Padding(
      // Inside a grouped card the rows sit flush against each other.
      padding: EdgeInsets.only(bottom: grouped ? 0 : 10),
      child: Slidable(
        key: Key('transaction_${transaction.id}'),
        groupTag: 'home_transactions_list',
        // Keep the physical gestures consistent in Arabic and English.
        useTextDirection: false,
        startActionPane: isGoalTransaction
            ? null
            : ActionPane(
                motion: const StretchMotion(),
                extentRatio: 0.20,
                dismissible: DismissiblePane(
                  dismissThreshold: 0.55,
                  closeOnCancel: true,
                  confirmDismiss: () async {
                    HapticFeedback.lightImpact();
                    _showEditTransactionDialog(transaction);
                    return false;
                  },
                  onDismissed: () {},
                ),
                children: [
                  CustomSlidableAction(
                    key: Key('transaction_edit_${transaction.id}'),
                    onPressed: (actionContext) {
                      Slidable.of(actionContext)?.close();
                      HapticFeedback.selectionClick();
                      _showEditTransactionDialog(transaction);
                    },
                    backgroundColor: Colors.transparent,
                    padding: EdgeInsets.zero,
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isDarkMode
                            ? const Color(0xFF3B82F6)
                            : const Color(0xFF2563EB),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        CupertinoIcons.pencil,
                        color: Colors.white,
                        size: 21,
                        semanticLabel: context.l10n.edit,
                      ),
                    ),
                  ),
                ],
              ),
        endActionPane: isGoalTransaction
            ? null
            : ActionPane(
                motion: const StretchMotion(),
                extentRatio: 0.20,
                dismissible: DismissiblePane(
                  dismissThreshold: 0.55,
                  closeOnCancel: true,
                  confirmDismiss: () async {
                    HapticFeedback.lightImpact();
                    _showDeleteConfirmationDialog(transaction);
                    return false;
                  },
                  onDismissed: () {},
                ),
                children: [
                  CustomSlidableAction(
                    key: Key('transaction_delete_${transaction.id}'),
                    onPressed: (actionContext) {
                      Slidable.of(actionContext)?.close();
                      HapticFeedback.selectionClick();
                      _showDeleteConfirmationDialog(transaction);
                    },
                    backgroundColor: Colors.transparent,
                    padding: EdgeInsets.zero,
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF3F34),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        CupertinoIcons.trash_fill,
                        color: Colors.white,
                        size: 20,
                        semanticLabel: context.l10n.delete,
                      ),
                    ),
                  ),
                ],
              ),
        child: Container(
          // Grouped rows inherit the shared card container from the section.
          decoration: grouped
              ? null
              : AppSurfaces.cardDecoration(isDarkMode: isDarkMode, radius: 18),
          child: Platform.isIOS
              ? IosHoldContextMenu(
                  borderRadius: grouped
                      ? BorderRadius.zero
                      : BorderRadius.circular(18),
                  onTap: handlePrimaryTap,
                  actions: [
                    if (isAssetSaleTx)
                      IosContextMenuAction(
                        id: 'view_asset',
                        title: context.l10n.viewAssetDetailsLabel,
                        iconSystemName: 'building.columns',
                      ),
                    if (!isGoalTransaction) IosContextMenuAction(
                      id: 'edit',
                      title: locale == 'ar'
                          ? 'تعديل المعاملة'
                          : 'Edit Transaction',
                      iconSystemName: 'pencil',
                    ),
                    IosContextMenuAction(
                      id: 'copy',
                      title: locale == 'ar' ? 'نسخ المبلغ' : 'Copy Amount',
                      iconSystemName: 'doc.on.doc',
                    ),
                    if (!isGoalTransaction) IosContextMenuAction(
                      id: 'delete',
                      title: locale == 'ar'
                          ? 'حذف المعاملة'
                          : 'Delete Transaction',
                      iconSystemName: 'trash',
                      destructive: true,
                    ),
                  ],
                  onSelected: (actionId) {
                    switch (actionId) {
                      case 'view_asset':
                        if (linkedAssetId != null) {
                          _openAssetDetailsById(linkedAssetId);
                        }
                        break;
                      case 'edit':
                        _showEditTransactionDialog(transaction);
                        break;
                      case 'copy':
                        HapticFeedback.selectionClick();
                        final amountStr = transaction.amount % 1 == 0
                            ? transaction.amount.toInt().toString()
                            : transaction.amount.toStringAsFixed(2);
                        Clipboard.setData(ClipboardData(text: amountStr));
                        break;
                      case 'delete':
                        _showDeleteConfirmationDialog(transaction);
                        break;
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        // Category Mono Icon Container
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: isDarkMode
                                ? const Color(0xFF27272A)
                                : const Color(0xFFE4E4E7),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            isAdjustment ? Icons.more_horiz_rounded : transaction.icon,
                            color: isAdjustment
                                ? amountColor
                                : (isDarkMode ? Colors.white : Colors.black),
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 14),
                        // Title · Category
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                visibleTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: isDarkMode
                                      ? Colors.white
                                      : Colors.black,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              if (isAdjustment || showCategorySubtitle) ...[
                                const SizedBox(height: 3),
                                Text(
                                  isAdjustment
                                      ? (context.l10n.balanceAdjustmentCategory)
                                      : categoryName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: isDarkMode
                                        ? Colors.grey[400]
                                        : Colors.grey[600],
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                              if (_selectedAccountId == 'all') ...[
                                const SizedBox(height: 2),
                                InferredWalletLabel(
                                  transaction: transaction,
                                  isDarkMode: isDarkMode,
                                  accountName: transactionAccount?.name,
                                  accountIcon: transactionAccount?.icon,
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        // Amount · Date (date sits under the price)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _buildBlurrableNumber(
                              transaction.amount,
                              TextStyle(
                                  color: amountColor,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                              ),
                              hideService.isHidden,
                              prefix: isIncome ? '+ ' : '- ',
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _formatDate(transaction.transactionDate),
                              style: TextStyle(
                                color: isDarkMode
                                    ? Colors.grey[500]
                                    : Colors.grey[500],
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                )
              : Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: handlePrimaryTap,
                    onLongPress: isGoalTransaction ? null : () {
                      _showDeleteConfirmationDialog(transaction);
                    },
                    borderRadius: grouped
                        ? BorderRadius.zero
                        : BorderRadius.circular(18),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          // Category Mono Icon Container
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: isDarkMode
                                  ? const Color(0xFF27272A)
                                  : const Color(0xFFE4E4E7),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              isAdjustment ? Icons.more_horiz_rounded : transaction.icon,
                              color: isAdjustment
                                  ? amountColor
                                  : (isDarkMode ? Colors.white : Colors.black),
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 14),
                          // Title · Category
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  visibleTitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: isDarkMode
                                        ? Colors.white
                                        : Colors.black,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                                if (isAdjustment || showCategorySubtitle) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    isAdjustment
                                        ? (context.l10n.balanceAdjustmentCategory)
                                        : categoryName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: isDarkMode
                                          ? Colors.grey[400]
                                          : Colors.grey[600],
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                                if (_selectedAccountId == 'all') ...[
                                  const SizedBox(height: 2),
                                  InferredWalletLabel(
                                    transaction: transaction,
                                    isDarkMode: isDarkMode,
                                    accountName: transactionAccount?.name,
                                    accountIcon: transactionAccount?.icon,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          // Amount · Date (date sits under the price)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildBlurrableNumber(
                                transaction.amount,
                                TextStyle(
                                  color: amountColor,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                ),
                                hideService.isHidden,
                                prefix: isIncome ? '+ ' : '- ',
                              ),
                              const SizedBox(height: 3),
                              Text(
                                _formatDate(transaction.transactionDate),
                                style: TextStyle(
                                  color: isDarkMode
                                      ? Colors.grey[500]
                                      : Colors.grey[500],
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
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
      ),
    );
  }
  //#endregion

  //#region Empty State
  Widget _buildEmptyState(bool isDarkMode) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
      child: Center(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: isDarkMode
                    ? const Color(0xFF18181B)
                    : const Color(0xFFF4F4F5),
                shape: BoxShape.circle,
                border: Border.all(
                  color: isDarkMode
                      ? const Color(0xFF27272A)
                      : const Color(0xFFE4E4E7),
                  width: 1,
                ),
              ),
              child: Icon(
                Icons.receipt_long_outlined,
                size: 32,
                color: isDarkMode ? Colors.grey[500] : Colors.grey[400],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              context.l10n.noTransactions,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: isDarkMode ? Colors.grey[300] : Colors.grey[700],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              context.l10n.tapToAddFirstExpense,
              style: TextStyle(
                fontSize: 12,
                color: isDarkMode ? Colors.grey[500] : Colors.grey[500],
              ),
            ),
          ],
        ),
      ),
    );
  }
  //#endregion

  //#region Error Widget
  @override
  Widget _buildErrorWidget(bool isDarkMode) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFFF43F5E).withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.error_outline_rounded,
                size: 48,
                color: Color(0xFFF43F5E),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              context.l10n.somethingWentWrong,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: isDarkMode ? Colors.white : Colors.black,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage ?? '',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _loadHomeData,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(context.l10n.tryAgain),
              style: ElevatedButton.styleFrom(
                backgroundColor: isDarkMode ? Colors.white : Colors.black,
                foregroundColor: isDarkMode ? Colors.black : Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 0,
              ),
            ),
          ],
        ),
      ),
    );
  }
  //#endregion

  //#region Blur Number Helper
  Widget _buildBlurrableNumber(
    double amount,
    TextStyle style,
    bool blurred, {
    String prefix = '',
    String? currencyCode,
  }) {
    final formatted = _formatAmount(
      amount,
      currencyCode: currencyCode,
      prefix: prefix,
    );
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: blurred ? 0 : 8, end: blurred ? 8 : 0),
      duration: const Duration(milliseconds: 250),
      builder: (context, sigma, child) {
        if (sigma == 0) {
          return Text(
            formatted,
            style: style,
            textDirection: ui.TextDirection.ltr,
          );
        }
        return ImageFiltered(
          imageFilter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
          child: Text(
            formatted,
            style: style,
            textDirection: ui.TextDirection.ltr,
          ),
        );
      },
    );
  }
  //#endregion
}

//#region Mini Donut / Pie Chart Component
class _MiniDonutChart extends StatelessWidget {
  final List<double> values;
  final List<Color> colors;
  final Widget? centerChild;
  final double size;
  final double strokeWidth;

  const _MiniDonutChart({
    required this.values,
    required this.colors,
    this.centerChild,
    this.size = 46,
    this.strokeWidth = 5.5,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: RepaintBoundary(
        child: Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: Size(size, size),
              painter: _MiniDonutChartPainter(
                values: values,
                colors: colors,
                strokeWidth: strokeWidth,
              ),
            ),
            if (centerChild != null) centerChild!,
          ],
        ),
      ),
    );
  }
}

class _MiniDonutChartPainter extends CustomPainter {
  final List<double> values;
  final List<Color> colors;
  final double strokeWidth;

  _MiniDonutChartPainter({
    required this.values,
    required this.colors,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;
    final total = values.fold<double>(0.0, (s, v) => s + (v > 0 ? v : 0.0));

    // Base subtle track ring
    final trackPaint = Paint()
      ..color = (colors.isNotEmpty ? colors.first : Colors.grey).withValues(
        alpha: 0.10,
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    if (total <= 0 || values.isEmpty) {
      return;
    }

    const startAngleBase = -math.pi / 2;
    double currentAngle = startAngleBase;
    final nonZeroCount = values.where((v) => v > 0).length;
    final hasMultiple = nonZeroCount > 1;
    // 0.08 radians (~4.6 degrees) clean gap between slices
    final gapAngle = hasMultiple ? 0.08 : 0.0;

    for (int i = 0; i < values.length; i++) {
      final val = values[i];
      if (val <= 0) continue;
      final sweepAngle = (val / total) * 2 * math.pi;
      final actualSweep = hasMultiple
          ? math.max(0.04, sweepAngle - gapAngle)
          : sweepAngle;
      final actualStart = hasMultiple
          ? currentAngle + (gapAngle / 2)
          : currentAngle;

      final paint = Paint()
        ..color = colors[i % colors.length]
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
  bool shouldRepaint(covariant _MiniDonutChartPainter oldDelegate) {
    return !listEquals(oldDelegate.values, values) ||
        !listEquals(oldDelegate.colors, colors) ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
//#endregion

/// Card wrapper that fades its content (text, icons, numbers) while it is
/// pressed or held — the card background itself stays untouched.
class _PressableCard extends StatefulWidget {
  final BoxDecoration decoration;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final Widget child;

  const _PressableCard({
    required this.decoration,
    required this.onTap,
    this.onLongPress,
    required this.child,
  });

  @override
  State<_PressableCard> createState() => _PressableCardState();
}

class _PressableCardState extends State<_PressableCard> {
  bool _pressed = false;
  bool _holding = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) {
        if (!_holding) _setPressed(false);
      },
      onTapCancel: () {
        if (!_holding) _setPressed(false);
      },
      onTap: widget.onTap,
      onLongPressStart: widget.onLongPress == null
          ? null
          : (_) {
              _holding = true;
              _setPressed(true);
              widget.onLongPress!();
            },
      onLongPressEnd: widget.onLongPress == null
          ? null
          : (_) {
              _holding = false;
              _setPressed(false);
            },
      onLongPressCancel: widget.onLongPress == null
          ? null
          : () {
              _holding = false;
              _setPressed(false);
            },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 130),
        curve: Curves.easeOut,
        decoration: widget.decoration,
        child: AnimatedOpacity(
          // Content dims → reads as a lighter, pressed state.
          opacity: _pressed ? 0.55 : 1.0,
          duration: const Duration(milliseconds: 130),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      ),
    );
  }
}

/* Retained as part of the commented expanded Insights implementation.
class _DashedInsightBorderPainter extends CustomPainter {
  final Color color;

  const _DashedInsightBorderPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16)),
      );
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;
    for (final metric in path.computeMetrics()) {
      for (var distance = 0.0; distance < metric.length; distance += 10) {
        canvas.drawPath(
          metric.extractPath(distance, math.min(distance + 5, metric.length)),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedInsightBorderPainter oldDelegate) =>
      color != oldDelegate.color;
}
*/

class _DailyCardDashedPainter extends CustomPainter {
  final Color color;

  _DailyCardDashedPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.4;
    const dashWidth = 4.0;
    const dashSpace = 4.0;
    double x = 0;
    while (x < size.width) {
      canvas.drawLine(
        Offset(x, size.height / 2),
        Offset(math.min(x + dashWidth, size.width), size.height / 2),
        paint,
      );
      x += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant _DailyCardDashedPainter oldDelegate) =>
      oldDelegate.color != color;
}
