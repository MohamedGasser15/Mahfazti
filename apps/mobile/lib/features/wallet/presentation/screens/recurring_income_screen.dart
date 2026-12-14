import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:my_wallet/core/data/offline_session_service.dart';
import 'package:my_wallet/core/data/request_coordinator.dart';
import 'package:my_wallet/core/data/resource_state.dart';
import 'package:my_wallet/core/services/wallet_cache_service.dart';
import 'package:my_wallet/core/services/wallet_data_sync_service.dart';
import 'package:my_wallet/core/utils/api_error_handler.dart';
import 'package:my_wallet/core/utils/money_formatter.dart';
import 'package:my_wallet/core/widgets/app_back_button.dart';
import 'package:my_wallet/core/widgets/app_icon_picker_modal.dart';
import 'package:my_wallet/features/wallet/data/models/recurring_income_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/account_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/recurring_income_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/add_recurring_income_screen.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:neo_cupertino/neo_cupertino.dart';

class RecurringIncomeScreen extends StatefulWidget {
  final String currency;
  final DateTime cycleDate;
  final int? accountId;
  final String? accountLabel;
  final List<AccountItem> accounts;
  final RecurringIncomeRepository? repository;
  final RecurringIncomeOverview? initialOverview;
  final VoidCallback onAddBankCertificate;
  final VoidCallback? onAddRecurringIncomeOverride;
  final Future<double?> Function(String from, String to)? fetchExchangeRate;

  const RecurringIncomeScreen({
    super.key,
    required this.currency,
    required this.cycleDate,
    this.accountId,
    this.accountLabel,
    this.accounts = const [],
    this.repository,
    this.initialOverview,
    required this.onAddBankCertificate,
    this.onAddRecurringIncomeOverride,
    this.fetchExchangeRate,
  });

  @override
  State<RecurringIncomeScreen> createState() => _RecurringIncomeScreenState();
}

class _RecurringIncomeScreenState extends State<RecurringIncomeScreen> {
  static const List<IconData> _iconOptions = [
    Icons.payments_outlined,
    Icons.work_outline_rounded,
    Icons.home_work_outlined,
    Icons.trending_up_rounded,
    Icons.card_giftcard_rounded,
    Icons.storefront_outlined,
    Icons.account_balance_outlined,
    Icons.laptop_mac_rounded,
  ];

  late final RecurringIncomeRepository _repo =
      widget.repository ?? RecurringIncomeRepository();
  StreamSubscription<void>? _syncSub;
  StreamSubscription<ResourceState<RecurringIncomeOverview>>? _overviewSub;

  RecurringIncomeOverview? _overview;
  bool _isLoading = true;
  bool _isOffline = false;
  DateTime? _lastUpdatedAt;
  String? _errorMessage;
  int _reqSeq = 0;
  String _activeUserScope = 'guest';

  @override
  void initState() {
    super.initState();
    _activeUserScope = WalletCacheService.resolveCurrentUserScope();
    if (widget.initialOverview != null) {
      _overview = widget.initialOverview;
      _isLoading = false;
      if (widget.repository == null) {
        _loadOverview();
      }
    } else {
      _loadOverview();
    }
    _syncSub = WalletDataSyncService.onDataChanged.listen((_) {
      if (mounted) _loadOverview(forceRefresh: true);
    });
  }

  @override
  void dispose() {
    _syncSub?.cancel();
    _overviewSub?.cancel();
    super.dispose();
  }

  Future<void> _loadOverview({bool forceRefresh = false}) async {
    final userScope = WalletCacheService.resolveCurrentUserScope();
    if (userScope != _activeUserScope) {
      _activeUserScope = userScope;
      _overview = null;
      _isOffline = false;
      _lastUpdatedAt = null;
    }
    final seq = ++_reqSeq;
    setState(() {
      _isLoading = _overview == null;
      _errorMessage = null;
    });

    await _overviewSub?.cancel();
    if (!mounted) return;

    final completer = Completer<void>();
    _overviewSub = _repo
        .loadOverviewSwr(
          accountId: widget.accountId,
          month: widget.cycleDate.month,
          year: widget.cycleDate.year,
          displayCurrency: widget.currency,
          priority: RequestPriority.high,
          forceRefresh: forceRefresh,
        )
        .listen(
          (state) {
            if (!mounted ||
                seq != _reqSeq ||
                userScope != WalletCacheService.resolveCurrentUserScope()) {
              if (!completer.isCompleted) completer.complete();
              return;
            }
            if (state.data != null) {
              setState(() {
                _overview = state.data;
                _isLoading = false;
                _isOffline = state.isOffline;
                _lastUpdatedAt = state.updatedAt;
                _errorMessage = null;
              });
            } else if (!state.isRefreshing) {
              setState(() {
                _isLoading = false;
                _isOffline = state.isOffline;
                _lastUpdatedAt = state.updatedAt;
                if (_overview == null) {
                  _errorMessage = state.error != null
                      ? ApiErrorHandler.getErrorMessage(state.error!, context)
                      : 'Failed to load recurring income';
                }
              });
            }
            if (!state.isRefreshing && !completer.isCompleted) {
              completer.complete();
            }
          },
          onError: (Object e) {
            if (!mounted || seq != _reqSeq) {
              if (!completer.isCompleted) completer.complete();
              return;
            }
            setState(() {
              _isLoading = false;
              if (_overview == null) {
                _errorMessage = ApiErrorHandler.getErrorMessage(e, context);
              }
            });
            if (!completer.isCompleted) completer.complete();
          },
          onDone: () {
            if (!completer.isCompleted) completer.complete();
          },
        );
    return completer.future;
  }

  static IconData _resolveSourceIcon(int code) {
    if (code >= 0 && code < _iconOptions.length) {
      return _iconOptions[code];
    }
    for (final icon in _iconOptions) {
      if (icon.codePoint == code) return icon;
    }
    for (final item in kAppIconItems) {
      if (item.icon.codePoint == code) return item.icon;
    }
    return Icons.payments_outlined;
  }

  Future<void> _showSourceDetailsSheet(RecurringIncomeSource source) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isIOS = Platform.isIOS;
    final sheetColor = isDark ? const Color(0xFF16161A) : const Color(0xFFF7F8F8);
    final cardBg = isDark ? const Color(0xFF1F1F23) : Colors.white;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.05);
    final dividerColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : const Color(0xFFF1F3F5);
    final fieldFill = isDark
        ? const Color(0xFF2C2C2E)
        : const Color(0xFFF2F2F7);
    final textPrimary = isDark ? Colors.white : Colors.black;
    final textSecondary = isDark ? Colors.grey[400]! : const Color(0xFF8E8E93);
    final emeraldAccent =
        isDark ? const Color(0xFF4ADE80) : const Color(0xFF16A34A);
    final iconData = _resolveSourceIcon(source.iconCode);
    final nextStr = DateFormat('yyyy-MM-dd').format(source.nextExpectedDate);
    final lastStr = source.lastPayoutDate != null
        ? '${_formatAmount(source.lastPayoutAmount ?? source.expectedAmount, source.currency)} · ${DateFormat('MMM d, yyyy').format(source.lastPayoutDate!)}'
        : (isAr ? 'لم تُسجل دفعة بعد' : 'No payout recorded yet');

    Widget detailRow({
      required IconData icon,
      required String label,
      required String value,
      Color? iconBg,
      Color? iconColor,
    }) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: iconBg ?? fieldFill,
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: Icon(
                icon,
                size: 17,
                color: iconColor ?? textPrimary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: textSecondary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    Widget buildContent(BuildContext ctx) {
      final list = ListView(
        controller: isIOS ? ScrollControllerProvider.of(ctx)?.controller : null,
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: EdgeInsets.fromLTRB(
          16,
          isIOS ? 10 : 16,
          16,
          MediaQuery.paddingOf(ctx).bottom + 28,
        ),
        children: [
          if (!isIOS) ...[
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: textSecondary.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],
          Center(
            child: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: cardBg,
                shape: BoxShape.circle,
                border: isIOS ? Border.all(color: borderColor) : null,
              ),
              alignment: Alignment.center,
              child: Icon(iconData, size: 22, color: emeraldAccent),
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Text(
              '${source.name} · ${_frequencyLabel(source, isAr)}',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: textSecondary,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${MoneyFormatter.format(source.expectedAmount)} ${source.currency}',
            textAlign: TextAlign.center,
            textDirection: ui.TextDirection.ltr,
            style: TextStyle(
              fontSize: 36,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.1,
              color: textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: source.isActive
                    ? const Color(0xFF16A34A).withValues(alpha: 0.12)
                    : fieldFill,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                !source.isActive
                    ? (isAr ? 'متوقف مؤقتًا' : 'Paused')
                    : (source.isAutoAdd
                          ? (isAr ? 'نشط · إضافة تلقائية' : 'Active · Auto-add')
                          : (isAr ? 'نشط · تسجيل يدوي' : 'Active · Manual')),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: source.isActive ? emeraldAccent : textSecondary,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Mini 3-Stat Strip (CertificateDetailsModal style)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: isIOS ? Border.all(color: borderColor) : null,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        isAr ? 'الموعد القادم' : 'Next payout',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: textSecondary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        source.isActive
                            ? DateFormat(
                                'MMM d',
                                isAr ? 'ar' : 'en_US',
                              ).format(source.nextExpectedDate)
                            : (isAr ? 'متوقف' : 'Paused'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: source.isActive
                              ? textPrimary
                              : const Color(0xFFEF4444),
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
                        isAr ? 'آخر دفعة' : 'Last payout',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: textSecondary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        source.lastPayoutAmount != null
                            ? MoneyFormatter.format(source.lastPayoutAmount!)
                            : '0',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: emeraldAccent,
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
                        isAr ? 'إضافة تلقائية' : 'Auto-add',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: textSecondary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        source.isActive && source.isAutoAdd
                            ? (isAr ? 'مفعلة' : 'ON')
                            : (isAr ? 'يدوي' : 'OFF'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: source.isActive && source.isAutoAdd
                              ? emeraldAccent
                              : textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            isAr
                ? 'الدخل المتوقع استرشادي فقط — لا يدخل التدفق المالي إلا عند تسجيل دفعة فعلية.'
                : 'Expected income is informational — Money Flow updates only when a payout is recorded.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, color: textSecondary),
          ),
          const SizedBox(height: 16),
          // 2 Sleek Pill Actions (CertificateDetailsModal style)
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
                        Navigator.pop(ctx);
                        _showRecordPaymentDialog(source);
                      },
                      child: Center(
                        child: Text(
                          isAr ? 'تسجيل دفعة' : 'Record income',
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
                    color: cardBg,
                    borderRadius: BorderRadius.circular(22),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(22),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        Navigator.pop(ctx);
                        _openAddOrEdit(source);
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          border: isIOS
                              ? Border.all(color: borderColor)
                              : null,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          isAr ? 'تعديل' : 'Edit',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              children: [
                detailRow(
                  icon: Icons.repeat_rounded,
                  iconBg: const Color(0xFF2563EB).withValues(alpha: 0.12),
                  iconColor: const Color(0xFF2563EB),
                  label: isAr ? 'التكرار' : 'Frequency',
                  value: _frequencyLabel(source, isAr),
                ),
                Divider(height: 1, color: dividerColor),
                detailRow(
                  icon: isIOS ? CupertinoIcons.calendar : Icons.calendar_today_outlined,
                  iconBg: const Color(0xFF059669).withValues(alpha: 0.12),
                  iconColor: const Color(0xFF059669),
                  label: isAr ? 'الموعد القادم' : 'Next expected',
                  value: nextStr,
                ),
                Divider(height: 1, color: dividerColor),
                detailRow(
                  icon: Icons.account_balance_wallet_outlined,
                  iconBg: const Color(0xFFD97706).withValues(alpha: 0.12),
                  iconColor: const Color(0xFFD97706),
                  label: isAr ? 'حساب الاستلام' : 'Deposit account',
                  value: source.depositAccountName ?? '-',
                ),
                Divider(height: 1, color: dividerColor),
                detailRow(
                  icon: Icons.history_rounded,
                  label: isAr ? 'آخر دفعة' : 'Last payout',
                  value: lastStr,
                ),
                if (source.notes != null && source.notes!.trim().isNotEmpty) ...[
                  Divider(height: 1, color: dividerColor),
                  detailRow(
                    icon: Icons.notes_rounded,
                    label: isAr ? 'ملاحظات' : 'Notes',
                    value: source.notes!.trim(),
                  ),
                ],
              ],
            ),
          ),
          if (source.recentPayouts.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              isAr ? 'أحدث الدفعات' : 'Recent payouts',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                children: [
                  for (int i = 0; i < source.recentPayouts.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: dividerColor),
                    detailRow(
                      icon: Icons.payments_outlined,
                      iconBg: const Color(0xFF16A34A).withValues(alpha: 0.12),
                      iconColor: emeraldAccent,
                      label: DateFormat('MMM d, yyyy').format(
                        source.recentPayouts[i].recordedDate,
                      ),
                      value: _formatAmount(
                        source.recentPayouts[i].sourceAmount,
                        source.currency,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              children: [
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () async {
                      HapticFeedback.selectionClick();
                      Navigator.pop(ctx);
                      await _repo.toggleStatus(
                        id: source.id,
                        isActive: !source.isActive,
                      );
                      if (mounted) _loadOverview();
                    },
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(20),
                    ),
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
                              color: fieldFill,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              source.isActive
                                  ? Icons.pause_circle_outline_rounded
                                  : Icons.play_circle_outline_rounded,
                              size: 18,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              source.isActive
                                  ? (isAr ? 'إيقاف المصدر مؤقتًا' : 'Pause source')
                                  : (isAr ? 'استئناف المصدر' : 'Resume source'),
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Divider(height: 1, color: dividerColor),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      Navigator.pop(ctx);
                      _confirmDeleteSource(source);
                    },
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(20),
                    ),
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
                              color: const Color(0xFFEF4444)
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            alignment: Alignment.center,
                            child: const Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: Color(0xFFEF4444),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              isAr ? 'حذف المصدر' : 'Delete source',
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFFEF4444),
                              ),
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
        ],
      );
      return Material(
        color: sheetColor,
        child: Stack(
          children: [
            list,
            if (isIOS)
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
                  onTap: () => Navigator.of(ctx).pop(),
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

    if (isIOS) {
      await GlassModalSheet.show<void>(
        context: context,
        useRootNavigator: true,
        platformViewBackdrop: false,
        halfSize: 0.68,
        fullSize: 0.90,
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
          glassColor: sheetColor,
          chromaticAberration: 0,
          lightIntensity: 0,
          ambientStrength: 0,
          fresnelStrength: 0,
          refractiveIndex: 1,
          glowIntensity: 0,
          shadowElevation: 0,
        ),
        builder: buildContent,
      );
    } else {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: sheetColor,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        clipBehavior: Clip.antiAlias,
        builder: (ctx) => SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.78,
          child: buildContent(ctx),
        ),
      );
    }
  }

  String _formatAmount(double amount, [String? currencyOverride]) =>
      '${currencyOverride ?? _overview?.baseCurrency ?? widget.currency} ${MoneyFormatter.format(amount)}';

  Future<void> _openAddOrEdit([RecurringIncomeSource? existing]) async {
    if (existing == null && widget.onAddRecurringIncomeOverride != null) {
      widget.onAddRecurringIncomeOverride!();
      return;
    }
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AddRecurringIncomeScreen(
          currency: widget.currency,
          accounts: widget.accounts,
          initialAccountId: widget.accountId,
          existingSource: existing,
          repository: _repo,
        ),
      ),
    );
    if (changed == true && mounted) {
      _loadOverview();
    }
  }

  Future<void> _showRecordPaymentDialog(RecurringIncomeSource source) async {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final amountCtrl = TextEditingController(
      text: source.expectedAmount.toStringAsFixed(
        source.expectedAmount == source.expectedAmount.roundToDouble() ? 0 : 2,
      ),
    );
    final rateCtrl = TextEditingController();
    final notesCtrl = TextEditingController(text: source.notes ?? '');
    DateTime paymentDate = DateTime.now();
    final needsRate =
        source.depositAccountCurrency != null &&
        source.depositAccountCurrency!.toUpperCase() !=
            source.currency.toUpperCase();
    String? dialogError;
    bool saving = false;
    bool loadingRate = needsRate;
    bool rateStarted = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          if (needsRate && !rateStarted) {
            rateStarted = true;
            final fetcher =
                widget.fetchExchangeRate ?? AccountRepository().getExchangeRate;
            fetcher(
              source.currency.toUpperCase(),
              source.depositAccountCurrency!.toUpperCase(),
            ).then((rate) {
              if (!ctx.mounted) return;
              setDialogState(() {
                loadingRate = false;
                if (rate != null && rate > 0 && rateCtrl.text.trim().isEmpty) {
                  rateCtrl.text = rate
                      .toStringAsFixed(rate >= 10 ? 2 : 4)
                      .replaceFirst(RegExp(r'\.?0+$'), '');
                }
              });
            }).catchError((_) {
              if (!ctx.mounted) return;
              setDialogState(() => loadingRate = false);
            });
          }
          return AlertDialog(
          title: Text(
            isAr ? 'تسجيل دفعة: ${source.name}' : 'Record payment: ${source.name}',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (dialogError != null) ...[
                  Text(
                    dialogError!,
                    style: const TextStyle(color: Colors.red, fontSize: 12.5),
                  ),
                  const SizedBox(height: 8),
                ],
                TextField(
                  controller: amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: isAr
                        ? 'المبلغ الفعلي (${source.currency})'
                        : 'Actual amount (${source.currency})',
                  ),
                ),
                const SizedBox(height: 10),
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: paymentDate,
                      firstDate: DateTime(2020, 1, 1),
                      lastDate: DateTime(2100, 12, 31),
                    );
                    if (picked != null) {
                      setDialogState(() {
                        paymentDate = DateTime(
                          picked.year,
                          picked.month,
                          picked.day,
                        );
                      });
                    }
                  },
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: isAr ? 'تاريخ الاستلام' : 'Payment date',
                    ),
                    child: Text(DateFormat('yyyy-MM-dd').format(paymentDate)),
                  ),
                ),
                if (needsRate) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: rateCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: isAr
                          ? 'سعر الصرف (1 ${source.currency} = ? ${source.depositAccountCurrency})'
                          : 'Exchange rate (1 ${source.currency} = ? ${source.depositAccountCurrency})',
                      suffixIcon: loadingRate
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                          : null,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: notesCtrl,
                  decoration: InputDecoration(
                    labelText: isAr ? 'ملاحظات (اختياري)' : 'Notes (optional)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: Text(isAr ? 'إلغاء' : 'Cancel'),
            ),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      final amount = double.tryParse(
                        amountCtrl.text.replaceAll(',', '').trim(),
                      );
                      if (amount == null || amount <= 0) {
                        setDialogState(
                          () => dialogError = isAr
                              ? 'أدخل مبلغًا أكبر من صفر'
                              : 'Enter amount > 0',
                        );
                        return;
                      }
                      double? rate;
                      if (needsRate) {
                        rate = double.tryParse(
                          rateCtrl.text.replaceAll(',', '').trim(),
                        );
                        if (rate == null || rate <= 0) {
                          setDialogState(
                            () => dialogError = isAr
                                ? 'أدخل سعر صرف صالح'
                                : 'Enter a valid exchange rate',
                          );
                          return;
                        }
                      }
                      if (_isOffline) {
                        setDialogState(
                          () => dialogError =
                              OfflineSessionService.formatOfflineMutationError(
                                isAr,
                              ),
                        );
                        return;
                      }
                      setDialogState(() {
                        saving = true;
                        dialogError = null;
                      });
                      try {
                        await _repo.recordPayment(
                          id: source.id,
                          actualAmount: amount,
                          paymentDate: paymentDate,
                          exchangeRate: rate,
                          notes: notesCtrl.text,
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) _loadOverview();
                      } catch (e) {
                        setDialogState(() {
                          saving = false;
                          dialogError = ApiErrorHandler.getErrorMessage(e, context);
                        });
                      }
                    },
              child: Text(isAr ? 'تسجيل' : 'Record'),
            ),
          ],
        );
        },
      ),
    );
  }

  Future<void> _confirmDeleteSource(RecurringIncomeSource source) async {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    bool deletePast = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(isAr ? 'حذف مصدر الدخل' : 'Delete income source'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isAr
                    ? 'هل تريد حذف "${source.name}"؟ ستبقى الدفعات المسجلة سابقًا في سجل المعاملات افتراضيًا.'
                    : 'Delete "${source.name}"? Previously recorded transactions are preserved by default.',
              ),
              const SizedBox(height: 12),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: deletePast,
                onChanged: (v) =>
                    setDialogState(() => deletePast = v ?? false),
                title: Text(
                  isAr
                      ? 'حذف الدفعات السابقة المرتبطة أيضًا'
                      : 'Also delete past recorded transactions',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(isAr ? 'إلغاء' : 'Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: Text(isAr ? 'حذف' : 'Delete'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      if (_isOffline) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                OfflineSessionService.formatOfflineMutationError(isAr),
              ),
            ),
          );
        }
        return;
      }
      await _repo.deleteSource(
        id: source.id,
        deletePastTransactions: deletePast,
      );
      if (mounted) _loadOverview(forceRefresh: true);
    }
  }

  String _frequencyLabel(RecurringIncomeSource s, bool isAr) {
    return switch (s.frequency) {
      'weekly' => isAr ? 'أسبوعيًا' : 'Weekly',
      'monthly' => isAr ? 'شهريًا' : 'Monthly',
      'quarterly' => isAr ? 'ربع سنوي' : 'Quarterly',
      'yearly' => isAr ? 'سنويًا' : 'Yearly',
      'custom' => isAr
          ? 'كل ${s.customInterval ?? 1} ${s.customUnit ?? ''}'
          : 'Every ${s.customInterval ?? 1} ${s.customUnit ?? ''}',
      _ => s.frequency,
    };
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isIOS = Platform.isIOS;

    final bgScaffold = isDarkMode
        ? const Color(0xFF000000)
        : const Color(0xFFF2F2F7);
    final cardBg = isDarkMode ? const Color(0xFF141418) : Colors.white;
    final textPrimary = isDarkMode ? Colors.white : const Color(0xFF111827);
    final textSecondary = isDarkMode
        ? const Color(0xFF8E8E93)
        : const Color(0xFF6B7280);
    final emeraldAccent = isDarkMode
        ? const Color(0xFF34D399)
        : const Color(0xFF059669);
    final redInk = isDarkMode
        ? const Color(0xFFFCA5A5)
        : const Color(0xFFDC2626);
    final greenInk = isDarkMode
        ? const Color(0xFF34D399)
        : const Color(0xFF10B981);
    final borderColor = isDarkMode
        ? const Color(0xFF27272A)
        : const Color(0xFFE2E8F0);

    final monthStr = DateFormat(
      'MMMM yyyy',
      isAr ? 'ar' : 'en_US',
    ).format(widget.cycleDate);

    final expectedMonthly = _overview?.expectedEachMonth ?? 0.0;
    final receivedThisCycle = _overview?.receivedThisCycle ?? 0.0;
    final spentThisCycle = _overview?.spentThisCycle ?? 0.0;
    final sources = _overview?.sources ?? const <RecurringIncomeSource>[];
    final baseline = expectedMonthly > 0 ? expectedMonthly : receivedThisCycle;
    final delta = baseline - spentThisCycle;
    final isOverspent = delta < 0;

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
                  child: _buildCircleGlassButton(
                    icon: appBackIcon(isIOS: isIOS, isRtl: isAr),
                    onPressed: () => Navigator.maybePop(context),
                    isDarkMode: isDarkMode,
                    isIOS: isIOS,
                  ),
                ),
              ),
              title: Text(
                isAr ? 'الدخل المتكرر' : 'Recurring income',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: textPrimary,
                ),
              ),
              centerTitle: true,
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
                child: Row(
                  children: [
                    Icon(
                      Icons.access_time_rounded,
                      size: 14,
                      color: textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      (widget.accountLabel != null &&
                              widget.accountLabel!.isNotEmpty)
                          ? '$monthStr · ${widget.accountLabel}'
                          : monthStr,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_isLoading)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 80),
                  child: Center(child: CircularProgressIndicator.adaptive()),
                ),
              )
            else if (_errorMessage != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 60),
                  child: Column(
                    children: [
                      Icon(
                        Icons.cloud_off_rounded,
                        size: 36,
                        color: textSecondary,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _errorMessage!,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: textSecondary),
                      ),
                      TextButton(
                        onPressed: _loadOverview,
                        child: Text(isAr ? 'إعادة المحاولة' : 'Retry'),
                      ),
                    ],
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 48),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    if (_isOffline && _overview != null) ...[
                      Container(
                        key: const ValueKey('recurring_income_offline_banner'),
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.amber.withValues(
                            alpha: isDarkMode ? 0.14 : 0.12,
                          ),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.amber.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Text(
                          OfflineSessionService.formatOfflineBanner(
                            isAr: isAr,
                            lastUpdatedAt: _lastUpdatedAt,
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDarkMode
                                ? Colors.amber.shade200
                                : Colors.amber.shade900,
                          ),
                        ),
                      ),
                    ],
                    // Summary Card
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: borderColor, width: 0.7),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isAr ? 'المتوقع كل شهر' : 'Expected each month',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                              color: textSecondary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _formatAmount(expectedMonthly),
                            textDirection: ui.TextDirection.ltr,
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.6,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isAr
                                ? 'توقعات المصادر النشطة فقط — لا تغيّر الرصيد حتى تسجيل الدفعة'
                                : 'Active sources total — expectations do not change balances until recorded',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: textSecondary,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Container(height: 1, color: borderColor),
                          const SizedBox(height: 14),
                          _summaryRow(
                            label: isAr
                                ? 'المستلم هذه الدورة'
                                : 'Received this cycle',
                            value: _formatAmount(receivedThisCycle),
                            valueColor: greenInk,
                            labelColor: textSecondary,
                          ),
                          const SizedBox(height: 8),
                          _summaryRow(
                            label: isAr
                                ? 'المصروف هذه الدورة'
                                : 'Spent this cycle',
                            value: _formatAmount(spentThisCycle),
                            valueColor: redInk,
                            labelColor: textSecondary,
                          ),
                          const SizedBox(height: 8),
                          _summaryRow(
                            label: isOverspent
                                ? (isAr ? 'تجاوز بـ' : 'Overspent by')
                                : (isAr ? 'المتبقي' : 'Left over'),
                            value: _formatAmount(delta.abs()),
                            valueColor: isOverspent ? redInk : greenInk,
                            labelColor: textPrimary,
                            boldLabel: true,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 22),
                    Text(
                      sources.isNotEmpty
                          ? (isAr
                                ? 'المصادر · ${sources.length}'
                                : 'Sources · ${sources.length}')
                          : (isAr ? 'المصادر' : 'Sources'),
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),

                    if (sources.isEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 26,
                        ),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: borderColor, width: 0.7),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              isIOS
                                  ? CupertinoIcons.graph_circle
                                  : Icons.trending_up_rounded,
                              size: 28,
                              color: emeraldAccent,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              isAr
                                  ? 'لم يتم إعداد دخل متكرر بعد'
                                  : 'No income set up yet',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              isAr
                                  ? 'أضف راتبك وأي دخل آخر يصل بشكل منتظم.'
                                  : 'Add your salary and anything else that arrives regularly.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13.5,
                                height: 1.4,
                                color: textSecondary,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Container(
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: borderColor, width: 0.7),
                        ),
                        child: Column(
                          children: [
                            for (int i = 0; i < sources.length; i++) ...[
                              if (i > 0)
                                Divider(
                                  height: 1,
                                  indent: isAr ? 16 : 68,
                                  endIndent: isAr ? 68 : 16,
                                  color: borderColor,
                                ),
                              _buildSourceRow(
                                source: sources[i],
                                isAr: isAr,
                                isDarkMode: isDarkMode,
                                textPrimary: textPrimary,
                                textSecondary: textSecondary,
                                greenInk: greenInk,
                              ),
                            ],
                          ],
                        ),
                      ),

                    const SizedBox(height: 16),

                    _buildActionButton(
                      icon: Icons.add_rounded,
                      label: isAr
                          ? 'إضافة دخل متكرر'
                          : 'Add recurring income',
                      color: emeraldAccent,
                      cardBg: cardBg,
                      borderColor: borderColor,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        _openAddOrEdit();
                      },
                    ),
                    const SizedBox(height: 10),

                    _buildActionButton(
                      icon: Icons.workspace_premium_outlined,
                      label: isAr
                          ? 'إضافة شهادة بنكية'
                          : 'Add bank certificate',
                      color: textPrimary,
                      cardBg: cardBg,
                      borderColor: borderColor,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        widget.onAddBankCertificate();
                      },
                    ),
                  ]),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _summaryRow({
    required String label,
    required String value,
    required Color valueColor,
    required Color labelColor,
    bool boldLabel = false,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: boldLabel ? 14.5 : 14,
              fontWeight: boldLabel ? FontWeight.w700 : FontWeight.w500,
              color: labelColor,
            ),
          ),
        ),
        Text(
          value,
          textDirection: ui.TextDirection.ltr,
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w800,
            color: valueColor,
          ),
        ),
      ],
    );
  }

  Widget _buildSourceRow({
    required RecurringIncomeSource source,
    required bool isAr,
    required bool isDarkMode,
    required Color textPrimary,
    required Color textSecondary,
    required Color greenInk,
  }) {
    final iconData = _resolveSourceIcon(source.iconCode);
    final nextShort = DateFormat(
      'MMM d',
      isAr ? 'ar' : 'en_US',
    ).format(source.nextExpectedDate);
    final badgeBg = isDarkMode
        ? const Color(0xFFF59E0B).withValues(alpha: 0.16)
        : const Color(0xFFFEF3C7);
    final badgeInk = isDarkMode
        ? const Color(0xFFFBBF24)
        : const Color(0xFFD97706);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          _showSourceDetailsSheet(source);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Icon(iconData, size: 20, color: badgeInk),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      source.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      source.isActive
                          ? _frequencyLabel(source, isAr)
                          : '${_frequencyLabel(source, isAr)} · ${isAr ? 'متوقف' : 'Paused'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '+${_formatAmount(source.expectedAmount, source.currency)}',
                    textDirection: ui.TextDirection.ltr,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: greenInk,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    nextShort,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required Color cardBg,
    required Color borderColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color: cardBg,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          height: 52,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor, width: 0.7),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 19, color: color),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCircleGlassButton({
    required IconData icon,
    required VoidCallback onPressed,
    required bool isDarkMode,
    required bool isIOS,
  }) {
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
        onTap: onPressed,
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
        onTap: onPressed,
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
