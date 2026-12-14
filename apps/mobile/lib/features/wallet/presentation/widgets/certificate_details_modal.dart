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
import 'package:my_wallet/features/wallet/data/models/certificate_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/account_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/certificate_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/savings_goal_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/add_account_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/home_tab.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/credit_card_details_modal.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';

class CertificateDetailsModal {
  static Future<void> show(
    BuildContext context, {
    required AccountItem certificateAccount,
    required List<AccountItem> availableAccounts,
    CertificateRepository? repository,
    Future<void> Function({
      required int fromAccountId,
      required int toAccountId,
      required double amount,
      String? notes,
    })?
    onTransferToGoal,
    Future<bool> Function(CertificateDetailsModel details)?
    onStartNewCertificate,
    VoidCallback? onUpdated,
  }) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final repo = repository ?? CertificateRepository();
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
            child: _CertificateDetailsSheet(
              certificateAccount: certificateAccount,
              availableAccounts: availableAccounts,
              repository: repo,
              onTransferToGoal: onTransferToGoal,
              onStartNewCertificate: onStartNewCertificate,
              onUpdated: onUpdated,
            ),
          ),
        ),
      );
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CertificateDetailsSheet(
        certificateAccount: certificateAccount,
        availableAccounts: availableAccounts,
        repository: repo,
        onTransferToGoal: onTransferToGoal,
        onStartNewCertificate: onStartNewCertificate,
        onUpdated: onUpdated,
      ),
    );
  }
}

class _CertificateDetailsSheet extends StatefulWidget {
  final AccountItem certificateAccount;
  final List<AccountItem> availableAccounts;
  final CertificateRepository repository;
  final Future<void> Function({
    required int fromAccountId,
    required int toAccountId,
    required double amount,
    String? notes,
  })?
  onTransferToGoal;
  final Future<bool> Function(CertificateDetailsModel details)?
  onStartNewCertificate;
  final VoidCallback? onUpdated;

  const _CertificateDetailsSheet({
    required this.certificateAccount,
    required this.availableAccounts,
    required this.repository,
    this.onTransferToGoal,
    this.onStartNewCertificate,
    this.onUpdated,
  });

  @override
  State<_CertificateDetailsSheet> createState() =>
      _CertificateDetailsSheetState();
}

class _CertificateDetailsSheetState extends State<_CertificateDetailsSheet> {
  CertificateDetailsModel? _details;
  bool _loading = true;
  String? _error;
  bool _isOffline = false;
  DateTime? _lastUpdatedAt;
  int _loadSeq = 0;
  String _activeUserScope = WalletCacheService.resolveCurrentUserScope();
  StreamSubscription<ResourceState<CertificateDetailsModel>>? _swrSub;
  StreamSubscription<void>? _syncSub;

  @override
  void initState() {
    super.initState();
    _load();
    _syncSub = WalletDataSyncService.onDataChanged.listen((_) {
      if (mounted) _load(forceRefresh: true);
    });
  }

  @override
  void dispose() {
    _swrSub?.cancel();
    _syncSub?.cancel();
    super.dispose();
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
    final expectedAccountId = widget.certificateAccount.id;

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
              setState(() {
                _details = state.data!;
                _loading = false;
                _error = null;
                _isOffline = state.isOffline;
                _lastUpdatedAt = state.updatedAt;
              });
            } else if (!state.isRefreshing) {
              setState(() {
                _isOffline = state.isOffline;
                if (_details == null) {
                  _error = (state.error?.toString() ?? '')
                      .replaceFirst('Exception: ', '');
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

  String _frequencyLabel(String freq, bool isAr) {
    switch (freq) {
      case 'weekly':
        return isAr ? 'أسبوعي' : 'Weekly';
      case 'quarterly':
        return isAr ? 'ربع سنوي' : 'Quarterly';
      case 'semi_annual':
        return isAr ? 'نصف سنوي' : 'Semi-annual';
      case 'annual':
        return isAr ? 'سنوي' : 'Annual';
      default:
        return isAr ? 'شهري' : 'Monthly';
    }
  }

  List<AccountItem> _sortedLiquidWallets(String baseCurrency) {
    final wallets =
        widget.availableAccounts.where((a) => a.isLiquidPaymentAccount).toList()
          ..sort((a, b) {
            final aSame =
                a.currency.toUpperCase() == baseCurrency.toUpperCase();
            final bSame =
                b.currency.toUpperCase() == baseCurrency.toUpperCase();
            if (aSame != bSame) return aSame ? -1 : 1;
            return a.name.toLowerCase().compareTo(b.name.toLowerCase());
          });
    return wallets;
  }

  Future<T?> _showStackedSheet<T>({
    required Widget Function(BuildContext sheetCtx) builder,
    double halfSize = 0.68,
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
        fullSize: 0.89,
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

  Widget _buildSheetShell({
    required BuildContext sheetCtx,
    required String title,
    String? subtitle,
    required Widget body,
    required String primaryLabel,
    required bool submitting,
    required VoidCallback onPrimary,
    Key? primaryKey,
  }) {
    final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
    final isIOS = Platform.isIOS;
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
          body,
          const SizedBox(height: 16),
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
      ),
    );
  }

  Widget _buildLabeledInput({
    required BuildContext context,
    required String label,
    required TextEditingController controller,
    Key? fieldKey,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    String? suffixText,
    String? hintText,
    bool autofocus = false,
    ValueChanged<String>? onChanged,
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
                  autofocus: autofocus,
                  keyboardType: keyboardType,
                  inputFormatters: inputFormatters,
                  textDirection: keyboardType != null
                      ? ui.TextDirection.ltr
                      : null,
                  textAlign: keyboardType != null
                      ? (isRtl ? TextAlign.right : TextAlign.left)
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
    required VoidCallback? onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fill = isDark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7);
    final muted = isDark ? Colors.grey[400]! : const Color(0xFF8E8E93);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap == null
            ? null
            : () {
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
              if (onTap != null) ...[
                const SizedBox(width: 6),
                Icon(appForwardIconOf(context), size: 15, color: muted),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showRecordIncomeDialog(bool isAr) async {
    final d = _details;
    if (d == null) return;
    final wallets = _sortedLiquidWallets(d.currency);
    if (wallets.isEmpty) {
      MessageService.showError(
        context: context,
        message: isAr
            ? 'أضف حساباً نقدياً أو بنكياً أولاً لاستلام العائد.'
            : 'Add a cash, bank, or e-wallet account first.',
      );
      return;
    }
    AccountItem selectedDeposit = wallets.firstWhere(
      (w) => w.id == d.depositAccountId?.toString(),
      orElse: () => wallets.first,
    );
    final amtCtrl = TextEditingController(
      text: d.expectedPayoutPerPeriod > 0
          ? d.expectedPayoutPerPeriod.toStringAsFixed(2)
          : '',
    );
    final rateCtrl = TextEditingController(text: '1.0');
    final noteCtrl = TextEditingController();
    bool loadingRate = false;
    bool submitting = false;
    bool initializedRate = false;

    Future<void> refreshRate(StateSetter setDlgState) async {
      if (selectedDeposit.currency.toUpperCase() == d.currency.toUpperCase()) {
        rateCtrl.text = '1.0';
        return;
      }
      setDlgState(() => loadingRate = true);
      final fetched = await AccountRepository().getExchangeRate(
        d.currency,
        selectedDeposit.currency,
      );
      if (fetched != null && fetched > 0) {
        rateCtrl.text = fetched.toStringAsFixed(4);
      }
      setDlgState(() => loadingRate = false);
    }

    await _showStackedSheet<void>(
      halfSize: 0.72,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          if (!initializedRate) {
            initializedRate = true;
            if (selectedDeposit.currency.toUpperCase() !=
                d.currency.toUpperCase()) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                refreshRate(setDlgState);
              });
            }
          }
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
          final isCross =
              selectedDeposit.currency.toUpperCase() !=
              d.currency.toUpperCase();

          return _buildSheetShell(
            sheetCtx: dlgCtx,
            title: isAr ? 'تسجيل عائد الشهادة' : 'Record income',
            submitting: submitting,
            primaryKey: const ValueKey('cert_record_submit_btn'),
            primaryLabel: isAr ? 'تسجيل العائد' : 'Record income',
            onPrimary: () async {
              final amount = MoneyFormatter.parse(amtCtrl.text);
              if (amount == null || amount <= 0) {
                MessageService.showError(
                  context: dlgCtx,
                  message: isAr
                      ? 'أدخل مبلغاً صحيحاً.'
                      : 'Enter a valid amount.',
                );
                return;
              }
              final rate = double.tryParse(rateCtrl.text.trim());
              setDlgState(() => submitting = true);
              try {
                await widget.repository.recordIncome(
                  accountId: widget.certificateAccount.id,
                  amount: amount,
                  depositAccountId: int.tryParse(selectedDeposit.id),
                  exchangeRate: isCross ? rate : null,
                  note: noteCtrl.text.trim(),
                );
                if (dlgCtx.mounted) Navigator.pop(dlgCtx);
                await _load();
                _notifyParent();
              } catch (e) {
                setDlgState(() => submitting = false);
                if (dlgCtx.mounted) {
                  MessageService.showError(
                    context: dlgCtx,
                    message: e.toString().replaceFirst('Exception: ', ''),
                  );
                }
              }
            },
            body: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Hero Income Amount Card
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(20),
                    border: isIOS ? Border.all(color: borderColor) : null,
                  ),
                  child: Column(
                    children: [
                      Text(
                        isAr
                            ? 'مبلغ العائد (${d.currency})'
                            : 'Income amount (${d.currency})',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: mutedColor,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        key: const ValueKey('cert_record_amount_field'),
                        controller: amtCtrl,
                        autofocus: true,
                        textAlign: TextAlign.center,
                        textDirection: ui.TextDirection.ltr,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: const [MoneyInputFormatter()],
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
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // 2. Deposit Account & Note Card
                Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(20),
                    border: isIOS ? Border.all(color: borderColor) : null,
                  ),
                  child: Column(
                    children: [
                      _buildSelectorRow(
                        context: ctx,
                        icon: isIOS
                            ? CupertinoIcons.building_2_fill
                            : Icons.account_balance_wallet_outlined,
                        iconBg: const Color(0xFF16A34A).withValues(alpha: 0.12),
                        iconColor: const Color(0xFF16A34A),
                        label: isAr ? 'حساب الاستلام' : 'Deposit account',
                        value:
                            '${selectedDeposit.name} (${selectedDeposit.currency})',
                        onTap: () async {
                          final result =
                              await CreditCardDetailsModal.showAccountPickerSheet(
                                hostContext: dlgCtx,
                                wallets: wallets,
                                selectedAccountId: int.tryParse(
                                  selectedDeposit.id,
                                ),
                                isAr: isAr,
                                title: isAr
                                    ? 'حساب الاستلام'
                                    : 'Deposit account',
                              );
                          if (result != null &&
                              result.picked &&
                              result.account != null) {
                            setDlgState(
                              () => selectedDeposit = result.account!,
                            );
                            await refreshRate(setDlgState);
                          }
                        },
                      ),
                      if (isCross) ...[
                        Divider(height: 1, color: dividerColor),
                        Padding(
                          padding: const EdgeInsets.all(14),
                          child: _buildLabeledInput(
                            context: ctx,
                            label: isAr
                                ? 'سعر الصرف (1 ${d.currency} → ${selectedDeposit.currency})'
                                : 'Exchange rate (1 ${d.currency} → ${selectedDeposit.currency})',
                            controller: rateCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            suffixText: loadingRate ? '...' : null,
                          ),
                        ),
                      ],
                      Divider(height: 1, color: dividerColor),
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: _buildLabeledInput(
                          context: ctx,
                          label: isAr ? 'ملاحظة (اختياري)' : 'Note (optional)',
                          hintText: isAr
                              ? 'مثال: عائد شهر ديسمبر'
                              : 'e.g. December payout',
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
  }

  Future<void> _showEditIncomeDialog(
    CertificatePayoutModel payout,
    bool isAr,
  ) async {
    final d = _details;
    if (d == null) return;
    final wallets = _sortedLiquidWallets(d.currency);
    AccountItem selectedDeposit = wallets.firstWhere(
      (w) => w.id == payout.depositAccountId.toString(),
      orElse: () => wallets.first,
    );
    final amtCtrl = TextEditingController(
      text: payout.amount.toStringAsFixed(2),
    );
    final rateCtrl = TextEditingController(
      text: payout.exchangeRate.toStringAsFixed(4),
    );
    final noteCtrl = TextEditingController(text: payout.note ?? '');
    bool submitting = false;

    await _showStackedSheet<void>(
      halfSize: 0.68,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final isIOS = Platform.isIOS;
          final cardColor = isDark ? const Color(0xFF1F1F23) : Colors.white;
          final borderColor = isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.05);
          final dividerColor = isDark
              ? Colors.white.withValues(alpha: 0.08)
              : const Color(0xFFF1F3F5);
          final isCross =
              selectedDeposit.currency.toUpperCase() !=
              d.currency.toUpperCase();

          return _buildSheetShell(
            sheetCtx: dlgCtx,
            title: isAr ? 'تعديل العائد' : 'Edit income',
            submitting: submitting,
            primaryKey: const ValueKey('cert_edit_payout_save_btn'),
            primaryLabel: isAr ? 'حفظ' : 'Save',
            onPrimary: () async {
              final amt = MoneyFormatter.parse(amtCtrl.text);
              if (amt == null || amt <= 0) return;
              final depId = int.tryParse(selectedDeposit.id);
              if (depId == null) return;
              setDlgState(() => submitting = true);
              try {
                await widget.repository.updateIncome(
                  accountId: widget.certificateAccount.id,
                  payoutId: payout.id,
                  amount: amt,
                  depositAccountId: depId,
                  exchangeRate: isCross
                      ? double.tryParse(rateCtrl.text.trim())
                      : null,
                  note: noteCtrl.text.trim(),
                );
                if (dlgCtx.mounted) Navigator.pop(dlgCtx);
                await _load();
                _notifyParent();
              } catch (e) {
                setDlgState(() => submitting = false);
                if (dlgCtx.mounted) {
                  MessageService.showError(
                    context: dlgCtx,
                    message: e.toString().replaceFirst('Exception: ', ''),
                  );
                }
              }
            },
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
                  _buildSelectorRow(
                    context: ctx,
                    icon: isIOS
                        ? CupertinoIcons.building_2_fill
                        : Icons.account_balance_wallet_outlined,
                    iconBg: const Color(0xFF16A34A).withValues(alpha: 0.12),
                    iconColor: const Color(0xFF16A34A),
                    label: isAr ? 'حساب الاستلام' : 'Deposit account',
                    value:
                        '${selectedDeposit.name} (${selectedDeposit.currency})',
                    onTap: () async {
                      final result =
                          await CreditCardDetailsModal.showAccountPickerSheet(
                            hostContext: dlgCtx,
                            wallets: wallets,
                            selectedAccountId: int.tryParse(selectedDeposit.id),
                            isAr: isAr,
                            title: isAr ? 'حساب الاستلام' : 'Deposit account',
                          );
                      if (result != null &&
                          result.picked &&
                          result.account != null) {
                        setDlgState(() => selectedDeposit = result.account!);
                      }
                    },
                  ),
                  Divider(height: 1, color: dividerColor),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        _buildLabeledInput(
                          context: ctx,
                          fieldKey: const ValueKey(
                            'cert_edit_payout_amount_field',
                          ),
                          label: isAr
                              ? 'المبلغ (${d.currency})'
                              : 'Amount (${d.currency})',
                          controller: amtCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: const [MoneyInputFormatter()],
                          suffixText: d.currency,
                        ),
                        if (isCross) ...[
                          const SizedBox(height: 12),
                          _buildLabeledInput(
                            context: ctx,
                            label: isAr ? 'سعر الصرف' : 'Exchange rate',
                            controller: rateCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        _buildLabeledInput(
                          context: ctx,
                          label: isAr ? 'ملاحظة' : 'Note',
                          controller: noteCtrl,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _showSettingsDialog(bool isAr) async {
    final d = _details;
    if (d == null) return;
    final wallets = _sortedLiquidWallets(d.currency);
    final rateCtrl = TextEditingController(
      text: d.annualYieldRate.toStringAsFixed(2),
    );
    String frequency = d.payoutFrequency;
    bool autoAdd = d.autoAddIncome;
    bool hasEndDate = d.maturityDate != null;
    DateTime maturityDate =
        d.maturityDate ?? DateTime.now().add(const Duration(days: 365 * 3));
    int? depositId = d.depositAccountValid ? d.depositAccountId : null;
    if (depositId == null && wallets.isNotEmpty) {
      depositId = int.tryParse(wallets.first.id);
    }
    bool saving = false;

    const freqValues = [
      'weekly',
      'monthly',
      'quarterly',
      'semi_annual',
      'annual',
    ];
    final freqLabels = isAr
        ? const ['أسبوعي', 'شهري', 'ربع سنوي', 'نصف سنوي', 'سنوي']
        : const ['Weekly', 'Monthly', 'Quarterly', '6M', 'Yearly'];

    await _showStackedSheet<void>(
      halfSize: 0.76,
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
          final freqIdx = freqValues.indexOf(frequency).clamp(0, 4);
          final selectedDeposit = wallets
              .where((w) => int.tryParse(w.id) == depositId)
              .toList();

          return _buildSheetShell(
            sheetCtx: dlgCtx,
            title: isAr ? 'إعدادات العائد الدوري' : 'Yield & schedule',
            submitting: saving,
            primaryKey: const ValueKey('cert_settings_save_btn'),
            primaryLabel: isAr ? 'حفظ' : 'Save',
            onPrimary: () async {
              final newRate = double.tryParse(
                rateCtrl.text.trim().replaceAll(',', ''),
              );
              if (newRate == null || newRate <= 0 || newRate > 100) {
                return;
              }
              setDlgState(() => saving = true);
              try {
                await widget.repository.updateCertificate(
                  accountId: widget.certificateAccount.id,
                  annualYieldRate: newRate,
                  payoutFrequency: frequency,
                  depositAccountId: depositId,
                  autoAddIncome: autoAdd,
                  subscriptionActive: true,
                  maturityDate: hasEndDate ? maturityDate : null,
                  clearMaturityDate: !hasEndDate && d.maturityDate != null,
                );
                if (dlgCtx.mounted) Navigator.pop(dlgCtx);
                await _load();
                _notifyParent();
              } catch (e) {
                setDlgState(() => saving = false);
                if (dlgCtx.mounted) {
                  MessageService.showError(
                    context: dlgCtx,
                    message: e.toString().replaceFirst('Exception: ', ''),
                  );
                }
              }
            },
            body: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(20),
                border: isIOS ? Border.all(color: borderColor) : null,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildLabeledInput(
                          context: ctx,
                          fieldKey: const ValueKey('cert_settings_rate_field'),
                          label: isAr
                              ? 'النسبة السنوية (%)'
                              : 'Annual yield rate (%)',
                          controller: rateCtrl,
                          autofocus: true,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          suffixText: '%',
                        ),
                        const SizedBox(height: 14),
                        Text(
                          isAr ? 'دورية الصرف' : 'Payout frequency',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: mutedColor,
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (isIOS)
                          GlassSegmentedControl(
                            selectedIndex: freqIdx,
                            onSegmentSelected: (idx) {
                              HapticFeedback.selectionClick();
                              setDlgState(() => frequency = freqValues[idx]);
                            },
                            segments: freqLabels
                                .map((l) => GlassSegment(label: l))
                                .toList(),
                            height: 36,
                            useOwnLayer: true,
                            backgroundColor: isDark
                                ? Colors.white.withValues(alpha: 0.08)
                                : Colors.black.withValues(alpha: 0.06),
                            indicatorColor: isDark
                                ? const Color(0xFF2C2C34)
                                : Colors.white,
                            selectedTextStyle: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white : Colors.black,
                              fontFamily: isAr ? 'Cairo' : null,
                            ),
                            unselectedTextStyle: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.6)
                                  : Colors.black.withValues(alpha: 0.55),
                              fontFamily: isAr ? 'Cairo' : null,
                            ),
                          )
                        else
                          SizedBox(
                            width: double.infinity,
                            child: CupertinoSlidingSegmentedControl<String>(
                              groupValue: frequency,
                              children: {
                                for (int i = 0; i < freqValues.length; i++)
                                  freqValues[i]: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 6,
                                    ),
                                    child: Text(
                                      freqLabels[i],
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                              },
                              onValueChanged: (v) {
                                if (v != null) {
                                  setDlgState(() => frequency = v);
                                }
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (wallets.isNotEmpty) ...[
                    Divider(height: 1, color: dividerColor),
                    _buildSelectorRow(
                      context: ctx,
                      icon: isIOS
                          ? CupertinoIcons.building_2_fill
                          : Icons.account_balance_wallet_outlined,
                      iconBg: const Color(0xFF16A34A).withValues(alpha: 0.12),
                      iconColor: const Color(0xFF16A34A),
                      label: isAr ? 'حساب الاستلام' : 'Deposit account',
                      value: selectedDeposit.isNotEmpty
                          ? '${selectedDeposit.first.name} (${selectedDeposit.first.currency})'
                          : (isAr ? 'اختر الحساب' : 'Select account'),
                      onTap: () async {
                        final result =
                            await CreditCardDetailsModal.showAccountPickerSheet(
                              hostContext: dlgCtx,
                              wallets: wallets,
                              selectedAccountId: depositId,
                              isAr: isAr,
                              title: isAr ? 'حساب الاستلام' : 'Deposit account',
                            );
                        if (result != null &&
                            result.picked &&
                            result.account != null) {
                          setDlgState(
                            () => depositId = int.tryParse(result.account!.id),
                          );
                        }
                      },
                    ),
                  ],
                  Divider(height: 1, color: dividerColor),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            isAr ? 'إضافة العائد تلقائياً' : 'Auto-add income',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white : Colors.black,
                            ),
                          ),
                        ),
                        CupertinoSwitch(
                          value: autoAdd,
                          onChanged: (v) {
                            HapticFeedback.selectionClick();
                            setDlgState(() => autoAdd = v);
                          },
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: dividerColor),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            isAr ? 'تحديد تاريخ انتهاء' : 'Set an end date',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white : Colors.black,
                            ),
                          ),
                        ),
                        CupertinoSwitch(
                          value: hasEndDate,
                          onChanged: (v) {
                            HapticFeedback.selectionClick();
                            setDlgState(() => hasEndDate = v);
                          },
                        ),
                      ],
                    ),
                  ),
                  if (hasEndDate) ...[
                    Divider(height: 1, color: dividerColor),
                    Builder(
                      builder: (anchorCtx) => _buildSelectorRow(
                        context: anchorCtx,
                        icon: isIOS
                            ? CupertinoIcons.flag_fill
                            : Icons.flag_outlined,
                        iconBg: const Color(0xFFD97706).withValues(alpha: 0.12),
                        iconColor: const Color(0xFFD97706),
                        label: isAr
                            ? 'تاريخ انتهاء الشهادة'
                            : 'Maturity / end date',
                        value: DateFormat('yyyy-MM-dd').format(maturityDate),
                        onTap: () async {
                          final minDate = d.startedDate ?? DateTime(2015);
                          final picked = isIOS
                              ? await HomeTab.showFloatingDatePicker(
                                  context: anchorCtx,
                                  initialDate: maturityDate.isBefore(minDate)
                                      ? minDate
                                      : maturityDate,
                                  isDarkMode: isDark,
                                  isAr: isAr,
                                  themeColor: isDark
                                      ? Colors.white
                                      : Colors.black,
                                  minimumDate: minDate,
                                  maximumDate: DateTime(2050),
                                )
                              : await showDatePicker(
                                  context: anchorCtx,
                                  initialDate: maturityDate.isBefore(minDate)
                                      ? minDate
                                      : maturityDate,
                                  firstDate: minDate,
                                  lastDate: DateTime(2050),
                                );
                          if (picked != null) {
                            setDlgState(() => maturityDate = picked);
                          }
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _confirmDeleteSubscription(bool isAr) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    bool confirmed = false;
    if (Platform.isIOS) {
      await NeoAlertDialog.show(
        context: context,
        title: isAr ? 'إيقاف العائد الدوري؟' : 'Delete Subscription?',
        message: isAr
            ? 'سيتم إيقاف جدولة العائد الدوري فقط، مع بقاء الشهادة وأصل مبلغها وسجل الدفعات السابقة كما هي.'
            : 'This stops the recurring yield schedule only. Your certificate, principal balance, and past payment history remain untouched.',
        isDark: isDark,
        actions: [
          NeoDialogAction(
            title: isAr ? 'إيقاف الجدول' : 'Delete Subscription',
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
      final res = await showDialog<bool>(
        context: context,
        builder: (dlgCtx) => AlertDialog(
          title: Text(isAr ? 'إيقاف العائد الدوري؟' : 'Delete Subscription?'),
          content: Text(
            isAr
                ? 'سيتم إيقاف جدولة العائد الدوري فقط، مع بقاء الشهادة وأصل مبلغها وسجل الدفعات السابقة كما هي.'
                : 'This stops the recurring yield schedule only. Your certificate, principal balance, and past payment history remain untouched.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dlgCtx, false),
              child: Text(isAr ? 'إلغاء' : 'Cancel'),
            ),
            FilledButton(
              key: const ValueKey('cert_confirm_delete_sub_btn'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFEF4444),
              ),
              onPressed: () => Navigator.pop(dlgCtx, true),
              child: Text(isAr ? 'إيقاف الجدول' : 'Delete Subscription'),
            ),
          ],
        ),
      );
      confirmed = res == true;
    }
    if (!confirmed) return;
    await widget.repository.deleteSubscription(widget.certificateAccount.id);
    await _load();
    _notifyParent();
  }

  Widget _buildBody(
    BuildContext context,
    ScrollController? scrollCtrl,
    CertificateDetailsModel d,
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
        : const Color(0xFFF1F3F5);
    final mutedColor = isDark ? Colors.grey[400]! : const Color(0xFF8E8E93);
    final fieldFill = isDark
        ? const Color(0xFF2C2C2E)
        : const Color(0xFFF2F2F7);
    final dateFmt = DateFormat('yyyy-MM-dd');
    final shortDateFmt = DateFormat('MMM d');

    Widget infoRow({
      required IconData icon,
      required String title,
      required String value,
      Color? valueColor,
      Color? iconBg,
      Color? iconColor,
      VoidCallback? onTap,
      Key? key,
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
                    color: iconBg ?? fieldFill,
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
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color:
                          valueColor ?? (isDark ? Colors.white : Colors.black),
                    ),
                  ),
                ),
                if (value.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color:
                            valueColor ??
                            (isDark ? Colors.white : Colors.black),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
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

    return ListView(
      controller: scrollCtrl,
      padding: EdgeInsets.fromLTRB(
        16,
        isIOS ? 22 : 18,
        16,
        MediaQuery.paddingOf(context).bottom + 28,
      ),
      children: [
        if (_isOffline)
          Container(
            key: const ValueKey('certificate_offline_notice'),
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1F1F23) : Colors.white,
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
                  color: isDark ? Colors.amber[300] : Colors.amber[800],
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    () {
                      final ts = _lastUpdatedAt?.toLocal();
                      final label = ts != null
                          ? DateFormat('d MMM, h:mm a', isAr ? 'ar' : 'en')
                              .format(ts)
                          : (isAr ? 'غير معروف' : 'Unknown');
                      return isAr
                          ? 'وضع عدم الاتصال · آخر تحديث: $label'
                          : 'Offline · Last updated: $label';
                    }(),
                    style: TextStyle(
                      color: isDark ? Colors.grey[300] : Colors.grey[700],
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        // Centered Certificate Identity
        Center(
          child: Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: cardColor,
              shape: BoxShape.circle,
              border: isIOS ? Border.all(color: cardBorderColor) : null,
            ),
            alignment: Alignment.center,
            child: Icon(
              isIOS
                  ? CupertinoIcons.checkmark_seal_fill
                  : Icons.verified_outlined,
              size: 22,
              color: const Color(0xFF16A34A),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: Text(
            '${d.name} · ${_frequencyLabel(d.payoutFrequency, isAr)}',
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

        // Hero Principal
        Text(
          '${MoneyFormatter.format(d.principalAmount)} ${d.currency}',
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

        // Green Rate & Expected Payout Pill
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFF16A34A).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Wrap(
              spacing: 8,
              alignment: WrapAlignment.center,
              children: [
                Text(
                  '${isAr ? 'النسبة' : 'Rate'}: ${d.annualYieldRate.toStringAsFixed(2)}%',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? const Color(0xFF4ADE80)
                        : const Color(0xFF16A34A),
                  ),
                ),
                Text(
                  '· ${isAr ? 'متوقع' : 'Expected'}: +${MoneyFormatter.format(d.expectedPayoutPerPeriod)} ${d.currency}',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? const Color(0xFF4ADE80)
                        : const Color(0xFF16A34A),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Mini 3-Stat Strip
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
                      isAr ? 'الموعد القادم' : 'Next payout',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: mutedColor,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      d.isDueToday
                          ? (isAr ? 'مستحق اليوم' : 'Due today')
                          : d.isMatured
                          ? (isAr ? 'منتهية' : 'Matured')
                          : (d.subscriptionActive && d.nextExpectedDate != null
                                ? shortDateFmt.format(d.nextExpectedDate!)
                                : (isAr ? 'متوقف' : 'Stopped')),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: d.isDueToday
                            ? const Color(0xFFD97706)
                            : d.isMatured
                            ? const Color(0xFF6366F1)
                            : d.subscriptionActive
                            ? (isDark ? Colors.white : Colors.black)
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
                      isAr ? 'المقيد فعلياً' : 'Recorded',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: mutedColor,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      MoneyFormatter.format(d.totalEarned),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: isDark
                            ? const Color(0xFF4ADE80)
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
                      isAr ? 'إضافة تلقائية' : 'Auto-add',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: mutedColor,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      d.subscriptionActive && d.autoAddIncome
                          ? (isAr ? 'مفعلة' : 'Auto-add ON')
                          : (isAr ? 'يدوي' : 'OFF'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: d.subscriptionActive && d.autoAddIncome
                            ? (isDark
                                  ? const Color(0xFF4ADE80)
                                  : const Color(0xFF16A34A))
                            : mutedColor,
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
              ? 'العائد المتوقع استرشادي فقط — لا يدخل التدفق المالي إلا عند تسجيل دفعة فعلية.'
              : 'Expected yield is informational — Money Flow updates only when a payout is recorded.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11.5, color: mutedColor),
        ),
        const SizedBox(height: 16),

        // 2 Sleek Pill Actions
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 44,
                child: Material(
                  key: const ValueKey('cert_record_income_btn'),
                  color: isDark ? Colors.white : Colors.black,
                  borderRadius: BorderRadius.circular(22),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(22),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      _showRecordIncomeDialog(isAr);
                    },
                    child: Center(
                      child: Text(
                        isAr ? 'تسجيل عائد' : 'Record income',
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
                  key: const ValueKey('cert_settings_btn'),
                  color: cardColor,
                  borderRadius: BorderRadius.circular(22),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(22),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      _showSettingsDialog(isAr);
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
                        isAr ? 'الإعدادات' : 'Settings',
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
        const SizedBox(height: 20),

        if (d.isMatured && !d.maturityAcknowledged) ...[
          Container(
            key: const ValueKey('cert_matured_card'),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF6366F1).withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color(0xFF6366F1).withValues(alpha: 0.35),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isAr ? 'انتهت مدة الشهادة' : 'Certificate matured',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : Colors.black,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isAr
                      ? 'وصلت شهادة ${d.name} (${MoneyFormatter.format(d.principalAmount)} ${d.currency}) لتاريخ انتهائها. ماذا تريد أن تفعل؟'
                      : '${d.name} (${MoneyFormatter.format(d.principalAmount)} ${d.currency}) reached its end date. What would you like to do?',
                  style: TextStyle(fontSize: 12.5, color: mutedColor),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton(
                      key: const ValueKey('cert_matured_leave_btn'),
                      onPressed: () async {
                        await widget.repository.acknowledgeMaturity(
                          widget.certificateAccount.id,
                        );
                        await _load();
                        _notifyParent();
                      },
                      child: Text(isAr ? 'اتركها كما هي' : 'Leave it'),
                    ),
                    if (d.principalAmount > 0)
                      OutlinedButton(
                        key: const ValueKey('cert_matured_goal_btn'),
                        onPressed: () => _showMoveToGoalSheet(d, isAr),
                        child: Text(
                          isAr
                              ? 'تحويل الأصل لهدف'
                              : 'Transfer principal to goal',
                        ),
                      ),
                    OutlinedButton(
                      key: const ValueKey('cert_matured_new_btn'),
                      onPressed: () => _startNewCertificateFromMatured(d),
                      child: Text(
                        isAr ? 'شهادة جديدة' : 'Start a new certificate',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ] else if (d.isMatured && d.maturityAcknowledged) ...[
          Container(
            key: const ValueKey('cert_matured_acknowledged_banner'),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: cardBorderColor),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.check_circle_outline_rounded,
                  size: 18,
                  color: Color(0xFF6366F1),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    d.principalAmount <= 0
                        ? (isAr
                              ? 'شهادة منتهية — تم تحويل الأصل بالكامل.'
                              : 'Matured — principal fully transferred.')
                        : (isAr
                              ? 'شهادة منتهية — تم تأكيد الاستحقاق (الأصل المتبقي ${MoneyFormatter.format(d.principalAmount)} ${d.currency}).'
                              : 'Matured — completed (remaining principal ${MoneyFormatter.format(d.principalAmount)} ${d.currency}).'),
                    style: TextStyle(fontSize: 12.5, color: mutedColor),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],

        // Linked Savings Goals (Back a goal without moving money)
        Padding(
          padding: const EdgeInsetsDirectional.only(
            start: 4,
            end: 4,
            bottom: 8,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  isAr ? 'أهداف ادخار مرتبطة' : 'Linked savings goals',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : Colors.black,
                  ),
                ),
              ),
              TextButton.icon(
                key: const ValueKey('cert_link_goal_btn'),
                onPressed: () => _showLinkGoalSheet(d, isAr),
                icon: const Icon(Icons.link_rounded, size: 16),
                label: Text(isAr ? 'ربط بهدف' : 'Link to goal'),
              ),
            ],
          ),
        ),
        Container(
          key: const ValueKey('cert_linked_goals_section'),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(20),
            border: isIOS ? Border.all(color: cardBorderColor) : null,
          ),
          child: d.linkedGoals.isEmpty
              ? Text(
                  isAr
                      ? 'لا توجد أهداف مرتبطة بهذه الشهادة. الربط يحسب قيمة الشهادة ضمن تقدم الهدف دون نقل المال أو احتسابها مرتين.'
                      : 'No goals linked yet. Linking counts this certificate toward a goal without moving money or double-counting.',
                  style: TextStyle(fontSize: 12.5, color: mutedColor),
                )
              : Column(
                  children: d.linkedGoals.map((g) {
                    final totalBacked =
                        g.goalBalance + g.linkedPrincipalContribution;
                    final target = g.targetSavingsGoal ?? 0.0;
                    final progress = target > 0
                        ? (totalBacked / target).clamp(0.0, 1.0)
                        : null;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.savings_outlined,
                                size: 18,
                                color: Color(0xFF10B981),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  g.goalName,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: isDark ? Colors.white : Colors.black,
                                  ),
                                ),
                              ),
                              IconButton(
                                key: ValueKey(
                                  'cert_unlink_goal_btn_${g.goalAccountId}',
                                ),
                                tooltip: isAr ? 'فك الربط' : 'Unlink',
                                icon: Icon(
                                  Icons.link_off_rounded,
                                  size: 18,
                                  color: mutedColor,
                                ),
                                onPressed: () async {
                                  final updated = await widget.repository
                                      .unlinkFromGoal(
                                        accountId: widget.certificateAccount.id,
                                        goalAccountId: g.goalAccountId,
                                        targetKind: g.targetKind,
                                      );
                                  if (mounted) {
                                    setState(() => _details = updated);
                                  }
                                  _notifyParent();
                                },
                              ),
                            ],
                          ),
                          Text(
                            target > 0
                                ? (isAr
                                      ? 'رصيد الهدف: ${MoneyFormatter.format(g.goalBalance)} + شهادة: ${MoneyFormatter.format(g.linkedPrincipalContribution)} من ${MoneyFormatter.format(target)} ${g.currency}'
                                      : 'Goal: ${MoneyFormatter.format(g.goalBalance)} + Cert: ${MoneyFormatter.format(g.linkedPrincipalContribution)} of ${MoneyFormatter.format(target)} ${g.currency}')
                                : (isAr
                                      ? 'رصيد الهدف: ${MoneyFormatter.format(g.goalBalance)} + تغطية الشهادة: ${MoneyFormatter.format(g.linkedPrincipalContribution)} ${g.currency}'
                                      : 'Goal: ${MoneyFormatter.format(g.goalBalance)} + Cert backing: ${MoneyFormatter.format(g.linkedPrincipalContribution)} ${g.currency}'),
                            style: TextStyle(fontSize: 12, color: mutedColor),
                          ),
                          if (g.sharedAcrossGoalsCount > 1)
                            Text(
                              isAr
                                  ? 'الشهادة مشتركة بين ${g.sharedAcrossGoalsCount} أهداف — الحصة محسوبة بالتساوي لمنع التضخيم.'
                                  : 'Shared across ${g.sharedAcrossGoalsCount} goals — split evenly to avoid inflated progress.',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFFF59E0B),
                              ),
                            ),
                          if (progress != null) ...[
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: progress,
                                minHeight: 6,
                                backgroundColor: isDark
                                    ? Colors.white12
                                    : Colors.black12,
                                valueColor: const AlwaysStoppedAnimation(
                                  Color(0xFF10B981),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  }).toList(),
                ),
        ),
        const SizedBox(height: 16),

        // Section 1: Schedule & Details
        Padding(
          padding: const EdgeInsetsDirectional.only(
            start: 4,
            end: 4,
            bottom: 8,
          ),
          child: Text(
            isAr ? 'الجدولة والتفاصيل' : 'Schedule & Details',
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
                    ? CupertinoIcons.building_2_fill
                    : Icons.account_balance_wallet_outlined,
                title: isAr ? 'حساب الاستلام' : 'Deposit account',
                value: d.depositAccountValid
                    ? '${d.depositAccountName} (${d.depositAccountCurrency})'
                    : (isAr
                          ? 'غير صالح — اختر حساباً آخر'
                          : 'Invalid — choose another'),
                valueColor: d.depositAccountValid
                    ? null
                    : const Color(0xFFF59E0B),
              ),
              Divider(height: 1, color: dividerColor),
              infoRow(
                icon: isIOS ? CupertinoIcons.calendar : Icons.event_outlined,
                title: isAr ? 'تاريخ البداية' : 'Started',
                value: d.startedDate != null
                    ? dateFmt.format(d.startedDate!)
                    : '—',
              ),
              Divider(height: 1, color: dividerColor),
              infoRow(
                icon: isIOS ? CupertinoIcons.flag_fill : Icons.flag_outlined,
                title: isAr ? 'تاريخ الانتهاء' : 'Maturity date',
                value: d.maturityDate != null
                    ? dateFmt.format(d.maturityDate!)
                    : (isAr ? 'بدون تاريخ انتهاء' : 'No end date'),
              ),
              if (d.subscriptionActive) ...[
                Divider(height: 1, color: dividerColor),
                infoRow(
                  key: const ValueKey('cert_delete_sub_btn'),
                  icon: isIOS
                      ? CupertinoIcons.pause_circle
                      : Icons.pause_circle_outline,
                  iconBg: const Color(0xFFEF4444).withValues(alpha: 0.10),
                  iconColor: const Color(0xFFEF4444),
                  title: isAr ? 'إيقاف العائد الدوري' : 'Delete Subscription',
                  value: '',
                  valueColor: const Color(0xFFEF4444),
                  onTap: () => _confirmDeleteSubscription(isAr),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Section 2: Payment History
        Padding(
          padding: const EdgeInsetsDirectional.only(
            start: 4,
            end: 4,
            bottom: 8,
          ),
          child: Text(
            '${isAr ? 'سجل الدفعات' : 'Payment history'}${d.paymentHistory.isNotEmpty ? ' (${d.paymentHistory.length})' : ''}',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : Colors.black,
            ),
          ),
        ),
        if (d.paymentHistory.isEmpty)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(20),
              border: isIOS ? Border.all(color: cardBorderColor) : null,
            ),
            child: Text(
              isAr ? 'لا توجد دفعات مستلمة بعد.' : 'No received payouts yet.',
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
                for (var i = 0; i < d.paymentHistory.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: dividerColor),
                  Builder(
                    builder: (_) {
                      final p = d.paymentHistory[i];
                      return Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: const Color(
                                  0xFF16A34A,
                                ).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                '+',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: isDark
                                      ? const Color(0xFF4ADE80)
                                      : const Color(0xFF16A34A),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    dateFmt.format(p.paidDate),
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: isDark
                                          ? Colors.white
                                          : Colors.black,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${p.depositAccountName} · ${p.source == 'auto' ? (isAr ? 'تلقائي' : 'Auto') : (isAr ? 'يدوي' : 'Manual')}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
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
                              '+${MoneyFormatter.format(p.amount)} ${d.currency}',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? const Color(0xFF4ADE80)
                                    : const Color(0xFF16A34A),
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            IconButton(
                              key: ValueKey('cert_edit_payout_${p.id}'),
                              icon: Icon(
                                Icons.edit_outlined,
                                size: 17,
                                color: mutedColor,
                              ),
                              visualDensity: VisualDensity.compact,
                              onPressed: () => _showEditIncomeDialog(p, isAr),
                            ),
                            IconButton(
                              key: ValueKey('cert_delete_payout_${p.id}'),
                              icon: const Icon(
                                Icons.delete_outline,
                                size: 17,
                                color: Color(0xFFEF4444),
                              ),
                              visualDensity: VisualDensity.compact,
                              onPressed: () async {
                                await widget.repository.deleteIncome(
                                  accountId: widget.certificateAccount.id,
                                  payoutId: p.id,
                                );
                                await _load();
                                _notifyParent();
                              },
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _startNewCertificateFromMatured(
    CertificateDetailsModel d,
  ) async {
    if (widget.onStartNewCertificate != null) {
      final created = await widget.onStartNewCertificate!(d);
      if (!created || !mounted) return;
      if (!d.maturityAcknowledged) {
        try {
          await widget.repository.acknowledgeMaturity(
            widget.certificateAccount.id,
          );
        } catch (_) {}
      }
      if (!mounted) return;
      await _load();
      _notifyParent();
      return;
    }

    final navigator = Navigator.of(context, rootNavigator: true);
    final maturedSourceAcc = AccountItem(
      id: widget.certificateAccount.id,
      name: d.name,
      type: 'certificate',
      balance: d.principalAmount,
      currency: d.currency,
      icon: widget.certificateAccount.icon,
    );
    final created = await navigator.push<dynamic>(
      MaterialPageRoute<dynamic>(
        builder: (_) => AddAccountScreen(
          currencyCode: d.currency,
          initialTypeId: 'certificate',
          initialPrincipalAmount: d.principalAmount > 0
              ? d.principalAmount
              : null,
          initialFundingSourceAccountId: d.principalAmount > 0
              ? d.accountId.toString()
              : null,
          initialAccounts: [maturedSourceAcc, ...widget.availableAccounts],
        ),
      ),
    );
    if (created == null || !mounted) return;

    await _load();
    if (!mounted) return;
    if (_details != null && !_details!.maturityAcknowledged) {
      try {
        await widget.repository.acknowledgeMaturity(
          widget.certificateAccount.id,
        );
        await _load();
      } catch (_) {}
    }
    if (mounted) {
      _notifyParent();
    }
  }

  Future<void> _showLinkGoalSheet(CertificateDetailsModel d, bool isAr) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sheetBg = isDark ? const Color(0xFF16161A) : const Color(0xFFF7F8F8);
    final cardBg = isDark ? const Color(0xFF1C1C1E) : Colors.white;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : const Color(0xFFE5E7EB);

    final linkedTargets = d.linkedGoals
        .map((g) => (id: g.goalAccountId, kind: g.targetKind))
        .toSet();
    final List<({int id, String name, String targetKind})> sameCurrencyGoals =
        [];
    try {
      final fetchedGoals = await SavingsGoalRepository().getGoals();
      for (final g in fetchedGoals) {
        if (g.currency.toUpperCase() == d.currency.toUpperCase() &&
            !linkedTargets.contains((id: g.id, kind: 'savings_goal')) &&
            (g.legacySavingsAccountId == null ||
                !linkedTargets.contains((
                  id: g.legacySavingsAccountId!,
                  kind: 'legacy_account',
                )))) {
          sameCurrencyGoals.add((
            id: g.id,
            name: g.name,
            targetKind: 'savings_goal',
          ));
        }
      }
    } catch (_) {}

    if (sameCurrencyGoals.isEmpty) {
      for (final a in widget.availableAccounts) {
        final id = a.savingsGoalId ?? int.tryParse(a.id) ?? 0;
        final kind = a.savingsGoalId != null
            ? 'savings_goal'
            : 'legacy_account';
        if (a.type.toLowerCase() == 'savings' &&
            a.currency.toUpperCase() == d.currency.toUpperCase() &&
            !linkedTargets.contains((id: id, kind: kind))) {
          sameCurrencyGoals.add((id: id, name: a.name, targetKind: kind));
        }
      }
    }

    if (!mounted) return;
    ({int id, String name, String targetKind})? selectedGoal =
        sameCurrencyGoals.isNotEmpty ? sameCurrencyGoals.first : null;
    bool submitting = false;
    String? localError;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Container(
          decoration: BoxDecoration(
            color: sheetBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: EdgeInsets.fromLTRB(
            20,
            14,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : Colors.black12,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                isAr ? 'ربط الشهادة بهدف ادخار' : 'Link certificate to a goal',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                isAr
                    ? 'لن يُنقل أي مال — يحتسب الهدف قيمة الشهادة (${MoneyFormatter.format(d.principalAmount)} ${d.currency}) دون تغيير الأرصدة أو صافي الثروة.'
                    : 'Nothing moves — the goal counts this certificate (${MoneyFormatter.format(d.principalAmount)} ${d.currency}) without changing balances or Net Worth.',
                style: TextStyle(
                  fontSize: 13,
                  color: isDark ? Colors.white70 : Colors.black54,
                ),
              ),
              const SizedBox(height: 16),
              if (sameCurrencyGoals.isEmpty) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: borderColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isAr
                            ? 'لا يوجد هدف ادخار متاح بنفس العملة (${d.currency}) للربط.'
                            : 'No unlinked savings goal in ${d.currency} found.',
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark ? Colors.white70 : Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        key: const ValueKey('cert_link_create_goal_btn'),
                        onPressed: () async {
                          Navigator.of(ctx).pop();
                          final nav = Navigator.of(
                            context,
                            rootNavigator: true,
                          );
                          await nav.push<dynamic>(
                            MaterialPageRoute<dynamic>(
                              builder: (_) => AddAccountScreen(
                                currencyCode: d.currency,
                                initialTypeId: 'savings',
                              ),
                            ),
                          );
                          widget.onUpdated?.call();
                        },
                        icon: const Icon(Icons.savings_outlined, size: 18),
                        label: Text(
                          isAr ? 'إنشاء هدف ادخار جديد' : 'Create savings goal',
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                DropdownButtonFormField<int>(
                  key: const ValueKey('cert_link_goal_dropdown'),
                  initialValue: selectedGoal?.id,
                  decoration: InputDecoration(
                    labelText: isAr ? 'هدف الادخار' : 'Savings goal',
                    filled: true,
                    fillColor: cardBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: borderColor),
                    ),
                  ),
                  items: sameCurrencyGoals.map((g) {
                    return DropdownMenuItem<int>(
                      value: g.id,
                      child: Text(g.name),
                    );
                  }).toList(),
                  onChanged: submitting
                      ? null
                      : (v) => setSheetState(() {
                          if (v == null) return;
                          selectedGoal = sameCurrencyGoals.firstWhere(
                            (g) => g.id == v,
                          );
                        }),
                ),
                if (localError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    localError!,
                    style: const TextStyle(
                      color: Color(0xFFEF4444),
                      fontSize: 12.5,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    key: const ValueKey('cert_link_goal_confirm_btn'),
                    onPressed: submitting
                        ? null
                        : () async {
                            if (selectedGoal == null || selectedGoal!.id <= 0) {
                              return;
                            }
                            setSheetState(() {
                              submitting = true;
                              localError = null;
                            });
                            try {
                              final updated = await widget.repository
                                  .linkToGoal(
                                    accountId: widget.certificateAccount.id,
                                    goalAccountId: selectedGoal!.id,
                                    targetKind: selectedGoal!.targetKind,
                                  );
                              if (ctx.mounted) Navigator.of(ctx).pop();
                              if (mounted) {
                                setState(() => _details = updated);
                              }
                              _notifyParent();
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
                    child: submitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(isAr ? 'تأكيد الربط' : 'Confirm link'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showMoveToGoalSheet(
    CertificateDetailsModel d,
    bool isAr,
  ) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sheetBg = isDark ? const Color(0xFF16161A) : const Color(0xFFF7F8F8);
    final cardBg = isDark ? const Color(0xFF1C1C1E) : Colors.white;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : const Color(0xFFE5E7EB);

    final eligibleAccounts =
        widget.availableAccounts.where((a) {
          final t = a.type.toLowerCase();
          return a.id != widget.certificateAccount.id &&
              !a.isIndependentSavingsGoal &&
              a.currency.toUpperCase() == d.currency.toUpperCase() &&
              (t == 'savings' || t == 'bank' || t == 'ewallet' || t == 'cash');
        }).toList()..sort((a, b) {
          final aIsSavings = a.type.toLowerCase() == 'savings' ? 0 : 1;
          final bIsSavings = b.type.toLowerCase() == 'savings' ? 0 : 1;
          if (aIsSavings != bIsSavings) return aIsSavings.compareTo(bIsSavings);
          return a.name.compareTo(b.name);
        });

    int? selectedToId = eligibleAccounts.isNotEmpty
        ? (eligibleAccounts.first.legacySavingsAccountId ??
              int.tryParse(eligibleAccounts.first.id))
        : null;
    final amountCtrl = TextEditingController(
      text: d.principalAmount % 1 == 0
          ? d.principalAmount.toStringAsFixed(0)
          : d.principalAmount.toStringAsFixed(2),
    );
    bool submitting = false;
    String? localError;
    final idempotencyKey =
        'cert_goal_${d.accountId}_${DateTime.now().microsecondsSinceEpoch}';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Container(
          decoration: BoxDecoration(
            color: sheetBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: EdgeInsets.fromLTRB(
            20,
            14,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : Colors.black12,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                isAr
                    ? 'تحويل أصل الشهادة إلى هدف'
                    : 'Transfer principal to goal',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                isAr
                    ? 'المتاح في الشهادة: ${MoneyFormatter.format(d.principalAmount)} ${d.currency} — سيتم تحويل المبلغ فعليًا من أصل الشهادة إلى رصيد الهدف/الحساب المختار.'
                    : 'Available principal: ${MoneyFormatter.format(d.principalAmount)} ${d.currency} — transfers funds from the certificate principal to the selected goal or account.',
                style: TextStyle(
                  fontSize: 13,
                  color: isDark ? Colors.white70 : Colors.black54,
                ),
              ),
              const SizedBox(height: 16),
              if (eligibleAccounts.isEmpty) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: borderColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isAr
                            ? 'لا يوجد حساب ادخار أو حساب بنفس العملة (${d.currency}) حاليًا.'
                            : 'No savings goal or account in ${d.currency} found yet.',
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark ? Colors.white70 : Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        key: const ValueKey('cert_move_create_goal_btn'),
                        onPressed: () async {
                          Navigator.of(ctx).pop();
                          final nav = Navigator.of(
                            context,
                            rootNavigator: true,
                          );
                          nav.pop();
                          await nav.push<dynamic>(
                            MaterialPageRoute<dynamic>(
                              builder: (_) => AddAccountScreen(
                                currencyCode: d.currency,
                                initialTypeId: 'savings',
                              ),
                            ),
                          );
                          widget.onUpdated?.call();
                        },
                        icon: const Icon(Icons.savings_outlined, size: 18),
                        label: Text(
                          isAr ? 'إنشاء هدف ادخار جديد' : 'Create savings goal',
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                DropdownButtonFormField<int>(
                  key: const ValueKey('cert_move_goal_dropdown'),
                  initialValue: selectedToId,
                  decoration: InputDecoration(
                    labelText: isAr
                        ? 'الحساب / الهدف المستلم'
                        : 'Destination goal / account',
                    filled: true,
                    fillColor: cardBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: borderColor),
                    ),
                  ),
                  items: eligibleAccounts.map((acc) {
                    final id =
                        acc.legacySavingsAccountId ?? int.tryParse(acc.id) ?? 0;
                    final badge = acc.type.toLowerCase() == 'savings'
                        ? (isAr ? ' (هدف ادخار)' : ' (Goal)')
                        : '';
                    return DropdownMenuItem<int>(
                      value: id,
                      child: Text('${acc.name}$badge'),
                    );
                  }).toList(),
                  onChanged: submitting
                      ? null
                      : (v) => setSheetState(() => selectedToId = v),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const ValueKey('cert_move_goal_amount_input'),
                  controller: amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: isAr
                        ? 'المبلغ (${d.currency})'
                        : 'Amount (${d.currency})',
                    filled: true,
                    fillColor: cardBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: borderColor),
                    ),
                  ),
                ),
                if (localError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    localError!,
                    style: const TextStyle(
                      color: Color(0xFFEF4444),
                      fontSize: 12.5,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    key: const ValueKey('cert_move_goal_confirm_btn'),
                    onPressed: submitting
                        ? null
                        : () async {
                            final parsed = double.tryParse(
                              amountCtrl.text.trim().replaceAll(',', ''),
                            );
                            if (selectedToId == null || selectedToId! <= 0) {
                              setSheetState(() {
                                localError = isAr
                                    ? 'اختر الحساب المستلم'
                                    : 'Select a destination account';
                              });
                              return;
                            }
                            if (parsed == null ||
                                parsed <= 0 ||
                                parsed > d.principalAmount) {
                              setSheetState(() {
                                localError = isAr
                                    ? 'أدخل مبلغًا صحيحًا لا يتجاوز أصل الشهادة'
                                    : 'Enter a valid amount up to the certificate principal';
                              });
                              return;
                            }
                            setSheetState(() {
                              submitting = true;
                              localError = null;
                            });
                            try {
                              final destName = eligibleAccounts
                                  .firstWhere(
                                    (a) =>
                                        (a.legacySavingsAccountId ??
                                            int.tryParse(a.id)) ==
                                        selectedToId,
                                  )
                                  .name;
                              CertificateDetailsModel updated;
                              if (widget.onTransferToGoal != null) {
                                await widget.onTransferToGoal!(
                                  fromAccountId: d.accountId,
                                  toAccountId: selectedToId!,
                                  amount: parsed,
                                  notes:
                                      'Matured certificate principal transfer',
                                );
                                updated = await widget.repository.getDetails(
                                  widget.certificateAccount.id,
                                );
                              } else {
                                updated = await widget.repository
                                    .transferMaturedPrincipalToGoal(
                                      accountId: widget.certificateAccount.id,
                                      toAccountId: selectedToId!,
                                      amount: parsed,
                                      expectedAvailablePrincipal:
                                          d.principalAmount,
                                      idempotencyKey: idempotencyKey,
                                      note:
                                          'Matured certificate principal transfer',
                                    );
                              }
                              if (ctx.mounted) Navigator.of(ctx).pop();
                              if (mounted) {
                                setState(() {
                                  _details = updated;
                                });
                              }
                              _notifyParent();
                              if (mounted) {
                                MessageService.showSuccess(
                                  context: context,
                                  message: isAr
                                      ? 'تم تحويل ${MoneyFormatter.format(parsed)} ${d.currency} إلى $destName وتأكيد استحقاق الشهادة'
                                      : 'Transferred ${MoneyFormatter.format(parsed)} ${d.currency} to $destName and completed maturity',
                                );
                              }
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
                    child: submitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(isAr ? 'تأكيد النقل' : 'Confirm transfer'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isIOS = Platform.isIOS;
    final d = _details;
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
                  : _error != null || d == null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _error ?? 'Error',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.red),
                            ),
                            const SizedBox(height: 12),
                            FilledButton(
                              onPressed: _load,
                              child: Text(isAr ? 'إعادة المحاولة' : 'Retry'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : _buildBody(context, sheetController, d, isAr, isDark),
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
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.92,
        ),
        decoration: BoxDecoration(
          color: sheetBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? Colors.white24 : Colors.black12,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null || d == null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _error ?? 'Error',
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 12),
                            FilledButton(
                              onPressed: _load,
                              child: Text(isAr ? 'إعادة المحاولة' : 'Retry'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : _buildBody(context, null, d, isAr, isDark),
            ),
          ],
        ),
      ),
    );
  }
}
