import 'dart:io' show Platform;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:my_wallet/core/widgets/app_adaptive_text_field.dart';
import 'package:intl/intl.dart';
import 'package:my_wallet/core/services/message_service.dart';
import 'package:my_wallet/core/utils/money_formatter.dart';
import 'package:my_wallet/features/wallet/data/models/certificate_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/account_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/certificate_repository.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';

class CertificateDetailsModal {
  static Future<void> show(
    BuildContext context, {
    required AccountItem certificateAccount,
    required List<AccountItem> availableAccounts,
    CertificateRepository? repository,
    VoidCallback? onUpdated,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _CertificateDetailsSheet(
        certificateAccount: certificateAccount,
        availableAccounts: availableAccounts,
        repository: repository ?? CertificateRepository(),
        onUpdated: onUpdated,
      ),
    );
  }
}

class _CertificateDetailsSheet extends StatefulWidget {
  final AccountItem certificateAccount;
  final List<AccountItem> availableAccounts;
  final CertificateRepository repository;
  final VoidCallback? onUpdated;

  const _CertificateDetailsSheet({
    required this.certificateAccount,
    required this.availableAccounts,
    required this.repository,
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

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await widget.repository.getDetails(widget.certificateAccount.id);
      if (!mounted) return;
      setState(() {
        _details = d;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  void _notifyParent() => widget.onUpdated?.call();

  List<AccountItem> get _liquidAccounts {
    final certCurrency =
        (_details?.currency ?? widget.certificateAccount.currency).toUpperCase();
    final list = widget.availableAccounts
        .where((a) => a.isLiquidPaymentAccount)
        .toList()
      ..sort((a, b) {
        final aSame = a.currency.toUpperCase() == certCurrency;
        final bSame = b.currency.toUpperCase() == certCurrency;
        if (aSame != bSame) return aSame ? -1 : 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    return list;
  }

  String _frequencyLabel(String freq, bool isAr) {
    switch (freq) {
      case 'quarterly':
        return isAr ? 'ربع سنوي' : 'Quarterly';
      case 'semi_annual':
        return isAr ? 'نصف سنوي' : 'Semi-annual';
      case 'annual':
        return isAr ? 'سنوي' : 'Annual';
      case 'monthly':
      default:
        return isAr ? 'شهري' : 'Monthly';
    }
  }

  Future<void> _showRecordIncomeDialog(bool isAr) async {
    final d = _details;
    if (d == null) return;
    final wallets = _liquidAccounts;
    if (wallets.isEmpty) {
      MessageService.showError(
        context: context,
        message: isAr
            ? 'أضف حساباً مالياً سائلاً أولاً لاستلام العائد.'
            : 'Add a liquid cash, bank, or e-wallet account first.',
      );
      return;
    }

    AccountItem selectedDeposit = wallets.first;
    if (d.depositAccountId != null && d.depositAccountValid) {
      for (final w in wallets) {
        if (w.id == d.depositAccountId.toString()) {
          selectedDeposit = w;
          break;
        }
      }
    }

    final amtCtrl = TextEditingController(
      text: d.expectedPayoutPerPeriod > 0
          ? d.expectedPayoutPerPeriod.toStringAsFixed(2)
          : '',
    );
    final rateCtrl = TextEditingController(text: '1.0');
    final noteCtrl = TextEditingController();
    DateTime paidDate = DateTime.now();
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

    await showDialog<void>(
      context: context,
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
          final isCross =
              selectedDeposit.currency.toUpperCase() != d.currency.toUpperCase();

          return AlertDialog(
            title: Text(isAr ? 'تسجيل عائد الشهادة' : 'Record income'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<AccountItem>(
                    initialValue: selectedDeposit,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: isAr ? 'حساب الاستلام' : 'Deposit account',
                    ),
                    items: wallets
                        .map(
                          (w) => DropdownMenuItem(
                            value: w,
                            child: Text(
                              '${w.name} (${w.currency})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val == null) return;
                      setDlgState(() => selectedDeposit = val);
                      refreshRate(setDlgState);
                    },
                  ),
                  const SizedBox(height: 10),
                  AppAdaptiveTextField(
                    key: const ValueKey('cert_record_amount_field'),
                    controller: amtCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: const [MoneyInputFormatter()],
                    decoration: InputDecoration(
                      labelText: isAr
                          ? 'مبلغ العائد (${d.currency})'
                          : 'Income amount (${d.currency})',
                    ),
                  ),
                  if (isCross) ...[
                    const SizedBox(height: 10),
                    AppAdaptiveTextField(
                      controller: rateCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: isAr
                            ? 'سعر الصرف (1 ${d.currency} → ${selectedDeposit.currency})'
                            : 'Exchange rate (1 ${d.currency} → ${selectedDeposit.currency})',
                        suffix: loadingRate
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : null,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  AppAdaptiveTextField(
                    controller: noteCtrl,
                    decoration: InputDecoration(
                      labelText: isAr ? 'ملاحظة (اختياري)' : 'Note (optional)',
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: submitting ? null : () => Navigator.pop(dlgCtx),
                child: Text(isAr ? 'إلغاء' : 'Cancel'),
              ),
              FilledButton(
                key: const ValueKey('cert_record_submit_btn'),
                onPressed: submitting
                    ? null
                    : () async {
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
                            scheduledDate: d.nextExpectedDate ?? paidDate,
                            paidDate: paidDate,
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
                              message: e.toString().replaceFirst(
                                'Exception: ',
                                '',
                              ),
                            );
                          }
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

  Future<void> _showEditIncomeDialog(
    CertificatePayoutModel payout,
    bool isAr,
  ) async {
    final d = _details;
    if (d == null) return;
    final wallets = _liquidAccounts;
    if (wallets.isEmpty) return;

    AccountItem selectedDeposit = wallets.first;
    for (final w in wallets) {
      if (w.id == payout.depositAccountId.toString()) {
        selectedDeposit = w;
        break;
      }
    }

    final amtCtrl = TextEditingController(
      text: payout.amount.toStringAsFixed(2),
    );
    final rateCtrl = TextEditingController(
      text: payout.exchangeRate.toStringAsFixed(4),
    );
    final noteCtrl = TextEditingController(text: payout.note ?? '');
    bool submitting = false;

    await showDialog<void>(
      context: context,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          final isCross =
              selectedDeposit.currency.toUpperCase() != d.currency.toUpperCase();
          return AlertDialog(
            title: Text(isAr ? 'تعديل العائد' : 'Edit income'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<AccountItem>(
                    initialValue: selectedDeposit,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: isAr ? 'حساب الاستلام' : 'Deposit account',
                    ),
                    items: wallets
                        .map(
                          (w) => DropdownMenuItem(
                            value: w,
                            child: Text(
                              '${w.name} (${w.currency})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setDlgState(() => selectedDeposit = val);
                    },
                  ),
                  const SizedBox(height: 10),
                  AppAdaptiveTextField(
                    key: const ValueKey('cert_edit_payout_amount_field'),
                    controller: amtCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: const [MoneyInputFormatter()],
                    decoration: InputDecoration(
                      labelText: isAr
                          ? 'المبلغ (${d.currency})'
                          : 'Amount (${d.currency})',
                    ),
                  ),
                  if (isCross) ...[
                    const SizedBox(height: 10),
                    AppAdaptiveTextField(
                      controller: rateCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: isAr ? 'سعر الصرف' : 'Exchange rate',
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  AppAdaptiveTextField(
                    controller: noteCtrl,
                    decoration: InputDecoration(
                      labelText: isAr ? 'ملاحظة' : 'Note',
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: submitting ? null : () => Navigator.pop(dlgCtx),
                child: Text(isAr ? 'إلغاء' : 'Cancel'),
              ),
              FilledButton(
                key: const ValueKey('cert_edit_payout_save_btn'),
                onPressed: submitting
                    ? null
                    : () async {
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
                              message: e.toString().replaceFirst(
                                'Exception: ',
                                '',
                              ),
                            );
                          }
                        }
                      },
                child: Text(isAr ? 'حفظ' : 'Save'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showSettingsDialog(bool isAr) async {
    final d = _details;
    if (d == null) return;
    final wallets = _liquidAccounts;
    final rateCtrl = TextEditingController(
      text: d.annualYieldRate.toStringAsFixed(2),
    );
    String frequency = d.payoutFrequency;
    bool autoAdd = d.autoAddIncome;
    int? depositId = d.depositAccountValid ? d.depositAccountId : null;
    if (depositId == null && wallets.isNotEmpty) {
      depositId = int.tryParse(wallets.first.id);
    }
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: Text(isAr ? 'إعدادات العائد الدوري' : 'Yield & schedule'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppAdaptiveTextField(
                  key: const ValueKey('cert_settings_rate_field'),
                  controller: rateCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText:
                        isAr ? 'النسبة السنوية (%)' : 'Annual yield rate (%)',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: frequency,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: isAr ? 'دورية الصرف' : 'Payout frequency',
                  ),
                  items: [
                    DropdownMenuItem(
                      value: 'monthly',
                      child: Text(isAr ? 'شهري' : 'Monthly'),
                    ),
                    DropdownMenuItem(
                      value: 'quarterly',
                      child: Text(isAr ? 'ربع سنوي' : 'Quarterly'),
                    ),
                    DropdownMenuItem(
                      value: 'semi_annual',
                      child: Text(isAr ? 'نصف سنوي' : 'Semi-annual'),
                    ),
                    DropdownMenuItem(
                      value: 'annual',
                      child: Text(isAr ? 'سنوي' : 'Annual'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setDlgState(() => frequency = v);
                  },
                ),
                const SizedBox(height: 10),
                if (wallets.isNotEmpty)
                  DropdownButtonFormField<int>(
                    initialValue: depositId,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: isAr ? 'حساب الاستلام' : 'Deposit account',
                    ),
                    items: wallets
                        .map(
                          (w) => DropdownMenuItem<int>(
                            value: int.tryParse(w.id),
                            child: Text(
                              '${w.name} (${w.currency})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setDlgState(() => depositId = v),
                  ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    isAr ? 'إضافة العائد تلقائياً' : 'Auto-add income',
                  ),
                  value: autoAdd,
                  onChanged: (v) => setDlgState(() => autoAdd = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(dlgCtx),
              child: Text(isAr ? 'إلغاء' : 'Cancel'),
            ),
            FilledButton(
              key: const ValueKey('cert_settings_save_btn'),
              onPressed: saving
                  ? null
                  : () async {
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
                        );
                        if (dlgCtx.mounted) Navigator.pop(dlgCtx);
                        await _load();
                        _notifyParent();
                      } catch (e) {
                        setDlgState(() => saving = false);
                        if (dlgCtx.mounted) {
                          MessageService.showError(
                            context: dlgCtx,
                            message: e.toString().replaceFirst(
                              'Exception: ',
                              '',
                            ),
                          );
                        }
                      }
                    },
              child: Text(isAr ? 'حفظ' : 'Save'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeleteSubscription(bool isAr) async {
    final confirmed = await showDialog<bool>(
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
    if (confirmed != true) return;
    await widget.repository.deleteSubscription(widget.certificateAccount.id);
    await _load();
    _notifyParent();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final bg = isDark
        ? (Platform.isIOS ? const Color(0xFF16161A) : const Color(0xFF101014))
        : Colors.white;
    final dateFmt = DateFormat('yyyy-MM-dd');
    final d = _details;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.92,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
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
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
            child: Row(
              children: [
                const Icon(
                  CupertinoIcons.checkmark_seal_fill,
                  color: Color(0xFF10B981),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        d?.name ?? widget.certificateAccount.name,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (d != null &&
                          (d.institutionNameEn != null ||
                              d.institutionNameAr != null))
                        Text(
                          isAr
                              ? (d.institutionNameAr ?? d.institutionNameEn ?? '')
                              : (d.institutionNameEn ?? d.institutionNameAr ?? ''),
                          style: TextStyle(
                            fontSize: 12.5,
                            color: isDark ? Colors.white60 : Colors.black54,
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_error!, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: _load,
                            child: Text(isAr ? 'إعادة المحاولة' : 'Retry'),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      // Principal & Rate Overview
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF18181F)
                              : const Color(0xFFF6F7FA),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isAr ? 'أصل الشهادة' : 'Certificate principal',
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark ? Colors.white60 : Colors.black54,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${MoneyFormatter.format(d!.principalAmount)} ${d.currency}',
                              style: const TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 16,
                              runSpacing: 6,
                              children: [
                                Text(
                                  '${isAr ? 'النسبة' : 'Rate'}: ${d.annualYieldRate.toStringAsFixed(2)}%',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  '${isAr ? 'العائد المتوقع' : 'Payout'}: ${MoneyFormatter.format(d.expectedPayoutPerPeriod)} ${d.currency} (${_frequencyLabel(d.payoutFrequency, isAr)})',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF10B981),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Schedule & Deposit Account Card
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF18181F)
                              : const Color(0xFFF6F7FA),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          children: [
                            _InfoRow(
                              label: isAr ? 'الموعد القادم' : 'Next expected',
                              value: d.subscriptionActive &&
                                      d.nextExpectedDate != null
                                  ? dateFmt.format(d.nextExpectedDate!)
                                  : (isAr ? 'متوقف' : 'Stopped'),
                            ),
                            const SizedBox(height: 8),
                            _InfoRow(
                              label: isAr ? 'تاريخ البداية' : 'Started',
                              value: d.startedDate != null
                                  ? dateFmt.format(d.startedDate!)
                                  : '—',
                            ),
                            const SizedBox(height: 8),
                            _InfoRow(
                              label: isAr ? 'حساب الاستلام' : 'Deposit account',
                              value: d.depositAccountValid
                                  ? '${d.depositAccountName} (${d.depositAccountCurrency})'
                                  : (isAr
                                        ? 'غير صالح — اختر حساباً آخر'
                                        : 'Invalid — choose another'),
                            ),
                            const SizedBox(height: 8),
                            _InfoRow(
                              label: isAr ? 'الإضافة التلقائية' : 'Auto-added',
                              value: d.subscriptionActive && d.autoAddIncome
                                  ? (isAr ? 'مفعلة' : 'Auto-add ON')
                                  : (isAr ? 'يدوي فقط' : 'OFF'),
                            ),
                            const SizedBox(height: 8),
                            _InfoRow(
                              label: isAr
                                  ? 'إجمالي العائد المستلم'
                                  : 'Total received',
                              value: '${MoneyFormatter.format(d.totalEarned)} ${d.currency}',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Quick Actions
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            key: const ValueKey('cert_record_income_btn'),
                            onPressed: () => _showRecordIncomeDialog(isAr),
                            icon: const Icon(Icons.add_circle_outline, size: 18),
                            label: Text(
                              isAr ? 'تسجيل عائد' : 'Record income',
                            ),
                          ),
                          FilledButton.tonalIcon(
                            key: const ValueKey('cert_settings_btn'),
                            onPressed: () => _showSettingsDialog(isAr),
                            icon: const Icon(Icons.tune_rounded, size: 18),
                            label: Text(
                              isAr ? 'الإعدادات' : 'Settings',
                            ),
                          ),
                          if (d.subscriptionActive)
                            OutlinedButton.icon(
                              key: const ValueKey('cert_delete_sub_btn'),
                              onPressed: () => _confirmDeleteSubscription(isAr),
                              icon: const Icon(
                                Icons.pause_circle_outline,
                                size: 18,
                                color: Color(0xFFEF4444),
                              ),
                              label: Text(
                                isAr
                                    ? 'إيقاف العائد الدوري'
                                    : 'Delete Subscription',
                                style: const TextStyle(color: Color(0xFFEF4444)),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 18),

                      // Payment History
                      Text(
                        isAr ? 'سجل الدفعات' : 'Payment history',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (d.paymentHistory.isEmpty)
                        Text(
                          isAr
                              ? 'لا توجد دفعات مستلمة بعد.'
                              : 'No received payouts yet.',
                          style: TextStyle(
                            fontSize: 13,
                            color: isDark ? Colors.white54 : Colors.black45,
                          ),
                        )
                      else
                        ...d.paymentHistory.map(
                          (p) => Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF18181F)
                                  : const Color(0xFFF6F7FA),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            '+${MoneyFormatter.format(p.amount)} ${d.currency}',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              color: Color(0xFF10B981),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: (p.source == 'auto'
                                                      ? const Color(0xFF6366F1)
                                                      : const Color(0xFF10B981))
                                                  .withValues(alpha: 0.14),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              p.source == 'auto'
                                                  ? (isAr ? 'تلقائي' : 'Auto')
                                                  : (isAr ? 'يدوي' : 'Manual'),
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w700,
                                                color: p.source == 'auto'
                                                    ? const Color(0xFF6366F1)
                                                    : const Color(0xFF10B981),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '${dateFmt.format(p.paidDate)} · ${p.depositAccountName} (${MoneyFormatter.format(p.depositedAmount)} ${p.depositAccountCurrency})',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: isDark
                                              ? Colors.white60
                                              : Colors.black54,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  key: ValueKey('cert_edit_payout_${p.id}'),
                                  icon: const Icon(Icons.edit_outlined, size: 18),
                                  onPressed: () =>
                                      _showEditIncomeDialog(p, isAr),
                                ),
                                IconButton(
                                  key: ValueKey('cert_delete_payout_${p.id}'),
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    size: 18,
                                    color: Color(0xFFEF4444),
                                  ),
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

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            color: isDark ? Colors.white60 : Colors.black54,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
