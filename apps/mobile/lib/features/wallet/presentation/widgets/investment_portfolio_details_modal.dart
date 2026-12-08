import 'dart:io' show Platform;
import 'dart:ui' as ui;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:neo_cupertino/neo_cupertino.dart';
import 'package:my_wallet/core/widgets/app_adaptive_text_field.dart';
import 'package:my_wallet/core/widgets/app_back_button.dart';
import 'package:intl/intl.dart';
import 'package:my_wallet/core/constants/app_constants.dart';
import 'package:my_wallet/core/services/message_service.dart';
import 'package:my_wallet/core/utils/money_formatter.dart';
import 'package:my_wallet/features/wallet/data/models/portfolio_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/account_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/portfolio_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/home_tab.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/add_stocks_crypto_flow_sheet.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';

class InvestmentPortfolioDetailsModal extends StatefulWidget {
  final int portfolioAccountId;
  final List<AccountItem> allAccounts;
  final VoidCallback? onChanged;
  final int? initialPositionId;

  const InvestmentPortfolioDetailsModal({
    super.key,
    required this.portfolioAccountId,
    required this.allAccounts,
    this.onChanged,
    this.initialPositionId,
  });

  static Future<void> show(
    BuildContext context, {
    required int portfolioAccountId,
    required List<AccountItem> allAccounts,
    VoidCallback? onChanged,
    int? initialPositionId,
  }) {
    if (Platform.isIOS) {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      final surface =
          isDark ? const Color(0xFF16161A) : const Color(0xFFF7F8F8);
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
        settings: glassSettings,
        halfSettings: glassSettings,
        fullSettings: glassSettings,
        builder: (sheetContext) => Material(
          type: MaterialType.transparency,
          child: DefaultTextStyle(
            style: Theme.of(sheetContext)
                .textTheme
                .bodyMedium!
                .copyWith(decoration: TextDecoration.none),
            child: InvestmentPortfolioDetailsModal(
              portfolioAccountId: portfolioAccountId,
              allAccounts: allAccounts,
              onChanged: onChanged,
              initialPositionId: initialPositionId,
            ),
          ),
        ),
      );
    }

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => InvestmentPortfolioDetailsModal(
        portfolioAccountId: portfolioAccountId,
        allAccounts: allAccounts,
        onChanged: onChanged,
        initialPositionId: initialPositionId,
      ),
    );
  }

  @override
  State<InvestmentPortfolioDetailsModal> createState() =>
      _InvestmentPortfolioDetailsModalState();
}

class _InvestmentPortfolioDetailsModalState
    extends State<InvestmentPortfolioDetailsModal> {
  final PortfolioRepository _repo = PortfolioRepository();
  PortfolioDetailsModel? _details;
  PortfolioPositionModel? _selectedPosition;
  List<MarketPricePoint> _positionHistory = const [];
  int _positionHistoryDays = 30;
  int _positionHistoryRequest = 0;
  bool _positionHistoryLoading = false;
  String? _positionHistoryError;
  bool _loading = true;
  String? _error;
  late final TextEditingController _detailNameController;
  late final FocusNode _detailNameFocusNode;

  List<AccountItem> get _liquidAccounts =>
      widget.allAccounts.where((a) => a.isLiquidPaymentAccount).toList();

  @override
  void initState() {
    super.initState();
    _detailNameController = TextEditingController();
    _detailNameFocusNode = FocusNode()
      ..addListener(() {
        if (!_detailNameFocusNode.hasFocus) {
          _commitDetailName(_detailNameController.text);
        }
      });
    _load(refreshQuotes: false);
  }

  @override
  void dispose() {
    _detailNameController.dispose();
    _detailNameFocusNode.dispose();
    super.dispose();
  }

  Future<void> _commitDetailName(String raw) async {
    final summary = _details?.summary;
    if (summary == null || summary.isReadOnly) return;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      _detailNameController.text = summary.name;
      return;
    }
    if (trimmed == summary.name) return;
    final currentAcc = widget.allAccounts
            .where((a) => int.tryParse(a.id) == summary.accountId)
            .firstOrNull ??
        AccountItem(
          id: summary.accountId.toString(),
          name: summary.name,
          type: 'portfolio',
          balance: summary.cashBalance,
          currency: summary.currency,
          icon: Icons.candlestick_chart_rounded,
        );
    try {
      await AccountRepository().updateAccount(currentAcc.copyWith(name: trimmed));
      widget.onChanged?.call();
      await _load(refreshQuotes: false);
    } catch (e) {
      if (mounted) {
        _detailNameController.text = summary.name;
        MessageService.showError(
          context: context,
          message: e.toString().replaceFirst('Exception: ', ''),
        );
      }
    }
  }

  Future<void> _load({bool refreshQuotes = false}) async {
    setState(() {
      if (!refreshQuotes) {
        _loading = true;
      }
      _error = null;
    });
    try {
      final data = await _repo.getPortfolioDetails(
        widget.portfolioAccountId,
        refreshQuotes: refreshQuotes,
      );
      if (!mounted) return;
      setState(() {
        _details = data;
        if (_selectedPosition != null) {
          _selectedPosition = data.summary.positions
              .where((p) => p.id == _selectedPosition!.id)
              .firstOrNull;
        } else if (widget.initialPositionId != null) {
          _selectedPosition = data.summary.positions
              .where((p) => p.id == widget.initialPositionId)
              .firstOrNull;
        }
        if (!_detailNameFocusNode.hasFocus) {
          _detailNameController.text = data.summary.name;
        }
        _loading = false;
      });
      if (_selectedPosition != null) {
        _loadPositionHistory(_selectedPosition!.id);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _selectPosition(PortfolioPositionModel position) {
    InvestmentPortfolioDetailsModal.show(
      context,
      portfolioAccountId: widget.portfolioAccountId,
      allAccounts: widget.allAccounts,
      initialPositionId: position.id,
      onChanged: () {
        widget.onChanged?.call();
        if (mounted) _load(refreshQuotes: false);
      },
    );
  }

  Future<void> _loadPositionHistory(int positionId, {int? days}) async {
    final requestedDays = days ?? _positionHistoryDays;
    final request = ++_positionHistoryRequest;
    setState(() {
      _positionHistoryDays = requestedDays;
      _positionHistoryLoading = true;
      _positionHistoryError = null;
    });
    try {
      final points = await _repo.getPositionHistory(
        portfolioAccountId: widget.portfolioAccountId,
        positionId: positionId,
        days: requestedDays,
      );
      if (!mounted ||
          request != _positionHistoryRequest ||
          _selectedPosition?.id != positionId) {
        return;
      }
      setState(() {
        _positionHistory = points
            .where((point) => point.price.isFinite && point.price > 0)
            .toList()
          ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
        _positionHistoryLoading = false;
      });
    } catch (error) {
      if (!mounted ||
          request != _positionHistoryRequest ||
          _selectedPosition?.id != positionId) {
        return;
      }
      setState(() {
        _positionHistoryLoading = false;
        _positionHistoryError = error.toString();
      });
    }
  }

  String _fmtMoney(double val, String currency) {
    final f = NumberFormat('#,##0.##');
    return '${f.format(val)} $currency';
  }

  String _formatIncompleteRealizedLabel(PortfolioSummaryModel s) {
    final reasons = <String>[];
    if (s.unknownCostRealizedSymbols.isNotEmpty) {
      reasons.add('Unknown cost: ${s.unknownCostRealizedSymbols.join(', ')}');
    }
    if (s.unconvertedRealizedCurrencies.isNotEmpty) {
      reasons.add('Missing FX: ${s.unconvertedRealizedCurrencies.join(', ')}');
    }
    final known = s.knownRealizedPnL != null && s.knownRealizedPnL != 0
        ? ' • Known: ${_fmtMoney(s.knownRealizedPnL!, s.currency)}'
        : '';
    return '${reasons.isEmpty ? 'Partial realized P&L' : reasons.join(' • ')}$known';
  }

  Widget _buildCircleActionButton({
    required bool isDark,
    required VoidCallback? onPressed,
    IconData? icon,
    Widget? child,
  }) {
    if (Platform.isIOS) {
      return GlassButton(
        width: 44,
        height: 44,
        shape: const LiquidOval(),
        useOwnLayer: true,
        quality: GlassQuality.premium,
        settings: isDark
            ? LiquidGlassSettings.ios27Dark
            : LiquidGlassSettings.ios27Light,
        onTap: onPressed ?? () {},
        icon: child ??
            Icon(
              icon,
              size: 20,
              color: isDark ? Colors.white : const Color(0xFF09090B),
            ),
      );
    }
    final fill = isDark
        ? Colors.white.withValues(alpha: 0.09)
        : Colors.black.withValues(alpha: 0.05);
    return Material(
      color: fill,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: SizedBox(
          width: 36,
          height: 36,
          child: Center(
            child: child ??
                Icon(
                  icon,
                  size: 18,
                  color: isDark ? Colors.white : Colors.black,
                ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionRow({
    required IconData icon,
    required String title,
    String? subtitle,
    Color? iconColor,
    Color? titleColor,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    final isIOS = Platform.isIOS;
    final mutedColor =
        isDark ? const Color(0xFFA1A1AA) : const Color(0xFF71717A);
    final fg = titleColor ?? (isDark ? Colors.white : Colors.black);
    final effectiveIconColor =
        iconColor ?? (isDark ? Colors.white : const Color(0xFF111111));

    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 16,
          vertical: isIOS ? 13 : 13,
        ),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: effectiveIconColor.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(
                icon,
                size: 16,
                color: effectiveIconColor,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
                  if (subtitle != null && subtitle.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.3,
                        color: mutedColor,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              appForwardIconOf(context),
              size: 16,
              color: isDark ? const Color(0xFF636366) : const Color(0xFFA1A1AA),
            ),
          ],
        ),
      ),
    );
  }

  String? _resolveAssetLogoUrl(String symbol, String market, String? externalId) {
    final m = market.trim().toUpperCase();
    final s = symbol.trim().toUpperCase();
    final ext = (externalId ?? '').trim().toLowerCase();
    if (m == 'CRYPTO') {
      switch (ext.isNotEmpty ? ext : s.toLowerCase()) {
        case 'bitcoin':
        case 'btc':
          return 'https://assets.coingecko.com/coins/images/1/small/bitcoin.png';
        case 'ethereum':
        case 'eth':
          return 'https://assets.coingecko.com/coins/images/279/small/ethereum.png';
        case 'tether':
        case 'usdt':
          return 'https://assets.coingecko.com/coins/images/325/small/Tether.png';
        case 'solana':
        case 'sol':
          return 'https://assets.coingecko.com/coins/images/4128/small/solana.png';
        case 'binancecoin':
        case 'bnb':
          return 'https://assets.coingecko.com/coins/images/825/small/bnb-icon2_2x.png';
        case 'ripple':
        case 'xrp':
          return 'https://assets.coingecko.com/coins/images/44/small/xrp-symbol-white-128.png';
      }
    }
    if (m == 'US' && s.isNotEmpty) {
      return 'https://financialmodelingprep.com/image-stock/${Uri.encodeComponent(s)}.png';
    }
    if (m == 'EGX') {
      final base = AppConstants.baseUrl.replaceAll(RegExp(r'/+$'), '');
      switch (s) {
        case 'COMI':
          return '$base/images/banks/cib.png';
        case 'FWRY':
          return '$base/images/banks/fawry.png';
        case 'TMGH':
          return 'https://s3-symbol-logo.tradingview.com/t-m-g--600.png';
        case 'HRHO':
          return 'https://s3-symbol-logo.tradingview.com/egyptian-financial-hermes-company--600.png';
        case 'ETEL':
          return 'https://s3-symbol-logo.tradingview.com/telecom-egypt--600.png';
        case 'SWDY':
          return 'https://s3-symbol-logo.tradingview.com/elswedy-electric--600.png';
        case 'ABUK':
          return 'https://s3-symbol-logo.tradingview.com/abou-kir-fertilizers--600.png';
        case 'ORAS':
          return 'https://s3-symbol-logo.tradingview.com/orascom-construction-plc--600.png';
      }
    }
    return null;
  }

  Widget _buildAssetBadge(
    String symbol,
    String assetClass,
    bool isDark, {
    String market = '',
    String? externalId,
    double size = 40,
    bool circle = false,
  }) {
    final sym = symbol.trim().toUpperCase();
    Color? brandBg;
    Color brandFg = Colors.white;
    String label = sym.length > 4 ? sym.substring(0, 4) : sym;

    if (assetClass == 'crypto') {
      switch (sym) {
        case 'BTC':
          brandBg = const Color(0xFFF7931A);
          label = '₿';
          break;
        case 'ETH':
          brandBg = const Color(0xFF627EEA);
          label = 'Ξ';
          break;
        case 'USDT':
          brandBg = const Color(0xFF26A17B);
          label = '₮';
          break;
        case 'SOL':
          brandBg = const Color(0xFF14F195);
          brandFg = Colors.black;
          label = 'S';
          break;
        case 'BNB':
          brandBg = const Color(0xFFF3BA2F);
          brandFg = Colors.black;
          break;
        case 'XRP':
          brandBg = const Color(0xFF23292F);
          break;
      }
    }

    final fallbackBg = isDark
        ? (Platform.isIOS ? const Color(0xFF27272A) : const Color(0xFF2C2C2E))
        : const Color(0xFFF1F5F9);
    final isGlyph = label.length == 1;
    final fallback = Center(
      child: Text(
        label,
        style: TextStyle(
          fontSize: isGlyph ? size * 0.44 : size * 0.27,
          fontWeight: FontWeight.w800,
          color: brandBg != null
              ? brandFg
              : (isDark ? Colors.white : const Color(0xFF111111)),
        ),
      ),
    );
    final logoUrl = _resolveAssetLogoUrl(
      symbol,
      market.isNotEmpty ? market : (assetClass == 'crypto' ? 'CRYPTO' : ''),
      externalId,
    );

    final borderColor =
        isDark ? const Color(0xFF2C2C36) : const Color(0xFFE4E4E7);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: logoUrl != null ? fallbackBg : (brandBg ?? fallbackBg),
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : BorderRadius.circular(size * 0.28),
        border: Border.all(color: borderColor, width: 0.8),
      ),
      clipBehavior: Clip.antiAlias,
      child: logoUrl != null
          ? Image.network(
              logoUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                color: brandBg ?? fallbackBg,
                child: fallback,
              ),
            )
          : fallback,
    );
  }

  Widget _buildDetailRow({
    required String label,
    required String value,
    required bool isDark,
  }) {
    final fg = isDark ? Colors.white : Colors.black;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 15,
              color: fg,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isIOS = Platform.isIOS;
    final summary = _details?.summary;
    final sheetBg = isDark
        ? const Color(0xFF16161A)
        : const Color(0xFFF8F9FA);
    final mutedColor =
        isDark ? Colors.grey[400]! : const Color(0xFF8E8E93);

    Widget buildSheetContent(ScrollController? scrollController) {
      return Column(
        children: [
          if (!isIOS) ...[
            const SizedBox(height: 8),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: mutedColor.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
          Padding(
            padding: EdgeInsets.fromLTRB(14, isIOS ? 14 : 10, 14, 8),
            child: Row(
              children: [
                if (_selectedPosition != null && widget.initialPositionId == null)
                  AppGlassBackButton(
                    isDarkMode: isDark,
                    onPressed: () =>
                        setState(() => _selectedPosition = null),
                  )
                else
                  _buildCircleActionButton(
                    isDark: isDark,
                    icon: isIOS
                        ? CupertinoIcons.xmark
                        : Icons.close_rounded,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        _selectedPosition != null
                            ? _selectedPosition!.name
                            : (summary?.name ?? 'Investment Portfolio'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16.5,
                          letterSpacing: -0.3,
                          color: isDark ? Colors.white : Colors.black,
                        ),
                      ),
                      if (summary != null) ...[
                        const SizedBox(height: 1),
                        Text(
                          _selectedPosition != null
                              ? '${_selectedPosition!.symbol} · ${_selectedPosition!.market}'
                              : '${summary.brokerPlatform} · ${summary.currency}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: mutedColor,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const SizedBox(width: 44),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? Center(
                    child: isIOS
                        ? const CupertinoActivityIndicator()
                        : const CircularProgressIndicator(),
                  )
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(_error!,
                                  textAlign: TextAlign.center,
                                  style:
                                      const TextStyle(color: Colors.red)),
                              const SizedBox(height: 12),
                              ElevatedButton(
                                onPressed: () => _load(),
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        child: _selectedPosition != null
                            ? KeyedSubtree(
                                key: ValueKey('pos_${_selectedPosition!.id}'),
                                child: _buildHoldingDetailsBody(
                                  scrollController,
                                  _details!,
                                  _selectedPosition!,
                                ),
                              )
                            : KeyedSubtree(
                                key: const ValueKey('portfolio_root'),
                                child: _buildBody(
                                    scrollController, _details!),
                              ),
                      ),
          ),
        ],
      );
    }

    if (isIOS) {
      final sheetController = ScrollControllerProvider.of(context)?.controller;
      return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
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
                                Text(_error!,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(color: Colors.red)),
                                const SizedBox(height: 12),
                                ElevatedButton(
                                  onPressed: () => _load(),
                                  child: const Text('Retry'),
                                ),
                              ],
                            ),
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: () => _load(refreshQuotes: true),
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInCubic,
                            child: _selectedPosition != null
                                ? KeyedSubtree(
                                    key:
                                        ValueKey('pos_${_selectedPosition!.id}'),
                                    child: _buildHoldingDetailsBody(
                                      sheetController,
                                      _details!,
                                      _selectedPosition!,
                                    ),
                                  )
                                : KeyedSubtree(
                                    key: const ValueKey('portfolio_root'),
                                    child:
                                        _buildBody(sheetController, _details!),
                                  ),
                          ),
                        ),
            ),
            PositionedDirectional(
              top: 12,
              start: 14,
              child: (_selectedPosition != null &&
                      widget.initialPositionId == null)
                  ? AppGlassBackButton(
                      isDarkMode: isDark,
                      onPressed: () => setState(() => _selectedPosition = null),
                    )
                  : _buildCircleActionButton(
                      isDark: isDark,
                      icon: CupertinoIcons.xmark,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
            ),
          ],
        ),
      );
    }

    return SafeArea(
      bottom: false,
      child: DraggableScrollableSheet(
        initialChildSize: 0.92,
        minChildSize: 0.55,
        maxChildSize: 0.96,
        expand: false,
        builder: (context, scrollController) {
          return Material(
            color: sheetBg,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(24)),
            clipBehavior: Clip.antiAlias,
            child: buildSheetContent(scrollController),
          );
        },
      ),
    );
  }

  Widget _buildBody(
      ScrollController? controller, PortfolioDetailsModel details) {
    final s = details.summary;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isIOS = Platform.isIOS;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final cardColor = isDark
        ? (isIOS
            ? const Color(0xFF212127).withValues(alpha: 0.65)
            : const Color(0xFF1C1C1E))
        : (isIOS ? Colors.white.withValues(alpha: 0.85) : Colors.white);
    final cardBorderColor =
        isDark ? const Color(0xFF2C2C36) : const Color(0xFFE4E4E7);
    final fieldFill = isDark
        ? (isIOS ? const Color(0xFF27272A) : const Color(0xFF2C2C2E))
        : const Color(0xFFF1F5F9);
    final mutedColor =
        isDark ? const Color(0xFFA1A1AA) : const Color(0xFF71717A);
    final dividerColor =
        isDark ? const Color(0xFF2C2C36) : const Color(0xFFF1F3F5);
    final activePositions =
        s.positions.where((p) => p.isQuantityUnknown || p.quantity > 0).toList();
    final isPartial = s.valuationStatus == 'partial';
    final chartPointsCount = s.chartSeries
        .where(
            (p) => p.pointType == 'market' || p.pointType == 'user_valuation')
        .length;
    final sectionTitleStyle = TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w700,
      color: isDark ? Colors.white : Colors.black,
    );

    return ListView(
      controller: controller,
      physics: isIOS
          ? const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            )
          : null,
      padding: EdgeInsets.fromLTRB(
        16,
        isIOS ? 18 : 8,
        16,
        MediaQuery.paddingOf(context).bottom + 24,
      ),
      children: [
        if (isIOS) ...[
          const SizedBox(height: 6),
          Center(
            child: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: cardColor,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(
                CupertinoIcons.chart_pie_fill,
                size: 22,
                color: isDark ? Colors.white : Colors.black,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Text(
              '${s.name} · ${s.brokerPlatform}',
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
          if (isPartial) ...[
            Text(
              isAr ? '-- · تقييم غير مكتمل' : '-- · Incomplete valuation',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: Colors.orange[700],
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.orange.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                isAr
                    ? 'القيمة المعروفة فقط: ${_fmtMoney(s.knownTotalValue, s.currency)}'
                        '${s.unpricedSymbols.isNotEmpty ? ' · بدون سعر: ${s.unpricedSymbols.join(', ')}' : ''}'
                        '${s.unconvertedCurrencies.isNotEmpty ? ' · بدون صرف: ${s.unconvertedCurrencies.join(', ')}' : ''}'
                    : 'Known value only: ${_fmtMoney(s.knownTotalValue, s.currency)}'
                        '${s.unpricedSymbols.isNotEmpty ? ' · Unpriced: ${s.unpricedSymbols.join(', ')}' : ''}'
                        '${s.unconvertedCurrencies.isNotEmpty ? ' · Missing FX: ${s.unconvertedCurrencies.join(', ')}' : ''}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.orange[800],
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ] else
            Text(
              _fmtMoney(s.worthNow ?? s.totalValue, s.currency),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 36,
                fontWeight: FontWeight.w800,
                letterSpacing: -1.1,
                color: isDark ? Colors.white : Colors.black,
              ),
            ),
          const SizedBox(height: 8),
          Center(
            child: s.simpleReturn != null
                ? Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 11, vertical: 5),
                    decoration: BoxDecoration(
                      color: (s.simpleReturn! >= 0
                              ? const Color(0xFF16A34A)
                              : Colors.redAccent)
                          .withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${s.simpleReturn! >= 0 ? '▲ +' : '▼ '}${_fmtMoney(s.simpleReturn!, s.currency)}'
                      '${s.simpleReturnPercent != null ? ' (${s.simpleReturnPercent!.toStringAsFixed(1)}%)' : ''}',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: s.simpleReturn! >= 0
                            ? const Color(0xFF16A34A)
                            : Colors.redAccent,
                      ),
                    ),
                  )
                : Text(
                    isAr
                        ? 'العائد: -- (${_returnReasonLabel(s.returnIncompleteReason, isAr)})'
                        : 'Return: -- (${_returnReasonLabel(s.returnIncompleteReason, isAr)})',
                    style: TextStyle(fontSize: 12.5, color: mutedColor),
                  ),
          ),
          const SizedBox(height: 16),
          if (chartPointsCount >= 2)
            _PortfolioChartWidget(
              series: s.chartSeries,
              currency: s.currency,
              isDark: isDark,
              isAr: isAr,
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Text(
                isAr
                    ? 'يظهر أداء المحفظة بعد توفر نقطتي تقييم حقيقيتين.'
                    : 'Portfolio performance appears after two real valuations are available.',
                textAlign: TextAlign.center,
                style: TextStyle(color: mutedColor, fontSize: 12),
              ),
            ),
          if (!s.isReadOnly) ...[
            const SizedBox(height: 18),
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
                        onTap: () => _openBuySheet(s),
                        child: Center(
                          child: Text(
                            isAr ? 'شراء' : 'Buy',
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
                        onTap: () => _openCashTransferSheet(s, isTopUp: true),
                        child: Center(
                          child: Text(
                            isAr ? 'إيداع نقد' : 'Top up',
                            style: TextStyle(
                              fontSize: 14.5,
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
          ],
          const SizedBox(height: 18),
        ],
        if (s.isReadOnly) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Icon(
                  isIOS ? CupertinoIcons.lock_fill : Icons.lock_outline_rounded,
                  size: 17,
                  color: mutedColor,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    s.status == 'archived'
                        ? (isAr
                            ? 'محفظة مؤرشفة (قراءة فقط — ما زالت ضمن صافي الثروة)'
                            : 'Archived portfolio (read-only — included in Net Worth)')
                        : (isAr
                            ? 'محفظة مغلقة (قراءة فقط — الحركات مقفلة)'
                            : 'Closed portfolio (read-only — history locked)'),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : Colors.black,
                    ),
                  ),
                ),
                if (s.status == 'archived')
                  TextButton(
                    onPressed: () => _applyLifecycle(s, 'unarchive'),
                    child: Text(isAr ? 'استعادة' : 'Restore'),
                  ),
              ],
            ),
          ),
        ],

        // 1. Summary Card (Android) / Clean Stats Card (iOS SAY Minimal)
        if (isIOS)
          Container(
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: cardBorderColor),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                _buildDetailRow(
                  label: isAr ? 'النقد المتاح (Cash)' : 'Cash',
                  value: _fmtMoney(s.cashBalance, s.currency),
                  isDark: isDark,
                ),
                Divider(height: 1, color: dividerColor),
                _buildDetailRow(
                  label: isAr ? 'المُدخل (Put in)' : 'Put in',
                  value: _fmtMoney(s.putIn, s.currency),
                  isDark: isDark,
                ),
                Divider(height: 1, color: dividerColor),
                _buildDetailRow(
                  label: isAr ? 'المسحوب (Took out)' : 'Took out',
                  value: _fmtMoney(s.tookOut, s.currency),
                  isDark: isDark,
                ),
                Divider(height: 1, color: dividerColor),
                _buildDetailRow(
                  label: isAr ? 'الربح المحقق' : 'Realized P&L',
                  value: (s.realizedPnLStatus == 'complete' &&
                          s.realizedPnL != null)
                      ? '${s.realizedPnL! >= 0 ? '+' : ''}${_fmtMoney(s.realizedPnL!, s.currency)}'
                      : _formatIncompleteRealizedLabel(s),
                  isDark: isDark,
                ),
              ],
            ),
          )
        else ...[
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isAr ? 'القيمة الآن' : 'Worth now',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: mutedColor,
                  ),
                ),
                const SizedBox(height: 4),
                if (isPartial) ...[
                  Text(
                    isAr ? '-- · تقييم غير مكتمل' : '-- · Incomplete valuation',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: Colors.orange[700],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.orange.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      isAr
                          ? 'القيمة المعروفة فقط: ${_fmtMoney(s.knownTotalValue, s.currency)}'
                              '${s.unpricedSymbols.isNotEmpty ? ' · بدون سعر: ${s.unpricedSymbols.join(', ')}' : ''}'
                              '${s.unconvertedCurrencies.isNotEmpty ? ' · بدون صرف: ${s.unconvertedCurrencies.join(', ')}' : ''}'
                          : 'Known value only: ${_fmtMoney(s.knownTotalValue, s.currency)}'
                              '${s.unpricedSymbols.isNotEmpty ? ' · Unpriced: ${s.unpricedSymbols.join(', ')}' : ''}'
                              '${s.unconvertedCurrencies.isNotEmpty ? ' · Missing FX: ${s.unconvertedCurrencies.join(', ')}' : ''}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.orange[800],
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ] else ...[
                  Text(
                    _fmtMoney(s.worthNow ?? s.totalValue, s.currency),
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.9,
                      color: isDark ? Colors.white : Colors.black,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                if (s.simpleReturn != null)
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: (s.simpleReturn! >= 0
                                  ? const Color(0xFF16A34A)
                                  : Colors.redAccent)
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${s.simpleReturn! >= 0 ? '▲ +' : '▼ '}${_fmtMoney(s.simpleReturn!, s.currency)}'
                          '${s.simpleReturnPercent != null ? ' (${s.simpleReturnPercent!.toStringAsFixed(1)}%)' : ''}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: s.simpleReturn! >= 0
                                ? const Color(0xFF16A34A)
                                : Colors.redAccent,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          isAr ? 'العائد البسيط' : 'Simple return',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: mutedColor,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  Text(
                    isAr
                        ? 'العائد: -- (${_returnReasonLabel(s.returnIncompleteReason, isAr)})'
                        : 'Return: -- (${_returnReasonLabel(s.returnIncompleteReason, isAr)})',
                    style: TextStyle(fontSize: 12.5, color: mutedColor),
                  ),
                if (chartPointsCount >= 2) ...[
                  const SizedBox(height: 16),
                  _PortfolioChartWidget(
                    series: s.chartSeries,
                    currency: s.currency,
                    isDark: isDark,
                    isAr: isAr,
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _MetricChip(
                        label: isAr ? 'المُدخل (Put in)' : 'Put in',
                        value: _fmtMoney(s.putIn, s.currency),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _MetricChip(
                        label: isAr ? 'المسحوب (Took out)' : 'Took out',
                        value: _fmtMoney(s.tookOut, s.currency),
                      ),
                    ),
                  ],
                ),
                if (s.openingValue > 0) ...[
                  const SizedBox(height: 10),
                  Text(
                    isAr
                        ? 'قيمة افتتاحية (بدون تكلفة مسجلة): ${_fmtMoney(s.openingValue, s.currency)}'
                        : 'Opening value (unknown cost): ${_fmtMoney(s.openingValue, s.currency)}',
                    style: TextStyle(fontSize: 12, color: mutedColor),
                  ),
                ],
                const SizedBox(height: 14),
                Divider(height: 1, color: dividerColor),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isAr ? 'الربح المحقق' : 'Realized P&L',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: mutedColor,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: (s.realizedPnLStatus == 'complete' &&
                              s.realizedPnL != null)
                          ? Text(
                              '${s.realizedPnL! >= 0 ? '+' : ''}${_fmtMoney(s.realizedPnL!, s.currency)}',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: s.realizedPnL! >= 0
                                    ? const Color(0xFF16A34A)
                                    : Colors.redAccent,
                              ),
                            )
                          : Text(
                              _formatIncompleteRealizedLabel(s),
                              textAlign: TextAlign.end,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: mutedColor,
                              ),
                            ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 2. Cash card (Android)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(16),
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
                  child: Icon(
                    Icons.account_balance_wallet_rounded,
                    size: 18,
                    color: isDark ? Colors.white : Colors.black,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  isAr ? 'النقد المتاح (Cash)' : 'Cash',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white : Colors.black,
                  ),
                ),
                const Spacer(),
                Text(
                  _fmtMoney(s.cashBalance, s.currency),
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : Colors.black,
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 22),

        // 3. Holdings grouped card (SAY Inset Grouped style — tapping opens Holding Details)
        Padding(
          padding: const EdgeInsets.only(left: 4, right: 4, bottom: 8),
          child: Text(
            isAr
                ? 'الأصول (${activePositions.length})'
                : 'Holdings (${activePositions.length})',
            style: sectionTitleStyle,
          ),
        ),
        if (activePositions.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(18),
              border: isIOS ? Border.all(color: cardBorderColor) : null,
            ),
            child: Text(
              isAr
                  ? 'لا توجد مراكز نشطة بعد. اضغط «شراء» للبدء.'
                  : 'No active holdings yet. Tap "Buy" to start.',
              style: TextStyle(color: mutedColor, fontSize: 14),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(18),
              border: isIOS ? Border.all(color: cardBorderColor) : null,
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < activePositions.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      color: dividerColor,
                    ),
                  _buildPositionCard(s, activePositions[i]),
                ],
              ],
            ),
          ),
        const SizedBox(height: 22),

        // 4. Manage section (SAY order: Buy, Top up, Withdraw, Archive/Close)
        if (!s.isReadOnly) ...[
          Padding(
            padding: const EdgeInsets.only(left: 4, right: 4, bottom: 8),
            child: Text(
              isAr ? 'إدارة المحفظة' : 'Manage',
              style: sectionTitleStyle,
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(18),
              border: isIOS ? Border.all(color: cardBorderColor) : null,
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                _buildActionRow(
                  icon: isIOS
                      ? CupertinoIcons.plus
                      : Icons.add_shopping_cart_rounded,
                  iconColor: isDark
                      ? const Color(0xFF10B981)
                      : const Color(0xFF059669),
                  title: isAr ? 'شراء أصل جديد' : 'Buy',
                  subtitle: isAr
                      ? 'إضافة سهم أو عملة لهذه المحفظة'
                      : 'Add a stock or coin to this portfolio',
                  onTap: () => _openBuySheet(s),
                  isDark: isDark,
                ),
                Divider(
                  height: 1,
                  color: dividerColor,
                ),
                _buildActionRow(
                  icon: isIOS
                      ? CupertinoIcons.add
                      : Icons.arrow_downward_rounded,
                  iconColor: isDark
                      ? const Color(0xFF10B981)
                      : const Color(0xFF059669),
                  title: isAr ? 'إيداع نقد' : 'Top up',
                  subtitle: isAr
                      ? 'تحويل أموال من حساب آخر'
                      : 'Move money in from another account',
                  onTap: () => _openCashTransferSheet(s, isTopUp: true),
                  isDark: isDark,
                ),
                Divider(
                  height: 1,
                  color: dividerColor,
                ),
                _buildActionRow(
                  icon: Icons.remove_rounded,
                  iconColor: const Color(0xFFEF4444),
                  title: isAr ? 'سحب نقد' : 'Withdraw',
                  subtitle: isAr
                      ? 'إرجاع أموال إلى حساب آخر'
                      : 'Move money back to another account',
                  onTap: () {
                    if (s.cashBalance <= 0) {
                      MessageService.showWarning(
                        context: context,
                        message: isAr
                            ? 'لا يوجد نقد متاح للسحب في المحفظة حالياً.'
                            : 'No cash available in portfolio to withdraw.',
                      );
                      return;
                    }
                    _openCashTransferSheet(s, isTopUp: false);
                  },
                  isDark: isDark,
                ),
                Divider(
                  height: 1,
                  color: dividerColor,
                ),
                _buildActionRow(
                  icon: isIOS
                      ? CupertinoIcons.archivebox
                      : Icons.archive_outlined,
                  title: isAr ? 'أرشفة أو إغلاق المحفظة' : 'Archive or close',
                  subtitle: isAr
                      ? 'إخفاء أو إغلاق المحفظة نهائياً'
                      : 'Hide or permanently close portfolio',
                  iconColor: const Color(0xFFEF4444),
                  titleColor: const Color(0xFFEF4444),
                  onTap: () => _openLifecycleSheet(s, activePositions),
                  isDark: isDark,
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
        ],

        // 5. Details section
        Padding(
          padding: const EdgeInsets.only(left: 4, right: 4, bottom: 8),
          child: Text(
            isAr ? 'تفاصيل المحفظة' : 'Details',
            style: sectionTitleStyle,
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(18),
            border: isIOS ? Border.all(color: cardBorderColor) : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: s.isReadOnly
                    ? null
                    : () => _detailNameFocusNode.requestFocus(),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                  child: Row(
                    children: [
                      Text(
                        isAr ? 'الاسم' : 'Name',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: isDark ? Colors.white : Colors.black,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: s.isReadOnly
                            ? Text(
                                s.name,
                                textAlign: TextAlign.end,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: isDark ? Colors.white : Colors.black,
                                ),
                              )
                            : (isIOS
                                ? CupertinoTextField(
                                    controller: _detailNameController,
                                    focusNode: _detailNameFocusNode,
                                    textAlign: TextAlign.end,
                                    textDirection: isAr
                                        ? ui.TextDirection.rtl
                                        : ui.TextDirection.ltr,
                                    padding: EdgeInsets.zero,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color:
                                          isDark ? Colors.white : Colors.black,
                                    ),
                                    decoration: null,
                                    cursorColor:
                                        isDark ? Colors.white : Colors.black,
                                    placeholder: isAr
                                        ? 'اسم المحفظة'
                                        : 'Portfolio name',
                                    placeholderStyle: TextStyle(
                                      color: mutedColor.withValues(alpha: 0.6),
                                      fontSize: 15,
                                    ),
                                    onSubmitted: _commitDetailName,
                                    onEditingComplete: () => _commitDetailName(
                                        _detailNameController.text),
                                  )
                                : TextField(
                                    controller: _detailNameController,
                                    focusNode: _detailNameFocusNode,
                                    textAlign: TextAlign.end,
                                    textDirection: isAr
                                        ? ui.TextDirection.rtl
                                        : ui.TextDirection.ltr,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color:
                                          isDark ? Colors.white : Colors.black,
                                    ),
                                    decoration: InputDecoration.collapsed(
                                      hintText: isAr
                                          ? 'اسم المحفظة'
                                          : 'Portfolio name',
                                      hintStyle: TextStyle(
                                        color:
                                            mutedColor.withValues(alpha: 0.6),
                                        fontSize: 15,
                                      ),
                                    ),
                                    onSubmitted: _commitDetailName,
                                    onEditingComplete: () => _commitDetailName(
                                        _detailNameController.text),
                                  )),
                      ),
                    ],
                  ),
                ),
              ),
              Divider(
                height: 1,
                color: dividerColor,
              ),
              _buildDetailRow(
                label: isAr ? 'الوسيط / المنصة' : 'Broker / Platform',
                value: s.brokerPlatform,
                isDark: isDark,
              ),
              Divider(
                height: 1,
                color: dividerColor,
              ),
              _buildDetailRow(
                label: isAr ? 'عملة المحفظة' : 'Currency',
                value: s.currency,
                isDark: isDark,
              ),
              Divider(
                height: 1,
                color: dividerColor,
              ),
              _buildDetailRow(
                label: isAr ? 'الحالة' : 'Status',
                value: s.status.toUpperCase(),
                isDark: isDark,
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _statusDisplayName(String status, bool isAr) {
    switch (status.toLowerCase()) {
      case 'live':
        return isAr ? 'مباشر' : 'Live';
      case 'delayed':
        return isAr ? 'متأخر' : 'Delayed';
      case 'last_close':
        return isAr ? 'آخر إغلاق' : 'Last close';
      case 'cached':
        return isAr ? 'محفوظ' : 'Cached';
      case 'manual':
        return isAr ? 'يدوي' : 'Manual';
      default:
        return isAr ? 'غير متاح' : 'Unavailable';
    }
  }

  String _formatPriceProvenance(PortfolioPositionModel pos, bool isAr) {
    final st = _statusDisplayName(pos.priceStatus, isAr);
    final src = (pos.priceSource != null && pos.priceSource!.isNotEmpty)
        ? ' · ${pos.priceSource}'
        : '';
    String agePart = '';
    if (pos.priceUpdatedAt != null) {
      final local = pos.priceUpdatedAt!.toLocal();
      final diff = DateTime.now().difference(local);
      final ageStr = diff.inDays >= 1
          ? (isAr ? 'منذ ${diff.inDays} يوم' : '${diff.inDays}d ago')
          : (diff.inHours >= 1
              ? (isAr ? 'منذ ${diff.inHours} س' : '${diff.inHours}h ago')
              : (isAr ? 'منذ ${diff.inMinutes.clamp(0, 59)} د' : '${diff.inMinutes.clamp(0, 59)}m ago'));
      agePart = ' · ${DateFormat('d MMM, HH:mm').format(local)} ($ageStr)';
    } else if (pos.priceStatus.toLowerCase() != 'unavailable') {
      agePart = isAr ? ' · الوقت غير متوفر' : ' · Time unavailable';
    }
    return '$st$src$agePart';
  }

  String _returnReasonLabel(String? reason, bool isAr) {
    switch (reason) {
      case 'partial_valuation':
        return isAr ? 'تقييم غير مكتمل' : 'incomplete valuation';
      case 'missing_historical_fx':
        return isAr ? 'غياب سعر الصرف التاريخي' : 'missing historical FX';
      case 'unknown_cost_and_missing_fx':
        return isAr
            ? 'تكلفة وسعر صرف غير مسجلين'
            : 'unknown cost & historical FX';
      default:
        return isAr ? 'تكلفة غير مسجلة' : 'unknown cost basis';
    }
  }

  Widget _buildPositionCard(
      PortfolioSummaryModel summary, PortfolioPositionModel pos) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final mutedColor =
        isDark ? const Color(0xFFA1A1AA) : const Color(0xFF71717A);
    final positiveGreen =
        isDark ? const Color(0xFF10B981) : const Color(0xFF059669);
    const negativeRed = Color(0xFFEF4444);
    final formattedQty = pos.assetClass == 'crypto'
        ? NumberFormat('#,##0.####').format(pos.quantity)
        : NumberFormat('#,##0.##').format(pos.quantity);
    final qtyStr = pos.isQuantityUnknown
        ? (isAr ? 'كمية غير محددة' : 'Quantity unknown')
        : '$formattedQty ${pos.assetClass == 'crypto' ? pos.symbol : (isAr ? 'سهم' : 'shares')}';

    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        _selectPosition(pos);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: [
            _buildAssetBadge(
              pos.symbol,
              pos.assetClass,
              isDark,
              market: pos.market,
              externalId: pos.externalId,
              size: 42,
              circle: pos.assetClass == 'crypto',
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    pos.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: isDark ? Colors.white : Colors.black,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    qtyStr,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: mutedColor),
                  ),
                  if (!pos.isQuantityConfirmed || pos.isQuantityUnknown) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        pos.isQuantityUnknown
                            ? (isAr
                                ? 'حدّد الكمية قبل البيع'
                                : 'Set quantity before selling')
                            : (isAr
                                ? 'أكّد الكمية (1)'
                                : 'Confirm quantity'),
                        style: TextStyle(
                          fontSize: 10.5,
                          color: Colors.amber[800],
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  pos.activePriceSourceType == 'unavailable'
                      ? '--'
                      : _fmtMoney(pos.marketValue, pos.currency),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: isDark ? Colors.white : Colors.black,
                  ),
                ),
                const SizedBox(height: 3),
                if (pos.hasKnownCostBasis && pos.unrealizedPnL != null)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: (pos.unrealizedPnL! >= 0
                              ? positiveGreen
                              : negativeRed)
                          .withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      pos.unrealizedPnLPercent != null
                          ? '${pos.unrealizedPnLPercent! >= 0 ? '+' : ''}${pos.unrealizedPnLPercent!.toStringAsFixed(1)}%'
                          : '${pos.unrealizedPnL! >= 0 ? '+' : ''}${_fmtMoney(pos.unrealizedPnL!, pos.currency)}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: pos.unrealizedPnL! >= 0
                            ? positiveGreen
                            : negativeRed,
                      ),
                    ),
                  )
                else if (pos.currency.toUpperCase() !=
                    summary.currency.toUpperCase())
                  Text(
                    pos.isConvertedToPortfolioCurrency &&
                            pos.convertedMarketValue != null
                        ? '≈ ${_fmtMoney(pos.convertedMarketValue!, summary.currency)}'
                        : 'Missing FX',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: pos.isConvertedToPortfolioCurrency
                          ? mutedColor
                          : Colors.orange[700],
                    ),
                  )
                else if (pos.priceStatus.isNotEmpty)
                  Text(
                    _statusDisplayName(pos.priceStatus, isAr),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: pos.priceStatus == 'live'
                          ? positiveGreen
                          : mutedColor,
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 8),
            Icon(
              appForwardIconOf(context),
              size: 16,
              color:
                  isDark ? const Color(0xFF636366) : const Color(0xFFA1A1AA),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHoldingDetailsBody(
    ScrollController? controller,
    PortfolioDetailsModel details,
    PortfolioPositionModel pos,
  ) {
    final s = details.summary;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isIOS = Platform.isIOS;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final cardColor = isDark
        ? (isIOS
            ? const Color(0xFF212127).withValues(alpha: 0.65)
            : const Color(0xFF1C1C1E))
        : (isIOS ? Colors.white.withValues(alpha: 0.85) : Colors.white);
    final cardBorderColor =
        isDark ? const Color(0xFF2C2C36) : const Color(0xFFE4E4E7);
    final mutedColor =
        isDark ? const Color(0xFFA1A1AA) : const Color(0xFF71717A);
    final dividerColor =
        isDark ? const Color(0xFF2C2C36) : const Color(0xFFF1F3F5);
    final posTxs = details.transactions
        .where((t) => t.positionId == pos.id)
        .toList();
    final staleDays = pos.manualValuationUpdatedAt != null
        ? DateTime.now().difference(pos.manualValuationUpdatedAt!).inDays
        : null;
    final sectionTitleStyle = TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w700,
      color: isDark ? Colors.white : Colors.black,
    );

    return ListView(
      controller: controller,
      physics: isIOS
          ? const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics())
          : null,
      padding: EdgeInsets.fromLTRB(
        16,
        isIOS ? 18 : 8,
        16,
        MediaQuery.paddingOf(context).bottom + 24,
      ),
      children: [
        const SizedBox(height: 6),
        Center(
          child: _buildAssetBadge(
            pos.symbol,
            pos.assetClass,
            isDark,
            market: pos.market,
            externalId: pos.externalId,
            size: 48,
            circle: pos.assetClass == 'crypto',
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: Text(
            '${pos.name} · ${s.name}',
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
        Text(
          pos.activePriceSourceType == 'unavailable'
              ? (isAr ? '-- · السعر غير متاح' : '-- · Price unavailable')
              : _fmtMoney(pos.marketValue, pos.currency),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 36,
            fontWeight: FontWeight.w800,
            letterSpacing: -1.1,
            color: isDark ? Colors.white : Colors.black,
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: (pos.hasKnownCostBasis && pos.unrealizedPnL != null)
              ? Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color:
                        (pos.unrealizedPnL! >= 0
                                ? const Color(0xFF16A34A)
                                : Colors.redAccent)
                            .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${pos.unrealizedPnL! >= 0 ? '▲ +' : '▼ '}${_fmtMoney(pos.unrealizedPnL!, pos.currency)}'
                    '${pos.unrealizedPnLPercent != null ? ' (${pos.unrealizedPnLPercent!.toStringAsFixed(1)}%)' : ''}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: pos.unrealizedPnL! >= 0
                          ? const Color(0xFF16A34A)
                          : Colors.redAccent,
                    ),
                  ),
                )
              : Text(
                  isAr
                      ? 'العائد غير متاح (تكلفة الشراء غير مسجلة)'
                      : 'Return unavailable (buy cost not recorded)',
                  style: TextStyle(fontSize: 12.5, color: mutedColor),
                ),
        ),
        const SizedBox(height: 16),
        _buildPositionHistoryCard(
            details, pos, isAr, isDark, cardColor, mutedColor),
        if (!s.isReadOnly) ...[
          const SizedBox(height: 18),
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
                      onTap: () => _openBuySheet(s, prefillPosition: pos),
                      child: Center(
                        child: Text(
                          isAr ? 'شراء المزيد' : 'Buy more',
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
                  child: Container(
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(22),
                      border: isIOS ? Border.all(color: cardBorderColor) : null,
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(22),
                        onTap: () async {
                          if (pos.isQuantityUnknown ||
                              !pos.isQuantityConfirmed) {
                            final confirmed = await _confirmQuantityDialog(
                              s,
                              pos,
                            );
                            if (!confirmed || !mounted) return;
                            final refreshed = _details?.summary.positions
                                .where((p) => p.id == pos.id)
                                .firstOrNull;
                            if (refreshed != null) {
                              await _openSellSheet(s, [refreshed]);
                            }
                            return;
                          }
                          await _openSellSheet(s, [pos]);
                        },
                        child: Center(
                          child: Text(
                            isAr ? 'بيع' : 'Sell',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white : Colors.black,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 18),
        Container(
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(18),
            border: isIOS ? Border.all(color: cardBorderColor) : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              _buildDetailRow(
                label: isAr ? 'الحيازة' : 'Holding',
                value: pos.isQuantityUnknown
                    ? (isAr ? 'غير محددة' : 'Unknown')
                    : '${pos.assetClass == 'crypto' ? NumberFormat('#,##0.####').format(pos.quantity) : NumberFormat('#,##0.##').format(pos.quantity)} ${pos.assetClass == 'crypto' ? pos.symbol : (isAr ? 'سهم' : 'shares')}',
                isDark: isDark,
              ),
              Divider(height: 1, color: dividerColor),
              _buildDetailRow(
                label: isAr ? 'متوسط التكلفة' : 'Average cost',
                value: pos.hasKnownCostBasis && pos.averageCostPerUnit != null
                    ? _fmtMoney(pos.averageCostPerUnit!, pos.currency)
                    : (isAr ? 'غير مسجلة' : 'Not recorded'),
                isDark: isDark,
              ),
              Divider(height: 1, color: dividerColor),
              _buildDetailRow(
                label: isAr ? 'السعر' : 'Price',
                value: _formatPriceProvenance(pos, isAr),
                isDark: isDark,
              ),
            ],
          ),
        ),
        if (pos.activePriceSourceType == 'manual' &&
            staleDays != null &&
            staleDays > 0) ...[
          const SizedBox(height: 8),
          Text(
            isAr
                ? 'مرحّل من آخر تقييم يدوي منذ $staleDays يومًا'
                : 'Carried from manual valuation ($staleDays days old)',
            style: TextStyle(
              fontSize: 12,
              color: Colors.amber[800],
              fontWeight: FontWeight.w600,
            ),
          ),
        ],

        // Independent UserReportedChange card (NEVER mixed into calculated P&L)
        if (pos.userReportedChange != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    isAr ? 'تغيّر مُبلَّغ يدويًا' : 'Self-reported change',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: mutedColor,
                    ),
                  ),
                ),
                Text(
                  '${pos.userReportedChange! >= 0 ? '+' : ''}${_fmtMoney(pos.userReportedChange!, pos.currency)}',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: pos.userReportedChange! >= 0
                        ? const Color(0xFF16A34A)
                        : Colors.redAccent,
                  ),
                ),
              ],
            ),
          ),
        ],

        // Quantity confirmation banner if unknown or legacy Qty=1 unconfirmed
        if (!s.isReadOnly &&
            (pos.isQuantityUnknown || !pos.isQuantityConfirmed)) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    pos.isQuantityUnknown
                        ? (isAr
                              ? 'الكمية غير محددة. حدّد الكمية الفعلية قبل أي بيع.'
                              : 'Quantity is unknown. Confirm held quantity before selling.')
                        : (isAr
                              ? 'الكمية المسجلة (1) من النظام القديم — يرجى تأكيد الكمية الفعلية.'
                              : 'Legacy quantity (1) needs confirmation before selling.'),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => _confirmQuantityDialog(s, pos),
                  child: Text(isAr ? 'تأكيد الكمية' : 'Confirm'),
                ),
              ],
            ),
          ),
        ],

        if (!s.isReadOnly) ...[
          const SizedBox(height: 22),
          Padding(
            padding: const EdgeInsets.only(left: 4, right: 4, bottom: 8),
            child: Text(
              isAr ? 'إدارة المركز' : 'Manage',
              style: sectionTitleStyle,
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(18),
              border: isIOS ? Border.all(color: cardBorderColor) : null,
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                _buildActionRow(
                  icon: isIOS
                      ? CupertinoIcons.plus_circle
                      : Icons.add_circle_outline_rounded,
                  title: isAr ? 'شراء المزيد' : 'Buy more',
                  subtitle: isAr
                      ? 'إضافة وحدات جديدة لهذا الأصل'
                      : 'Add more units to this holding',
                  onTap: () => _openBuySheet(s, prefillPosition: pos),
                  isDark: isDark,
                ),
                Divider(height: 1, color: dividerColor),
                _buildActionRow(
                  icon: isIOS
                      ? CupertinoIcons.minus_circle
                      : Icons.remove_circle_outline_rounded,
                  title: isAr ? 'بيع' : 'Sell',
                  subtitle: isAr
                      ? 'بيع جزء أو كل وحدات هذا الأصل'
                      : 'Sell some or all units of this holding',
                  onTap: () async {
                    if (pos.isQuantityUnknown || !pos.isQuantityConfirmed) {
                      final confirmed = await _confirmQuantityDialog(s, pos);
                      if (!confirmed || !mounted) return;
                      final refreshed = _details?.summary.positions
                          .where((p) => p.id == pos.id)
                          .firstOrNull;
                      if (refreshed != null) {
                        await _openSellSheet(s, [refreshed]);
                      }
                      return;
                    }
                    await _openSellSheet(s, [pos]);
                  },
                  isDark: isDark,
                ),
                Divider(height: 1, color: dividerColor),
                _buildActionRow(
                  icon: isIOS
                      ? CupertinoIcons.slider_horizontal_3
                      : Icons.price_change_outlined,
                  title: isAr ? 'تحديث السعر' : 'Update price',
                  subtitle: isAr
                      ? 'تعديل سعر الوحدة الحالي يدوياً'
                      : 'Set current unit price manually',
                  onTap: () => _openValuationDialog(s, pos),
                  isDark: isDark,
                ),
                Divider(height: 1, color: dividerColor),
                _buildActionRow(
                  icon: isIOS
                      ? CupertinoIcons.chart_bar
                      : Icons.show_chart_rounded,
                  title: isAr ? 'سجل الأسعار' : 'Price history',
                  subtitle: isAr
                      ? 'عرض تقييمات السعر السابقة'
                      : 'View recorded price valuations',
                  onTap: () => _openHistoryDialog(s, pos),
                  isDark: isDark,
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 22),
        Padding(
          padding: const EdgeInsets.only(left: 4, right: 4, bottom: 8),
          child: Text(
            isAr
                ? 'سجل الأصل (${posTxs.length})'
                : 'History (${posTxs.length})',
            style: sectionTitleStyle,
          ),
        ),
        if (posTxs.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(18),
              border: isIOS ? Border.all(color: cardBorderColor) : null,
            ),
            child: Text(
              isAr ? 'لا توجد حركات لهذا الأصل.' : 'No history yet.',
              style: TextStyle(color: mutedColor, fontSize: 14),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(18),
              border: isIOS ? Border.all(color: cardBorderColor) : null,
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < posTxs.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      indent: 62,
                      endIndent: 14,
                      color: dividerColor,
                    ),
                  _buildTxTile(s, posTxs[i]),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildPositionHistoryCard(
    PortfolioDetailsModel details,
    PortfolioPositionModel pos,
    bool isAr,
    bool isDark,
    Color cardColor,
    Color mutedColor,
  ) {
    final marketPoints = _positionHistory
        .where((point) =>
            !point.source.startsWith('trade_') &&
            point.source != 'manual_valuation' &&
            point.source != 'market_snapshot')
        .toList();
    final hasMarketHistory = marketPoints.length >= 2;
    final recordedPoints = details.transactions
        .where((tx) =>
            tx.positionId == pos.id &&
            tx.unitPrice != null &&
            tx.unitPrice! > 0 &&
            (tx.type == 'Buy' ||
                tx.type == 'Sell' ||
                tx.type == 'Valuation' ||
                tx.type == 'OpeningHolding'))
        .map((tx) => MarketPricePoint(
              timestamp: tx.transactionDate,
              price: tx.unitPrice!,
              source: 'recorded_${tx.type.toLowerCase()}',
            ))
        .toList();
    void addSnapshot(double? price, DateTime? timestamp, String source) {
      if (price == null ||
          !price.isFinite ||
          price <= 0 ||
          timestamp == null ||
          recordedPoints.any((point) =>
              point.timestamp.isAtSameMomentAs(timestamp) &&
              point.price == price)) {
        return;
      }
      recordedPoints.add(MarketPricePoint(
        timestamp: timestamp,
        price: price,
        source: source,
      ));
    }
    addSnapshot(pos.currentPrice, pos.marketPriceUpdatedAt, 'market_snapshot');
    addSnapshot(pos.manualUnitPrice, pos.manualValuationUpdatedAt,
        'manual_valuation');
    for (final point in _positionHistory.where((point) =>
        point.source.startsWith('trade_') ||
        point.source == 'manual_valuation' ||
        point.source == 'market_snapshot')) {
      addSnapshot(point.price, point.timestamp, point.source);
    }
    recordedPoints.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    final isRecorded = !hasMarketHistory && recordedPoints.isNotEmpty;
    final points = hasMarketHistory
        ? marketPoints
        : isRecorded
            ? recordedPoints
            : _positionHistory;
    final hasTrend = points.length >= 2;
    final change = hasTrend ? points.last.price - points.first.price : 0.0;
    final changePercent = hasTrend && points.first.price > 0
        ? change / points.first.price * 100
        : 0.0;
    final trendColor = change >= 0
        ? (isDark ? const Color(0xFF4ADE80) : const Color(0xFF16A34A))
        : Colors.redAccent;
    final dateFormat = DateFormat('d MMM', isAr ? 'ar' : 'en');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Platform.isIOS
            ? Border.all(
                color: isDark
                    ? const Color(0xFF2C2C36)
                    : const Color(0xFFE4E4E7),
              )
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  isRecorded
                      ? (isAr ? 'الأسعار المسجلة' : 'Recorded prices')
                      : (isAr ? 'أداء سعر الوحدة' : 'Unit price history'),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : Colors.black,
                  ),
                ),
              ),
              if (!isRecorded)
              for (final days in const [7, 30, 90]) ...[
                if (days != 7) const SizedBox(width: 5),
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {
                    if (days != _positionHistoryDays) {
                      _loadPositionHistory(pos.id, days: days);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: days == _positionHistoryDays
                          ? (isDark ? const Color(0xFF303036) : const Color(0xFFF2F2F7))
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${days}D',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: days == _positionHistoryDays
                            ? FontWeight.w800
                            : FontWeight.w600,
                        color: days == _positionHistoryDays
                            ? (isDark ? Colors.white : Colors.black)
                            : mutedColor,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (_positionHistoryLoading && !isRecorded) ...[
            const SizedBox(height: 36),
            const Center(child: CircularProgressIndicator(strokeWidth: 2)),
            const SizedBox(height: 36),
          ] else if (_positionHistoryError != null && !isRecorded) ...[
            const SizedBox(height: 18),
            Text(
              isAr ? 'تعذّر تحميل سجل الأسعار' : 'Could not load price history',
              textAlign: TextAlign.center,
              style: TextStyle(color: mutedColor, fontSize: 12.5),
            ),
            Center(
              child: TextButton(
                onPressed: () => _loadPositionHistory(pos.id),
                child: Text(isAr ? 'إعادة المحاولة' : 'Retry'),
              ),
            ),
          ] else if (points.isEmpty) ...[
            const SizedBox(height: 25),
            Icon(
              Icons.show_chart_rounded,
              size: 23,
              color: mutedColor,
            ),
            const SizedBox(height: 9),
            Text(
              isAr
                  ? 'لا توجد أسعار تاريخية لهذه الفترة'
                  : 'No historical prices for this period',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: mutedColor,
              ),
            ),
            const SizedBox(height: 25),
          ] else ...[
            const SizedBox(height: 15),
            Row(
              children: [
                Text(
                  _fmtMoney(points.last.price, pos.currency),
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : Colors.black,
                  ),
                ),
                const Spacer(),
                if (hasTrend)
                  Text(
                    '${change >= 0 ? '+' : ''}${changePercent.toStringAsFixed(1)}%',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: trendColor,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (hasTrend)
              _InteractivePositionChart(
                points: points,
                currency: pos.currency,
                isDark: isDark,
                isAr: isAr,
                isRecorded: isRecorded,
                dateFormat: dateFormat,
                fmtMoney: _fmtMoney,
              )
            else ...[
              SizedBox(
                height: 82,
                child: CustomPaint(
                  painter: _PositionHistoryPainter(
                    points: points,
                    isDark: isDark,
                    isRecorded: isRecorded,
                  ),
                ),
              ),
              Text(
                dateFormat.format(points.first.timestamp.toLocal()),
                textAlign: TextAlign.center,
                style: TextStyle(color: mutedColor, fontSize: 10.5),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              !hasTrend
                  ? (isAr
                      ? 'سعر واحد متاح؛ تظهر حركة السعر عند توفر سعر ثانٍ'
                      : 'One price available; a second price is needed to show a trend')
                  : isRecorded
                      ? (isAr
                          ? 'نقاط من التداولات والتقييمات وآخر سعر متاح؛ الخط المتقطع لا يمثل أسعارًا يومية'
                          : 'Trades, valuations and latest price; the dashed line is not daily market history')
                      : (isAr
                          ? 'أسعار سوق تاريخية'
                          : 'Historical market prices'),
              style: TextStyle(color: mutedColor, fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTxTile(
      PortfolioSummaryModel summary, PortfolioTransactionModel tx) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isIOS = Platform.isIOS;
    final fieldFill =
        isDark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7);
    final mutedColor =
        isDark ? Colors.grey[400]! : const Color(0xFF8E8E93);
    final isLocked = tx.isLocked || summary.isReadOnly;
    final canEdit = !isLocked;
    final dateStr =
        DateFormat('MMM d, yyyy').format(tx.transactionDate.toLocal());
    final priceLabel = (tx.type == 'Buy' || tx.type == 'Sell')
        ? (tx.unitPrice != null ? ' · @ ${tx.unitPrice}' : '')
        : (tx.type == 'Valuation' && tx.unitPrice != null
            ? ' · @ ${tx.unitPrice}'
            : '');

    IconData txIcon;
    Color? txColor;
    switch (tx.type.toLowerCase()) {
      case 'buy':
        txIcon = isIOS
            ? CupertinoIcons.arrow_down_left
            : Icons.south_west_rounded;
        txColor = const Color(0xFF16A34A);
        break;
      case 'sell':
        txIcon = isIOS
            ? CupertinoIcons.arrow_up_right
            : Icons.north_east_rounded;
        txColor = Colors.redAccent;
        break;
      case 'valuation':
        txIcon = isIOS
            ? CupertinoIcons.slider_horizontal_3
            : Icons.price_change_outlined;
        txColor = null;
        break;
      default:
        txIcon = isIOS
            ? CupertinoIcons.arrow_left_right
            : Icons.swap_horiz_rounded;
        txColor = null;
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: canEdit ? () => _openEditTxDialog(summary, tx) : null,
        onLongPress: canEdit
            ? () {
                HapticFeedback.mediumImpact();
                _confirmDeleteTx(summary, tx);
              }
            : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: txColor != null
                      ? txColor.withValues(alpha: 0.12)
                      : fieldFill,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Icon(
                  txIcon,
                  size: 17,
                  color: txColor ?? (isDark ? Colors.white : Colors.black),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${tx.type}${tx.symbol != null ? ' · ${tx.symbol}' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                        color: isDark ? Colors.white : Colors.black,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$dateStr'
                      '${tx.quantity != null ? ' · ${tx.quantity}' : ''}'
                      '$priceLabel'
                      '${tx.fundingAccountName != null ? ' · ${tx.fundingAccountName}' : ''}'
                      '${tx.feeAmount > 0 ? ' · Fee ${tx.feeAmount}' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: mutedColor),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _fmtMoney(tx.grossAmount, tx.currency),
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14.5,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
              if (isLocked)
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 6),
                  child: Icon(
                    isIOS ? CupertinoIcons.lock_fill : Icons.lock_outline_rounded,
                    size: 15,
                    color: mutedColor,
                  ),
                )
              else if (canEdit) ...[
                const SizedBox(width: 6),
                Icon(
                  appForwardIconOf(context),
                  size: 15,
                  color: mutedColor.withValues(alpha: 0.7),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openCashTransferSheet(
    PortfolioSummaryModel summary, {
    required bool isTopUp,
  }) async {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    if (_liquidAccounts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'أنشئ حساباً نقدياً أو بنكياً أو محفظة إلكترونية أولاً.'
                : 'Create a Cash, Bank, or E-Wallet account first.',
          ),
        ),
      );
      return;
    }

    final portfolioAcc = widget.allAccounts
            .where((a) => int.tryParse(a.id) == summary.accountId)
            .firstOrNull ??
        AccountItem(
          id: summary.accountId.toString(),
          name: summary.name,
          type: 'portfolio',
          balance: summary.cashBalance,
          currency: summary.currency,
          icon: Icons.candlestick_chart_rounded,
        );

    await HomeTab.showAssetCapitalSheet(
      context,
      assetAccount: portfolioAcc,
      availableFinancialAccounts: _liquidAccounts,
      currency: summary.currency,
      initialIsTopUp: isTopUp,
      recoverableCapital: summary.cashBalance,
      fetchExchangeRate: AccountRepository().getExchangeRate,
      onSubmit: ({
        required bool isTopUp,
        required double amount,
        required String title,
        required String note,
        required DateTime date,
        required String? financialAccountId,
        required double? exchangeRate,
        double? newAssetValue,
      }) async {
        final accId = int.tryParse(financialAccountId ?? '') ?? 0;
        if (isTopUp) {
          await _repo.topUpCash(
            portfolioAccountId: summary.accountId,
            amount: amount,
            fundingAccountId: accId,
            executionExchangeRate: exchangeRate,
            note: note,
          );
        } else {
          await _repo.withdrawCash(
            portfolioAccountId: summary.accountId,
            amount: amount,
            fundingAccountId: accId,
            executionExchangeRate: exchangeRate,
            note: note,
          );
        }
        widget.onChanged?.call();
        await _load();
        if (mounted) {
          MessageService.showSuccess(
            context: context,
            message: isTopUp
                ? (isAr ? 'تم إيداع النقد بنجاح' : 'Cash topped up successfully')
                : (isAr ? 'تم سحب النقد بنجاح' : 'Cash withdrawn successfully'),
          );
        }
      },
    );
  }

  Future<void> _openBuySheet(
    PortfolioSummaryModel summary, {
    PortfolioPositionModel? prefillPosition,
  }) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final result = Platform.isIOS
        ? await GlassModalSheet.show<int>(
            context: context,
            useRootNavigator: true,
            platformViewBackdrop: false,
            halfSize: 0.72,
            fullSize: 0.89,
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
            builder: (sheetCtx) => Material(
              type: MaterialType.transparency,
              child: DefaultTextStyle(
                style: Theme.of(sheetCtx)
                    .textTheme
                    .bodyMedium!
                    .copyWith(decoration: TextDecoration.none),
                child: AddStocksCryptoFlowSheet(
                  userCurrency: summary.currency,
                  initialPortfolioId: summary.accountId,
                  initialPosition: prefillPosition,
                  inGlassSheet: true,
                ),
              ),
            ),
          )
        : showModalBottomSheet<int>(
            context: context,
            isScrollControlled: true,
            useSafeArea: false,
            backgroundColor: Colors.transparent,
            builder: (_) => AddStocksCryptoFlowSheet(
              userCurrency: summary.currency,
              initialPortfolioId: summary.accountId,
              initialPosition: prefillPosition,
            ),
          );
    if (result != null && mounted) {
      widget.onChanged?.call();
      await _load();
    }
  }

  Future<T?> _showStyledSubSheet<T>({
    required Widget Function(BuildContext sheetCtx) builder,
    double halfSize = 0.62,
    double fullSize = 0.89,
    GlassSheetState initialState = GlassSheetState.half,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isIOS = Platform.isIOS;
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
            child: SingleChildScrollView(
              child: builder(sheetCtx),
            ),
          ),
        ),
      );
    }

    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor:
          isDark ? const Color(0xFF16161A) : const Color(0xFFF7F8F8),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(child: builder(ctx)),
      ),
    );
  }

  Widget _buildSheetHeader(
    BuildContext sheetCtx, {
    required String title,
    required String subtitle,
    Widget? trailing,
  }) {
    final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
    final isIOS = Platform.isIOS;
    final mutedColor =
        isDark ? Colors.grey[400]! : const Color(0xFF8E8E93);
    return Column(
      children: [
        if (!isIOS) ...[
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: mutedColor.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        Row(
          children: [
            if (isIOS)
              GlassButton(
                width: 44,
                height: 44,
                shape: const LiquidOval(),
                useOwnLayer: true,
                quality: GlassQuality.premium,
                settings: isDark
                    ? LiquidGlassSettings.ios27Dark
                    : LiquidGlassSettings.ios27Light,
                onTap: () => Navigator.pop(sheetCtx),
                icon: Icon(
                  CupertinoIcons.xmark,
                  size: 20,
                  color: isDark ? Colors.white : const Color(0xFF09090B),
                ),
              )
            else
              IconButton(
                onPressed: () => Navigator.pop(sheetCtx),
                icon: const Icon(Icons.close_rounded),
              ),
            Expanded(
              child: Column(
                children: [
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : Colors.black,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: mutedColor),
                  ),
                ],
              ),
            ),
            trailing ?? const SizedBox(width: 44),
          ],
        ),
      ],
    );
  }

  Widget _buildSheetNumberField({
    required TextEditingController controller,
    required String label,
    required bool isDark,
    String? prefixText,
    String? suffixText,
    String? optionalTag,
    double fontSize = 16,
    bool onSheetSurface = false,
    ValueChanged<String>? onChanged,
  }) {
    final isIOS = Platform.isIOS;
    final mutedColor =
        isDark ? Colors.grey[400]! : const Color(0xFF8E8E93);
    final fieldFill = onSheetSurface
        ? (isDark ? const Color(0xFF232329) : Colors.white)
        : (isDark ? const Color(0xFF2C2C32) : const Color(0xFFEDEFF3));
    final fieldBorder = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : Colors.black.withValues(alpha: 0.07);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: onSheetSurface ? 14 : 12.5,
                fontWeight: onSheetSurface ? FontWeight.w700 : FontWeight.w600,
                color: onSheetSurface
                    ? (isDark ? Colors.white : Colors.black)
                    : mutedColor,
              ),
            ),
            if (optionalTag != null) ...[
              const SizedBox(width: 6),
              Text(
                optionalTag,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: mutedColor,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: fieldFill,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: fieldBorder),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          child: Row(
            children: [
              if (prefixText != null) ...[
                Text(
                  prefixText,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: mutedColor,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: AppAdaptiveTextField(
                  controller: controller,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: const [MoneyInputFormatter(maxDecimals: 6)],
                  onChanged: onChanged,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  style: TextStyle(
                    fontSize: fontSize,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : Colors.black,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  decoration: isIOS
                      ? const BoxDecoration(color: Colors.transparent)
                      : const InputDecoration(
                          border: InputBorder.none,
                          filled: false,
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(vertical: 12),
                        ),
                ),
              ),
              if (suffixText != null) ...[
                const SizedBox(width: 8),
                Text(
                  suffixText,
                  style: TextStyle(
                    fontSize: 13,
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

  String _formatCleanQty(double val) {
    if (val == val.roundToDouble()) return val.toInt().toString();
    return val
        .toStringAsFixed(6)
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }

  Future<AccountItem?> _pickLiquidAccountSheet(AccountItem? current) async {
    final isAr = Localizations.localeOf(context)
        .languageCode
        .toLowerCase()
        .startsWith('ar');
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? const Color(0xFF1F1F23) : Colors.white;
    final cardBorderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.06);
    final mutedColor =
        isDark ? Colors.grey[400]! : const Color(0xFF8E8E93);
    final fieldFill =
        isDark ? const Color(0xFF26262B) : const Color(0xFFEDEFF3);
    final dividerColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : const Color(0xFFE5E5EA);

    return _showStyledSubSheet<AccountItem>(
      halfSize: 0.62,
      fullSize: 0.85,
      builder: (sheetCtx) => Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          MediaQuery.paddingOf(sheetCtx).bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildSheetHeader(
              sheetCtx,
              title: isAr ? 'اختر حساب الإيداع' : 'Select Account',
              subtitle: isAr
                  ? 'الحساب الذي سيُودَع فيه عائد البيع'
                  : 'Account to receive sale proceeds',
            ),
            const SizedBox(height: 16),
            Container(
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: cardBorderColor),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (var i = 0; i < _liquidAccounts.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: dividerColor),
                    Builder(builder: (_) {
                      final acc = _liquidAccounts[i];
                      final isSelected = current?.id == acc.id;
                      return Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => Navigator.of(sheetCtx).pop(acc),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 12),
                            child: Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: fieldFill,
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                  alignment: Alignment.center,
                                  child: Icon(
                                    acc.icon,
                                    size: 18,
                                    color: isDark
                                        ? Colors.white
                                        : const Color(0xFF111111),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        acc.name,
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
                                        '${NumberFormat('#,##0.##').format(acc.balance)} ${acc.currency}',
                                        style: TextStyle(
                                            fontSize: 12, color: mutedColor),
                                      ),
                                    ],
                                  ),
                                ),
                                if (isSelected)
                                  Icon(
                                    Platform.isIOS
                                        ? CupertinoIcons.check_mark_circled_solid
                                        : Icons.check_circle_rounded,
                                    size: 20,
                                    color: isDark
                                        ? Colors.white
                                        : const Color(0xFF111111),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openSellSheet(
    PortfolioSummaryModel summary,
    List<PortfolioPositionModel> positions,
  ) async {
    final isAr = Localizations.localeOf(context)
        .languageCode
        .toLowerCase()
        .startsWith('ar');
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isIOS = Platform.isIOS;
    final cardColor = isDark ? const Color(0xFF1F1F23) : Colors.white;
    final cardBorderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.06);
    final mutedColor =
        isDark ? Colors.grey[400]! : const Color(0xFF8E8E93);

    PortfolioPositionModel selected = positions.first;
    final qtyCtrl = TextEditingController();
    final priceCtrl = TextEditingController(
      text: selected.currentPrice?.toString() ?? '',
    );
    final feeCtrl = TextEditingController(text: '0');
    final fxCtrl = TextEditingController();
    DateTime sellDate = DateTime.now();
    String settlementMode = 'portfolio_cash';
    AccountItem? destAcc =
        _liquidAccounts.isNotEmpty ? _liquidAccounts.first : null;
    double? selectedPct;

    final ok = await _showStyledSubSheet<bool>(
      halfSize: 0.80,
      fullSize: 0.89,
      initialState: GlassSheetState.full,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          final qtyVal = MoneyFormatter.parse(qtyCtrl.text) ?? 0;
          final priceVal = MoneyFormatter.parse(priceCtrl.text) ?? -1;
          final feeVal = MoneyFormatter.parse(feeCtrl.text) ?? 0;
          final netProceeds =
              (qtyVal > 0 && priceVal >= 0) ? (qtyVal * priceVal - feeVal) : null;
          final canSubmit =
              qtyVal > 0 && qtyVal <= selected.quantity + 1e-9 && priceVal >= 0;
          final needsFx = (settlementMode == 'portfolio_cash' &&
                  selected.currency.toUpperCase() !=
                      summary.currency.toUpperCase()) ||
              (settlementMode == 'liquid_account' &&
                  destAcc != null &&
                  destAcc!.currency.toUpperCase() !=
                      selected.currency.toUpperCase());

          Widget pctChip(String label, double pct) {
            final active = selectedPct == pct;
            return Expanded(
              child: Material(
                color: active
                    ? (isDark ? Colors.white : const Color(0xFF111111))
                    : cardColor,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    setSheetState(() {
                      selectedPct = pct;
                      qtyCtrl.text = _formatCleanQty(selected.quantity * pct);
                    });
                  },
                  child: Container(
                    height: 34,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: active
                          ? null
                          : Border.all(color: cardBorderColor),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                        color: active
                            ? (isDark ? Colors.black : Colors.white)
                            : (isDark ? Colors.white : const Color(0xFF111111)),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              22,
              16,
              MediaQuery.viewInsetsOf(sheetCtx).bottom +
                  MediaQuery.paddingOf(sheetCtx).bottom +
                  20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildSheetHeader(
                  sheetCtx,
                  title: isAr ? 'بيع أصل' : 'Sell Position',
                  subtitle: selected.name.isNotEmpty
                      ? '${selected.symbol} · ${selected.name}'
                      : selected.symbol,
                ),
                const SizedBox(height: 16),
                if (positions.length > 1) ...[
                  if (isIOS)
                    Material(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () async {
                          final chosen =
                              await showCupertinoModalPopup<PortfolioPositionModel>(
                            context: sheetCtx,
                            builder: (ctx) => CupertinoActionSheet(
                              title: Text(
                                isAr ? 'اختر الأصل' : 'Select Position',
                              ),
                              actions: positions
                                  .map((p) => CupertinoActionSheetAction(
                                        onPressed: () =>
                                            Navigator.of(ctx).pop(p),
                                        child: Text(
                                          '${p.symbol} (${_formatCleanQty(p.quantity)})',
                                          style: TextStyle(
                                            fontWeight: p.id == selected.id
                                                ? FontWeight.w700
                                                : FontWeight.w400,
                                          ),
                                        ),
                                      ))
                                  .toList(),
                              cancelButton: CupertinoActionSheetAction(
                                isDefaultAction: true,
                                onPressed: () => Navigator.of(ctx).pop(),
                                child: Text(isAr ? 'إلغاء' : 'Cancel'),
                              ),
                            ),
                          );
                          if (chosen != null) {
                            setSheetState(() {
                              selected = chosen;
                              selectedPct = null;
                              qtyCtrl.clear();
                              priceCtrl.text =
                                  chosen.currentPrice?.toString() ?? '';
                            });
                          }
                        },
                        child: Container(
                          height: 48,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: cardBorderColor),
                          ),
                          child: Row(
                            children: [
                              _buildAssetBadge(
                                selected.symbol,
                                selected.assetClass,
                                isDark,
                                market: selected.market,
                                size: 30,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  '${selected.symbol} (${_formatCleanQty(selected.quantity)})',
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                    color:
                                        isDark ? Colors.white : Colors.black,
                                  ),
                                ),
                              ),
                              Icon(
                                CupertinoIcons.chevron_up_chevron_down,
                                size: 15,
                                color: mutedColor,
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 4),
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: cardBorderColor),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<PortfolioPositionModel>(
                          value: selected,
                          isExpanded: true,
                          dropdownColor: cardColor,
                          items: positions
                              .map((p) => DropdownMenuItem(
                                    value: p,
                                    child: Text(
                                      '${p.symbol} (${_formatCleanQty(p.quantity)})',
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w600,
                                        color: isDark
                                            ? Colors.white
                                            : Colors.black,
                                      ),
                                    ),
                                  ))
                              .toList(),
                          onChanged: (v) {
                            if (v == null) return;
                            setSheetState(() {
                              selected = v;
                              selectedPct = null;
                              qtyCtrl.clear();
                              priceCtrl.text =
                                  v.currentPrice?.toString() ?? '';
                            });
                          },
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                ] else ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: cardBorderColor),
                    ),
                    child: Row(
                      children: [
                        _buildAssetBadge(
                          selected.symbol,
                          selected.assetClass,
                          isDark,
                          market: selected.market,
                          size: 34,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isAr ? 'المتاح للبيع' : 'Available to sell',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: isDark ? Colors.white : Colors.black,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${_formatCleanQty(selected.quantity)} ${isAr ? 'وحدة' : 'units'}${selected.currentPrice != null ? ' · ${_fmtMoney(selected.currentPrice!, selected.currency)}' : ''}',
                                style:
                                    TextStyle(fontSize: 12, color: mutedColor),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Row(
                  children: [
                    pctChip('25%', 0.25),
                    const SizedBox(width: 8),
                    pctChip('50%', 0.50),
                    const SizedBox(width: 8),
                    pctChip('75%', 0.75),
                    const SizedBox(width: 8),
                    pctChip(isAr ? 'الكل' : 'All', 1.0),
                  ],
                ),
                const SizedBox(height: 18),
                _buildSheetNumberField(
                  controller: qtyCtrl,
                  label: isAr ? 'الكمية المباعة' : 'Sell Quantity',
                  suffixText: selected.assetClass.toLowerCase() == 'crypto'
                      ? selected.symbol
                      : (isAr ? 'سهم' : 'shares'),
                  isDark: isDark,
                  onSheetSurface: true,
                  onChanged: (_) => setSheetState(() => selectedPct = null),
                ),
                const SizedBox(height: 14),
                _buildSheetNumberField(
                  controller: priceCtrl,
                  label: isAr ? 'سعر بيع الوحدة' : 'Sell Unit Price',
                  prefixText: selected.currency,
                  isDark: isDark,
                  onSheetSurface: true,
                  onChanged: (_) => setSheetState(() {}),
                ),
                const SizedBox(height: 14),
                _buildSheetNumberField(
                  controller: feeCtrl,
                  label: isAr ? 'الرسوم' : 'Fees',
                  optionalTag: isAr ? '(اختياري)' : '(optional)',
                  prefixText: selected.currency,
                  isDark: isDark,
                  onSheetSurface: true,
                  onChanged: (_) => setSheetState(() {}),
                ),
                const SizedBox(height: 18),
                Text(
                  isAr ? 'إيداع العائد في' : 'Deposit Proceeds To',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : Colors.black,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Material(
                        color: settlementMode == 'portfolio_cash'
                            ? (isDark ? Colors.white : const Color(0xFF111111))
                            : cardColor,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => setSheetState(
                              () => settlementMode = 'portfolio_cash'),
                          child: Container(
                            height: 44,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: settlementMode == 'portfolio_cash'
                                  ? null
                                  : Border.all(color: cardBorderColor),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              isAr ? 'نقد المحفظة' : 'Portfolio Cash',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: settlementMode == 'portfolio_cash'
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                                color: settlementMode == 'portfolio_cash'
                                    ? (isDark ? Colors.black : Colors.white)
                                    : mutedColor,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Material(
                        color: settlementMode == 'liquid_account'
                            ? (isDark ? Colors.white : const Color(0xFF111111))
                            : cardColor,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => setSheetState(
                              () => settlementMode = 'liquid_account'),
                          child: Container(
                            height: 44,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: settlementMode == 'liquid_account'
                                  ? null
                                  : Border.all(color: cardBorderColor),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              isAr ? 'حساب بنكي' : 'Liquid Account',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: settlementMode == 'liquid_account'
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                                color: settlementMode == 'liquid_account'
                                    ? (isDark ? Colors.black : Colors.white)
                                    : mutedColor,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (settlementMode == 'liquid_account' &&
                    _liquidAccounts.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Material(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () async {
                        final chosen = await _pickLiquidAccountSheet(destAcc);
                        if (chosen != null) {
                          setSheetState(() => destAcc = chosen);
                        }
                      },
                      child: Container(
                        height: 48,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: cardBorderColor),
                        ),
                        child: Row(
                          children: [
                            if (destAcc != null) ...[
                              Icon(
                                destAcc!.icon,
                                size: 18,
                                color: isDark
                                    ? Colors.white
                                    : const Color(0xFF111111),
                              ),
                              const SizedBox(width: 10),
                            ],
                            Expanded(
                              child: Text(
                                destAcc != null
                                    ? '${destAcc!.name} (${destAcc!.currency})'
                                    : (isAr
                                        ? 'اختر الحساب'
                                        : 'Select Account'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: isDark ? Colors.white : Colors.black,
                                ),
                              ),
                            ),
                            Icon(
                              appForwardIconOf(sheetCtx),
                              size: 15,
                              color: mutedColor,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
                if (needsFx) ...[
                  const SizedBox(height: 12),
                  _buildSheetNumberField(
                    controller: fxCtrl,
                    label: settlementMode == 'liquid_account' && destAcc != null
                        ? 'Rate (1 ${destAcc!.currency} = ? ${selected.currency})'
                        : 'Rate (1 ${summary.currency} = ? ${selected.currency})',
                    isDark: isDark,
                    onSheetSurface: true,
                  ),
                ],
                const SizedBox(height: 10),
                Builder(
                  builder: (dateRowCtx) => Material(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () async {
                        FocusScope.of(dateRowCtx).unfocus();
                        HapticFeedback.selectionClick();
                        final picked = isIOS
                            ? await HomeTab.showFloatingDatePicker(
                                context: dateRowCtx,
                                initialDate: sellDate,
                                isDarkMode: isDark,
                                isAr: isAr,
                                themeColor:
                                    isDark ? Colors.white : Colors.black,
                                minimumDate: DateTime(2000),
                                maximumDate: DateTime.now(),
                              )
                            : await showDatePicker(
                                context: dateRowCtx,
                                initialDate: sellDate,
                                firstDate: DateTime(2000),
                                lastDate: DateTime.now(),
                              );
                        if (picked != null) {
                          final now = DateTime.now();
                          final isPast = picked.year != now.year ||
                              picked.month != now.month ||
                              picked.day != now.day;
                          setSheetState(() {
                            sellDate = picked;
                            if (isPast) priceCtrl.clear();
                          });
                        }
                      },
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: cardBorderColor),
                        ),
                        child: Row(
                          children: [
                            Text(
                              isAr ? 'تاريخ البيع' : 'Sale Date',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: isDark ? Colors.white : Colors.black,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              DateFormat('yyyy-MM-dd').format(sellDate),
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: mutedColor,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              appForwardIconOf(dateRowCtx),
                              size: 15,
                              color: mutedColor,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 52,
                  child: Material(
                    color: canSubmit
                        ? (isDark ? Colors.white : Colors.black)
                        : (isDark
                            ? Colors.white.withValues(alpha: 0.16)
                            : Colors.black.withValues(alpha: 0.14)),
                    borderRadius: BorderRadius.circular(26),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(26),
                      onTap: canSubmit
                          ? () => Navigator.pop(sheetCtx, true)
                          : null,
                      child: Center(
                        child: Text(
                          netProceeds != null
                              ? '${isAr ? 'تأكيد البيع' : 'Confirm Sale'} · ${_fmtMoney(netProceeds, selected.currency)}'
                              : (isAr ? 'تأكيد البيع' : 'Confirm Sale'),
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: canSubmit
                                ? (isDark ? Colors.black : Colors.white)
                                : mutedColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (!isIOS) const SizedBox(height: 4),
              ],
            ),
          );
        },
      ),
    );

    final qty = MoneyFormatter.parse(qtyCtrl.text) ?? 0;
    final price = MoneyFormatter.parse(priceCtrl.text) ?? -1;
    final fee = MoneyFormatter.parse(feeCtrl.text) ?? 0;
    final fx = MoneyFormatter.parse(fxCtrl.text);

    qtyCtrl.dispose();
    priceCtrl.dispose();
    feeCtrl.dispose();
    fxCtrl.dispose();

    if (ok != true || !mounted) return;
    if (qty <= 0 || price < 0) return;

    try {
      await _repo.sellPosition(
        portfolioAccountId: summary.accountId,
        positionId: selected.id,
        symbol: selected.symbol,
        quantity: qty,
        unitPrice: price,
        feeAmount: fee,
        settlementMode: settlementMode,
        fundingAccountId: settlementMode == 'liquid_account' && destAcc != null
            ? int.tryParse(destAcc!.id)
            : null,
        executionExchangeRate: fx,
        transactionDate: sellDate,
      );
      widget.onChanged?.call();
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _openValuationDialog(
    PortfolioSummaryModel summary,
    PortfolioPositionModel pos,
  ) async {
    final isAr = Localizations.localeOf(context)
        .languageCode
        .toLowerCase()
        .startsWith('ar');
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? const Color(0xFF1F1F23) : Colors.white;
    final cardBorderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.06);
    final mutedColor =
        isDark ? Colors.grey[400]! : const Color(0xFF8E8E93);
    final pillBg =
        isDark ? const Color(0xFF26262B) : const Color(0xFFEDEFF3);

    final priceCtrl =
        TextEditingController(text: pos.currentPrice?.toString() ?? '');

    final ok = await _showStyledSubSheet<bool>(
      halfSize: 0.56,
      fullSize: 0.78,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          final parsed = MoneyFormatter.parse(priceCtrl.text);
          final canSave = parsed != null && parsed >= 0;
          final newTotal =
              (canSave && pos.quantity > 0) ? parsed * pos.quantity : null;
          final oldTotal = (pos.currentPrice != null && pos.quantity > 0)
              ? pos.currentPrice! * pos.quantity
              : null;
          final delta = (newTotal != null && oldTotal != null)
              ? (newTotal - oldTotal)
              : null;

          return Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              22,
              16,
              MediaQuery.viewInsetsOf(sheetCtx).bottom +
                  MediaQuery.paddingOf(sheetCtx).bottom +
                  20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildSheetHeader(
                  sheetCtx,
                  title: isAr ? 'تحديث السعر' : 'Update Price',
                  subtitle:
                      '${pos.symbol} · ${_formatCleanQty(pos.quantity)} ${isAr ? 'وحدة' : 'units'}',
                ),
                const SizedBox(height: 16),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: cardBorderColor),
                  ),
                  child: Row(
                    children: [
                      _buildAssetBadge(
                        pos.symbol,
                        pos.assetClass,
                        isDark,
                        market: pos.market,
                        size: 34,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isAr
                                  ? 'السعر المسجل حالياً'
                                  : 'Current Recorded Price',
                              style: TextStyle(fontSize: 12, color: mutedColor),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              pos.currentPrice != null
                                  ? _fmtMoney(pos.currentPrice!, pos.currency)
                                  : '—',
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                                color: isDark ? Colors.white : Colors.black,
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: pillBg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          pos.activePriceSourceType == 'manual'
                              ? (isAr ? 'يدوي' : 'Manual')
                              : (isAr ? 'سوق' : 'Market'),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: mutedColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                _buildSheetNumberField(
                  controller: priceCtrl,
                  label: isAr
                      ? 'سعر الوحدة الجديد'
                      : 'New Unit Price',
                  prefixText: pos.currency,
                  fontSize: 20,
                  isDark: isDark,
                  onSheetSurface: true,
                  onChanged: (_) => setSheetState(() {}),
                ),
                if (newTotal != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: cardBorderColor),
                    ),
                    child: Row(
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isAr
                                  ? 'القيمة الإجمالية بعد التحديث'
                                  : 'New Position Value',
                              style: TextStyle(fontSize: 12, color: mutedColor),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _fmtMoney(newTotal, pos.currency),
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: isDark ? Colors.white : Colors.black,
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                              ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        if (delta != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: (delta >= 0
                                      ? const Color(0xFF16A34A)
                                      : const Color(0xFFEF4444))
                                  .withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${delta >= 0 ? '+' : ''}${_fmtMoney(delta, pos.currency)}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: delta >= 0
                                    ? (isDark
                                        ? const Color(0xFF4ADE80)
                                        : const Color(0xFF15803D))
                                    : const Color(0xFFEF4444),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                SizedBox(
                  height: 52,
                  child: Material(
                    color: canSave
                        ? (isDark ? Colors.white : Colors.black)
                        : (isDark
                            ? Colors.white.withValues(alpha: 0.16)
                            : Colors.black.withValues(alpha: 0.14)),
                    borderRadius: BorderRadius.circular(25),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(25),
                      onTap: canSave
                          ? () => Navigator.pop(sheetCtx, true)
                          : null,
                      child: Center(
                        child: Text(
                          isAr ? 'حفظ السعر' : 'Save Price',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: canSave
                                ? (isDark ? Colors.black : Colors.white)
                                : mutedColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    final p = MoneyFormatter.parse(priceCtrl.text);
    priceCtrl.dispose();

    if (ok != true || !mounted || p == null || p < 0) return;

    try {
      await _repo.updatePositionValuation(
        portfolioAccountId: summary.accountId,
        positionId: pos.id,
        currentPrice: p,
      );
      widget.onChanged?.call();
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _openHistoryDialog(
    PortfolioSummaryModel summary,
    PortfolioPositionModel pos,
  ) async {
    final isAr = Localizations.localeOf(context)
        .languageCode
        .toLowerCase()
        .startsWith('ar');
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? const Color(0xFF1F1F23) : Colors.white;
    final cardBorderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.06);
    final mutedColor =
        isDark ? Colors.grey[400]! : const Color(0xFF8E8E93);
    final dividerColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : const Color(0xFFE5E5EA);
    final pillBg =
        isDark ? const Color(0xFF26262B) : const Color(0xFFEDEFF3);

    try {
      final points = await _repo.getPositionHistory(
        portfolioAccountId: summary.accountId,
        positionId: pos.id,
      );
      if (!mounted) return;

      final reversed = points.reversed.toList();
      final latest = reversed.isNotEmpty ? reversed.first : null;
      final oldest = reversed.isNotEmpty ? reversed.last : null;
      final pctChange = (latest != null && oldest != null && oldest.price > 0)
          ? ((latest.price - oldest.price) / oldest.price) * 100
          : null;
      final isUp = (pctChange ?? 0) >= 0;
      final trendColor = isUp
          ? (isDark ? const Color(0xFF34D399) : const Color(0xFF16A34A))
          : const Color(0xFFEF4444);

      await _showStyledSubSheet<void>(
        halfSize: 0.64,
        fullSize: 0.89,
        builder: (sheetCtx) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            12,
            16,
            MediaQuery.paddingOf(sheetCtx).bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildSheetHeader(
                sheetCtx,
                title: isAr ? 'سجل الأسعار' : 'Price History',
                subtitle: '${pos.symbol} · ${pos.name}',
              ),
              const SizedBox(height: 16),
              if (points.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: cardBorderColor),
                  ),
                  child: Text(
                    isAr
                        ? 'لا يوجد سجل أسعار سوقي أو تقييمات مسجلة بعد.'
                        : 'No verified market history or recorded valuations yet.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13.5, color: mutedColor),
                  ),
                )
              else ...[
                if (latest != null)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: cardBorderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isAr
                                      ? 'أحدث تقييم مسجل'
                                      : 'Latest Recorded Price',
                                  style:
                                      TextStyle(fontSize: 12, color: mutedColor),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _fmtMoney(latest.price, pos.currency),
                                  style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                    color:
                                        isDark ? Colors.white : Colors.black,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const Spacer(),
                            if (pctChange != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: trendColor.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  '${isUp ? '+' : ''}${pctChange.toStringAsFixed(2)}%',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: trendColor,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        if (points.length >= 2) ...[
                          const SizedBox(height: 12),
                          SizedBox(
                            height: 42,
                            child: CustomPaint(
                              painter: _MiniPriceSparklinePainter(
                                values: points.map((e) => e.price).toList(),
                                color: trendColor,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
                Container(
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: cardBorderColor),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (var i = 0; i < reversed.length; i++) ...[
                        if (i > 0) Divider(height: 1, color: dividerColor),
                        Builder(builder: (_) {
                          final pt = reversed[i];
                          final isManual =
                              pt.source.toLowerCase().contains('manual');
                          return Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 12),
                            child: Row(
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _fmtMoney(pt.price, pos.currency),
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: isDark
                                            ? Colors.white
                                            : Colors.black,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures()
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      DateFormat('MMM d, HH:mm')
                                          .format(pt.timestamp.toLocal()),
                                      style: TextStyle(
                                          fontSize: 12, color: mutedColor),
                                    ),
                                  ],
                                ),
                                const Spacer(),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: isManual
                                        ? pillBg
                                        : const Color(0xFF10B981)
                                            .withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    isManual
                                        ? (isAr ? 'يدوي' : 'Manual')
                                        : (isAr ? 'السوق' : pt.source),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: isManual
                                          ? (isDark
                                              ? const Color(0xFFE5E7EB)
                                              : const Color(0xFF374151))
                                          : (isDark
                                              ? const Color(0xFF34D399)
                                              : const Color(0xFF15803D)),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _openEditTxDialog(
    PortfolioSummaryModel summary,
    PortfolioTransactionModel tx,
  ) async {
    final isAr = Localizations.localeOf(context)
        .languageCode
        .toLowerCase()
        .startsWith('ar');
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isIOS = Platform.isIOS;
    final cardColor = isDark ? const Color(0xFF1F1F23) : Colors.white;
    final cardBorderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.05);
    final mutedColor =
        isDark ? Colors.grey[400]! : const Color(0xFF8E8E93);

    final qtyCtrl = TextEditingController(text: tx.quantity?.toString() ?? '');
    final priceCtrl =
        TextEditingController(text: tx.unitPrice?.toString() ?? '');
    final grossCtrl = TextEditingController(text: tx.grossAmount.toString());
    final feeCtrl = TextEditingController(text: tx.feeAmount.toString());
    final isTransfer = tx.type == 'TopUp' || tx.type == 'Withdraw';

    Widget buildSheetBody(BuildContext sheetCtx) {
      return Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          22,
          16,
          MediaQuery.viewInsetsOf(sheetCtx).bottom +
              MediaQuery.paddingOf(sheetCtx).bottom +
              20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildSheetHeader(
              sheetCtx,
              title: isAr ? 'تعديل العملية' : 'Edit ${tx.type}',
              subtitle:
                  '${tx.type} · ${tx.symbol ?? summary.name} · ${DateFormat('MMM d, yyyy').format(tx.transactionDate.toLocal())}',
              trailing: isIOS
                  ? GlassButton(
                      width: 44,
                      height: 44,
                      shape: const LiquidOval(),
                      useOwnLayer: true,
                      quality: GlassQuality.premium,
                      settings: isDark
                          ? LiquidGlassSettings.ios27Dark
                          : LiquidGlassSettings.ios27Light,
                      onTap: () => Navigator.pop(sheetCtx, 'delete'),
                      icon: const Icon(
                        CupertinoIcons.trash,
                        size: 19,
                        color: Color(0xFFEF4444),
                      ),
                    )
                  : IconButton(
                      onPressed: () => Navigator.pop(sheetCtx, 'delete'),
                      icon: const Icon(
                        Icons.delete_outline,
                        color: Color(0xFFEF4444),
                      ),
                    ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: cardBorderColor),
              ),
              child: Row(
                children: [
                  Text(
                    tx.type,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: tx.type.toLowerCase() == 'buy'
                          ? const Color(0xFF16A34A)
                          : (tx.type.toLowerCase() == 'sell'
                              ? const Color(0xFFEF4444)
                              : (isDark ? Colors.white : Colors.black)),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${isAr ? 'الإجمالي الحالي' : 'Current'}: ${_fmtMoney(tx.grossAmount, tx.currency)}',
                    style: TextStyle(fontSize: 12.5, color: mutedColor),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            if (isTransfer)
              _buildSheetNumberField(
                controller: grossCtrl,
                label: isAr ? 'المبلغ' : 'Amount',
                prefixText: tx.currency,
                isDark: isDark,
                onSheetSurface: true,
              )
            else ...[
              _buildSheetNumberField(
                controller: qtyCtrl,
                label: isAr ? 'الكمية' : 'Quantity',
                isDark: isDark,
                onSheetSurface: true,
              ),
              const SizedBox(height: 14),
              _buildSheetNumberField(
                controller: priceCtrl,
                label: isAr ? 'سعر الوحدة' : 'Unit Price',
                prefixText: tx.currency,
                isDark: isDark,
                onSheetSurface: true,
              ),
              const SizedBox(height: 14),
              _buildSheetNumberField(
                controller: feeCtrl,
                label: isAr ? 'الرسوم' : 'Fees',
                optionalTag: isAr ? '(اختياري)' : '(optional)',
                prefixText: tx.currency,
                isDark: isDark,
                onSheetSurface: true,
              ),
            ],
            const SizedBox(height: 22),
            SizedBox(
              height: 52,
              child: Material(
                color: isDark ? Colors.white : Colors.black,
                borderRadius: BorderRadius.circular(26),
                child: InkWell(
                  borderRadius: BorderRadius.circular(26),
                  onTap: () => Navigator.pop(sheetCtx, 'save'),
                  child: Center(
                    child: Text(
                      isAr ? 'حفظ التعديلات' : 'Save changes',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.black : Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final action = isIOS
        ? await GlassModalSheet.show<String>(
            context: context,
            useRootNavigator: true,
            platformViewBackdrop: false,
            halfSize: 0.62,
            fullSize: 0.85,
            initialState: GlassSheetState.half,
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
                child: SingleChildScrollView(
                  child: buildSheetBody(sheetCtx),
                ),
              ),
            ),
          )
        : await showModalBottomSheet<String>(
            context: context,
            isScrollControlled: true,
            backgroundColor:
                isDark ? const Color(0xFF16161A) : const Color(0xFFF7F8F8),
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            builder: (ctx) => SafeArea(
              child: SingleChildScrollView(child: buildSheetBody(ctx)),
            ),
          );

    if (action == null || !mounted) {
      qtyCtrl.dispose();
      priceCtrl.dispose();
      grossCtrl.dispose();
      feeCtrl.dispose();
      return;
    }

    if (action == 'delete') {
      qtyCtrl.dispose();
      priceCtrl.dispose();
      grossCtrl.dispose();
      feeCtrl.dispose();
      await _confirmDeleteTx(summary, tx);
      return;
    }

    if (action != 'save') return;

    final parsedQty = isTransfer ? null : MoneyFormatter.parse(qtyCtrl.text);
    final parsedPrice =
        isTransfer ? null : MoneyFormatter.parse(priceCtrl.text);
    final parsedGross =
        isTransfer ? MoneyFormatter.parse(grossCtrl.text) : null;
    final parsedFee = isTransfer ? null : MoneyFormatter.parse(feeCtrl.text);

    qtyCtrl.dispose();
    priceCtrl.dispose();
    grossCtrl.dispose();
    feeCtrl.dispose();

    try {
      await _repo.updateTransaction(
        portfolioAccountId: summary.accountId,
        transactionId: tx.id,
        quantity: parsedQty,
        unitPrice: parsedPrice,
        grossAmount: parsedGross,
        feeAmount: parsedFee,
      );
      widget.onChanged?.call();
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _confirmDeleteTx(
    PortfolioSummaryModel summary,
    PortfolioTransactionModel tx,
  ) async {
    final isAr = Localizations.localeOf(context)
        .languageCode
        .toLowerCase()
        .startsWith('ar');
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isIOS = Platform.isIOS;

    bool ok = false;
    if (isIOS) {
      await NeoAlertDialog.show(
        context: context,
        title: isAr ? 'حذف العملية' : 'Delete Transaction',
        message: isAr
            ? 'سيتم عكس تأثير النقد والمراكز على الجانبين. هل أنت متأكد؟'
            : 'This will reverse the cash and position impact on both sides.',
        isDark: isDark,
        actions: [
          NeoDialogAction(
            title: isAr ? 'حذف' : 'Delete',
            role: NeoDialogActionRole.destructive,
            onPressed: () => ok = true,
          ),
          NeoDialogAction(
            title: isAr ? 'إلغاء' : 'Cancel',
            role: NeoDialogActionRole.cancel,
            onPressed: () {},
          ),
        ],
      );
    } else {
      final res = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(isAr ? 'حذف العملية' : 'Delete Transaction'),
          content: Text(
            isAr
                ? 'سيتم عكس تأثير النقد والمراكز على الجانبين. هل أنت متأكد؟'
                : 'This will reverse the cash and position impact on both sides.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(isAr ? 'إلغاء' : 'Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFEF4444),
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(isAr ? 'حذف' : 'Delete'),
            ),
          ],
        ),
      );
      ok = res == true;
    }

    if (!ok || !mounted) return;

    try {
      await _repo.deleteTransaction(
        portfolioAccountId: summary.accountId,
        transactionId: tx.id,
      );
      widget.onChanged?.call();
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<bool> _confirmQuantityDialog(
    PortfolioSummaryModel summary,
    PortfolioPositionModel pos,
  ) async {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final ctrl = TextEditingController(
      text: pos.quantity > 0 ? pos.quantity.toString() : '',
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isAr ? 'تأكيد الكمية الفعلية' : 'Confirm held quantity'),
        content: AppAdaptiveTextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: isAr ? 'الكمية الحالية (${pos.symbol})' : 'Current quantity',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(isAr ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(isAr ? 'تأكيد' : 'Confirm'),
          ),
        ],
      ),
    );
    if (ok != true) return false;
    final qty = double.tryParse(ctrl.text.trim());
    if (qty == null || qty <= 0) return false;
    try {
      await _repo.confirmPositionQuantity(
        portfolioAccountId: summary.accountId,
        positionId: pos.id,
        quantity: qty,
      );
      widget.onChanged?.call();
      await _load();
      return true;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
      return false;
    }
  }

  Future<void> _openLifecycleSheet(
    PortfolioSummaryModel summary,
    List<PortfolioPositionModel> activePositions,
  ) async {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isIOS = Platform.isIOS;
    final isEmpty =
        summary.cashBalance.abs() <= 0.001 && activePositions.isEmpty;

    final title = isAr ? 'أرشفة أو إغلاق المحفظة' : 'Archive or close';
    final message = isEmpty
        ? (isAr
            ? 'اختر الإجراء المناسب لـ "${summary.name}".'
            : 'Choose an action for "${summary.name}".')
        : (isAr
            ? 'اختر الإجراء المناسب لـ "${summary.name}".\n(لإغلاق المحفظة نهائياً اسحب النقد وبِع المراكز أولاً).'
            : 'Choose an action for "${summary.name}".\n(Withdraw cash and sell positions first to close).');

    String? mode;
    if (isIOS) {
      await NeoAlertDialog.show(
        context: context,
        title: title,
        message: message,
        isDark: isDark,
        actions: [
          NeoDialogAction(
            title: isAr ? 'أرشفة المحفظة' : 'Archive portfolio',
            role: NeoDialogActionRole.standard,
            onPressed: () => mode = 'archive',
          ),
          if (isEmpty)
            NeoDialogAction(
              title: isAr ? 'إغلاق المحفظة' : 'Close portfolio',
              role: NeoDialogActionRole.standard,
              onPressed: () => mode = 'close',
            ),
          NeoDialogAction(
            title: isAr ? 'حذف المحفظة كخسارة' : 'Write off portfolio',
            role: NeoDialogActionRole.destructive,
            onPressed: () => mode = 'write_off',
          ),
          NeoDialogAction(
            title: isAr ? 'إلغاء' : 'Cancel',
            role: NeoDialogActionRole.cancel,
            onPressed: () {},
          ),
        ],
      );
    } else {
      mode = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(isAr ? 'إلغاء' : 'Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'archive'),
              child: Text(isAr ? 'أرشفة المحفظة' : 'Archive portfolio'),
            ),
            if (isEmpty)
              TextButton(
                onPressed: () => Navigator.pop(ctx, 'close'),
                child: Text(isAr ? 'إغلاق المحفظة' : 'Close portfolio'),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'write_off'),
              child: Text(
                isAr ? 'حذف المحفظة كخسارة' : 'Write off portfolio',
                style: const TextStyle(color: Color(0xFFEF4444)),
              ),
            ),
          ],
        ),
      );
    }

    if (mode == null || !mounted) return;
    if (mode == 'write_off') {
      bool confirmed = false;
      if (isIOS) {
        await NeoAlertDialog.show(
          context: context,
          title: isAr ? 'تأكيد حذف المحفظة' : 'Confirm Write-Off',
          message: isAr
              ? 'سيتم إزالة المحفظة من صافي الثروة وقفل سجلها نهائياً بدون تعديل أرصدة البنوك. هل أنت متأكد؟'
              : 'This writes off the portfolio from Net Worth and locks history without altering bank balances. Continue?',
          isDark: isDark,
          actions: [
            NeoDialogAction(
              title: isAr ? 'حذف نهائي' : 'Write Off',
              role: NeoDialogActionRole.destructive,
              onPressed: () => confirmed = true,
            ),
            NeoDialogAction(
              title: isAr ? 'إلغاء' : 'Cancel',
              role: NeoDialogActionRole.cancel,
              onPressed: () {},
            ),
          ],
        );
      } else {
        final dlg = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(isAr ? 'تأكيد حذف المحفظة' : 'Confirm Write-Off'),
            content: Text(isAr
                ? 'سيتم إزالة المحفظة من صافي الثروة وقفل سجلها نهائياً بدون تعديل أرصدة البنوك. هل أنت متأكد؟'
                : 'This writes off the portfolio from Net Worth and locks history without altering bank balances. Continue?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(isAr ? 'إلغاء' : 'Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(isAr ? 'حذف نهائي' : 'Write Off'),
              ),
            ],
          ),
        );
        confirmed = dlg == true;
      }
      if (!confirmed || !mounted) return;
    }
    await _applyLifecycle(summary, mode!);
  }

  Future<void> _applyLifecycle(
    PortfolioSummaryModel summary,
    String mode,
  ) async {
    try {
      await _repo.updatePortfolioLifecycle(
        portfolioAccountId: summary.accountId,
        mode: mode,
      );
      widget.onChanged?.call();
      if (!mounted) return;
      if (mode == 'archive' || mode == 'close' || mode == 'write_off') {
        Navigator.of(context).pop();
      } else {
        await _load();
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }
}

class _PortfolioChartWidget extends StatefulWidget {
  final List<PortfolioChartPoint> series;
  final String currency;
  final bool isDark;
  final bool isAr;

  const _PortfolioChartWidget({
    required this.series,
    required this.currency,
    required this.isDark,
    required this.isAr,
  });

  @override
  State<_PortfolioChartWidget> createState() => _PortfolioChartWidgetState();
}

class _PortfolioChartWidgetState extends State<_PortfolioChartWidget> {
  int? _scrubIndex;

  void _updateScrub(Offset localPos, double width) {
    if (widget.series.length < 2 || width <= 0) return;
    final frac = (localPos.dx / width).clamp(0.0, 1.0);
    final idx = (frac * (widget.series.length - 1)).round();
    if (_scrubIndex != idx) {
      setState(() => _scrubIndex = idx);
    }
  }

  @override
  Widget build(BuildContext context) {
    final series = widget.series;
    final realPoints = series
        .where(
            (p) => p.pointType == 'market' || p.pointType == 'user_valuation')
        .toList();
    if (realPoints.length < 2) return const SizedBox.shrink();
    final vals =
        series.where((p) => p.value != null).map((p) => p.value!).toList();
    if (vals.length < 2) return const SizedBox.shrink();

    final firstV = vals.first;
    final lastV = vals.last;
    final isUp = lastV >= firstV;
    final diffColor = isUp ? const Color(0xFF16A34A) : Colors.redAccent;
    final pctChange = firstV > 0 ? ((lastV - firstV) / firstV) * 100 : 0.0;
    final hasGaps = series.any((p) => p.pointType == 'gap');
    final carriedMax = series
        .where((p) => p.pointType == 'carried' && p.carriedDays != null)
        .fold<int>(0, (m, p) => p.carriedDays! > m ? p.carriedDays! : m);
    final mutedColor =
        widget.isDark ? Colors.grey[400]! : const Color(0xFF8E8E93);
    final dateFmt = DateFormat('d MMM', widget.isAr ? 'ar' : 'en');
    final numFmt = NumberFormat('#,##0.##');

    final activePt = (_scrubIndex != null &&
            _scrubIndex! >= 0 &&
            _scrubIndex! < series.length &&
            series[_scrubIndex!].value != null)
        ? series[_scrubIndex!]
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: activePt != null
                  ? Text(
                      '${widget.currency} ${numFmt.format(activePt.value)} · ${dateFmt.format(activePt.date.toLocal())}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: widget.isDark
                            ? const Color(0xFFD1D5DB)
                            : const Color(0xFF4B5563),
                      ),
                    )
                  : Text(
                      '${dateFmt.format(series.first.date.toLocal())} – ${dateFmt.format(series.last.date.toLocal())}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: mutedColor,
                      ),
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
                    '${pctChange >= 0 ? '+' : ''}${pctChange.toStringAsFixed(1)}%',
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
        LayoutBuilder(
          builder: (ctx, constraints) {
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: (d) =>
                  _updateScrub(d.localPosition, constraints.maxWidth),
              onHorizontalDragUpdate: (d) =>
                  _updateScrub(d.localPosition, constraints.maxWidth),
              onHorizontalDragEnd: (_) => setState(() => _scrubIndex = null),
              onTapDown: (d) =>
                  _updateScrub(d.localPosition, constraints.maxWidth),
              onTapUp: (_) => setState(() => _scrubIndex = null),
              onTapCancel: () => setState(() => _scrubIndex = null),
              child: SizedBox(
                height: 82,
                width: double.infinity,
                child: CustomPaint(
                  painter: _PortfolioChartPainter(
                    series: series,
                    isDark: widget.isDark,
                    scrubIndex: _scrubIndex,
                  ),
                ),
              ),
            );
          },
        ),
        if (hasGaps || carriedMax > 0) ...[
          const SizedBox(height: 6),
          Text(
            [
              if (carriedMax > 0)
                (widget.isAr
                    ? 'الخط المتقطع مرحّل من آخر تقييم (حتى $carriedMax يومًا)'
                    : 'Dashed: carried from last valuation (up to $carriedMax d)'),
              if (hasGaps)
                (widget.isAr
                    ? 'الفجوات تعني غياب سعر أو صرف تاريخي'
                    : 'Gaps indicate missing historical price/FX'),
            ].join(' · '),
            style: const TextStyle(fontSize: 10.5, color: Colors.grey),
          ),
        ],
      ],
    );
  }
}

class _PortfolioChartPainter extends CustomPainter {
  final List<PortfolioChartPoint> series;
  final bool isDark;
  final int? scrubIndex;

  _PortfolioChartPainter({
    required this.series,
    required this.isDark,
    this.scrubIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final vals =
        series.where((p) => p.value != null).map((p) => p.value!).toList();
    if (vals.length < 2) return;

    double minV = vals.reduce((a, b) => a < b ? a : b);
    double maxV = vals.reduce((a, b) => a > b ? a : b);
    if ((maxV - minV).abs() < 0.01) {
      minV -= 1;
      maxV += 1;
    }

    final isUp = vals.last >= vals.first;
    final lineColor = isUp ? const Color(0xFF16A34A) : Colors.redAccent;
    final hasSpecialSegments = series
        .any((p) => p.value == null || p.pointType == 'carried');

    final solidPaint = Paint()
      ..color = lineColor
      ..strokeWidth = 2.4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final carriedPaint = Paint()
      ..color = Colors.grey
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;

    final userDotPaint = Paint()
      ..color = const Color(0xFF16A34A)
      ..style = PaintingStyle.fill;

    Offset pointAt(int i, double v) {
      final x = series.length <= 1
          ? 5.0
          : 5.0 + (i / (series.length - 1)) * (size.width - 10);
      final norm = (v - minV) / (maxV - minV);
      final y = size.height - 8 - norm * (size.height - 16);
      return Offset(x, y);
    }

    if (!hasSpecialSegments) {
      final pts = <Offset>[
        for (int i = 0; i < series.length; i++) pointAt(i, series[i].value!),
      ];
      final linePath = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (int i = 0; i < pts.length - 1; i++) {
        linePath.lineTo(pts[i + 1].dx, pts[i + 1].dy);
      }
      final fillPath = Path.from(linePath)
        ..lineTo(pts.last.dx, size.height)
        ..lineTo(pts.first.dx, size.height)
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
      canvas.drawPath(linePath, solidPaint);
      canvas.drawCircle(pts.last, 3.5, Paint()..color = lineColor);

      if (scrubIndex != null &&
          scrubIndex! >= 0 &&
          scrubIndex! < pts.length) {
        final selected = pts[scrubIndex!];
        canvas.drawLine(
          Offset(selected.dx, 4),
          Offset(selected.dx, size.height - 4),
          Paint()
            ..color = lineColor.withValues(alpha: 0.25)
            ..strokeWidth = 1,
        );
        canvas.drawCircle(selected, 5, Paint()..color = lineColor);
      }
      return;
    }

    for (int i = 1; i < series.length; i++) {
      final prev = series[i - 1];
      final curr = series[i];
      if (prev.value == null || curr.value == null) continue; // Gap!

      final p1 = pointAt(i - 1, prev.value!);
      final p2 = pointAt(i, curr.value!);
      if (curr.pointType == 'carried') {
        // Dashed segment for carried valuations
        const dash = 4.0;
        final dx = p2.dx - p1.dx;
        final dy = p2.dy - p1.dy;
        final dist = (p2 - p1).distance;
        if (dist > 0) {
          final steps = (dist / (dash * 2)).floor().clamp(1, 20);
          for (int s = 0; s < steps; s++) {
            final t0 = (s * 2 * dash) / dist;
            final t1 = (((s * 2) + 1) * dash / dist).clamp(0.0, 1.0);
            canvas.drawLine(
              Offset(p1.dx + dx * t0, p1.dy + dy * t0),
              Offset(p1.dx + dx * t1, p1.dy + dy * t1),
              carriedPaint,
            );
          }
        }
      } else {
        canvas.drawLine(p1, p2, solidPaint);
      }

      if (curr.pointType == 'user_valuation') {
        canvas.drawCircle(p2, 3.5, userDotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PortfolioChartPainter oldDelegate) =>
      oldDelegate.series != series ||
      oldDelegate.isDark != isDark ||
      oldDelegate.scrubIndex != scrubIndex;
}

class _InteractivePositionChart extends StatefulWidget {
  final List<MarketPricePoint> points;
  final String currency;
  final bool isDark;
  final bool isAr;
  final bool isRecorded;
  final DateFormat dateFormat;
  final String Function(double, String) fmtMoney;

  const _InteractivePositionChart({
    required this.points,
    required this.currency,
    required this.isDark,
    required this.isAr,
    required this.isRecorded,
    required this.dateFormat,
    required this.fmtMoney,
  });

  @override
  State<_InteractivePositionChart> createState() =>
      _InteractivePositionChartState();
}

class _InteractivePositionChartState extends State<_InteractivePositionChart> {
  int? _scrubIndex;

  void _updateScrub(Offset localPos, double width) {
    if (widget.points.length < 2 || width <= 0) return;
    final first = widget.points.first.timestamp.millisecondsSinceEpoch;
    final span = widget.points.last.timestamp.millisecondsSinceEpoch - first;
    final target = ((localPos.dx - 5) / (width - 10).clamp(1.0, double.infinity))
        .clamp(0.0, 1.0);
    var idx = 0;
    var nearest = double.infinity;
    for (var i = 0; i < widget.points.length; i++) {
      final fraction = span > 0
          ? (widget.points[i].timestamp.millisecondsSinceEpoch - first) / span
          : i / (widget.points.length - 1);
      final distance = (fraction - target).abs();
      if (distance < nearest) {
        nearest = distance;
        idx = i;
      }
    }
    if (_scrubIndex != idx) setState(() => _scrubIndex = idx);
  }

  @override
  Widget build(BuildContext context) {
    final pts = widget.points;
    final mutedColor =
        widget.isDark ? Colors.grey[400]! : const Color(0xFF8E8E93);
    final activePt = (_scrubIndex != null &&
            _scrubIndex! >= 0 &&
            _scrubIndex! < pts.length)
        ? pts[_scrubIndex!]
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (activePt != null) ...[
          Text(
            '${widget.fmtMoney(activePt.price, widget.currency)} · ${widget.dateFormat.format(activePt.timestamp.toLocal())}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: widget.isDark
                  ? const Color(0xFFD1D5DB)
                  : const Color(0xFF4B5563),
            ),
          ),
          const SizedBox(height: 6),
        ],
        LayoutBuilder(
          builder: (ctx, constraints) {
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: (d) =>
                  _updateScrub(d.localPosition, constraints.maxWidth),
              onHorizontalDragUpdate: (d) =>
                  _updateScrub(d.localPosition, constraints.maxWidth),
              onHorizontalDragEnd: (_) => setState(() => _scrubIndex = null),
              onTapDown: (d) =>
                  _updateScrub(d.localPosition, constraints.maxWidth),
              onTapUp: (_) => setState(() => _scrubIndex = null),
              onTapCancel: () => setState(() => _scrubIndex = null),
              child: SizedBox(
                height: 82,
                width: double.infinity,
                child: CustomPaint(
                  painter: _PositionHistoryPainter(
                    points: pts,
                    isDark: widget.isDark,
                    isRecorded: widget.isRecorded,
                    scrubIndex: _scrubIndex,
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 6),
        Directionality(
          textDirection: ui.TextDirection.ltr,
          child: Row(
            children: [
              Text(
                widget.dateFormat.format(pts.first.timestamp.toLocal()),
                style: TextStyle(color: mutedColor, fontSize: 10.5),
              ),
              const Spacer(),
              Text(
                widget.dateFormat.format(pts.last.timestamp.toLocal()),
                style: TextStyle(color: mutedColor, fontSize: 10.5),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PositionHistoryPainter extends CustomPainter {
  final List<MarketPricePoint> points;
  final bool isDark;
  final bool isRecorded;
  final int? scrubIndex;

  _PositionHistoryPainter({
    required this.points,
    required this.isDark,
    required this.isRecorded,
    this.scrubIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty || size.isEmpty) return;
    if (points.length == 1) {
      final color = isDark ? const Color(0xFF4ADE80) : const Color(0xFF16A34A);
      final center = Offset(size.width / 2, size.height / 2);
      canvas.drawCircle(center, 8, Paint()..color = color.withValues(alpha: 0.18));
      canvas.drawCircle(center, 4.5, Paint()..color = color);
      return;
    }

    final prices = points.map((point) => point.price).toList();
    final low = prices.reduce((a, b) => a < b ? a : b);
    final high = prices.reduce((a, b) => a > b ? a : b);
    final padding = (high - low) == 0 ? high * 0.02 : (high - low) * 0.12;
    final minPrice = low - padding;
    final priceRange = high - low + padding * 2;
    final firstTime = points.first.timestamp.millisecondsSinceEpoch;
    final timeRange = points.last.timestamp.millisecondsSinceEpoch - firstTime;
    final lineColor = prices.last >= prices.first
        ? const Color(0xFF16A34A)
        : Colors.redAccent;

    Offset position(int index) {
      final xFraction = timeRange > 0
          ? (points[index].timestamp.millisecondsSinceEpoch - firstTime) /
              timeRange
          : index / (points.length - 1);
      final yFraction = (points[index].price - minPrice) / priceRange;
      return Offset(
        5 + xFraction * (size.width - 10),
        size.height - 8 - yFraction * (size.height - 16),
      );
    }

    final positions = [for (var i = 0; i < points.length; i++) position(i)];
    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    if (isRecorded) {
      for (var i = 1; i < positions.length; i++) {
        final start = positions[i - 1];
        final end = positions[i];
        final length = (end - start).distance;
        if (length == 0) continue;
        for (var distance = 0.0; distance < length; distance += 8) {
          canvas.drawLine(
            Offset.lerp(start, end, distance / length)!,
            Offset.lerp(start, end, (distance + 4).clamp(0.0, length) / length)!,
            linePaint,
          );
        }
      }
      for (final point in positions) {
        canvas.drawCircle(point, 3.5, Paint()..color = lineColor);
      }
    } else {
      final path = Path()..moveTo(positions.first.dx, positions.first.dy);
      for (final point in positions.skip(1)) {
        path.lineTo(point.dx, point.dy);
      }
      final fillPath = Path.from(path)
        ..lineTo(positions.last.dx, size.height)
        ..lineTo(positions.first.dx, size.height)
        ..close();
      canvas.drawPath(
        fillPath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              lineColor.withValues(alpha: 0.24),
              lineColor.withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
      );
      canvas.drawPath(path, linePaint);
      canvas.drawCircle(positions.last, 3.5, Paint()..color = lineColor);
      if (scrubIndex != null &&
          scrubIndex! >= 0 &&
          scrubIndex! < positions.length) {
        final selected = positions[scrubIndex!];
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
  }

  @override
  bool shouldRepaint(covariant _PositionHistoryPainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.isDark != isDark ||
      oldDelegate.isRecorded != isRecorded ||
      oldDelegate.scrubIndex != scrubIndex;
}

class _MetricChip extends StatelessWidget {
  final String label;
  final String value;

  const _MetricChip({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final mutedColor =
        isDark ? Colors.grey[400]! : const Color(0xFF8E8E93);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: mutedColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : Colors.black,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniPriceSparklinePainter extends CustomPainter {
  final List<double> values;
  final Color color;

  const _MiniPriceSparklinePainter({
    required this.values,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2 || size.width <= 0 || size.height <= 0) return;
    final minV = values.reduce((a, b) => a < b ? a : b);
    final maxV = values.reduce((a, b) => a > b ? a : b);
    final span = (maxV - minV).abs() < 1e-9 ? 1.0 : (maxV - minV);

    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = (i / (values.length - 1)) * size.width;
      final norm = (values[i] - minV) / span;
      final y = size.height - (norm * (size.height - 8)) - 4;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _MiniPriceSparklinePainter oldDelegate) {
    return oldDelegate.values != values || oldDelegate.color != color;
  }
}

