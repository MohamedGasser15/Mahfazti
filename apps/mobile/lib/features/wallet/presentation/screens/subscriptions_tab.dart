import 'dart:convert';
import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:my_wallet/core/widgets/app_adaptive_text_field.dart';
import 'package:flutter/services.dart';
import 'package:neo_cupertino/neo_cupertino.dart';
import 'package:intl/intl.dart';
import 'package:my_wallet/core/constants/currency_constants.dart';
import 'package:my_wallet/core/extensions/context_extensions.dart';
import 'package:my_wallet/core/services/message_service.dart';
import 'package:my_wallet/core/utils/app_responsive.dart';
import 'package:my_wallet/core/utils/money_formatter.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/core/widgets/app_progress_indicator.dart';
import 'package:my_wallet/features/wallet/data/models/certificate_models.dart';
import 'package:my_wallet/features/wallet/data/models/credit_card_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/account_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/certificate_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/credit_card_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/recurring_bill_repository.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/certificate_details_modal.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SubscriptionItem {
  final String id;
  final String title;
  final double amount;
  final String billingCycle; // 'monthly', 'yearly'
  final int renewalDay; // Day of month (1-31)
  final String category;
  final IconData icon;

  const SubscriptionItem({
    required this.id,
    required this.title,
    required this.amount,
    required this.billingCycle,
    required this.renewalDay,
    required this.category,
    required this.icon,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'amount': amount,
    'billingCycle': billingCycle,
    'renewalDay': renewalDay,
    'category': category,
    'iconCode': icon.codePoint,
  };

  factory SubscriptionItem.fromJson(Map<String, dynamic> json) =>
      SubscriptionItem(
        id: json['id']?.toString() ?? '',
        title: json['title'] ?? '',
        amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
        billingCycle: json['billingCycle'] ?? 'monthly',
        renewalDay: json['renewalDay'] ?? 1,
        category:
            json['category']?.toString() ??
            json['categoryNameEn']?.toString() ??
            json['categoryNameAr']?.toString() ??
            '',
        icon: _iconFromCode(json['iconCode'] as int?),
      );

  static IconData _iconFromCode(int? code) {
    if (code == null) return Icons.subscriptions_rounded;
    const supportedIcons = <IconData>[
      Icons.movie_filter_rounded,
      Icons.wifi_rounded,
      Icons.fitness_center_rounded,
      Icons.music_note_rounded,
      Icons.play_circle_fill_rounded,
      Icons.cloud_rounded,
      Icons.credit_card_rounded,
      Icons.subscriptions_rounded,
    ];
    for (final icon in supportedIcons) {
      if (icon.codePoint == code) return icon;
    }
    return Icons.subscriptions_rounded;
  }

  static List<SubscriptionItem> defaultSeed() {
    return const <SubscriptionItem>[];
  }
}

class SubscriptionsTab extends StatefulWidget {
  const SubscriptionsTab({super.key});

  @override
  State<SubscriptionsTab> createState() => _SubscriptionsTabState();
}

class _SubscriptionsTabState extends State<SubscriptionsTab> {
  final RecurringBillRepository _billRepository = RecurringBillRepository();
  static const String _storageKey = 'user_subscriptions_list';
  List<SubscriptionItem> _subscriptions = [];
  List<CreditCardUpcomingItemModel> _creditCardUpcoming = [];
  List<CertificateUpcomingItemModel> _certificateUpcoming = [];
  List<AccountItem> _allAccounts = [];
  List<AccountItem> _maturedCertificates = [];
  bool _isLoading = true;
  String _currencyCode = 'EGP';

  @override
  void initState() {
    super.initState();
    SharedPrefs.currencyNotifier.addListener(_onCurrencyPreferenceChanged);
    _loadData();
  }

  @override
  void dispose() {
    SharedPrefs.currencyNotifier.removeListener(_onCurrencyPreferenceChanged);
    super.dispose();
  }

  void _onCurrencyPreferenceChanged() {
    if (mounted)
      setState(() => _currencyCode = SharedPrefs.currencyNotifier.value);
  }

  Future<void> _loadData() async {
    final code = await SharedPrefs.getCurrency();
    final list = await _billRepository.getSubscriptions();
    final ccUpcoming = await CreditCardRepository().getUpcomingItems();
    final certUpcoming = await CertificateRepository().getUpcomingItems();
    List<AccountItem> accounts = [];
    try {
      accounts = await AccountRepository().getAccounts();
    } catch (_) {}

    if (mounted) {
      setState(() {
        _currencyCode = code ?? 'EGP';
        _subscriptions = list;
        _creditCardUpcoming = ccUpcoming;
        _certificateUpcoming = certUpcoming;
        _allAccounts = accounts;
        _maturedCertificates = accounts
            .where((a) =>
                a.isCertificateMatured && !a.certificateMaturityAcknowledged)
            .toList();
        _isLoading = false;
      });
    }
  }

  Future<void> _saveSubscriptions() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      jsonEncode(_subscriptions.map((e) => e.toJson()).toList()),
    );
  }

  String _formatAmount(double amount) {
    final symbol = currencySymbols[_currencyCode] ?? _currencyCode;
    return '$symbol ${MoneyFormatter.format(amount)}';
  }

  double get _totalMonthlyCommitment {
    return _subscriptions.fold(0.0, (acc, item) {
      if (item.billingCycle == 'yearly') {
        return acc + (item.amount / 12);
      }
      return acc + item.amount;
    });
  }

  SubscriptionItem? get _nearestDueSubscription {
    if (_subscriptions.isEmpty) return null;
    final now = DateTime.now();
    final sorted = List<SubscriptionItem>.from(_subscriptions);
    sorted.sort((a, b) {
      int daysA = a.renewalDay - now.day;
      if (daysA < 0) daysA += 30;
      int daysB = b.renewalDay - now.day;
      if (daysB < 0) daysB += 30;
      return daysA.compareTo(daysB);
    });
    return sorted.first;
  }

  int _getDaysUntil(int renewalDay) {
    final now = DateTime.now();
    int diff = renewalDay - now.day;
    if (diff < 0) diff += 30;
    return diff;
  }

  void _showAddSubscriptionModal(bool isDarkMode) {
    if (Platform.isIOS) {
      _showIosAddSubscriptionModal(isDarkMode);
    } else {
      _showAndroidAddSubscriptionModal(isDarkMode);
    }
  }

  void _showIosAddSubscriptionModal(bool isDarkMode) {
    final titleController = TextEditingController();
    final amountController = TextEditingController();
    final dayController = TextEditingController(text: '15');
    String cycle = 'monthly';
    IconData selectedIcon = Icons.credit_card_rounded;

    final presets = [
      {'name': 'Netflix', 'amount': '250', 'icon': Icons.movie_filter_rounded},
      {'name': 'Spotify', 'amount': '80', 'icon': Icons.music_note_rounded},
      {
        'name': context.l10n.weInternet,
        'amount': '380',
        'icon': Icons.wifi_rounded,
      },
      {
        'name': context.l10n.gym,
        'amount': '600',
        'icon': Icons.fitness_center_rounded,
      },
      {
        'name': 'YouTube',
        'amount': '90',
        'icon': Icons.play_circle_fill_rounded,
      },
      {'name': 'iCloud', 'amount': '45', 'icon': Icons.cloud_rounded},
    ];

    showGlassModalSheet(
      context: context,
      halfSize: 0.72,
      fullSize: 0.92,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 12,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            context.l10n.newSubscription,
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                              color: isDarkMode
                                  ? Colors.white
                                  : const Color(0xFF09090B),
                            ),
                          ),
                          GlassButton(
                            width: 44,
                            height: 44,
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
                              Navigator.pop(ctx);
                            },
                            icon: Icon(
                              CupertinoIcons.xmark,
                              size: 22,
                              color: isDarkMode
                                  ? Colors.white
                                  : const Color(0xFF18181B),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        context.l10n.trackRecurringBillsSubtitle,
                        style: TextStyle(
                          fontSize: 13,
                          color: isDarkMode
                              ? Colors.grey[400]
                              : Colors.grey[600],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Quick Presets
                      SizedBox(
                        height: 38,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: presets.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (context, index) {
                            final preset = presets[index];
                            return GestureDetector(
                              onTap: () {
                                setModalState(() {
                                  titleController.text =
                                      preset['name'] as String;
                                  amountController.text =
                                      preset['amount'] as String;
                                  selectedIcon = preset['icon'] as IconData;
                                });
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color:
                                      (isDarkMode ? Colors.white : Colors.black)
                                          .withValues(
                                            alpha: isDarkMode ? 0.08 : 0.05,
                                          ),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isDarkMode
                                        ? const Color(0xFF27272A)
                                        : const Color(0xFFE4E4E7),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      preset['icon'] as IconData,
                                      size: 15,
                                      color: isDarkMode
                                          ? Colors.white
                                          : Colors.black,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      preset['name'] as String,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: isDarkMode
                                            ? Colors.white
                                            : Colors.black,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Title Field
                      Text(
                        context.l10n.title,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: isDarkMode
                              ? Colors.grey[300]
                              : Colors.grey[800],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        decoration: BoxDecoration(
                          color: (isDarkMode ? Colors.white : Colors.black)
                              .withValues(alpha: isDarkMode ? 0.08 : 0.05),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isDarkMode
                                ? const Color(0xFF27272A)
                                : const Color(0xFFE4E4E7),
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        child: AppAdaptiveTextField(
                          controller: titleController,
                          keyboardAppearance: isDarkMode
                              ? Brightness.dark
                              : Brightness.light,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: isDarkMode ? Colors.white : Colors.black,
                          ),
                          decoration: InputDecoration(
                            border: InputBorder.none,
                            hintText: context.l10n.subscriptionTitleHint,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Amount & Renewal Day
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  context.l10n.amount,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: isDarkMode
                                        ? Colors.grey[300]
                                        : Colors.grey[800],
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  decoration: BoxDecoration(
                                    color:
                                        (isDarkMode
                                                ? Colors.white
                                                : Colors.black)
                                            .withValues(
                                              alpha: isDarkMode ? 0.08 : 0.05,
                                            ),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: isDarkMode
                                          ? const Color(0xFF27272A)
                                          : const Color(0xFFE4E4E7),
                                    ),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 4,
                                  ),
                                  child: AppAdaptiveTextField(
                                    controller: amountController,
                                    keyboardAppearance: isDarkMode
                                        ? Brightness.dark
                                        : Brightness.light,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    inputFormatters: const [
                                      MoneyInputFormatter(),
                                    ],
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: isDarkMode
                                          ? Colors.white
                                          : Colors.black,
                                    ),
                                    decoration: const InputDecoration(
                                      border: InputBorder.none,
                                      hintText: '0.00',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  context.l10n.subscriptionDayHint,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: isDarkMode
                                        ? Colors.grey[300]
                                        : Colors.grey[800],
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  decoration: BoxDecoration(
                                    color:
                                        (isDarkMode
                                                ? Colors.white
                                                : Colors.black)
                                            .withValues(
                                              alpha: isDarkMode ? 0.08 : 0.05,
                                            ),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: isDarkMode
                                          ? const Color(0xFF27272A)
                                          : const Color(0xFFE4E4E7),
                                    ),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 4,
                                  ),
                                  child: AppAdaptiveTextField(
                                    controller: dayController,
                                    keyboardAppearance: isDarkMode
                                        ? Brightness.dark
                                        : Brightness.light,
                                    keyboardType: TextInputType.number,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: isDarkMode
                                          ? Colors.white
                                          : Colors.black,
                                    ),
                                    decoration: const InputDecoration(
                                      border: InputBorder.none,
                                      hintText: '1-31',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Billing Cycle Toggle
                      Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () =>
                                  setModalState(() => cycle = 'monthly'),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                height: 42,
                                decoration: BoxDecoration(
                                  color: cycle == 'monthly'
                                      ? (isDarkMode
                                            ? Colors.white
                                            : const Color(0xFF09090B))
                                      : (isDarkMode
                                            ? const Color(0xFF1E1E24)
                                            : const Color(0xFFF4F4F5)),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Center(
                                  child: Text(
                                    context.l10n.monthly,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: cycle == 'monthly'
                                          ? (isDarkMode
                                                ? Colors.black
                                                : Colors.white)
                                          : (isDarkMode
                                                ? Colors.grey[400]
                                                : Colors.grey[600]),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: GestureDetector(
                              onTap: () =>
                                  setModalState(() => cycle = 'yearly'),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                height: 42,
                                decoration: BoxDecoration(
                                  color: cycle == 'yearly'
                                      ? (isDarkMode
                                            ? Colors.white
                                            : const Color(0xFF09090B))
                                      : (isDarkMode
                                            ? const Color(0xFF1E1E24)
                                            : const Color(0xFFF4F4F5)),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Center(
                                  child: Text(
                                    context.l10n.yearly,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: cycle == 'yearly'
                                          ? (isDarkMode
                                                ? Colors.black
                                                : Colors.white)
                                          : (isDarkMode
                                                ? Colors.grey[400]
                                                : Colors.grey[600]),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Submit Button
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton(
                          onPressed: () async {
                            final title = titleController.text.trim();
                            final amount = MoneyFormatter.parse(
                              amountController.text,
                            );
                            final day =
                                int.tryParse(dayController.text.trim()) ?? 1;

                            if (title.isEmpty ||
                                amount == null ||
                                amount <= 0) {
                              MessageService.showError(
                                context: context,
                                message: context
                                    .l10n
                                    .pleaseEnterSubscriptionTitleAndAmount,
                              );
                              return;
                            }

                            Navigator.pop(ctx);
                            HapticFeedback.mediumImpact();

                            final newItem = SubscriptionItem(
                              id: 'sub_${DateTime.now().millisecondsSinceEpoch}',
                              title: title,
                              amount: amount,
                              billingCycle: cycle,
                              renewalDay: day.clamp(1, 31),
                              category: 'Subscriptions',
                              icon: selectedIcon,
                            );

                            try {
                              final created = await _billRepository
                                  .createSubscription(
                                    newItem,
                                    currency: _currencyCode,
                                  );
                              if (!mounted) return;
                              setState(() {
                                _subscriptions.insert(0, created);
                              });
                              await _saveSubscriptions();
                              if (context.mounted) {
                                MessageService.showSuccess(
                                  context: context,
                                  message:
                                      context.l10n.subscriptionAddedSuccess,
                                );
                              }
                            } catch (error) {
                              if (context.mounted) {
                                MessageService.showError(
                                  context: context,
                                  message: error.toString().replaceFirst(
                                    'Exception: ',
                                    '',
                                  ),
                                );
                              }
                            }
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
                            context.l10n.saveSubscription,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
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

  void _showAndroidAddSubscriptionModal(bool isDarkMode) {
    final titleController = TextEditingController();
    final amountController = TextEditingController();
    final dayController = TextEditingController(text: '15');
    String cycle = 'monthly';
    IconData selectedIcon = Icons.credit_card_rounded;

    // Presets for quick 1-tap fill
    final presets = [
      {'name': 'Netflix', 'amount': '250', 'icon': Icons.movie_filter_rounded},
      {'name': 'Spotify', 'amount': '80', 'icon': Icons.music_note_rounded},
      {
        'name': context.l10n.weInternet,
        'amount': '380',
        'icon': Icons.wifi_rounded,
      },
      {
        'name': context.l10n.gym,
        'amount': '600',
        'icon': Icons.fitness_center_rounded,
      },
      {
        'name': 'YouTube',
        'amount': '90',
        'icon': Icons.play_circle_fill_rounded,
      },
      {'name': 'iCloud', 'amount': '45', 'icon': Icons.cloud_rounded},
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              padding: EdgeInsets.only(
                left: 22,
                right: 22,
                top: 20,
                bottom: bottomInset > 0 ? bottomInset + 16 : 32,
              ),
              decoration: BoxDecoration(
                color: isDarkMode ? const Color(0xFF141418) : Colors.white,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                border: Border.all(
                  color: isDarkMode
                      ? const Color(0xFF27272A)
                      : const Color(0xFFE4E4E7),
                  width: 1,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: isDarkMode
                            ? const Color(0xFF2E2E36)
                            : const Color(0xFFD4D4D8),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    context.l10n.newSubscription,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                      color: isDarkMode ? Colors.white : Colors.black,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    context.l10n.trackRecurringBillsSubtitle,
                    style: TextStyle(
                      fontSize: 13,
                      color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Presets chips
                  SizedBox(
                    height: 34,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: presets.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final p = presets[index];
                        return InkWell(
                          onTap: () {
                            setModalState(() {
                              titleController.text = p['name'] as String;
                              amountController.text = p['amount'] as String;
                              selectedIcon = p['icon'] as IconData;
                            });
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: isDarkMode
                                  ? const Color(0xFF222228)
                                  : const Color(0xFFF4F4F5),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isDarkMode
                                    ? const Color(0xFF2E2E36)
                                    : const Color(0xFFE4E4E7),
                                width: 0.8,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  p['icon'] as IconData,
                                  size: 14,
                                  color: isDarkMode
                                      ? Colors.grey[300]
                                      : Colors.grey[700],
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  p['name'] as String,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: isDarkMode
                                        ? Colors.white
                                        : Colors.black,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Title Input
                  Container(
                    decoration: BoxDecoration(
                      color: isDarkMode
                          ? const Color(0xFF09090B)
                          : const Color(0xFFF4F4F5),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isDarkMode
                            ? const Color(0xFF27272A)
                            : const Color(0xFFE4E4E7),
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    child: AppAdaptiveTextField(
                      controller: titleController,
                      keyboardAppearance: isDarkMode
                          ? Brightness.dark
                          : Brightness.light,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: isDarkMode ? Colors.white : Colors.black,
                      ),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        hintText: context.l10n.subscriptionTitleHint,
                        hintStyle: TextStyle(
                          color: isDarkMode
                              ? Colors.grey[600]
                              : Colors.grey[400],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Amount & Renewal Day Row
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Container(
                          decoration: BoxDecoration(
                            color: isDarkMode
                                ? const Color(0xFF09090B)
                                : const Color(0xFFF4F4F5),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isDarkMode
                                  ? const Color(0xFF27272A)
                                  : const Color(0xFFE4E4E7),
                            ),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          child: AppAdaptiveTextField(
                            controller: amountController,
                            keyboardAppearance: isDarkMode
                                ? Brightness.dark
                                : Brightness.light,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: const [MoneyInputFormatter()],
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: isDarkMode ? Colors.white : Colors.black,
                            ),
                            decoration: InputDecoration(
                              border: InputBorder.none,
                              hintText: '0.00',
                              hintStyle: TextStyle(
                                color: isDarkMode
                                    ? Colors.grey[600]
                                    : Colors.grey[400],
                              ),
                              prefixIcon: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                child: Text(
                                  _currencyCode,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: isDarkMode
                                        ? Colors.grey[400]
                                        : Colors.grey[600],
                                  ),
                                ),
                              ),
                              prefixIconConstraints: const BoxConstraints(
                                minWidth: 44,
                                minHeight: 0,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: Container(
                          decoration: BoxDecoration(
                            color: isDarkMode
                                ? const Color(0xFF09090B)
                                : const Color(0xFFF4F4F5),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isDarkMode
                                  ? const Color(0xFF27272A)
                                  : const Color(0xFFE4E4E7),
                            ),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          child: AppAdaptiveTextField(
                            controller: dayController,
                            keyboardAppearance: isDarkMode
                                ? Brightness.dark
                                : Brightness.light,
                            keyboardType: TextInputType.number,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: isDarkMode ? Colors.white : Colors.black,
                            ),
                            decoration: InputDecoration(
                              border: InputBorder.none,
                              hintText: context.l10n.subscriptionDayHint,
                              hintStyle: TextStyle(
                                color: isDarkMode
                                    ? Colors.grey[600]
                                    : Colors.grey[400],
                              ),
                              suffixText: context.l10n.ofMonthSuffix,
                              suffixStyle: TextStyle(
                                fontSize: 11,
                                color: isDarkMode
                                    ? Colors.grey[500]
                                    : Colors.grey[600],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Billing Cycle Toggle
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setModalState(() => cycle = 'monthly'),
                          child: Container(
                            height: 42,
                            decoration: BoxDecoration(
                              color: cycle == 'monthly'
                                  ? (isDarkMode ? Colors.white : Colors.black)
                                  : (isDarkMode
                                        ? const Color(0xFF1E1E24)
                                        : const Color(0xFFF4F4F5)),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Center(
                              child: Text(
                                context.l10n.monthly,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: cycle == 'monthly'
                                      ? (isDarkMode
                                            ? Colors.black
                                            : Colors.white)
                                      : (isDarkMode
                                            ? Colors.grey[400]
                                            : Colors.grey[600]),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setModalState(() => cycle = 'yearly'),
                          child: Container(
                            height: 42,
                            decoration: BoxDecoration(
                              color: cycle == 'yearly'
                                  ? (isDarkMode ? Colors.white : Colors.black)
                                  : (isDarkMode
                                        ? const Color(0xFF1E1E24)
                                        : const Color(0xFFF4F4F5)),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Center(
                              child: Text(
                                context.l10n.yearly,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: cycle == 'yearly'
                                      ? (isDarkMode
                                            ? Colors.black
                                            : Colors.white)
                                      : (isDarkMode
                                            ? Colors.grey[400]
                                            : Colors.grey[600]),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Submit Button
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: () async {
                        final title = titleController.text.trim();
                        final amount = MoneyFormatter.parse(
                          amountController.text,
                        );
                        final day =
                            int.tryParse(dayController.text.trim()) ?? 1;

                        if (title.isEmpty || amount == null || amount <= 0) {
                          MessageService.showError(
                            context: context,
                            message: context
                                .l10n
                                .pleaseEnterSubscriptionTitleAndAmount,
                          );
                          return;
                        }

                        Navigator.pop(ctx);
                        HapticFeedback.mediumImpact();

                        final newItem = SubscriptionItem(
                          id: 'sub_${DateTime.now().millisecondsSinceEpoch}',
                          title: title,
                          amount: amount,
                          billingCycle: cycle,
                          renewalDay: day.clamp(1, 31),
                          category: 'Subscriptions',
                          icon: selectedIcon,
                        );

                        try {
                          final created = await _billRepository
                              .createSubscription(
                                newItem,
                                currency: _currencyCode,
                              );
                          if (!mounted) return;
                          setState(() {
                            _subscriptions.insert(0, created);
                          });
                          await _saveSubscriptions();
                          if (context.mounted) {
                            MessageService.showSuccess(
                              context: context,
                              message: context.l10n.subscriptionAddedSuccess,
                            );
                          }
                        } catch (error) {
                          if (context.mounted) {
                            MessageService.showError(
                              context: context,
                              message: error.toString().replaceFirst(
                                'Exception: ',
                                '',
                              ),
                            );
                          }
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isDarkMode
                            ? Colors.white
                            : Colors.black,
                        foregroundColor: isDarkMode
                            ? Colors.black
                            : Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 0,
                      ),
                      child: Text(
                        context.l10n.saveSubscription,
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
          },
        );
      },
    );
  }

  void _showSubscriptionOptions(SubscriptionItem sub, bool isDarkMode) {
    if (Platform.isIOS) {
      _showIosSubscriptionOptions(sub, isDarkMode);
    } else {
      _showAndroidSubscriptionOptions(sub, isDarkMode);
    }
  }

  void _showIosSubscriptionOptions(SubscriptionItem sub, bool isDarkMode) {
    showGlassModalSheet(
      context: context,
      halfSize: 0.32,
      fullSize: 0.45,
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: (isDarkMode ? Colors.white : Colors.black)
                            .withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        sub.icon,
                        size: 22,
                        color: isDarkMode ? Colors.white : Colors.black,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            sub.title,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: isDarkMode ? Colors.white : Colors.black,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${_formatAmount(sub.amount)} / ${sub.billingCycle == 'yearly' ? context.l10n.yrUnit : context.l10n.moUnit}',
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
                  ],
                ),
                const SizedBox(height: 16),
                CupertinoListTile(
                  leading: const Icon(
                    CupertinoIcons.trash,
                    color: CupertinoColors.destructiveRed,
                    size: 20,
                  ),
                  title: Text(
                    context.l10n.deleteSubscription,
                    style: const TextStyle(
                      color: CupertinoColors.destructiveRed,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  trailing: const CupertinoListTileChevron(),
                  onTap: () {
                    Navigator.pop(ctx);
                    _deleteSubscription(sub);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _deleteSubscription(SubscriptionItem sub) async {
    HapticFeedback.mediumImpact();
    try {
      await _billRepository.deleteSubscription(sub.id);
      if (!mounted) return;
      setState(() {
        _subscriptions.removeWhere((item) => item.id == sub.id);
      });
      await _saveSubscriptions();
      if (mounted) {
        MessageService.showSuccess(
          context: context,
          message: context.l10n.subscriptionDeletedSuccess,
        );
      }
    } catch (error) {
      if (mounted) {
        MessageService.showError(
          context: context,
          message: error.toString().replaceFirst('Exception: ', ''),
        );
      }
    }
  }

  void _showAndroidSubscriptionOptions(SubscriptionItem sub, bool isDarkMode) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
        decoration: BoxDecoration(
          color: isDarkMode ? const Color(0xFF141418) : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(
            color: isDarkMode
                ? const Color(0xFF27272A)
                : const Color(0xFFE4E4E7),
            width: 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: isDarkMode
                    ? const Color(0xFF2E2E36)
                    : const Color(0xFFD4D4D8),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: (isDarkMode ? Colors.white : Colors.black)
                        .withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    sub.icon,
                    size: 22,
                    color: isDarkMode ? Colors.white : Colors.black,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sub.title,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: isDarkMode ? Colors.white : Colors.black,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_formatAmount(sub.amount)} / ${sub.billingCycle == 'yearly' ? context.l10n.yrUnit : context.l10n.moUnit}',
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
              ],
            ),
            const SizedBox(height: 20),
            Divider(
              height: 1,
              color: isDarkMode
                  ? const Color(0xFF222228)
                  : const Color(0xFFF1F1F5),
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(
                Icons.delete_outline_rounded,
                color: Colors.redAccent,
              ),
              title: Text(
                context.l10n.deleteSubscription,
                style: const TextStyle(
                  color: Colors.redAccent,
                  fontWeight: FontWeight.w700,
                  fontSize: 14.5,
                ),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              onTap: () async {
                Navigator.pop(ctx);
                HapticFeedback.mediumImpact();
                setState(() {
                  _subscriptions.removeWhere((item) => item.id == sub.id);
                });
                await _saveSubscriptions();
                if (mounted) {
                  MessageService.showSuccess(
                    context: context,
                    message: context.l10n.subscriptionDeletedSuccess,
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDarkMode
        ? const Color(0xFF09090B)
        : const Color(0xFFF8F8FA);
    final borderColor = isDarkMode
        ? const Color(0xFF27272A)
        : const Color(0xFFE4E4E7);

    final nextDue = _nearestDueSubscription;
    final nextDays = nextDue != null ? _getDaysUntil(nextDue.renewalDay) : 0;

    return Scaffold(
      backgroundColor: bgColor,
      resizeToAvoidBottomInset: !Platform.isIOS,
      appBar: AppBar(
        title: Text(
          context.l10n.subscriptionsAndBills,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
            color: isDarkMode ? Colors.white : const Color(0xFF09090B),
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        actions: [
          Center(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _showAddSubscriptionModal(isDarkMode),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: isDarkMode ? const Color(0xFF141418) : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: borderColor, width: 1),
                  ),
                  child: Icon(
                    Icons.add_rounded,
                    size: 20,
                    color: isDarkMode ? Colors.white : Colors.black,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: _isLoading
          ? const Center(child: AppProgressIndicator())
          : SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(
                left: 20,
                right: 20,
                top: 8,
                bottom: 120,
              ),
              child: ResponsiveWrapper(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ================= 1. HERO COMMITMENTS CARD =================
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: isDarkMode
                            ? const Color(0xFF141418)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: borderColor, width: 1),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha: isDarkMode ? 0.35 : 0.04,
                            ),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                context.l10n.monthlyRecurringCosts,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: isDarkMode
                                      ? Colors.grey[400]
                                      : Colors.grey[600],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: isDarkMode
                                      ? const Color(0xFF222228)
                                      : const Color(0xFFF4F4F5),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: borderColor,
                                    width: 0.8,
                                  ),
                                ),
                                child: Text(
                                  context.l10n.activeSubscriptionsCount(
                                    _subscriptions.length,
                                  ),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: isDarkMode
                                        ? Colors.white
                                        : Colors.black,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                _formatAmount(_totalMonthlyCommitment),
                                style: TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.6,
                                  color: isDarkMode
                                      ? Colors.white
                                      : Colors.black,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                context.l10n.perMonth,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: isDarkMode
                                      ? Colors.grey[500]
                                      : Colors.grey[600],
                                ),
                              ),
                            ],
                          ),

                          // Nearest upcoming bill banner pill
                          if (nextDue != null) ...[
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: isDarkMode
                                    ? const Color(0xFF1B1B22)
                                    : const Color(0xFFF8F9FA),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: borderColor,
                                  width: 0.8,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: const BoxDecoration(
                                      color: Color(0xFFF59E0B),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          context.l10n.nextDueBill(
                                            nextDue.title,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: isDarkMode
                                                ? Colors.white
                                                : Colors.black,
                                          ),
                                        ),
                                        const SizedBox(height: 1),
                                        Text(
                                          nextDays == 0
                                              ? context.l10n.dueTodayExclamation
                                              : context.l10n.dueInDaysWithDay(
                                                  nextDays,
                                                  nextDue.renewalDay,
                                                ),
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFFF59E0B),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _formatAmount(nextDue.amount),
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: isDarkMode
                                          ? Colors.white
                                          : Colors.black,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          if (_maturedCertificates.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            ..._maturedCertificates.map(
                              (certAcc) => Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: () => CertificateDetailsModal.show(
                                    context,
                                    certificateAccount: certAcc,
                                    availableAccounts: _allAccounts,
                                    onUpdated: _loadData,
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF6366F1)
                                          .withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: const Color(0xFF6366F1)
                                            .withValues(alpha: 0.35),
                                        width: 0.9,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.verified_rounded,
                                          size: 18,
                                          color: Color(0xFF6366F1),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            Localizations.localeOf(context)
                                                        .languageCode ==
                                                    'ar'
                                                ? '${certAcc.name} · انتهت المدة — اتخذ قرارًا'
                                                : '${certAcc.name} · Matured — Action needed',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          '${MoneyFormatter.format(certAcc.balance)} ${certAcc.currency}',
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xFF6366F1),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                          if (_certificateUpcoming.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            ..._certificateUpcoming.take(3).map(
                              (certItem) => Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isDarkMode
                                        ? const Color(0xFF1B1B22)
                                        : const Color(0xFFF8F9FA),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: borderColor,
                                      width: 0.8,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.verified_rounded,
                                        size: 18,
                                        color: Color(0xFF10B981),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          '${certItem.certificateName} · ${DateFormat('yyyy-MM-dd').format(certItem.nextExpectedDate)}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        '+${MoneyFormatter.format(certItem.expectedAmount)} ${certItem.currency}',
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF10B981),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                          if (_creditCardUpcoming.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            ..._creditCardUpcoming.take(3).map(
                              (ccItem) => Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isDarkMode
                                        ? const Color(0xFF1B1B22)
                                        : const Color(0xFFF8F9FA),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: borderColor,
                                      width: 0.8,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.credit_card_rounded,
                                        size: 18,
                                        color: Color(0xFF6366F1),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          '${ccItem.title} · ${DateFormat('yyyy-MM-dd').format(ccItem.dueDate)}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        '${MoneyFormatter.format(ccItem.amount)} ${ccItem.currency}',
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    // ================= 2. ACTIVE SUBSCRIPTIONS HEADER =================
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Text(
                              context.l10n.activeSubscriptions,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                                color: isDarkMode ? Colors.white : Colors.black,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: isDarkMode
                                    ? const Color(0xFF222228)
                                    : const Color(0xFFF4F4F5),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '${_subscriptions.length}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: isDarkMode
                                      ? Colors.grey[400]
                                      : Colors.grey[600],
                                ),
                              ),
                            ),
                          ],
                        ),
                        InkWell(
                          onTap: () => _showAddSubscriptionModal(isDarkMode),
                          borderRadius: BorderRadius.circular(6),
                          child: Padding(
                            padding: const EdgeInsets.all(4.0),
                            child: Text(
                              context.l10n.addNewSubscriptionAction,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: isDarkMode ? Colors.white : Colors.black,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    // ================= 3. GROUPED SUBSCRIPTIONS CARD =================
                    Container(
                      decoration: BoxDecoration(
                        color: isDarkMode
                            ? const Color(0xFF141418)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: borderColor, width: 1),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha: isDarkMode ? 0.25 : 0.03,
                            ),
                            blurRadius: 14,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ListView.separated(
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _subscriptions.length,
                        separatorBuilder: (context, index) => Divider(
                          height: 1,
                          thickness: 1,
                          color: isDarkMode
                              ? const Color(0xFF222228)
                              : const Color(0xFFF4F4F5),
                        ),
                        itemBuilder: (context, index) {
                          final sub = _subscriptions[index];
                          final days = _getDaysUntil(sub.renewalDay);

                          return Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                _showSubscriptionOptions(sub, isDarkMode);
                              },
                              borderRadius: index == 0
                                  ? const BorderRadius.vertical(
                                      top: Radius.circular(22),
                                    )
                                  : index == _subscriptions.length - 1
                                  ? const BorderRadius.vertical(
                                      bottom: Radius.circular(22),
                                    )
                                  : BorderRadius.zero,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 14,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color:
                                            (isDarkMode
                                                    ? Colors.white
                                                    : Colors.black)
                                                .withValues(alpha: 0.07),
                                        borderRadius: BorderRadius.circular(13),
                                      ),
                                      child: Icon(
                                        sub.icon,
                                        size: 20,
                                        color: isDarkMode
                                            ? Colors.white
                                            : Colors.black,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            sub.title,
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                              color: isDarkMode
                                                  ? Colors.white
                                                  : Colors.black,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Row(
                                            children: [
                                              Text(
                                                days == 0
                                                    ? context
                                                          .l10n
                                                          .dueTodayExclamation
                                                    : context.l10n
                                                          .inDaysFormatted(
                                                            days,
                                                          ),
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: days <= 3
                                                      ? const Color(0xFFF59E0B)
                                                      : (isDarkMode
                                                            ? Colors.grey[400]
                                                            : Colors.grey[600]),
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                '•',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  color: isDarkMode
                                                      ? Colors.grey[600]
                                                      : Colors.grey[400],
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                context.l10n
                                                    .dayOfMonthFormatted(
                                                      sub.renewalDay,
                                                    ),
                                                style: TextStyle(
                                                  fontSize: 11.5,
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
                                    const SizedBox(width: 8),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          _formatAmount(sub.amount),
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800,
                                            color: isDarkMode
                                                ? Colors.white
                                                : Colors.black,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isDarkMode
                                                ? const Color(0xFF222228)
                                                : const Color(0xFFF4F4F5),
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                          ),
                                          child: Text(
                                            sub.billingCycle == 'yearly'
                                                ? context.l10n.yearly
                                                : context.l10n.monthly,
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              color: isDarkMode
                                                  ? Colors.grey[400]
                                                  : Colors.grey[600],
                                            ),
                                          ),
                                        ),
                                      ],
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
              ),
            ),
    );
  }
}
