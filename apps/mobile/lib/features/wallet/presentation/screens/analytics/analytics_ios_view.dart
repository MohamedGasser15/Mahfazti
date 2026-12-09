import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:neo_cupertino/neo_cupertino.dart';
import 'package:my_wallet/core/extensions/context_extensions.dart';
import 'package:my_wallet/core/utils/app_responsive.dart';
import 'package:my_wallet/features/wallet/presentation/screens/add_account_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/home_tab.dart';
import 'package:my_wallet/features/wallet/presentation/screens/analytics/analytics_controller.dart';
import 'package:my_wallet/features/wallet/presentation/screens/analytics/analytics_models.dart';
import 'package:my_wallet/features/wallet/presentation/screens/analytics/wealth_spline_chart.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/asset_account_details_modal.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/certificate_details_modal.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/credit_card_details_modal.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/investment_portfolio_details_modal.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/metal_account_details_modal.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/savings_goal_details_modal.dart';
import 'package:my_wallet/l10n/app_localizations.dart';

/// iOS-styled Wealth & Analytics view matching the executive personal wealth design
/// with obsidian dark / monochrome theme, smooth spline curves, and direct asset management.
class AnalyticsIosView extends StatefulWidget {
  const AnalyticsIosView({super.key, this.controller});

  @visibleForTesting
  final AnalyticsController? controller;

  @override
  State<AnalyticsIosView> createState() => _AnalyticsIosViewState();
}

class _AnalyticsIosViewState extends State<AnalyticsIosView>
    with AutomaticKeepAliveClientMixin<AnalyticsIosView> {
  @override
  bool get wantKeepAlive => true;

  Color get _accent => _isDark ? Colors.white : Colors.black;

  late final AnalyticsController _controller =
      widget.controller ?? AnalyticsController();
  late final bool _ownsController = widget.controller == null;
  final ScrollController _scrollController = ScrollController();

  static const Color _red = Color(0xFFF87171);

  int? _scrubbedIndex;
  double? _scrubbedValue;
  final Set<WealthGroupKind> _expandedGroups = <WealthGroupKind>{};

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onControllerChanged);
    _controller.initialize();
  }

  void _onControllerChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    if (_ownsController) _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;

  Color get _background =>
      _isDark ? const Color(0xFF09090C) : const Color(0xFFF8F8FA);

  Color get _cardBg => _isDark ? const Color(0xFF131317) : Colors.white;

  Color get _textPrimary =>
      _isDark ? const Color(0xFFEDEDF0) : const Color(0xFF141416);

  Color get _textSecondary =>
      _isDark ? const Color(0xFF8A8A96) : const Color(0xFF71717A);

  Color get _border =>
      _isDark ? const Color(0xFF22222A) : const Color(0xFFE5E5EB);

  Color get _pillContainer =>
      _isDark ? const Color(0xFF18181B) : const Color(0xFFF4F4F5);

  double get _hPadding => AppResponsive.isTablet(context) ? 48 : 20;

  bool get _canPop => Navigator.of(context).canPop();

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = context.l10n;
    final isAr = context.isArabic;
    final topPadding = MediaQuery.paddingOf(context).top;
    final bottomPadding = _canPop
        ? 28.0
        : MediaQuery.paddingOf(context).bottom + 104;

    return Scaffold(
      backgroundColor: _background,
      body: SingleChildScrollView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: _hPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(height: topPadding > 0 ? topPadding + 8 : 18),
              _buildHeader(isAr: isAr),
              const SizedBox(height: 18),
              _buildTopTabSwitcher(isAr: isAr),
              const SizedBox(height: 22),
              _buildHeroMetrics(isAr: isAr, l10n: l10n),
              const SizedBox(height: 14),
              _buildChartSection(isAr: isAr),
              const SizedBox(height: 18),
              _buildPeriodPills(isAr: isAr),
              const SizedBox(height: 16),
              _buildWealthGroupsSection(isAr: isAr),
              const SizedBox(height: 18),
              _buildWealthIntelligence(isAr: isAr),
              const SizedBox(height: 18),
              _buildDynamicContentCard(isAr: isAr),
              SizedBox(height: bottomPadding),
            ],
          ),
        ),
      ),
    );
  }

  //#region Header
  Widget _buildHeader({required bool isAr}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_canPop) ...[
              GlassIconButton(
                size: 38,
                iconSize: 20,
                useOwnLayer: true,
                shape: GlassIconButtonShape.circle,
                icon: Icon(
                  isAr
                      ? CupertinoIcons.chevron_right
                      : CupertinoIcons.chevron_left,
                  size: 20,
                  color: _textPrimary,
                ),
                onPressed: () {
                  HapticFeedback.selectionClick();
                  Navigator.of(context).maybePop();
                },
              ),
              const SizedBox(width: 8),
            ],
            Text(
              context.l10n.analytics,
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.8,
                color: _textPrimary,
              ),
            ),
          ],
        ),
        // Plus Action Button matching Mahfazti iOS header GlassButton
        Builder(
          builder: (ctx) {
            Future<void> openAddAccount() async {
              HapticFeedback.selectionClick();
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      const AddAccountScreen(thingsYouOwnFirst: true),
                ),
              );
              _controller.refresh();
            }

            if (PlatformInfo.isIOS26OrHigher()) {
              return SizedBox(
                width: 44,
                height: 44,
                child: Center(
                  child: GlassButton(
                    key: const ValueKey('wealth_ios_add_btn'),
                    width: 38,
                    height: 38,
                    shape: const LiquidOval(),
                    useOwnLayer: true,
                    quality: GlassQuality.premium,
                    settings: _isDark
                        ? LiquidGlassSettings.ios27Dark
                        : LiquidGlassSettings.ios27Light,
                    onTap: openAddAccount,
                    icon: Icon(
                      CupertinoIcons.add,
                      size: 19,
                      color: _textPrimary,
                    ),
                  ),
                ),
              );
            }

            return CupertinoButton(
              key: const ValueKey('wealth_ios_add_btn'),
              padding: EdgeInsets.zero,
              minimumSize: const Size(44, 44),
              onPressed: openAddAccount,
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: _isDark
                      ? CupertinoColors.systemGrey6.darkColor
                      : CupertinoColors.systemGrey6,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  CupertinoIcons.add,
                  size: 19,
                  color: _textPrimary,
                ),
              ),
            );
          },
        ),
      ],
    );
  }
  //#endregion

  //#region Top 3-Way Segmented Control
  Widget _buildTopTabSwitcher({required bool isAr}) {
    final selectedIdx = _controller.wealthTab == WealthTab.netWorth
        ? 0
        : (_controller.wealthTab == WealthTab.assets ? 1 : 2);
    final isGlass = PlatformInfo.isIOS26OrHigher();

    if (isGlass) {
      return GlassSegmentedControl(
        selectedIndex: selectedIdx,
        onSegmentSelected: (idx) {
          HapticFeedback.selectionClick();
          if (idx == 0) {
            _controller.setWealthTab(WealthTab.netWorth);
          } else if (idx == 1) {
            _controller.setWealthTab(WealthTab.assets);
          } else {
            _controller.setWealthTab(WealthTab.debt);
          }
        },
        segments: [
          GlassSegment(label: context.l10n.netWorth),
          GlassSegment(label: context.l10n.assets),
          GlassSegment(label: context.l10n.debt),
        ],
        height: 42,
        useOwnLayer: true,
        backgroundColor: _isDark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.black.withValues(alpha: 0.06),
        indicatorColor: _isDark ? const Color(0xFF27272A) : Colors.white,
        selectedTextStyle: TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w700,
          color: _isDark ? Colors.white : Colors.black,
          fontFamily: isAr ? 'Cairo' : null,
        ),
        unselectedTextStyle: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: _isDark
              ? Colors.white.withValues(alpha: 0.6)
              : Colors.black.withValues(alpha: 0.55),
          fontFamily: isAr ? 'Cairo' : null,
        ),
      );
    }

    const tabs = WealthTab.values;
    return Container(
      height: 44,
      padding: const EdgeInsets.all(3.5),
      decoration: BoxDecoration(
        color: _pillContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: _isDark ? const Color(0xFF27272A) : const Color(0xFFE4E4E7),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tabWidth = constraints.maxWidth / tabs.length;
          return Stack(
            children: [
              AnimatedPositionedDirectional(
                duration: const Duration(milliseconds: 250),
                curve: Curves.fastOutSlowIn,
                start: selectedIdx * tabWidth,
                top: 0,
                bottom: 0,
                width: tabWidth,
                child: Container(
                  decoration: BoxDecoration(
                    color: _isDark ? const Color(0xFF27272A) : Colors.white,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: _isDark
                          ? Colors.white.withValues(alpha: 0.08)
                          : Colors.black.withValues(alpha: 0.06),
                    ),
                  ),
                ),
              ),
              Row(
                children: tabs.map((tab) {
                  final isSelected = _controller.wealthTab == tab;
                  return Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        _controller.setWealthTab(tab);
                      },
                      child: Center(
                        child: AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 200),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: isSelected
                                ? (_isDark ? Colors.white : Colors.black)
                                : (_isDark
                                      ? Colors.white.withValues(alpha: 0.6)
                                      : Colors.black.withValues(alpha: 0.55)),
                            fontFamily: isAr ? 'Cairo' : null,
                          ),
                          child: Text(
                            tab.label(isAr: isAr),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          );
        },
      ),
    );
  }
  //#endregion

  //#region Hero Balance Display
  Widget _buildHeroMetrics({
    required bool isAr,
    required AppLocalizations l10n,
  }) {
    final isScrubbing = _scrubbedIndex != null && _scrubbedValue != null;
    final currentAmount =
        _scrubbedValue ??
        (_controller.wealthTab == WealthTab.debt
            ? _controller.totalDebt
            : (_controller.wealthTab == WealthTab.assets
                  ? _controller.totalAssets
                  : _controller.netWorth));

    final baseSubtitleText = isScrubbing
        ? (context.l10n.historicalChartPoint)
        : (_controller.wealthTab == WealthTab.netWorth
              ? (context.l10n.totalNetWorth)
              : (_controller.wealthTab == WealthTab.assets
                    ? (context.l10n.totalOwnedAssets)
                    : (context.l10n.totalOutstandingDebt)));
    final statusSuffixes = <String>[
      if (!isScrubbing && _controller.isWealthFromCache)
        (isAr ? 'محفوظ محليًا' : 'Cached'),
      if (!isScrubbing && _controller.hasUnconvertedCurrencies)
        (isAr ? 'جزئي' : 'Partial'),
    ];
    final subtitleText = statusSuffixes.isNotEmpty
        ? '$baseSubtitleText (${statusSuffixes.join(' · ')})'
        : baseSubtitleText;

    final double deltaVal;
    final double deltaPct;
    final bool isPositive;
    if (isScrubbing) {
      deltaVal = _controller.deltaForPointIndex(
        _scrubbedIndex!,
        _scrubbedValue!,
      );
      deltaPct = _controller.deltaPercentForPointIndex(
        _scrubbedIndex!,
        _scrubbedValue!,
      );
      isPositive = deltaVal >= 0;
    } else {
      deltaVal = _controller.deltaAmount;
      deltaPct = _controller.deltaPercent;
      isPositive = _controller.deltaIsPositive;
    }

    final isDeltaReliable = isScrubbing
        ? _controller.isPointReliableForDelta(_scrubbedIndex!)
        : (_controller.trendPoints.length < 2 ||
              _controller.hasReliableWealthDelta);
    final isZeroDelta = deltaVal == 0.0;
    final deltaColor = _textPrimary;
    final deltaSign = isPositive && !isZeroDelta ? '+' : '';
    final deltaFormatted =
        '$deltaSign${_controller.formatWealthAmount(deltaVal, isAr: isAr, decimals: false)} (${deltaPct.abs().toStringAsFixed(1)}%)';
    final periodOrDateLabel = isScrubbing
        ? _controller.formatPointDate(_scrubbedIndex!, isAr: isAr)
        : (_controller.hasReliableWealthDelta &&
                  _controller.wealthHistoryPoints.isNotEmpty &&
                  _controller.wealthHistoryPoints.first.isPartial &&
                  _controller.deltaStartDate != null
              ? (isAr
                    ? 'منذ ${_controller.formatShortDate(_controller.deltaStartDate!, isAr: true)}'
                    : 'Since ${_controller.formatShortDate(_controller.deltaStartDate!, isAr: false)}')
              : (_controller.wealthPeriod == WealthPeriod.oneMonth
                    ? context.l10n.thisMonth2
                    : _controller.wealthPeriod.label(isAr: isAr)));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Main Amount
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            _controller.formatWealthAmount(
              currentAmount,
              isAr: isAr,
              decimals: false,
            ),
            style: TextStyle(
              fontSize: 42,
              fontWeight: FontWeight.w900,
              letterSpacing: -1.2,
              color: _textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 8),

        // Growth Delta Badge & Period/Date
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            if (_controller.wealthTab == WealthTab.debt &&
                _controller.totalDebt == 0 &&
                !isScrubbing)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 3.5,
                ),
                decoration: BoxDecoration(
                  color: _isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.black.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _border, width: 0.8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      CupertinoIcons.checkmark_shield_fill,
                      size: 11,
                      color: _textPrimary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      context.l10n.debtFree,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: _textPrimary,
                      ),
                    ),
                  ],
                ),
              )
            else if (isDeltaReliable)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 3.5,
                ),
                decoration: BoxDecoration(
                  color: _isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.black.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _border, width: 0.8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!isZeroDelta) ...[
                      Icon(
                        isPositive
                            ? CupertinoIcons.arrowtriangle_up_fill
                            : CupertinoIcons.arrowtriangle_down_fill,
                        size: 9,
                        color: deltaColor,
                      ),
                      const SizedBox(width: 4),
                    ],
                    Text(
                      deltaFormatted,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: deltaColor,
                      ),
                    ),
                  ],
                ),
              ),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 160),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isScrubbing ? _textPrimary : _textSecondary,
              ),
              child: Text(periodOrDateLabel),
            ),
          ],
        ),
        const SizedBox(height: 6),

        // Subtitle (available now or historical note)
        AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 160),
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: _textSecondary,
          ),
          child: Text(subtitleText),
        ),
        if (_controller.wealthLoadStatus == WealthLoadStatus.initialLoading &&
            !_controller.hasWealthData) ...[
          const SizedBox(height: 8),
          Row(
            key: const ValueKey('wealth_initial_loading_indicator'),
            mainAxisSize: MainAxisSize.min,
            children: [
              CupertinoActivityIndicator(radius: 7, color: _textSecondary),
              const SizedBox(width: 6),
              Text(
                isAr ? 'جارٍ تحميل الثروة...' : 'Loading wealth...',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _textSecondary,
                ),
              ),
            ],
          ),
        ] else if (_controller.wealthLoadStatus ==
            WealthLoadStatus.errorWithCache) ...[
          const SizedBox(height: 8),
          Container(
            key: const ValueKey('wealth_error_with_cache_banner'),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: _red.withValues(alpha: _isDark ? 0.14 : 0.10),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: _red.withValues(alpha: 0.35),
                width: 0.8,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(CupertinoIcons.wifi_slash, size: 13, color: _red),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    isAr
                        ? 'تعذّر التحديث — عرض آخر بيانات محفوظة'
                        : 'Refresh failed — showing saved data',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => _controller.refreshWealth(),
                  child: Text(
                    isAr ? 'إعادة المحاولة' : 'Retry',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _accent,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ] else if (_controller.wealthLoadStatus ==
            WealthLoadStatus.errorWithoutCache) ...[
          const SizedBox(height: 8),
          Container(
            key: const ValueKey('wealth_error_without_cache_banner'),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: _red.withValues(alpha: _isDark ? 0.14 : 0.10),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: _red.withValues(alpha: 0.35),
                width: 0.8,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(CupertinoIcons.exclamationmark_circle, size: 13, color: _red),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    isAr
                        ? 'تعذّر تحميل بيانات الثروة'
                        : 'Could not load wealth data',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => _controller.refreshWealth(),
                  child: Text(
                    isAr ? 'إعادة المحاولة' : 'Retry',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _accent,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (_controller.hasUnconvertedCurrencies) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFF59E0B).withValues(alpha: _isDark ? 0.16 : 0.12),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
                width: 0.8,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  CupertinoIcons.exclamationmark_triangle_fill,
                  size: 13,
                  color: Color(0xFFF59E0B),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    isAr
                        ? 'إجمالي جزئي — تعذّر تحويل: ${_controller.unconvertedCurrencies.join(', ')}'
                        : 'Partial total — rate unavailable for: ${_controller.unconvertedCurrencies.join(', ')}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _textPrimary,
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
  //#endregion

  //#region Spline Chart Section
  Widget _buildChartSection({required bool isAr}) {
    final points = _controller.trendPoints;
    final isScrubbing = _scrubbedIndex != null && _scrubbedValue != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        WealthSplineChart(
          points: points,
          currentValue: _controller.knownCurrentChartValue,
          isDark: _isDark,
          lineColor: _accent,
          glowColor: _accent,
          height: 200.0,
          minY: points.isNotEmpty ? _controller.chartMinY : null,
          maxY: points.isNotEmpty ? _controller.chartMaxY : null,
          maxDisplayPoints: _controller.wealthPeriod == WealthPeriod.oneYear ? 53 : null,
          isLoading: _controller.isWealthHistoryLoading,
          errorMessage: _controller.wealthHistoryError,
          onRetry: _controller.refreshWealth,
          onScrubContinuous: points.length > 1
              ? (fraction, value) {
                  if (_scrubbedValue != value) {
                    setState(() {
                      _scrubbedValue = value;
                      _scrubbedIndex = (fraction * (points.length - 1)).round();
                    });
                  }
                }
              : null,
          onScrubEnd: () {
            if (_scrubbedIndex != null || _scrubbedValue != null) {
              setState(() {
                _scrubbedIndex = null;
                _scrubbedValue = null;
              });
            }
          },
        ),
        if (points.length >= 2) ...[
          const SizedBox(height: 6),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 160),
                  opacity: isScrubbing ? 0.35 : 1.0,
                  child: Text(
                    _controller.firstPointDateLabel(isAr: isAr),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _textSecondary,
                    ),
                  ),
                ),
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 160),
                  opacity: isScrubbing ? 0.35 : 1.0,
                  child: Text(
                    _controller.lastPointDateLabel(isAr: isAr),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _textSecondary,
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
  //#endregion

  //#region Period Selector Pills
  Widget _buildPeriodPills({required bool isAr}) {
    const periods = WealthPeriod.values;
    final selectedIdx = _controller.wealthPeriod.index;
    final isGlass = PlatformInfo.isIOS26OrHigher();

    if (isGlass) {
      return GlassSegmentedControl(
        selectedIndex: selectedIdx,
        onSegmentSelected: (idx) {
          HapticFeedback.selectionClick();
          _controller.setWealthPeriod(periods[idx]);
        },
        segments: periods
            .map((p) => GlassSegment(label: p.label(isAr: isAr)))
            .toList(),
        height: 38,
        useOwnLayer: true,
        backgroundColor: _isDark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.black.withValues(alpha: 0.06),
        indicatorColor: _isDark ? const Color(0xFF27272A) : Colors.white,
        selectedTextStyle: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: _isDark ? Colors.white : Colors.black,
          fontFamily: isAr ? 'Cairo' : null,
        ),
        unselectedTextStyle: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
          color: _isDark
              ? Colors.white.withValues(alpha: 0.6)
              : Colors.black.withValues(alpha: 0.55),
          fontFamily: isAr ? 'Cairo' : null,
        ),
      );
    }

    return Container(
      height: 38,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: _pillContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _isDark ? const Color(0xFF27272A) : const Color(0xFFE4E4E7),
          width: 0.8,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tabWidth = constraints.maxWidth / periods.length;
          return Stack(
            children: [
              AnimatedPositionedDirectional(
                duration: const Duration(milliseconds: 220),
                curve: Curves.fastOutSlowIn,
                start: selectedIdx * tabWidth,
                top: 0,
                bottom: 0,
                width: tabWidth,
                child: Container(
                  decoration: BoxDecoration(
                    color: _isDark ? const Color(0xFF27272A) : Colors.white,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: _isDark
                          ? Colors.white.withValues(alpha: 0.08)
                          : Colors.black.withValues(alpha: 0.06),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: _isDark ? 0.35 : 0.08,
                        ),
                        blurRadius: 5,
                        offset: const Offset(0, 1.5),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: periods.map((p) {
                  final isSelected = _controller.wealthPeriod == p;
                  return Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        _controller.setWealthPeriod(p);
                      },
                      child: Center(
                        child: AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 180),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: isSelected
                                ? (_isDark ? Colors.white : Colors.black)
                                : (_isDark
                                      ? Colors.white.withValues(alpha: 0.6)
                                      : Colors.black.withValues(alpha: 0.55)),
                            fontFamily: isAr ? 'Cairo' : null,
                          ),
                          child: Text(p.label(isAr: isAr)),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          );
        },
      ),
    );
  }
  //#endregion

  //#region Wealth Intelligence & Insights
  Widget _buildWealthIntelligence({required bool isAr}) {
    final tab = _controller.wealthTab;
    if (tab == WealthTab.netWorth) {
      return _buildNetWorthInsights(isAr: isAr);
    } else if (tab == WealthTab.assets) {
      return _buildAssetsInsights(isAr: isAr);
    } else {
      return _buildDebtInsights(isAr: isAr);
    }
  }

  Widget _buildNetWorthInsights({required bool isAr}) {
    final runway = _controller.runwayMonths;
    final isRunwaySafe = runway >= 3.0;
    final isRunwayModerate = runway >= 1.0;

    final statusText = isRunwaySafe
        ? (context.l10n.safe)
        : (isRunwayModerate
              ? (context.l10n.fair)
              : (context.l10n.low));

    final totalAssets = _controller.totalAssets > 0
        ? _controller.totalAssets
        : 1.0;
    final cashPct = ((_controller.liquidCashTotal / totalAssets) * 100).round();
    final goldPct = ((_controller.goldAssetsTotal / totalAssets) * 100).round();
    final certPct = ((_controller.certificatesTotal / totalAssets) * 100)
        .round();
    final propPct = ((_controller.propertiesTotal / totalAssets) * 100).round();

    // Monochrome allocation palette (executive grayscale obsidian)
    final cashColor = _isDark ? Colors.white : const Color(0xFF18181B);
    final goldColor = _isDark
        ? Colors.white.withValues(alpha: 0.65)
        : const Color(0xFF52525B);
    final certColor = _isDark
        ? Colors.white.withValues(alpha: 0.40)
        : const Color(0xFF8E8E93);
    final propColor = _isDark
        ? Colors.white.withValues(alpha: 0.20)
        : const Color(0xFFC7C7CC);

    return Container(
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border, width: 0.8),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Emergency Runway
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: _isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.black.withValues(alpha: 0.05),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  CupertinoIcons.shield_lefthalf_fill,
                  size: 16,
                  color: _textPrimary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.financialRunway,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: _textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isAr
                          ? 'السيولة تكفي نفقاتك لمدة ${runway.toStringAsFixed(1)} شهر بدون دخل'
                          : 'Liquid cash covers ${runway.toStringAsFixed(1)} months of burn rate',
                      style: TextStyle(fontSize: 11.5, color: _textSecondary),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3.5,
                ),
                decoration: BoxDecoration(
                  color: _isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.black.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _border, width: 0.8),
                ),
                child: Text(
                  statusText,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: _textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Runway Progress Bar (Target 6 Months)
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              height: 5,
              child: LinearProgressIndicator(
                value: (runway / 6.0).clamp(0.05, 1.0),
                backgroundColor: _isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.06),
                valueColor: AlwaysStoppedAnimation<Color>(_accent),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Divider(height: 1, color: _border),
          const SizedBox(height: 14),

          // 2. Asset Allocation Breakdown Bar
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                context.l10n.assetAllocation,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: _textPrimary,
                ),
              ),
              Text(
                '100%',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: _textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              height: 6,
              child: Row(
                children: [
                  if (cashPct > 0)
                    Flexible(
                      flex: cashPct,
                      child: Container(color: cashColor),
                    ),
                  if (goldPct > 0)
                    Flexible(
                      flex: goldPct,
                      child: Container(color: goldColor),
                    ),
                  if (certPct > 0)
                    Flexible(
                      flex: certPct,
                      child: Container(color: certColor),
                    ),
                  if (propPct > 0)
                    Flexible(
                      flex: propPct,
                      child: Container(color: propColor),
                    ),
                  if (cashPct == 0 &&
                      goldPct == 0 &&
                      certPct == 0 &&
                      propPct == 0)
                    Expanded(child: Container(color: cashColor)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              _buildAllocationPill(
                color: cashColor,
                label: context.l10n.cashBank,
                pct: cashPct > 0 ? cashPct : 100,
              ),
              if (goldPct > 0)
                _buildAllocationPill(
                  color: goldColor,
                  label: context.l10n.goldMetals,
                  pct: goldPct,
                ),
              if (certPct > 0)
                _buildAllocationPill(
                  color: certColor,
                  label: context.l10n.cdsYield,
                  pct: certPct,
                ),
              if (propPct > 0)
                _buildAllocationPill(
                  color: propColor,
                  label: context.l10n.properties,
                  pct: propPct,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAllocationPill({
    required Color color,
    required String label,
    required int pct,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          '$label $pct%',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: _textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildAssetsInsights({required bool isAr}) {
    final certTotal = _controller.certificatesTotal;
    final goldTotal = _controller.goldAssetsTotal;

    return Container(
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border, width: 0.8),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: _isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.black.withValues(alpha: 0.05),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  certTotal > 0
                      ? CupertinoIcons.sparkles
                      : CupertinoIcons.chart_pie_fill,
                  size: 16,
                  color: _textPrimary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      certTotal > 0
                          ? (isAr
                                ? 'دخل متوقع من الشهادات (لم يُستلم بعد)'
                                : 'Expected certificate yield (not yet received)')
                          : (context.l10n.growYourAssetYield),
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: _textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      certTotal > 0
                          ? (isAr
                                ? 'يُضاف إلى تدفق المال فقط عند تسجيل الدفعة فعلياً'
                                : 'Added to Money Flow Income only when actually received')
                          : (context.l10n.addCdsFundsOrGoldTo),
                      style: TextStyle(fontSize: 11.5, color: _textSecondary),
                    ),
                  ],
                ),
              ),
              if (certTotal > 0 && _controller.estimatedMonthlyYield > 0)
                Text(
                  '+${_controller.formatWealthAmount(_controller.estimatedMonthlyYield, isAr: isAr, decimals: true)}/${context.l10n.mo}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: _textPrimary,
                  ),
                ),
            ],
          ),
          if (goldTotal > 0) ...[
            const SizedBox(height: 12),
            Divider(height: 1, color: _border),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(
                  CupertinoIcons.shield_fill,
                  size: 14,
                  color: _textSecondary,
                ),
                const SizedBox(width: 6),
                Text(
                  context.l10n.inflationHedgeGold,
                  style: TextStyle(fontSize: 11.5, color: _textSecondary),
                ),
                Text(
                  _controller.formatWealthAmount(
                    goldTotal,
                    isAr: isAr,
                    decimals: false,
                  ),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _textPrimary,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDebtInsights({required bool isAr}) {
    final debtRatio = _controller.debtRatio;
    final isZero = _controller.totalDebt == 0;

    return Container(
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border, width: 0.8),
      ),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: _isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.black.withValues(alpha: 0.05),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isZero
                  ? CupertinoIcons.checkmark_shield_fill
                  : CupertinoIcons.gauge_badge_plus,
              size: 16,
              color: _textPrimary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.debtToAssetHealth,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: _textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isZero
                      ? (context.l10n.zeroOutstandingLiabilities100DebtFree)
                      : (isAr
                            ? 'الديون تمثل ${debtRatio.toStringAsFixed(1)}% من ثروتك (الأمان تحت 30%)'
                            : 'Debt represents ${debtRatio.toStringAsFixed(1)}% of assets (Keep under 30%)'),
                  style: TextStyle(fontSize: 11.5, color: _textSecondary),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
            decoration: BoxDecoration(
              color: _isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.black.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _border, width: 0.8),
            ),
            child: Text(
              isZero ? '0%' : '${debtRatio.toStringAsFixed(1)}%',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: _textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
  //#endregion

  //#region Dynamic Content Card (Onboarding or Breakdown)
  Widget _buildDynamicContentCard({required bool isAr}) {
    final isDebt = _controller.wealthTab == WealthTab.debt;

    if (isDebt) {
      if (_controller.debtList.isEmpty) {
        return _buildDebtSection(isAr: isAr);
      }
      return const SizedBox.shrink();
    }

    if (_controller.assetsList.isNotEmpty || _controller.debtList.isNotEmpty) {
      return const SizedBox.shrink();
    }

    // Default screenshot card: Nothing you own is here yet
    return Container(
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _border, width: 1.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: _isDark ? 0.45 : 0.04),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: _isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.black.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _isDark
                          ? Colors.white.withValues(alpha: 0.16)
                          : Colors.black.withValues(alpha: 0.10),
                      width: 0.8,
                    ),
                  ),
                  child: Icon(
                    CupertinoIcons.house_fill,
                    size: 18,
                    color: _accent,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    context.l10n.nothingYouOwnIsHereYet,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: _textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              context.l10n.anApartmentACarAFund,
              style: TextStyle(
                fontSize: 13,
                height: 1.45,
                fontWeight: FontWeight.w500,
                color: _textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton(
                onPressed: () async {
                  HapticFeedback.selectionClick();
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                          const AddAccountScreen(thingsYouOwnFirst: true),
                    ),
                  );
                  _controller.refresh();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: _isDark ? Colors.white : Colors.black,
                  foregroundColor: _isDark ? Colors.black : Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  context.l10n.addSomethingYouOwn,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWealthGroupsSection({required bool isAr}) {
    final groups = _controller.wealthGroupsForTab(_controller.wealthTab);
    if (groups.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int i = 0; i < groups.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          _buildWealthGroupCard(group: groups[i], isAr: isAr),
        ],
      ],
    );
  }

  Widget _buildWealthGroupCard({
    required WealthGroup group,
    required bool isAr,
  }) {
    final isExpanded = _expandedGroups.contains(group.kind);
    final isDebtGroup = group.kind.isDebt;
    final cardKey = group.kind == WealthGroupKind.spendable
        ? const ValueKey('wealth_ios_spendable_section')
        : ValueKey('wealth_group_${group.kind.name}');
    final toggleKey = group.kind == WealthGroupKind.spendable
        ? const ValueKey('wealth_ios_spendable_toggle')
        : ValueKey('wealth_group_toggle_${group.kind.name}');

    return Container(
      key: cardKey,
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border, width: 1.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: _isDark ? 0.40 : 0.04),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: toggleKey,
              borderRadius: BorderRadius.circular(20),
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() {
                  if (isExpanded) {
                    _expandedGroups.remove(group.kind);
                  } else {
                    _expandedGroups.add(group.kind);
                  }
                });
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 50),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: isDebtGroup
                              ? _red.withValues(alpha: 0.14)
                              : (_isDark
                                  ? Colors.white.withValues(alpha: 0.08)
                                  : Colors.black.withValues(alpha: 0.05)),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(
                          group.icon,
                          size: 16,
                          color: isDebtGroup ? _red : _textPrimary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          group.title(isAr: isAr),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: isAr ? 0 : 0.5,
                            color: _textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _controller.formatWealthAmount(
                          group.total,
                          isAr: isAr,
                          decimals: false,
                        ),
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: isDebtGroup ? _red : _textPrimary,
                        ),
                      ),
                      const SizedBox(width: 6),
                      AnimatedRotation(
                        turns: isExpanded ? 0.5 : 0.0,
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        child: Icon(
                          CupertinoIcons.chevron_down,
                          size: 15,
                          color: _textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: isExpanded
                ? Column(
                    children: [
                      Divider(height: 1, thickness: 0.8, color: _border),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                        child: group.items.isEmpty
                            ? Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                child: Text(
                                  isAr
                                      ? 'لا توجد حسابات قابلة للصرف'
                                      : 'No spendable accounts yet',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: _textSecondary,
                                  ),
                                ),
                              )
                            : Column(
                                children: group.items.map((item) {
                                  final subtitle = item.displaySubtitle(
                                    isAr: isAr,
                                  );
                                  final canOpen =
                                      item.id != 'goal_allocated_cash' &&
                                      _controller.rawAccountById(item.id) !=
                                          null;
                                  final showOriginal =
                                      item.originalBalance != null &&
                                      item.originalCurrency != null &&
                                      item.originalCurrency !=
                                          _controller.wealthBaseCurrency;

                                  return Material(
                                    type: MaterialType.transparency,
                                    child: InkWell(
                                      key: ValueKey('wealth_item_${item.id}'),
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: canOpen
                                          ? () {
                                              HapticFeedback.selectionClick();
                                              _openAccountDetails(item);
                                            }
                                          : null,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 7,
                                          horizontal: 2,
                                        ),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 34,
                                              height: 34,
                                              decoration: BoxDecoration(
                                                color: _isDark
                                                    ? Colors.white.withValues(
                                                        alpha: 0.08,
                                                      )
                                                    : Colors.black.withValues(
                                                        alpha: 0.05,
                                                      ),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: Icon(
                                                item.icon,
                                                size: 17,
                                                color: isDebtGroup
                                                    ? _red
                                                    : _textPrimary,
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    item.displayName(
                                                      isAr: isAr,
                                                    ),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 13.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: _textPrimary,
                                                    ),
                                                  ),
                                                  if (subtitle != null &&
                                                      subtitle.isNotEmpty) ...[
                                                    const SizedBox(height: 1),
                                                    Text(
                                                      subtitle,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.w500,
                                                        color: _textSecondary,
                                                      ),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.end,
                                              children: [
                                                Text(
                                                  _controller
                                                      .formatWealthAmount(
                                                        item.balance,
                                                        isAr: isAr,
                                                        decimals: false,
                                                      ),
                                                  style: TextStyle(
                                                    fontSize: 13.5,
                                                    fontWeight: FontWeight.w800,
                                                    color: isDebtGroup
                                                        ? _red
                                                        : _textPrimary,
                                                  ),
                                                ),
                                                if (showOriginal)
                                                  Text(
                                                    '${item.originalBalance!.toStringAsFixed(item.originalBalance! % 1 == 0 ? 0 : 2)} ${item.originalCurrency}',
                                                    style: TextStyle(
                                                      fontSize: 10.5,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                      color: _textSecondary,
                                                    ),
                                                  ),
                                              ],
                                            ),
                                            if (canOpen) ...[
                                              const SizedBox(width: 6),
                                              Icon(
                                                isAr
                                                    ? CupertinoIcons
                                                          .chevron_back
                                                    : CupertinoIcons
                                                          .chevron_forward,
                                                size: 13,
                                                color: _textSecondary,
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                      ),
                    ],
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  void _openAccountDetails(WealthItem item) {
    final AccountItem? acc = _controller.rawAccountById(item.id);
    if (acc == null) return;
    final rawAccounts = _controller.rawAccounts;

    switch (acc.type.toLowerCase()) {
      case 'main':
      case 'bank':
      case 'cash':
      case 'ewallet':
        HomeTab.openFinancialAccountDetails(acc);
        return;
      case 'savings':
        SavingsGoalDetailsModal.show(
          context,
          goalAccount: acc,
          availableAccounts: rawAccounts,
          onUpdated: () => _controller.refresh(),
        );
        return;
      case 'certificate':
        CertificateDetailsModal.show(
          context,
          certificateAccount: acc,
          availableAccounts: rawAccounts,
          onUpdated: () => _controller.refresh(),
        );
        return;
      case 'credit_card':
        CreditCardDetailsModal.show(
          context,
          cardAccount: acc,
          availableSpendableAccounts: rawAccounts,
          onUpdated: () => _controller.refresh(),
        );
        return;
      case 'portfolio':
        InvestmentPortfolioDetailsModal.show(
          context,
          portfolioAccountId: int.tryParse(acc.id) ?? 0,
          allAccounts: rawAccounts,
          onChanged: () => _controller.refresh(),
        );
        return;
      case 'gold':
      case 'silver':
        MetalAccountDetailsModal.show(
          context,
          account: acc,
          availableFinancialAccounts: rawAccounts,
          onAccountUpdated: () => _controller.refresh(),
          onAccountDeleted: () => _controller.refresh(),
        );
        return;
      default:
        AssetAccountDetailsModal.show(
          context,
          account: acc,
          availableFinancialAccounts: rawAccounts
              .where((a) => a.isLiquidPaymentAccount)
              .toList(),
          onAccountUpdated: () => _controller.refresh(),
          onAccountDeleted: () => _controller.refresh(),
        );
        return;
    }
  }

  Widget _buildDebtSection({required bool isAr}) {
    final debts = _controller.debtList;

    return Container(
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _border, width: 1.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: _isDark ? 0.45 : 0.04),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: debts.isEmpty
            ? Column(
                children: [
                  Icon(
                    CupertinoIcons.checkmark_shield_fill,
                    size: 40,
                    color: _textPrimary,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    context.l10n.noDebtOrLiabilitiesRecorded,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: _textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    context.l10n.youAreCurrentlyDebtFree,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.5, color: _textSecondary),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 42,
                    child: ElevatedButton(
                      onPressed: () async {
                        HapticFeedback.selectionClick();
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const AddAccountScreen(),
                          ),
                        );
                        _controller.refresh();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : Colors.black.withValues(alpha: 0.05),
                        foregroundColor: _textPrimary,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: _border, width: 0.8),
                        ),
                      ),
                      child: Text(
                        context.l10n.addCreditCardOrLiability,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          context.l10n.debtLiabilities,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: _textPrimary,
                          ),
                        ),
                      ),
                      TextButton(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () async {
                          HapticFeedback.selectionClick();
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const AddAccountScreen(),
                            ),
                          );
                          _controller.refresh();
                        },
                        child: Text(
                          context.l10n.add2,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: _accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ...debts.map((d) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: _isDark
                                  ? Colors.white.withValues(alpha: 0.08)
                                  : Colors.black.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              CupertinoIcons.creditcard_fill,
                              size: 18,
                              color: _textPrimary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              d.name,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: _textPrimary,
                              ),
                            ),
                          ),
                          Text(
                            _controller.formatWealthAmount(
                              d.balance,
                              isAr: isAr,
                              decimals: false,
                            ),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: _textPrimary,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
      ),
    );
  }
  //#endregion
}
