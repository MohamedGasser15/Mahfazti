import 'package:flutter/material.dart';
import 'package:my_wallet/core/utils/money_formatter.dart';
import 'package:my_wallet/core/widgets/app_adaptive_text_field.dart';
import 'package:my_wallet/features/wallet/data/repositories/account_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/portfolio_repository.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';

class CreatePortfolioSheet extends StatefulWidget {
  final List<AccountItem> availableAccounts;
  final String? defaultBroker;
  final String? defaultCurrency;

  const CreatePortfolioSheet({
    super.key,
    this.availableAccounts = const [],
    this.defaultBroker,
    this.defaultCurrency,
  });

  @override
  State<CreatePortfolioSheet> createState() => _CreatePortfolioSheetState();
}

class _CreatePortfolioSheetState extends State<CreatePortfolioSheet> {
  static const List<String> _brokers = [
    'Thndr',
    'EFG Hermes',
    'IBKR',
    'Azimut',
    'Telda',
    'Binance',
    'Coinbase',
    'Bybit',
    'OKX',
    'Other',
  ];

  static const List<String> _currencies = ['EGP', 'USD', 'EUR', 'SAR', 'AED'];

  final PortfolioRepository _repo = PortfolioRepository();
  final _nameCtrl = TextEditingController();
  final _cashCtrl = TextEditingController(text: '0');
  final _fxCtrl = TextEditingController();

  String _broker = 'Thndr';
  String _currency = 'EGP';
  AccountItem? _fundingAcc;
  bool _excludeFromTotal = false;
  bool _saving = false;
  List<AccountItem> _loadedAccounts = const [];

  @override
  void initState() {
    super.initState();
    if (widget.defaultBroker != null && _brokers.contains(widget.defaultBroker)) {
      _broker = widget.defaultBroker!;
      _nameCtrl.text = _broker == 'Other' ? '' : _broker;
    }
    if (widget.defaultCurrency != null && _currencies.contains(widget.defaultCurrency)) {
      _currency = widget.defaultCurrency!;
    }
    _loadedAccounts = widget.availableAccounts;
    if (_loadedAccounts.isEmpty) {
      AccountRepository().getAccounts().then((list) {
        if (mounted) setState(() => _loadedAccounts = list);
      }).catchError((_) {});
    }
  }

  List<AccountItem> get _liquidAccounts => _loadedAccounts
      .where((a) =>
          a.type == 'cash' || a.type == 'bank' || a.type == 'ewallet')
      .toList();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _cashCtrl.dispose();
    _fxCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a portfolio name.')),
      );
      return;
    }

    final initialCash = MoneyFormatter.parse(_cashCtrl.text) ?? 0;
    if (initialCash < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Initial cash cannot be negative.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final created = await _repo.createPortfolio(
        name: name,
        brokerPlatform: _broker,
        currency: _currency,
        initialCash: initialCash,
        fundingAccountId:
            initialCash > 0 && _fundingAcc != null ? int.tryParse(_fundingAcc!.id) : null,
        executionExchangeRate: MoneyFormatter.parse(_fxCtrl.text),
        excludeFromTotal: _excludeFromTotal,
      );
      if (!mounted) return;
      Navigator.of(context).pop(created);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final initialCash = MoneyFormatter.parse(_cashCtrl.text) ?? 0;
    final showFx = initialCash > 0 &&
        _fundingAcc != null &&
        _fundingAcc!.currency.toUpperCase() != _currency.toUpperCase();

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'New Investment Portfolio',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _brokers.map((b) {
                  final selected = _broker == b;
                  final isDark = Theme.of(context).brightness == Brightness.dark;
                  return ChoiceChip(
                    label: Text(b),
                    selected: selected,
                    selectedColor: isDark ? Colors.white : Colors.black,
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: selected
                          ? (isDark ? Colors.black : Colors.white)
                          : (isDark ? Colors.white : Colors.black),
                    ),
                    onSelected: (_) {
                      setState(() {
                        _broker = b;
                        if (_nameCtrl.text.trim().isEmpty || _brokers.contains(_nameCtrl.text.trim())) {
                          _nameCtrl.text = b == 'Other' ? '' : b;
                        }
                        if (b == 'Binance' || b == 'Coinbase' || b == 'Bybit' || b == 'OKX' || b == 'IBKR') {
                          _currency = 'USD';
                        } else if (b == 'Thndr' || b == 'EFG Hermes' || b == 'Azimut' || b == 'Telda') {
                          _currency = 'EGP';
                        }
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              AppAdaptiveTextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Portfolio Name *',
                  hintText: 'e.g. Thndr EGX, Binance Spot',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _currency,
                decoration: const InputDecoration(
                  labelText: 'Portfolio Currency',
                  border: OutlineInputBorder(),
                ),
                items: _currencies
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _currency = v);
                },
              ),
              const SizedBox(height: 12),
              AppAdaptiveTextField(
                controller: _cashCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: const [MoneyInputFormatter()],
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: 'Initial Cash Inside Portfolio ($_currency)',
                  border: const OutlineInputBorder(),
                ),
              ),
              if (initialCash > 0 && _liquidAccounts.isNotEmpty) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<AccountItem?>(
                  initialValue: _fundingAcc,
                  decoration: const InputDecoration(
                    labelText: 'Paid From (optional)',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem<AccountItem?>(
                      value: null,
                      child: Text('Already inside portfolio (no deduction)'),
                    ),
                    ..._liquidAccounts.map(
                      (a) => DropdownMenuItem<AccountItem?>(
                        value: a,
                        child: Text('${a.name} (${a.currency})'),
                      ),
                    ),
                  ],
                  onChanged: (v) => setState(() => _fundingAcc = v),
                ),
              ],
              if (showFx) ...[
                const SizedBox(height: 12),
                AppAdaptiveTextField(
                  controller: _fxCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText:
                        'Execution Rate (1 ${_fundingAcc!.currency} = ? $_currency)',
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Hide from Net Worth totals'),
                value: _excludeFromTotal,
                onChanged: (v) => setState(() => _excludeFromTotal = v),
              ),
              const SizedBox(height: 12),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).brightness == Brightness.dark ? Colors.white : Colors.black,
                  foregroundColor: Theme.of(context).brightness == Brightness.dark ? Colors.black : Colors.white,
                ),
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Create Portfolio'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
