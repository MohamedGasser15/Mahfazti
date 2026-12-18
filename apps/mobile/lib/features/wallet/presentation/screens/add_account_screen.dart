import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:my_wallet/core/widgets/app_adaptive_text_field.dart';
import 'package:my_wallet/core/extensions/context_extensions.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:neo_cupertino/neo_cupertino.dart';

import 'package:my_wallet/core/constants/currency_constants.dart';
import 'package:my_wallet/core/services/message_service.dart';
import 'package:my_wallet/core/themes/ios_system_colors.dart';
import 'package:my_wallet/core/themes/app_theme.dart';
import 'package:my_wallet/core/utils/money_formatter.dart';
import 'package:my_wallet/core/widgets/app_back_button.dart';
import 'package:my_wallet/core/widgets/app_icon_picker_modal.dart';
import 'package:my_wallet/core/widgets/app_progress_indicator.dart';
import 'package:my_wallet/features/wallet/data/models/metal_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/account_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/bank_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/bank_picker_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/currency_picker_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/home_tab.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/add_stocks_crypto_flow_sheet.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/credit_card_details_modal.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';

/// Navigation steps for the Add Account wizard
enum AddAccountStep {
  selectType, // Step 1: Type selection
  selectPropertyCategory, // If Investment/Property: pick MMF, Apartment, Car, etc.
  fundAnnualYield, // For MMF: what does it pay a year
  assetValueChange, // For Apartment/Car/Business/Other: does value change on its own
  selectEWallet, // If E-Wallet: pick Vodafone, Orange, Etisalat, WE, Other
  selectNotifyMethod, // If Debit/Credit: SMS vs Notification
  enterSmsCardNumbers, // If SMS: enter card digits + examples + skip
  details, // Final details form
}

/// Property and investment categories
enum PropertyCategory {
  moneyMarketFund,
  apartment,
  car,
  business,
  stocksCrypto,
  somethingElse,
}

/// Configuration definition for each account / wallet type in monochrome style.
class AccountTypeDefinition {
  final String id;
  final String section; // 'spend' or 'own'
  final String titleAr;
  final String titleEn;
  final String subtitleAr;
  final String subtitleEn;
  final IconData icon;
  final String namePlaceholderAr;
  final String namePlaceholderEn;
  final String? extraFieldLabelAr;
  final String? extraFieldLabelEn;
  final String? extraFieldPlaceholderAr;
  final String? extraFieldPlaceholderEn;
  final TextInputType extraFieldKeyboardType;

  const AccountTypeDefinition({
    required this.id,
    required this.section,
    required this.titleAr,
    required this.titleEn,
    required this.subtitleAr,
    required this.subtitleEn,
    required this.icon,
    required this.namePlaceholderAr,
    required this.namePlaceholderEn,
    this.extraFieldLabelAr,
    this.extraFieldLabelEn,
    this.extraFieldPlaceholderAr,
    this.extraFieldPlaceholderEn,
    this.extraFieldKeyboardType = TextInputType.text,
  });
}

const List<AccountTypeDefinition> kAccountTypeDefinitions = [
  // SECTION 1: MONEY YOU CAN SPEND
  AccountTypeDefinition(
    id: 'bank',
    section: 'spend',
    titleAr: 'كارت خصم مباشر أو حساب بنكي',
    titleEn: 'Debit Card',
    subtitleAr: 'حساب بنكي جاري أو توفير، أو كارت خصم للسحب والمشتريات.',
    subtitleEn: 'A debit card or bank transfer account.',
    icon: Icons.wallet_outlined,
    namePlaceholderAr: 'مثال: CIB، البنك الأهلي، بنك مصر',
    namePlaceholderEn: 'e.g. CIB, NBE, HSBC',
  ),
  AccountTypeDefinition(
    id: 'credit_card',
    section: 'spend',
    titleAr: 'كارت مشتريات (ائتمان)',
    titleEn: 'Credit Card',
    subtitleAr: 'تتبع المصاريف والمديونية مقابل الحد الائتماني (Limit).',
    subtitleEn: 'Tracks spending against a credit limit.',
    icon: Icons.credit_card_outlined,
    namePlaceholderAr: 'مثال: CIB تيتانيوم، مشتريات الأهلي',
    namePlaceholderEn: 'e.g. CIB Titanium, NBE Platinum',
  ),
  AccountTypeDefinition(
    id: 'cash',
    section: 'spend',
    titleAr: 'كاش ونقدي',
    titleEn: 'Cash',
    subtitleAr: 'بدون بنك أو رسائل — تسجله بنفسك في أي وقت.',
    subtitleEn: 'No bank, no texts — you log it yourself.',
    icon: Icons.payments_outlined,
    namePlaceholderAr: 'مثال: فلوس الجيب، محفظة العربية، درج البيت',
    namePlaceholderEn: 'e.g. Pocket Cash, Home Drawer',
  ),
  AccountTypeDefinition(
    id: 'ewallet',
    section: 'spend',
    titleAr: 'محفظة إلكترونية',
    titleEn: 'E-wallet',
    subtitleAr: 'فودافون كاش، أورانج كاش، إنستاباي وما شابه.',
    subtitleEn: 'Vodafone Cash, Orange Cash, and similar.',
    icon: Icons.smartphone_outlined,
    namePlaceholderAr: 'مثال: فودافون كاش الأساسي، محفظة إنستاباي',
    namePlaceholderEn: 'e.g. Vodafone Cash, InstaPay',
  ),
  AccountTypeDefinition(
    id: 'savings',
    section: 'spend',
    titleAr: 'هدف ادخار',
    titleEn: 'Savings Goal',
    subtitleAr: 'هدف ادخار مستقل لتتبّع التقدم وربط الشهادات دون نقل المال.',
    subtitleEn:
        'Independent savings goal to track progress & link certificates without moving money.',
    icon: Icons.savings_outlined,
    namePlaceholderAr: 'مثال: حصالة الطوارئ، سيارة جديدة',
    namePlaceholderEn: 'e.g. Emergency Fund, New Car',
    extraFieldLabelAr: 'المبلغ المستهدف توفيره (اختياري)',
    extraFieldLabelEn: 'Target Savings Goal (optional)',
    extraFieldPlaceholderAr: 'مثال: 100,000',
    extraFieldPlaceholderEn: 'e.g. 100,000',
    extraFieldKeyboardType: TextInputType.number,
  ),

  // SECTION 2: THINGS YOU OWN
  AccountTypeDefinition(
    id: 'investment',
    section: 'own',
    titleAr: 'أصول واستثمار',
    titleEn: 'Property or investment',
    subtitleAr: 'شقة، عربية، بيزنس، أسهم أو صندوق استثماري.',
    subtitleEn: 'An apartment, a car, a business, a fund.',
    icon: Icons.view_in_ar_outlined,
    namePlaceholderAr: 'مثال: محفظة ثندر (Thndr)، صندوق استثماري',
    namePlaceholderEn: 'e.g. Thndr Portfolio, Mutual Fund',
    extraFieldLabelAr: 'نوع الأصل أو الملاحظة (اختياري)',
    extraFieldLabelEn: 'Asset Type / Note (optional)',
    extraFieldPlaceholderAr: 'مثال: محفظة أسهم البورصة',
    extraFieldPlaceholderEn: 'e.g. Stock Market Portfolio',
    extraFieldKeyboardType: TextInputType.text,
  ),
  AccountTypeDefinition(
    id: 'certificate',
    section: 'own',
    titleAr: 'شهادة بنكية أو وديعة',
    titleEn: 'Bank Certificate (CD)',
    subtitleAr: 'شهادات ادخار وودائع بعائد شهري أو سنوي.',
    subtitleEn: 'Certificates of deposit or fixed-term bank deposits.',
    icon: Icons.verified_outlined,
    namePlaceholderAr: 'مثال: شهادة البنك الأهلي 27%، شهادة بنك مصر',
    namePlaceholderEn: 'e.g. NBE 27% Certificate, Banque Misr CD',
    extraFieldLabelAr: 'نسبة العائد أو تاريخ الاستحقاق (اختياري)',
    extraFieldLabelEn: 'Yield % or Maturity Date (optional)',
    extraFieldPlaceholderAr: 'مثال: عائد 27% سنوي - يستحق 2027',
    extraFieldPlaceholderEn: 'e.g. 27% Annual Yield - Matures 2027',
    extraFieldKeyboardType: TextInputType.text,
  ),
  AccountTypeDefinition(
    id: 'gold',
    section: 'own',
    titleAr: 'ذهب وملاذ آمن',
    titleEn: 'Gold',
    subtitleAr: 'سبائك أو جنيهات ذهب، مقيمة بسعر اليوم.',
    subtitleEn: 'Bars or jewellery, valued at today\'s price.',
    icon: Icons.diamond_outlined,
    namePlaceholderAr: 'مثال: ذهب العائلة، ذهب الادخار',
    namePlaceholderEn: 'e.g. Family Gold, Savings Bullion',
  ),
  AccountTypeDefinition(
    id: 'silver',
    section: 'own',
    titleAr: 'فضة وسبائك',
    titleEn: 'Silver',
    subtitleAr: 'سبائك أو جنيهات وعملات فضة، مقيمة بسعر اليوم.',
    subtitleEn: 'Bars or coins, valued at today\'s price.',
    icon: Icons.circle_outlined,
    namePlaceholderAr: 'مثال: سبائك فضة، فضة الادخار',
    namePlaceholderEn: 'e.g. Silver Bars, Silver Savings',
  ),
];

class EWalletProvider {
  final String id;
  final String titleAr;
  final String titleEn;
  final String prefix;
  final IconData icon;

  const EWalletProvider({
    required this.id,
    required this.titleAr,
    required this.titleEn,
    required this.prefix,
    required this.icon,
  });
}

const List<EWalletProvider> kEWalletProviders = [
  EWalletProvider(
    id: 'vodafone',
    titleAr: 'فودافون كاش',
    titleEn: 'Vodafone Cash',
    prefix: '010',
    icon: Icons.phone_iphone_rounded,
  ),
  EWalletProvider(
    id: 'instapay',
    titleAr: 'إنستاباي (InstaPay)',
    titleEn: 'InstaPay',
    prefix: 'IP',
    icon: Icons.send_to_mobile_rounded,
  ),
  EWalletProvider(
    id: 'orange',
    titleAr: 'أورانج كاش',
    titleEn: 'Orange Cash',
    prefix: '012',
    icon: Icons.phone_android_rounded,
  ),
  EWalletProvider(
    id: 'etisalat',
    titleAr: 'اتصالات كاش (e&)',
    titleEn: 'Etisalat Cash (e&)',
    prefix: '011',
    icon: Icons.cell_tower_rounded,
  ),
  EWalletProvider(
    id: 'wepay',
    titleAr: 'وي باي (WE Pay)',
    titleEn: 'WE Pay',
    prefix: '015',
    icon: Icons.payment_rounded,
  ),
  EWalletProvider(
    id: 'telda',
    titleAr: 'تيلدا (Telda)',
    titleEn: 'Telda',
    prefix: 'Telda',
    icon: Icons.credit_card_rounded,
  ),
  EWalletProvider(
    id: 'fawry',
    titleAr: 'ماي فوري (myfawry)',
    titleEn: 'myfawry',
    prefix: 'Fawry',
    icon: Icons.account_balance_wallet_rounded,
  ),
  EWalletProvider(
    id: 'other',
    titleAr: 'محفظة أخرى',
    titleEn: 'Other E-Wallet',
    prefix: 'أخرى',
    icon: Icons.account_balance_wallet_outlined,
  ),
];

const List<String> kSupportedCurrenciesList = [
  'EGP',
  'USD',
  'EUR',
  'SAR',
  'AED',
  'KWD',
];

/// AddAccountScreen in clean monochrome (black & white) styling.
class AddAccountScreen extends StatefulWidget {
  final String currencyCode;
  final bool thingsYouOwnFirst;
  final Future<double?> Function(String from, String to)? fetchExchangeRate;
  final String? initialTypeId;
  final double? initialPrincipalAmount;
  final String? initialFundingSourceAccountId;
  final List<AccountItem>? initialAccounts;

  const AddAccountScreen({
    super.key,
    this.currencyCode = 'EGP',
    this.thingsYouOwnFirst = false,
    this.fetchExchangeRate,
    this.initialTypeId,
    this.initialPrincipalAmount,
    this.initialFundingSourceAccountId,
    this.initialAccounts,
  });

  @override
  State<AddAccountScreen> createState() => _AddAccountScreenState();
}

class _AddAccountScreenState extends State<AddAccountScreen> {
  final List<AddAccountStep> _stepHistory = [AddAccountStep.selectType];
  bool _navigatingBack = false;
  bool _trackingBackSwipe = false;
  double _backSwipeDistance = 0;
  AddAccountStep get _currentStep => _stepHistory.last;

  String _selectedTypeId = 'bank';
  bool _hasChosenType = false;
  late IconData _selectedIcon;
  late String _selectedCurrency;
  bool _hasUserManuallySelectedIcon = false;
  String? _autoGuessReason;

  IconData? _guessIconFromName(String text) {
    final clean = text.trim().toLowerCase();
    if (clean.isEmpty) return null;

    // Gold / Jewelry
    if (clean.contains('ذهب') ||
        clean.contains('gold') ||
        clean.contains('سبيك') ||
        clean.contains('عيار')) {
      return Icons.diamond_outlined;
    }
    // Silver / Bullion
    if (clean.contains('فضة') ||
        clean.contains('فضه') ||
        clean.contains('silver')) {
      return Icons.circle_outlined;
    }
    // Bank Certificate / Deposit
    if (clean.contains('شهادة') ||
        clean.contains('شهاده') ||
        clean.contains('وديعة') ||
        clean.contains('وديعه') ||
        clean.contains('certificate') ||
        clean.contains('cd')) {
      return Icons.verified_outlined;
    }
    // Car / Vehicle / Fuel
    if (clean.contains('عرب') ||
        clean.contains('سيار') ||
        clean.contains('car') ||
        clean.contains('بنزين') ||
        clean.contains('أوبر') ||
        clean.contains('uber')) {
      return Icons.directions_car_rounded;
    }
    // Home / Apartment / Rent / Real Estate
    if (clean.contains('بيت') ||
        clean.contains('شقة') ||
        clean.contains('منزل') ||
        clean.contains('home') ||
        clean.contains('إيجار') ||
        clean.contains('عقار')) {
      return Icons.home_rounded;
    }
    // Travel / Flight / Vacation
    if (clean.contains('سفر') ||
        clean.contains('رحل') ||
        clean.contains('طيران') ||
        clean.contains('travel') ||
        clean.contains('flight') ||
        clean.contains('مصيف') ||
        clean.contains('تذاكر')) {
      return Icons.flight_takeoff_rounded;
    }
    // Savings / Gam'eya / Emergency
    if (clean.contains('جمعية') ||
        clean.contains('حصالة') ||
        clean.contains('تحويش') ||
        clean.contains('توفير') ||
        clean.contains('savings')) {
      return Icons.savings_rounded;
    }
    // Emergency / Safety / Protection
    if (clean.contains('طوارئ') ||
        clean.contains('أمان') ||
        clean.contains('حماية') ||
        clean.contains('emergency') ||
        clean.contains('تأمين')) {
      return Icons.shield_outlined;
    }
    // Stocks / Trading / Crypto / Funds / Thndr
    if (clean.contains('أسهم') ||
        clean.contains('بورصة') ||
        clean.contains('ثندر') ||
        clean.contains('thndr') ||
        clean.contains('تداول') ||
        clean.contains('صندوق') ||
        clean.contains('crypto') ||
        clean.contains('بيتكوين') ||
        clean.contains('استثمار') ||
        clean.contains('أرباح')) {
      return Icons.trending_up_rounded;
    }
    // Cash / Pocket / Wallet
    if (clean.contains('كاش') ||
        clean.contains('نقدي') ||
        clean.contains('جيب') ||
        clean.contains('cash') ||
        clean.contains('درج') ||
        clean.contains('فكة')) {
      return Icons.payments_outlined;
    }
    // Mobile Wallets / InstaPay / Telda
    if (clean.contains('فودافون') ||
        clean.contains('vodafone') ||
        clean.contains('أورانج') ||
        clean.contains('orange') ||
        clean.contains('اتصالات') ||
        clean.contains('etisalat') ||
        clean.contains('we pay') ||
        clean.contains('وي باي') ||
        clean.contains('إنستاباي') ||
        clean.contains('instapay') ||
        clean.contains('تيلدا') ||
        clean.contains('telda') ||
        clean.contains('كلافر')) {
      return Icons.smartphone_outlined;
    }
    // Credit Card / Shopping Card
    if (clean.contains('كريدت') ||
        clean.contains('credit') ||
        clean.contains('مشتريات') ||
        clean.contains('فيزا') ||
        clean.contains('تيتانيوم') ||
        clean.contains('بلاتينيوم') ||
        clean.contains('gold card')) {
      return Icons.credit_card_rounded;
    }
    // Bank Account / Debit
    if (clean.contains('بنك') ||
        clean.contains('bank') ||
        clean.contains('cib') ||
        clean.contains('أهلي') ||
        clean.contains('nbe') ||
        clean.contains('مصر') ||
        clean.contains('qnb') ||
        clean.contains('hsbc') ||
        clean.contains('إسكندرية') ||
        clean.contains('حساب جاري') ||
        clean.contains('حساب توفير')) {
      return Icons.account_balance_rounded;
    }
    // Shopping / Grocery
    if (clean.contains('شراء') ||
        clean.contains('تسوق') ||
        clean.contains('shop') ||
        clean.contains('سوق') ||
        clean.contains('كارفور') ||
        clean.contains('هايبر')) {
      return Icons.shopping_bag_outlined;
    }
    // Gift
    if (clean.contains('هدية') || clean.contains('gift')) {
      return Icons.card_giftcard_rounded;
    }
    // Gym / Sports
    if (clean.contains('جيم') ||
        clean.contains('gym') ||
        clean.contains('رياضة') ||
        clean.contains('تمرين')) {
      return Icons.fitness_center_rounded;
    }
    // Food / Restaurant / Cafe
    if (clean.contains('مطعم') ||
        clean.contains('أكل') ||
        clean.contains('طعام') ||
        clean.contains('food') ||
        clean.contains('كافيه') ||
        clean.contains('قهوة') ||
        clean.contains('cafe') ||
        clean.contains('coffee')) {
      return Icons.restaurant_rounded;
    }
    // Medical / Pharmacy / Health
    if (clean.contains('صيدلية') ||
        clean.contains('دواء') ||
        clean.contains('دكتور') ||
        clean.contains('علاج') ||
        clean.contains('مستشفى') ||
        clean.contains('health') ||
        clean.contains('medical')) {
      return Icons.medical_services_rounded;
    }
    // School / Education
    if (clean.contains('مدرسة') ||
        clean.contains('جامعة') ||
        clean.contains('كورس') ||
        clean.contains('تعليم') ||
        clean.contains('دراسة') ||
        clean.contains('school')) {
      return Icons.school_rounded;
    }
    // Salary / Work
    if (clean.contains('راتب') ||
        clean.contains('مرتب') ||
        clean.contains('شغل') ||
        clean.contains('عمل') ||
        clean.contains('وظيفة') ||
        clean.contains('salary')) {
      return Icons.work_rounded;
    }
    // Bills / Electricity / Utilities
    if (clean.contains('كهرباء') ||
        clean.contains('غاز') ||
        clean.contains('مياه') ||
        clean.contains('فاتورة') ||
        clean.contains('نور') ||
        clean.contains('bills')) {
      return Icons.lightbulb_rounded;
    }

    return null;
  }

  void _handleNameChanged(String val) {
    if (!_hasUserManuallySelectedIcon) {
      final guessed = _guessIconFromName(val);
      if (guessed != null) {
        _selectedIcon = guessed;
        _autoGuessReason = val.trim();
      } else if (val.trim().isEmpty) {
        _selectedIcon = _selectedType.icon;
        _autoGuessReason = null;
      }
    }
    setState(() {});
  }

  // E-Wallet state
  String? _selectedEWallet;

  // Debit & Credit notification & SMS state
  String? _selectedNotifyMethod; // 'sms' or 'notification'
  final List<String> _smsCardNumbers = [];
  final TextEditingController _smsNumberInputController =
      TextEditingController();
  final FocusNode _smsNumberFocusNode = FocusNode();
  bool _showSmsExamples = false;

  // Bank & Credit Card fields
  String? _selectedBank;
  static const int _defaultBillingDay = 25;
  static const int _defaultDueDay = 15;

  // Text Controllers
  final TextEditingController _nameController = TextEditingController();
  bool _hideNameSuggestions = false;
  final TextEditingController _balanceController = TextEditingController();
  final TextEditingController _creditLimitController = TextEditingController();
  final TextEditingController _billingDayController = TextEditingController();
  final TextEditingController _dueDayController = TextEditingController();
  final TextEditingController _availableBalanceController =
      TextEditingController();
  final TextEditingController _minPaymentController = TextEditingController();
  final TextEditingController _extraFieldController = TextEditingController();

  // Precious Metals (Gold & Silver)
  final TextEditingController _metalWeightController = TextEditingController();
  final TextEditingController _metalPurchasePriceController =
      TextEditingController();
  final FocusNode _metalWeightFocusNode = FocusNode();
  final FocusNode _metalPurchasePriceFocusNode = FocusNode();
  String _selectedMetalKarat = '21';
  DateTime? _metalPurchaseDate;
  final GlobalKey _metalPurchaseDateButtonKey = GlobalKey();
  bool _autoUpdateMetalPrice = true;
  MetalQuotesModel? _metalQuotes;
  final ValueNotifier<int> _metalQuoteRevision = ValueNotifier<int>(0);
  bool _isLoadingMetalQuotes = false;
  bool _metalPurchasePriceWasEdited = false;
  String? _initialFinancialAccountId;
  String? _defaultPaymentAccountId;
  List<AccountItem> _availableFinancialAccounts = [];

  // Bank Certificate / Deposit state
  final TextEditingController _certPrincipalController =
      TextEditingController();
  final FocusNode _certPrincipalFocusNode = FocusNode();
  final TextEditingController _certRateController = TextEditingController();
  final FocusNode _certRateFocusNode = FocusNode();
  final TextEditingController _certExchangeRateController =
      TextEditingController(text: '1.0');
  DateTime _certStartDate = DateUtils.dateOnly(DateTime.now());
  DateTime? _certFirstPayoutDate;
  bool _certHasEndDate = false;
  bool _hasGoalTargetDate = false;
  DateTime _goalTargetDate = DateTime.now().add(const Duration(days: 365));
  DateTime _certMaturityDate = DateUtils.dateOnly(
    DateTime.now(),
  ).add(const Duration(days: 365 * 3));
  String _certFrequency = 'monthly';
  String? _certDepositAccountId;
  bool _certAutoAddIncome = true;
  String _certFundingSource = 'already_in_bank';
  String? _certSourceAccountId;
  bool _certFxLoading = false;
  bool _certFxFailed = false;
  String? _certValidationError;

  // Property & Investment wizard state
  PropertyCategory? _selectedPropertyCategory;
  String? _selectedStocksPlatform;
  final TextEditingController _investedAmountController =
      TextEditingController();
  final FocusNode _investedAmountFocusNode = FocusNode();
  final TextEditingController _assetPurchasePriceController =
      TextEditingController();
  final FocusNode _assetPurchasePriceFocusNode = FocusNode();
  double? _assetFxRate = 1.0;
  bool _isLoadingAssetFx = false;
  bool _assetFxFailed = false;
  int _assetFxRequestId = 0;
  final TextEditingController _fundYieldController = TextEditingController();
  final FocusNode _fundYieldFocusNode = FocusNode();
  String? _fundYieldError;

  static double? _parseValidFundYieldRate(String raw) {
    final cleaned = raw.trim().replaceAll(',', '').replaceAll('%', '');
    if (cleaned.isEmpty) return null;
    final parsed = double.tryParse(cleaned);
    if (parsed == null || !parsed.isFinite || parsed < 0 || parsed > 100) {
      return null;
    }
    return parsed;
  }

  bool _autoEstimateValue = false; // false = update myself, true = yes about X%
  String _reminderPeriod =
      'monthly'; // 'monthly', '3_months', '6_months', 'never'
  final TextEditingController _estimateRateController = TextEditingController();
  final FocusNode _estimateRateFocusNode = FocusNode();
  String _estimateDirection = 'up'; // 'up' or 'down'
  final TextEditingController _noteController = TextEditingController();
  final FocusNode _noteFocusNode = FocusNode();

  // Focus Nodes
  final FocusNode _nameFocusNode = FocusNode();
  final FocusNode _balanceFocusNode = FocusNode();
  final FocusNode _creditLimitFocusNode = FocusNode();
  final FocusNode _billingDayFocusNode = FocusNode();
  final FocusNode _dueDayFocusNode = FocusNode();
  final FocusNode _availableBalanceFocusNode = FocusNode();
  final FocusNode _minPaymentFocusNode = FocusNode();
  final FocusNode _extraFieldFocusNode = FocusNode();

  // Additional Account Options (Toggles)
  bool _excludeFromTotal = false;
  bool _receiveAtmWithdrawals = false;
  bool _autoAddInstapayFee = false;

  bool _isSubmitting = false;

  AccountTypeDefinition get _selectedType => kAccountTypeDefinitions.firstWhere(
    (t) => t.id == _selectedTypeId,
    orElse: () => kAccountTypeDefinitions.first,
  );

  bool get _isIOSPlatform =>
      Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;

  Color _fieldLabelColor(bool isDarkMode) => _isIOSPlatform
      ? resolveIosSystemColor(context, CupertinoColors.label)
      : (isDarkMode ? const Color(0xFFE4E4E7) : const Color(0xFF27272A));

  Color _secondaryTextColor(bool isDarkMode) => _isIOSPlatform
      ? resolveIosSystemColor(context, CupertinoColors.secondaryLabel)
      : (isDarkMode ? const Color(0xFFA1A1AA) : const Color(0xFF71717A));

  Color _chevronColor(bool isDarkMode) => _isIOSPlatform
      ? resolveIosSystemColor(context, CupertinoColors.tertiaryLabel)
      : (isDarkMode ? const Color(0xFFA1A1AA) : const Color(0xFF71717A));

  @override
  void initState() {
    super.initState();
    _selectedIcon = kAccountTypeDefinitions.first.icon;
    _selectedCurrency = widget.currencyCode.isNotEmpty
        ? widget.currencyCode
        : 'EGP';

    if (widget.initialTypeId != null && widget.initialTypeId!.isNotEmpty) {
      final matchedType = kAccountTypeDefinitions.firstWhere(
        (t) => t.id == widget.initialTypeId,
        orElse: () => kAccountTypeDefinitions.first,
      );
      _selectedTypeId = matchedType.id;
      _selectedIcon = matchedType.icon;
      _stepHistory
        ..clear()
        ..add(AddAccountStep.details);
      if (widget.initialPrincipalAmount != null &&
          widget.initialPrincipalAmount! > 0) {
        final v = widget.initialPrincipalAmount!;
        _certPrincipalController.text = v % 1 == 0
            ? v.toStringAsFixed(0)
            : v.toStringAsFixed(2);
      }
      if (widget.initialFundingSourceAccountId != null &&
          widget.initialFundingSourceAccountId!.isNotEmpty) {
        _certFundingSource = 'from_account';
        _certSourceAccountId = widget.initialFundingSourceAccountId;
      }
    }
    if (widget.initialAccounts != null && widget.initialAccounts!.isNotEmpty) {
      _availableFinancialAccounts = widget.initialAccounts!
          .where(
            (a) =>
                a.isFinancialAccount ||
                (widget.initialFundingSourceAccountId != null &&
                    a.id == widget.initialFundingSourceAccountId),
          )
          .toList();
    }

    _nameFocusNode.addListener(_onFocusChange);
    _balanceFocusNode.addListener(_onFocusChange);
    _creditLimitFocusNode.addListener(_onFocusChange);
    _billingDayFocusNode.addListener(_onFocusChange);
    _dueDayFocusNode.addListener(_onFocusChange);
    _availableBalanceFocusNode.addListener(_onFocusChange);
    _minPaymentFocusNode.addListener(_onFocusChange);
    _extraFieldFocusNode.addListener(_onFocusChange);
    _smsNumberFocusNode.addListener(_onFocusChange);
    _metalWeightFocusNode.addListener(_onFocusChange);
    _metalPurchasePriceFocusNode.addListener(_onFocusChange);
    _fundYieldFocusNode.addListener(_onFocusChange);
    _estimateRateFocusNode.addListener(_onFocusChange);
    _noteFocusNode.addListener(_onFocusChange);
    _investedAmountFocusNode.addListener(_onFocusChange);
    _assetPurchasePriceFocusNode.addListener(_onFocusChange);

    _loadInitialMetalData();
  }

  Future<void> _syncAssetFundingFxRate() async {
    final requestId = ++_assetFxRequestId;
    final expectedWalletId = _initialFinancialAccountId;
    if (_selectedTypeId != 'investment' || expectedWalletId == null) {
      if (mounted) {
        setState(() {
          _assetFxRate = 1.0;
          _isLoadingAssetFx = false;
          _assetFxFailed = false;
        });
      }
      return;
    }
    final wallet = _availableFinancialAccounts
        .where((a) => a.id == expectedWalletId)
        .firstOrNull;
    if (wallet == null) return;
    final fromCurr = _selectedCurrency.trim().toUpperCase();
    final toCurr = wallet.currency.trim().toUpperCase();
    if (fromCurr == toCurr) {
      if (mounted) {
        setState(() {
          _assetFxRate = 1.0;
          _isLoadingAssetFx = false;
          _assetFxFailed = false;
        });
      }
      return;
    }
    if (mounted) {
      setState(() {
        _isLoadingAssetFx = true;
        _assetFxFailed = false;
        _assetFxRate = null;
      });
    }
    try {
      final fetcher =
          widget.fetchExchangeRate ?? AccountRepository().getExchangeRate;
      final rate = await fetcher(fromCurr, toCurr);
      if (!mounted ||
          requestId != _assetFxRequestId ||
          _initialFinancialAccountId != expectedWalletId ||
          _selectedCurrency.trim().toUpperCase() != fromCurr) {
        return;
      }
      setState(() {
        _isLoadingAssetFx = false;
        if (rate != null && rate > 0) {
          _assetFxRate = rate;
          _assetFxFailed = false;
        } else {
          _assetFxRate = null;
          _assetFxFailed = true;
        }
      });
    } catch (_) {
      if (!mounted ||
          requestId != _assetFxRequestId ||
          _initialFinancialAccountId != expectedWalletId ||
          _selectedCurrency.trim().toUpperCase() != fromCurr) {
        return;
      }
      setState(() {
        _isLoadingAssetFx = false;
        _assetFxRate = null;
        _assetFxFailed = true;
      });
    }
  }

  void _loadInitialMetalData() {
    _fetchFinancialAccounts();
    _fetchLiveMetalQuotes();
  }

  Future<void> _fetchFinancialAccounts() async {
    try {
      final accounts = await AccountRepository().getAccounts();
      if (!mounted) return;
      setState(() {
        _availableFinancialAccounts = accounts
            .where(
              (a) =>
                  a.isFinancialAccount ||
                  (widget.initialFundingSourceAccountId != null &&
                      a.id == widget.initialFundingSourceAccountId),
            )
            .toList();
        final liquid = _availableFinancialAccounts
            .where((a) => a.isLiquidPaymentAccount)
            .toList();
        if (_certSourceAccountId == null && liquid.isNotEmpty) {
          final mainAcc = liquid.where((a) => a.isMain).toList();
          _certSourceAccountId =
              (mainAcc.isNotEmpty ? mainAcc.first : liquid.first).id;
        }
      });
    } catch (_) {}
  }

  Future<void> _fetchLiveMetalQuotes() async {
    if (!mounted) return;
    final requestedCurrency = _selectedCurrency;
    setState(() => _isLoadingMetalQuotes = true);
    try {
      final quotes = await AccountRepository().getMetalLiveQuotes(
        currency: requestedCurrency,
      );
      if (!mounted || _selectedCurrency != requestedCurrency) return;
      setState(() {
        _metalQuotes = quotes;
        _isLoadingMetalQuotes = false;
      });
      _metalQuoteRevision.value++;
    } catch (_) {
      if (mounted && _selectedCurrency == requestedCurrency) {
        setState(() => _isLoadingMetalQuotes = false);
      }
    }
  }

  void _onFocusChange() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _metalQuoteRevision.dispose();
    _nameFocusNode.removeListener(_onFocusChange);
    _balanceFocusNode.removeListener(_onFocusChange);
    _creditLimitFocusNode.removeListener(_onFocusChange);
    _billingDayFocusNode.removeListener(_onFocusChange);
    _dueDayFocusNode.removeListener(_onFocusChange);
    _availableBalanceFocusNode.removeListener(_onFocusChange);
    _minPaymentFocusNode.removeListener(_onFocusChange);
    _extraFieldFocusNode.removeListener(_onFocusChange);
    _smsNumberFocusNode.removeListener(_onFocusChange);
    _metalWeightFocusNode.removeListener(_onFocusChange);
    _metalPurchasePriceFocusNode.removeListener(_onFocusChange);
    _fundYieldFocusNode.removeListener(_onFocusChange);
    _estimateRateFocusNode.removeListener(_onFocusChange);
    _noteFocusNode.removeListener(_onFocusChange);
    _investedAmountFocusNode.removeListener(_onFocusChange);
    _assetPurchasePriceFocusNode.removeListener(_onFocusChange);

    _smsNumberInputController.dispose();
    _smsNumberFocusNode.dispose();
    _nameController.dispose();
    _balanceController.dispose();
    _creditLimitController.dispose();
    _billingDayController.dispose();
    _dueDayController.dispose();
    _availableBalanceController.dispose();
    _minPaymentController.dispose();
    _extraFieldController.dispose();
    _metalWeightController.dispose();
    _metalPurchasePriceController.dispose();
    _fundYieldController.dispose();
    _estimateRateController.dispose();
    _noteController.dispose();
    _investedAmountController.dispose();
    _assetPurchasePriceController.dispose();
    _certPrincipalController.dispose();
    _certPrincipalFocusNode.dispose();
    _certRateController.dispose();
    _certRateFocusNode.dispose();
    _certExchangeRateController.dispose();

    _nameFocusNode.dispose();
    _balanceFocusNode.dispose();
    _creditLimitFocusNode.dispose();
    _billingDayFocusNode.dispose();
    _dueDayFocusNode.dispose();
    _availableBalanceFocusNode.dispose();
    _minPaymentFocusNode.dispose();
    _investedAmountFocusNode.dispose();
    _assetPurchasePriceFocusNode.dispose();
    _extraFieldFocusNode.dispose();
    _metalWeightFocusNode.dispose();
    _metalPurchasePriceFocusNode.dispose();
    _fundYieldFocusNode.dispose();
    _estimateRateFocusNode.dispose();
    _noteFocusNode.dispose();
    super.dispose();
  }

  void _pushStep(AddAccountStep step) {
    HapticFeedback.selectionClick();
    FocusScope.of(context).unfocus();
    setState(() {
      _navigatingBack = false;
      _stepHistory.add(step);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (step == AddAccountStep.fundAnnualYield) {
        _fundYieldFocusNode.requestFocus();
      } else if (step == AddAccountStep.assetValueChange) {
        if (_autoEstimateValue) {
          _estimateRateFocusNode.requestFocus();
        }
      } else if (step == AddAccountStep.details) {
        FocusScope.of(context).unfocus();
      }
    });
  }

  void _onBackTapped() {
    HapticFeedback.selectionClick();
    FocusScope.of(context).unfocus();
    if (_stepHistory.length > 1) {
      setState(() {
        _navigatingBack = true;
        _stepHistory.removeLast();
      });
    } else {
      Navigator.of(context).pop();
    }
  }

  void _startBackSwipe(DragStartDetails details) {
    final isIOS =
        Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    if (!isIOS || _stepHistory.length <= 1) {
      _trackingBackSwipe = false;
      return;
    }
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final width = MediaQuery.sizeOf(context).width;
    final dx = details.globalPosition.dx;
    _trackingBackSwipe = isRtl ? dx >= width - 32 : dx <= 32;
    _backSwipeDistance = 0;
  }

  void _updateBackSwipe(DragUpdateDetails details) {
    if (_trackingBackSwipe) {
      _backSwipeDistance += details.primaryDelta ?? 0;
    }
  }

  void _endBackSwipe(DragEndDetails details) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final directionalDistance = isRtl
        ? -_backSwipeDistance
        : _backSwipeDistance;
    final directionalVelocity = isRtl
        ? -(details.primaryVelocity ?? 0)
        : (details.primaryVelocity ?? 0);
    final shouldGoBack =
        _trackingBackSwipe &&
        (directionalDistance >= 72 || directionalVelocity >= 450);
    _trackingBackSwipe = false;
    _backSwipeDistance = 0;
    if (shouldGoBack) _onBackTapped();
  }

  Future<void> _openStocksCryptoFlow() async {
    final createdId = await Navigator.of(context).push<int>(
      Platform.isIOS
          ? CupertinoPageRoute(
              builder: (_) =>
                  AddStocksCryptoFlowSheet(userCurrency: widget.currencyCode),
            )
          : MaterialPageRoute(
              builder: (_) =>
                  AddStocksCryptoFlowSheet(userCurrency: widget.currencyCode),
            ),
    );
    if (createdId != null && mounted) {
      AccountItem? createdAccount;
      try {
        final accounts = await AccountRepository().getAccounts();
        createdAccount = accounts
            .where((a) => a.id == createdId.toString())
            .firstOrNull;
      } catch (_) {}
      if (!mounted) return;
      Navigator.of(context).pop(createdAccount);
    }
  }

  void _onTypeSelected(AccountTypeDefinition typeDef) async {
    HapticFeedback.selectionClick();
    final isSameType = _hasChosenType && _selectedTypeId == typeDef.id;
    if (!isSameType) {
      setState(() {
        _hasChosenType = true;
        _selectedTypeId = typeDef.id;
        _selectedIcon = typeDef.icon;
        _hasUserManuallySelectedIcon = false;
        _autoGuessReason = null;
        _selectedBank = null;
        _selectedEWallet = null;
        _selectedNotifyMethod = null;
        _nameController.clear();
        _hideNameSuggestions = false;
        _balanceController.clear();
        _creditLimitController.clear();
        _availableBalanceController.clear();
        _minPaymentController.clear();
        _defaultPaymentAccountId = null;
        _certPrincipalController.clear();
        _certRateController.clear();
        _certExchangeRateController.text = '1.0';
        _certStartDate = DateUtils.dateOnly(DateTime.now());
        _certFirstPayoutDate = null;
        _certHasEndDate = false;
        _hasGoalTargetDate = false;
        _goalTargetDate = DateTime.now().add(const Duration(days: 365));
        _certMaturityDate = DateUtils.dateOnly(
          DateTime.now(),
        ).add(const Duration(days: 365 * 3));
        _certFrequency = 'monthly';
        _certAutoAddIncome = true;
        _certFundingSource = 'already_in_bank';
        _certValidationError = null;
        _extraFieldController.clear();
        _metalWeightController.clear();
        _metalPurchasePriceController.clear();
        _metalPurchasePriceWasEdited = false;
        _metalPurchaseDate = null;
        _autoUpdateMetalPrice = true;
        _selectedMetalKarat = (typeDef.id == 'silver') ? '925' : '21';
        _excludeFromTotal = false;
        _receiveAtmWithdrawals = false;
        _autoAddInstapayFee = false;
        _selectedPropertyCategory = null;
        _fundYieldController.clear();
        _fundYieldError = null;
        _autoEstimateValue = false;
        _reminderPeriod = 'monthly';
        _estimateRateController.clear();
        _estimateDirection = 'up';
        _noteController.clear();
      });
    }

    if (typeDef.id == 'cash') {
      _pushStep(AddAccountStep.details);
    } else if (typeDef.id == 'ewallet') {
      _pushStep(AddAccountStep.selectEWallet);
    } else if (typeDef.id == 'bank' || typeDef.id == 'credit_card') {
      _pushStep(AddAccountStep.selectNotifyMethod);
    } else if (typeDef.id == 'investment') {
      _pushStep(AddAccountStep.selectPropertyCategory);
    } else {
      _pushStep(AddAccountStep.details);
    }
  }

  void _onPropertyCategorySelected(PropertyCategory cat, bool isAr) {
    HapticFeedback.selectionClick();

    setState(() {
      _selectedPropertyCategory = cat;
      _hasUserManuallySelectedIcon = false;
    });

    switch (cat) {
      case PropertyCategory.stocksCrypto:
        _openStocksCryptoFlow();
        break;
      case PropertyCategory.moneyMarketFund:
        setState(() {
          _selectedIcon = CupertinoIcons.chart_pie_fill;
          _autoGuessReason = context.l10n.moneyMarketFund2;
          _nameController.text = context.l10n.moneyMarketFund2;
        });
        _pushStep(AddAccountStep.fundAnnualYield);
        break;
      case PropertyCategory.apartment:
        setState(() {
          _selectedIcon = CupertinoIcons.building_2_fill;
          _autoGuessReason = context.l10n.apartment;
          _nameController.text = context.l10n.apartment;
          _estimateDirection = 'up';
        });
        _pushStep(AddAccountStep.assetValueChange);
        break;
      case PropertyCategory.car:
        setState(() {
          _selectedIcon = CupertinoIcons.car_detailed;
          _autoGuessReason = context.l10n.car;
          _nameController.text = context.l10n.car;
          _estimateDirection = 'down';
        });
        _pushStep(AddAccountStep.assetValueChange);
        break;
      case PropertyCategory.business:
        setState(() {
          _selectedIcon = CupertinoIcons.briefcase_fill;
          _autoGuessReason = context.l10n.business2;
          _nameController.text = context.l10n.business2;
          _estimateDirection = 'up';
        });
        _pushStep(AddAccountStep.assetValueChange);
        break;
      case PropertyCategory.somethingElse:
        setState(() {
          _selectedIcon = CupertinoIcons.cube_box_fill;
          _autoGuessReason = context.l10n.personalAsset2;
          _nameController.text = context.l10n.personalAsset2;
          _estimateDirection = 'up';
        });
        _pushStep(AddAccountStep.assetValueChange);
        break;
    }
  }

  void _onEWalletSelected(EWalletProvider wallet) {
    HapticFeedback.selectionClick();
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isSameWallet = _selectedEWallet == wallet.id;
    setState(() {
      _selectedEWallet = wallet.id;
      if (!isSameWallet || !_hasUserManuallySelectedIcon) {
        _selectedIcon = wallet.icon;
      }
      _autoGuessReason = wallet.titleAr;
      if (!isSameWallet || _nameController.text.trim().isEmpty) {
        _nameController.text = isAr ? wallet.titleAr : wallet.titleEn;
      }
    });
    _pushStep(AddAccountStep.details);
  }

  void _onNotifyMethodSelected(String method) {
    HapticFeedback.selectionClick();
    setState(() {
      _selectedNotifyMethod = method;
    });

    if (method == 'sms') {
      _pushStep(AddAccountStep.enterSmsCardNumbers);
    } else {
      // In notification method: skip the last 4 digits screen and go directly to details
      _pushStep(AddAccountStep.details);
    }
  }

  void _addSmsCardNumber() {
    final text = _smsNumberInputController.text.trim();
    if (text.isEmpty) return;
    final digits = text.replaceAll(RegExp(r'\D'), '');
    final cardNumber = digits.length > 4
        ? digits.substring(digits.length - 4)
        : digits;
    if (cardNumber.isEmpty) return;

    HapticFeedback.lightImpact();
    setState(() {
      if (!_smsCardNumbers.contains(cardNumber)) {
        _smsCardNumbers.add(cardNumber);
      }
      _smsNumberInputController.clear();
    });
  }

  void _removeSmsCardNumber(String number) {
    HapticFeedback.lightImpact();
    setState(() {
      _smsCardNumbers.remove(number);
    });
  }

  void _proceedFromSmsStep() {
    // If user has written something in the field but didn't press '+', add it
    final remaining = _smsNumberInputController.text.trim();
    if (remaining.isNotEmpty) {
      final digits = remaining.replaceAll(RegExp(r'\D'), '');
      final cardNumber = digits.length > 4
          ? digits.substring(digits.length - 4)
          : digits;
      if (cardNumber.isNotEmpty && !_smsCardNumbers.contains(cardNumber)) {
        _smsCardNumbers.add(cardNumber);
        _smsNumberInputController.clear();
      }
    }
    _pushStep(AddAccountStep.details);
  }

  int _calculateTotalSteps() {
    if (_currentStep == AddAccountStep.selectType) {
      return 2;
    }
    if (_selectedTypeId == 'investment') {
      return 3;
    }
    if (_selectedTypeId == 'cash' ||
        _selectedTypeId == 'savings' ||
        _selectedTypeId == 'gold' ||
        _selectedTypeId == 'silver' ||
        _selectedTypeId == 'certificate') {
      return 2;
    }
    if (_selectedTypeId == 'ewallet') {
      return 3;
    }
    if (_selectedTypeId == 'bank' || _selectedTypeId == 'credit_card') {
      if (_selectedNotifyMethod == 'notification') {
        return 3;
      }
      return 4;
    }
    return 3;
  }

  String _getStepTitle(bool isAr) {
    switch (_currentStep) {
      case AddAccountStep.selectType:
        return context.l10n.whatAreYouAdding;
      case AddAccountStep.selectPropertyCategory:
        return context.l10n.assetCategory;
      case AddAccountStep.fundAnnualYield:
        return context.l10n.annualYield;
      case AddAccountStep.assetValueChange:
        return context.l10n.assetValueChange;
      case AddAccountStep.selectEWallet:
        return context.l10n.selectEWallet;
      case AddAccountStep.selectNotifyMethod:
        return context.l10n.trackingMethod;
      case AddAccountStep.enterSmsCardNumbers:
        return context.l10n.cardSmsNumbers;
      case AddAccountStep.details:
        return context.l10n.accountDetails;
    }
  }

  String _getStepSubtitle(bool isAr) {
    switch (_currentStep) {
      case AddAccountStep.selectType:
        return context.l10n.chooseAnAccountTypeToCustomize;
      case AddAccountStep.selectPropertyCategory:
        return context.l10n.chooseInvestmentOrAssetTypeTo;
      case AddAccountStep.fundAnnualYield:
        return context.l10n.estimatedAnnualYieldGuidelineOnly;
      case AddAccountStep.assetValueChange:
        return context.l10n.automaticEstimateOrManualUpdate;
      case AddAccountStep.selectEWallet:
        return context.l10n.selectYourMobileWalletToConfigure;
      case AddAccountStep.selectNotifyMethod:
        return context.l10n.howDoesYourBankNotifyYou;
      case AddAccountStep.enterSmsCardNumbers:
        return context.l10n.theNumberThatAppearsInBank;
      case AddAccountStep.details:
        return context.l10n.enterAccountDetailsToSaveImmediately;
    }
  }

  Future<void> _submitAccount() async {
    final name = _nameController.text.trim();

    if (name.isEmpty) {
      HapticFeedback.heavyImpact();
      MessageService.showError(
        context: context,
        message: context.l10n.pleaseEnterAccountOrWalletName,
      );
      _nameFocusNode.requestFocus();
      return;
    }

    if (_selectedTypeId == 'certificate') {
      final principal = double.tryParse(
        _certPrincipalController.text.trim().replaceAll(',', ''),
      );
      final rate = double.tryParse(
        _certRateController.text.trim().replaceAll(',', ''),
      );
      if (principal == null || principal <= 0) {
        setState(() {
          _certValidationError = context.l10n.enterACertificatePrincipalGreater;
        });
        return;
      }
      if (rate == null || rate <= 0 || rate > 100) {
        setState(() {
          _certValidationError = context.l10n.enterAValidAnnualYield;
        });
        return;
      }
      if (_certDepositAccountId == null ||
          int.tryParse(_certDepositAccountId!) == null) {
        setState(() {
          _certValidationError = context.l10n.selectALiquidFinancialAccount;
        });
        return;
      }
      double? certFx;
      if (_certFundingSource == 'from_account') {
        if (_certSourceAccountId == null ||
            int.tryParse(_certSourceAccountId!) == null) {
          setState(() {
            _certValidationError = context.l10n.selectTheSourceAccountTo;
          });
          return;
        }
        final srcAcc = _availableFinancialAccounts.firstWhere(
          (a) => a.id == _certSourceAccountId,
          orElse: () => AccountItem(
            id: '',
            name: '',
            type: 'cash',
            balance: 0,
            icon: Icons.payments_outlined,
          ),
        );
        if (srcAcc.currency.toUpperCase() != _selectedCurrency.toUpperCase()) {
          certFx = double.tryParse(_certExchangeRateController.text.trim());
          if (certFx == null || certFx <= 0) {
            setState(() {
              _certValidationError =
                  context.l10n.exchangeRateIsUnavailableEnter;
            });
            return;
          }
        }
        final requiredFromSource = certFx != null
            ? principal * certFx
            : principal;
        if (srcAcc.id.isNotEmpty &&
            srcAcc.type.toLowerCase() == 'certificate' &&
            requiredFromSource > srcAcc.balance) {
          setState(() {
            _certValidationError = context.l10n.sourceMaturedCertificateDoesNot;
          });
          return;
        }
      }
      setState(() => _certValidationError = null);
    }

    if (_selectedTypeId == 'credit_card') {
      final rawLimit = _creditLimitController.text.trim().replaceAll(',', '');
      final rawAvail = _availableBalanceController.text.trim().replaceAll(
        ',',
        '',
      );
      final parsedLimit = rawLimit.isEmpty ? null : double.tryParse(rawLimit);
      final parsedAvail = rawAvail.isEmpty ? null : double.tryParse(rawAvail);

      if ((rawLimit.isNotEmpty && parsedLimit == null) ||
          (parsedLimit != null && parsedLimit < 0)) {
        HapticFeedback.heavyImpact();
        MessageService.showError(
          context: context,
          message: context.l10n.creditLimitCannotBeNegative,
        );
        _creditLimitFocusNode.requestFocus();
        return;
      }

      if ((rawAvail.isNotEmpty && parsedAvail == null) ||
          (parsedAvail != null && parsedAvail < 0)) {
        HapticFeedback.heavyImpact();
        MessageService.showError(
          context: context,
          message: context.l10n.availableCreditCannotBeNegative,
        );
        _availableBalanceFocusNode.requestFocus();
        return;
      }

      if (parsedLimit == null && parsedAvail != null && parsedAvail > 0) {
        HapticFeedback.heavyImpact();
        MessageService.showError(
          context: context,
          message: context.l10n.pleaseEnterTheCreditLimit,
        );
        _creditLimitFocusNode.requestFocus();
        return;
      }

      if (parsedLimit != null &&
          parsedAvail != null &&
          parsedAvail > parsedLimit) {
        HapticFeedback.heavyImpact();
        MessageService.showError(
          context: context,
          message: context.l10n.availableCreditCannotExceedThe,
        );
        _availableBalanceFocusNode.requestFocus();
        return;
      }
    }

    setState(() => _isSubmitting = true);
    HapticFeedback.mediumImpact();

    await Future.delayed(const Duration(milliseconds: 200));
    if (!mounted) return;

    final initialBalance =
        double.tryParse(_balanceController.text.trim().replaceAll(',', '')) ??
        0.0;
    if ((_selectedTypeId == 'cash' ||
            _selectedTypeId == 'bank' ||
            _selectedTypeId == 'ewallet') &&
        _initialFinancialAccountId != null) {
      final source = _availableFinancialAccounts
          .where((a) => a.id == _initialFinancialAccountId)
          .firstOrNull;
      final message =
          source == null ||
              source.currency.toUpperCase() != _selectedCurrency.toUpperCase()
          ? (context.l10n.chooseASourceAccountIn)
          : initialBalance <= 0 || source.balance < initialBalance
          ? (context.l10n.theSourceAccountDoesNot)
          : null;
      if (message != null) {
        setState(() => _isSubmitting = false);
        MessageService.showError(context: context, message: message);
        return;
      }
    }
    final creditLimit = double.tryParse(
      _creditLimitController.text.trim().replaceAll(',', ''),
    );
    final availableBalance = double.tryParse(
      _availableBalanceController.text.trim().replaceAll(',', ''),
    );
    final minPayment = double.tryParse(
      _minPaymentController.text.trim().replaceAll('%', '').trim(),
    );

    final billingDayParsed = int.tryParse(_billingDayController.text.trim());
    final dueDayParsed = int.tryParse(_dueDayController.text.trim());
    final billingDay = (billingDayParsed != null && billingDayParsed > 0)
        ? billingDayParsed.clamp(1, 31)
        : _defaultBillingDay;
    final dueDay = (dueDayParsed != null && dueDayParsed > 0)
        ? dueDayParsed.clamp(1, 31)
        : _defaultDueDay;

    final extraText = _extraFieldController.text.trim();
    double? targetSavingsGoal;
    if (_selectedTypeId == 'savings' && extraText.isNotEmpty) {
      targetSavingsGoal = double.tryParse(extraText.replaceAll(',', ''));
      if (targetSavingsGoal == null || targetSavingsGoal <= 0) {
        MessageService.showError(
          context: context,
          message: context.l10n.enterAValidTargetSavings,
        );
        return;
      }
    }
    final newId = 'custom_${DateTime.now().millisecondsSinceEpoch}';

    final isMetal = _selectedTypeId == 'gold' || _selectedTypeId == 'silver';
    final metalWeight = double.tryParse(
      _metalWeightController.text.trim().replaceAll(',', ''),
    );
    final enteredPurchaseTotal = double.tryParse(
      _metalPurchasePriceController.text.trim().replaceAll(',', ''),
    );
    final metalPurchasePrice =
        metalWeight != null && metalWeight > 0 && enteredPurchaseTotal != null
        ? enteredPurchaseTotal / metalWeight
        : null;
    final metalTodayPrice = isMetal
        ? _getTodayMetalPrice(
            _selectedTypeId,
            _selectedMetalKarat,
            _selectedCurrency,
          )
        : null;
    final double metalEstimatedValue;
    if (metalWeight != null &&
        metalWeight > 0 &&
        metalTodayPrice != null &&
        metalTodayPrice > 0) {
      metalEstimatedValue = metalWeight * metalTodayPrice;
    } else if (enteredPurchaseTotal != null && enteredPurchaseTotal > 0) {
      metalEstimatedValue = enteredPurchaseTotal;
    } else {
      metalEstimatedValue = 0.0;
    }

    final isCertificate = _selectedTypeId == 'certificate';
    final certPrincipal = isCertificate
        ? (double.tryParse(
                _certPrincipalController.text.trim().replaceAll(',', ''),
              ) ??
              0.0)
        : 0.0;
    final certRate = isCertificate
        ? double.tryParse(_certRateController.text.trim().replaceAll(',', ''))
        : null;
    final finalBalance = _selectedTypeId == 'credit_card'
        ? (creditLimit != null && availableBalance != null
              ? (creditLimit - availableBalance)
              : initialBalance)
        : (isCertificate
              ? certPrincipal
              : (isMetal ? metalEstimatedValue : initialBalance));

    final propertyCatStr =
        _selectedPropertyCategory == PropertyCategory.stocksCrypto
        ? 'stocks_crypto'
        : (_selectedPropertyCategory == PropertyCategory.moneyMarketFund
              ? 'fund'
              : (_selectedPropertyCategory == PropertyCategory.apartment
                    ? 'apartment'
                    : (_selectedPropertyCategory == PropertyCategory.car
                          ? 'car'
                          : (_selectedPropertyCategory ==
                                    PropertyCategory.business
                                ? 'business'
                                : (_selectedPropertyCategory ==
                                          PropertyCategory.somethingElse
                                      ? 'other'
                                      : null)))));

    final double? fundYield =
        _selectedPropertyCategory == PropertyCategory.moneyMarketFund
        ? _parseValidFundYieldRate(_fundYieldController.text)
        : double.tryParse(_fundYieldController.text.trim().replaceAll(',', ''));
    if (_selectedPropertyCategory == PropertyCategory.moneyMarketFund &&
        fundYield == null) {
      final msg = context.l10n.enterAValidAnnualYield2;
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _fundYieldError = msg;
        });
        MessageService.showError(context: context, message: msg);
      }
      return;
    }
    final double? estimateRate = double.tryParse(
      _estimateRateController.text.trim().replaceAll(',', ''),
    );
    final double? totalInvested = double.tryParse(
      _investedAmountController.text.trim().replaceAll(',', ''),
    );
    final double? enteredAssetPaid = double.tryParse(
      _assetPurchasePriceController.text.trim().replaceAll(',', ''),
    );
    final double? effectiveAssetPurchasePrice =
        (!isMetal && propertyCatStr != null)
        ? (enteredAssetPaid ??
              (_selectedPropertyCategory == PropertyCategory.stocksCrypto
                  ? totalInvested
                  : null))
        : null;
    final bool hasExplicitAssetPurchase =
        effectiveAssetPurchasePrice != null && effectiveAssetPurchasePrice > 0;

    if (!isMetal &&
        propertyCatStr != null &&
        _initialFinancialAccountId != null) {
      if (!hasExplicitAssetPurchase) {
        if (mounted) {
          setState(() => _isSubmitting = false);
          MessageService.showError(
            context: context,
            message: context.l10n.pleaseEnterPaidPurchaseAmount,
          );
          _assetPurchasePriceFocusNode.requestFocus();
        }
        return;
      }
      final selectedWallet = _availableFinancialAccounts
          .where((a) => a.id == _initialFinancialAccountId)
          .firstOrNull;
      if (selectedWallet != null &&
          selectedWallet.currency.trim().toUpperCase() !=
              _selectedCurrency.trim().toUpperCase() &&
          (_isLoadingAssetFx || _assetFxRate == null || _assetFxRate! <= 0)) {
        if (mounted) {
          setState(() => _isSubmitting = false);
          MessageService.showError(
            context: context,
            message: _isLoadingAssetFx
                ? context.l10n.fetchingExchangeRate
                : context.l10n.exchangeRateUnavailableForConversion(
                    _selectedCurrency.trim().toUpperCase(),
                    selectedWallet.currency.trim().toUpperCase(),
                  ),
          );
        }
        return;
      }
    }

    final String? noteText = _noteController.text.trim().isNotEmpty
        ? _noteController.text.trim()
        : null;

    final newAccount = AccountItem(
      id: newId,
      name: name,
      type: _selectedTypeId,
      balance: finalBalance,
      icon: _selectedIcon,
      accountNumber: (_selectedTypeId != 'savings' && extraText.isNotEmpty)
          ? extraText
          : null,
      targetSavingsGoal: targetSavingsGoal,
      targetDate: _selectedTypeId == 'savings' && _hasGoalTargetDate
          ? _goalTargetDate
          : null,
      currency: _selectedCurrency,
      bankName: _selectedBank,
      provider: _selectedEWallet,
      notificationMethod: _selectedNotifyMethod,
      cardNumbers: _smsCardNumbers.isNotEmpty
          ? List.from(_smsCardNumbers)
          : null,
      creditLimit: creditLimit,
      billingDay: _selectedTypeId == 'credit_card' ? billingDay : null,
      dueDay: _selectedTypeId == 'credit_card' ? dueDay : null,
      minPaymentPercentage: minPayment,
      defaultPaymentAccountId: _selectedTypeId == 'credit_card'
          ? int.tryParse(_defaultPaymentAccountId ?? '')
          : null,
      availableBalance: availableBalance,
      excludeFromTotal: _excludeFromTotal,
      receiveAtmWithdrawals:
          _selectedTypeId == 'cash' && _receiveAtmWithdrawals,
      autoAddInstapayFee: _selectedTypeId == 'bank' && _autoAddInstapayFee,
      metalKarat: isMetal ? _selectedMetalKarat : null,
      metalWeightGrams: isMetal ? metalWeight : null,
      metalPurchasePricePerGram: isMetal ? metalPurchasePrice : null,
      metalPurchaseDate: isMetal ? _metalPurchaseDate : null,
      metalCurrentPricePerGram: isMetal ? metalTodayPrice : null,
      autoUpdateMetalPrice: isMetal ? _autoUpdateMetalPrice : true,
      initialFinancialAccountId: isCertificate
          ? (_certFundingSource == 'from_account' ? _certSourceAccountId : null)
          : ((isMetal ||
                    propertyCatStr != null ||
                    _selectedTypeId == 'cash' ||
                    _selectedTypeId == 'bank' ||
                    _selectedTypeId == 'ewallet')
                ? _initialFinancialAccountId
                : null),
      propertyCategory: propertyCatStr,
      annualYieldRate: isCertificate ? certRate : fundYield,
      certificatePayoutFrequency: isCertificate ? _certFrequency : null,
      certificateDepositAccountId: isCertificate
          ? int.tryParse(_certDepositAccountId ?? '')
          : null,
      certificateAutoAddIncome: isCertificate ? _certAutoAddIncome : false,
      certificateSubscriptionActive: isCertificate,
      certificateNextPayoutDate: isCertificate
          ? _computeCertFirstPayoutDate()
          : null,
      certificateMaturityDate: isCertificate && _certHasEndDate
          ? _certMaturityDate
          : null,
      autoEstimateValue: _autoEstimateValue,
      estimateRateYearly: estimateRate,
      estimateDirection: _estimateDirection,
      reminderFrequency: _reminderPeriod,
      note: noteText,
      totalInvestedAmount:
          _selectedPropertyCategory == PropertyCategory.stocksCrypto
          ? totalInvested
          : ((propertyCatStr == 'fund' || propertyCatStr == 'business') &&
                    hasExplicitAssetPurchase
                ? effectiveAssetPurchasePrice
                : null),
      investmentPlatform:
          _selectedPropertyCategory == PropertyCategory.stocksCrypto
          ? _selectedStocksPlatform
          : null,
      purchasePrice: hasExplicitAssetPurchase
          ? effectiveAssetPurchasePrice
          : null,
      hasExplicitPurchasePrice: hasExplicitAssetPurchase,
      purchaseDate: isCertificate
          ? _certStartDate
          : (propertyCatStr != null
                ? (_metalPurchaseDate ?? DateTime.now())
                : null),
      initialExchangeRate: isCertificate && _certFundingSource == 'from_account'
          ? double.tryParse(_certExchangeRateController.text.trim())
          : ((!isMetal &&
                    propertyCatStr != null &&
                    _initialFinancialAccountId != null)
                ? _assetFxRate
                : null),
    );

    Navigator.of(context).pop(newAccount);
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isIOS =
        Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    final bgColor =
        isIOS && _currentStep == AddAccountStep.details
        ? resolveIosSystemColor(
            context,
            CupertinoColors.systemGroupedBackground,
          )
        : (isDarkMode ? const Color(0xFF09090B) : const Color(0xFFF8F8FA));

    final stepCounter = '${_stepHistory.length}/${_calculateTotalSteps()}';

    return PopScope(
      canPop: _stepHistory.length <= 1,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _stepHistory.length > 1) {
          _onBackTapped();
        }
      },
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        onHorizontalDragStart: _startBackSwipe,
        onHorizontalDragUpdate: _updateBackSwipe,
        onHorizontalDragEnd: _endBackSwipe,
        onHorizontalDragCancel: () {
          _trackingBackSwipe = false;
          _backSwipeDistance = 0;
        },
        behavior: HitTestBehavior.translucent,
        child: Scaffold(
          backgroundColor: bgColor,
          resizeToAvoidBottomInset: false,
          appBar: AppBar(
            clipBehavior: Clip.none,
            backgroundColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            toolbarHeight: 68,
            leadingWidth: 62,
            leading: AppGlassBackButton(onPressed: _onBackTapped),
            centerTitle: true,
            title: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        _getStepTitle(isAr),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: isDarkMode
                              ? Colors.white
                              : const Color(0xFF09090B),
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: (isDarkMode ? Colors.white : Colors.black)
                            .withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        stepCounter,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: _secondaryTextColor(isDarkMode),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  _getStepSubtitle(isAr),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: _secondaryTextColor(isDarkMode),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
            actions: const [SizedBox(width: 62)],
          ),
          body: Column(
            children: [
              if (isIOS)
                Builder(
                  builder: (context) {
                    final totalSteps = _calculateTotalSteps();
                    final activeIdx = (_stepHistory.length - 1).clamp(
                      0,
                      totalSteps - 1,
                    );
                    final activeColor = isDarkMode
                        ? Colors.white
                        : const Color(0xFF18181B);
                    final completedColor = activeColor.withValues(alpha: 0.45);
                    final inactiveColor = isDarkMode
                        ? Colors.white.withValues(alpha: 0.16)
                        : Colors.black.withValues(alpha: 0.14);

                    return Padding(
                      padding: const EdgeInsets.only(top: 6, bottom: 10),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(totalSteps, (i) {
                          final isActive = i == activeIdx;
                          final isCompleted = i < activeIdx;
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 240),
                            curve: Curves.easeOutCubic,
                            width: isActive ? 20 : 6,
                            height: 6,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(3),
                              color: isActive
                                  ? activeColor
                                  : (isCompleted
                                        ? completedColor
                                        : inactiveColor),
                            ),
                          );
                        }),
                      ),
                    );
                  },
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(
                        end: (_stepHistory.length / _calculateTotalSteps())
                            .clamp(0.0, 1.0),
                      ),
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOutCubic,
                      builder: (context, progress, _) =>
                          LinearProgressIndicator(
                            value: progress,
                            minHeight: 3,
                            backgroundColor:
                                (isDarkMode ? Colors.white : Colors.black)
                                    .withValues(alpha: 0.08),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              isDarkMode
                                  ? Colors.white
                                  : const Color(0xFF18181B),
                            ),
                          ),
                    ),
                  ),
                ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) {
                    final isIncoming = child.key == ValueKey(_currentStep);
                    final direction =
                        (isAr ? -1.0 : 1.0) * (_navigatingBack ? -1.0 : 1.0);
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: Offset(
                            (isIncoming ? direction : -direction) * 0.06,
                            0,
                          ),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: KeyedSubtree(
                    key: ValueKey(_currentStep),
                    child: _buildCurrentStepView(isDarkMode, isAr, isIOS),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCurrentStepView(bool isDarkMode, bool isAr, bool isIOS) {
    switch (_currentStep) {
      case AddAccountStep.selectType:
        return _buildTypeSelectionView(isDarkMode, isAr);
      case AddAccountStep.selectPropertyCategory:
        return _buildPropertyCategorySelectionView(isDarkMode, isAr);
      case AddAccountStep.fundAnnualYield:
        return _buildFundAnnualYieldView(isDarkMode, isAr, isIOS);
      case AddAccountStep.assetValueChange:
        return _buildAssetValueChangeView(isDarkMode, isAr, isIOS);
      case AddAccountStep.selectEWallet:
        return _buildEWalletSelectionView(isDarkMode, isAr);
      case AddAccountStep.selectNotifyMethod:
        return _buildNotifyMethodSelectionView(isDarkMode, isAr);
      case AddAccountStep.enterSmsCardNumbers:
        return _buildSmsCardNumbersView(isDarkMode, isAr, isIOS);
      case AddAccountStep.details:
        return _buildAccountDetailsView(isDarkMode, isAr, isIOS);
    }
  }

  // ==========================================
  // STEP 1: ACCOUNT TYPE SELECTION VIEW
  // ==========================================
  Widget _buildTypeSelectionView(bool isDarkMode, bool isAr) {
    final spendTypes = kAccountTypeDefinitions
        .where((t) => t.section == 'spend')
        .toList();
    final ownTypes = kAccountTypeDefinitions
        .where((t) => t.section == 'own')
        .toList();

    final spendSection = [
      Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 8, left: 2, right: 2),
        child: Text(
          context.l10n.moneyYouCanSpend,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            color: _secondaryTextColor(isDarkMode),
            letterSpacing: 0.6,
          ),
        ),
      ),
      ...spendTypes.map((t) => _buildCompactCard(t, isDarkMode, isAr)),
    ];

    final ownSection = [
      Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 8, left: 2, right: 2),
        child: Text(
          context.l10n.thingsYouOwn,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            color: _secondaryTextColor(isDarkMode),
            letterSpacing: 0.6,
          ),
        ),
      ),
      ...ownTypes.map((t) => _buildCompactCard(t, isDarkMode, isAr)),
    ];

    final children = widget.thingsYouOwnFirst
        ? [...ownSection, const SizedBox(height: 12), ...spendSection]
        : [...spendSection, const SizedBox(height: 12), ...ownSection];

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
      children: children,
    );
  }

  Widget _buildCompactCard(
    AccountTypeDefinition typeDef,
    bool isDarkMode,
    bool isAr,
  ) {
    final title = isAr ? typeDef.titleAr : typeDef.titleEn;
    final subtitle = isAr ? typeDef.subtitleAr : typeDef.subtitleEn;

    final cardBgColor = isDarkMode ? const Color(0xFF141418) : Colors.white;
    final borderColor = isDarkMode
        ? Colors.white.withValues(alpha: 0.07)
        : const Color(0xFFF1F1F4);

    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _onTypeSelected(typeDef),
          borderRadius: BorderRadius.circular(16),
          splashColor: (isDarkMode ? Colors.white : Colors.black).withValues(
            alpha: 0.05,
          ),
          highlightColor: (isDarkMode ? Colors.white : Colors.black).withValues(
            alpha: 0.03,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            decoration: BoxDecoration(
              color: cardBgColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor, width: 1),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: isDarkMode ? 0.16 : 0.03,
                  ),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: isDarkMode
                        ? const Color(0xFF27272A)
                        : const Color(0xFFF4F4F5),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isDarkMode
                          ? const Color(0xFF3F3F46).withValues(alpha: 0.5)
                          : const Color(0xFFE4E4E7),
                      width: 1,
                    ),
                  ),
                  child: Center(
                    child: Icon(
                      typeDef.icon,
                      size: 22,
                      color: isDarkMode ? Colors.white : Colors.black,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: isDarkMode
                              ? Colors.white
                              : const Color(0xFF09090B),
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 2.5),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                          color: _secondaryTextColor(isDarkMode),
                          height: 1.25,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  appForwardIconOf(context),
                  size: 15,
                  color: isDarkMode
                      ? const Color(0xFF71717A)
                      : const Color(0xFFD4D4D8),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // PROPERTY & INVESTMENT CATEGORY SELECTION
  // ==========================================
  Widget _buildPropertyCategorySelectionView(bool isDarkMode, bool isAr) {
    final categories = [
      {
        'cat': PropertyCategory.stocksCrypto,
        'title': context.l10n.stocksAndCrypto,
        'subtitle': context.l10n.stockMarketPortfoliosAndDigitalAssets,
        'icon': CupertinoIcons.chart_bar,
        'badge': null,
      },
      {
        'cat': PropertyCategory.moneyMarketFund,
        'title': context.l10n.moneyMarketFund3,
        'subtitle': context.l10n.moneyMarketFundWithEstimatedAnnual,
        'icon': CupertinoIcons.chart_pie,
        'badge': null,
      },
      {
        'cat': PropertyCategory.apartment,
        'title': context.l10n.apartmentOrLand,
        'subtitle': context.l10n.residentialCommercialApartmentOrLand,
        'icon': CupertinoIcons.house,
        'badge': null,
      },
      {
        'cat': PropertyCategory.car,
        'title': context.l10n.car,
        'subtitle': context.l10n.personalVehicleAutomobileOrRide,
        'icon': CupertinoIcons.car_detailed,
        'badge': null,
      },
      {
        'cat': PropertyCategory.business,
        'title': context.l10n.business3,
        'subtitle': context.l10n.aStartupCompanyRetailShopOr,
        'icon': CupertinoIcons.briefcase,
        'badge': null,
      },
      {
        'cat': PropertyCategory.somethingElse,
        'title': context.l10n.somethingElseYouOwn,
        'subtitle': context.l10n.valuablesCollectiblesArtOrOtherAssets,
        'icon': CupertinoIcons.cube_box,
        'badge': null,
      },
    ];

    final cardBgColor = isDarkMode ? const Color(0xFF141418) : Colors.white;
    final borderColor = isDarkMode
        ? Colors.white.withValues(alpha: 0.07)
        : const Color(0xFFF1F1F4);

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
      children: categories.map((c) {
        final cat = c['cat'] as PropertyCategory;
        final title = c['title'] as String;
        final subtitle = c['subtitle'] as String;
        final icon = c['icon'] as IconData;
        final badge = c['badge'] as String?;
        final isSoon = badge != null;

        return Padding(
          padding: const EdgeInsets.only(bottom: 9),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _onPropertyCategorySelected(cat, isAr),
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 13,
                ),
                decoration: BoxDecoration(
                  color: cardBgColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor, width: 1),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDarkMode ? 0.16 : 0.03,
                      ),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: isDarkMode
                            ? const Color(0xFF27272A)
                            : const Color(0xFFF4F4F5),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: Icon(
                          icon,
                          size: 23,
                          color: isSoon
                              ? (isDarkMode
                                    ? const Color(0xFF71717A)
                                    : const Color(0xFFA1A1AA))
                              : (_fieldLabelColor(isDarkMode)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  title,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: isSoon
                                        ? (_secondaryTextColor(isDarkMode))
                                        : (isDarkMode
                                              ? Colors.white
                                              : const Color(0xFF09090B)),
                                    letterSpacing: -0.2,
                                  ),
                                ),
                              ),
                              if (badge != null) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        (isDarkMode
                                                ? Colors.white
                                                : Colors.black)
                                            .withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    badge,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: _secondaryTextColor(isDarkMode),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2.5),
                          Text(
                            subtitle,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w400,
                              color: _secondaryTextColor(isDarkMode),
                              height: 1.25,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      appForwardIconOf(context),
                      size: 15,
                      color: isDarkMode
                          ? const Color(0xFF71717A)
                          : const Color(0xFFD4D4D8),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  // ==========================================
  // RADIO BUTTON CIRCLE (AUTHENTIC IOS STYLE)
  // ==========================================
  Widget _buildRadioCircle(bool isSelected, bool isDarkMode) {
    final borderColor = isSelected
        ? (isDarkMode ? Colors.white : Colors.black)
        : (isDarkMode ? const Color(0xFF52525B) : const Color(0xFFD4D4D8));

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: borderColor, width: isSelected ? 2.0 : 1.5),
        color: Colors.transparent,
      ),
      child: isSelected
          ? Center(
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDarkMode ? Colors.white : Colors.black,
                ),
              ),
            )
          : null,
    );
  }

  // ==========================================
  // MONEY MARKET FUND: ANNUAL YIELD RATE VIEW
  // ==========================================
  Widget _buildFundAnnualYieldView(bool isDarkMode, bool isAr, bool isIOS) {
    final viewInsetsBottom = MediaQuery.of(context).viewInsets.bottom;
    final safeAreaBottom = MediaQuery.of(context).padding.bottom;
    final restingBottom = safeAreaBottom > 0 ? safeAreaBottom + 3.0 : 11.0;
    final buttonBottom = math.max(restingBottom, viewInsetsBottom + 7.0);

    final cardBgColor = isDarkMode ? const Color(0xFF141418) : Colors.white;
    final borderColor = isDarkMode
        ? Colors.white.withValues(alpha: 0.08)
        : const Color(0xFFE4E4E7);

    return Stack(
      children: [
        ListView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            (safeAreaBottom > 0 ? safeAreaBottom + 85 : 95) + viewInsetsBottom,
          ),
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                context.l10n.whatDoesItPayAYear,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: isDarkMode ? Colors.white : Colors.black,
                  letterSpacing: -0.5,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 24),
              child: Text(
                context.l10n.theYearlyRateAnnouncedByThe,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  height: 1.35,
                  color: _secondaryTextColor(isDarkMode),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              decoration: BoxDecoration(
                color: cardBgColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor, width: 1),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: isDarkMode ? 0.2 : 0.03,
                    ),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 58,
                    height: 38,
                    decoration: BoxDecoration(
                      color: isDarkMode
                          ? const Color(0xFF27272A)
                          : const Color(0xFFF2F2F7),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: AppAdaptiveTextField(
                      controller: _fundYieldController,
                      focusNode: _fundYieldFocusNode,
                      autofocus: true,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: isDarkMode ? Colors.white : Colors.black,
                      ),
                      cursorColor: isDarkMode ? Colors.white : Colors.black,
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        errorBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        focusedErrorBorder: InputBorder.none,
                        hintText: '22',
                        hintStyle: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: isDarkMode
                              ? const Color(0xFF52525B)
                              : const Color(0xFFC7C7CC),
                        ),
                      ),
                      onChanged: (_) {
                        setState(() {
                          if (_fundYieldError != null &&
                              _parseValidFundYieldRate(
                                    _fundYieldController.text,
                                  ) !=
                                  null) {
                            _fundYieldError = null;
                          }
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    context.l10n.aYear,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: isDarkMode ? Colors.white : Colors.black,
                    ),
                  ),
                ],
              ),
            ),
            if (_fundYieldError != null) ...[
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  _fundYieldError!,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFEF4444),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: isDarkMode
                    ? Colors.white.withValues(alpha: 0.04)
                    : const Color(0xFFF4F4F5),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor, width: 0.8),
              ),
              child: Text(
                context.l10n.thisRateIsAnEstimated,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  fontWeight: FontWeight.w500,
                  color: isDarkMode
                      ? const Color(0xFFA1A1AA)
                      : const Color(0xFF52525B),
                ),
              ),
            ),
          ],
        ),

        // Bottom Continue Button
        Positioned(
          left: 20,
          right: 20,
          bottom: buttonBottom,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                if (_parseValidFundYieldRate(_fundYieldController.text) ==
                    null) {
                  setState(() {
                    _fundYieldError = context.l10n.enterAValidAnnualYield2;
                  });
                  _fundYieldFocusNode.requestFocus();
                  return;
                }
                setState(() => _fundYieldError = null);
                _pushStep(AddAccountStep.details);
              },
              borderRadius: BorderRadius.circular(18),
              child: Container(
                height: 52,
                decoration: BoxDecoration(
                  color: isDarkMode ? Colors.white : Colors.black,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: (isDarkMode ? Colors.white : Colors.black)
                          .withValues(alpha: isDarkMode ? 0.18 : 0.22),
                      blurRadius: 18,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Center(
                  child: Text(
                    context.l10n.continueText,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: isDarkMode ? Colors.black : Colors.white,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // PROPERTY/CAR/BUSINESS: ASSET VALUE CHANGE
  // ==========================================
  Widget _buildAssetValueChangeView(bool isDarkMode, bool isAr, bool isIOS) {
    final viewInsetsBottom = MediaQuery.of(context).viewInsets.bottom;
    final safeAreaBottom = MediaQuery.of(context).padding.bottom;
    final restingBottom = safeAreaBottom > 0 ? safeAreaBottom + 3.0 : 11.0;
    final buttonBottom = math.max(restingBottom, viewInsetsBottom + 7.0);

    final cardBgColor = isDarkMode ? const Color(0xFF141418) : Colors.white;
    final borderColor = isDarkMode
        ? Colors.white.withValues(alpha: 0.08)
        : const Color(0xFFE4E4E7);

    return Stack(
      children: [
        ListView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            (safeAreaBottom > 0 ? safeAreaBottom + 85 : 95) + viewInsetsBottom,
          ),
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                context.l10n.doesItsValueChangeOnIts,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: isDarkMode ? Colors.white : Colors.black,
                  letterSpacing: -0.4,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Text(
                context.l10n.thePrimaryAndReliableModeFor,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  height: 1.4,
                  color: _secondaryTextColor(isDarkMode),
                ),
              ),
            ),

            // CARD 1: "No, I'll update it myself"
            GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                FocusScope.of(context).unfocus();
                setState(() => _autoEstimateValue = false);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cardBgColor,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: borderColor, width: 1),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDarkMode ? 0.2 : 0.03,
                      ),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        _buildRadioCircle(!_autoEstimateValue, isDarkMode),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.l10n.noILlUpdateItMyself,
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                  color: isDarkMode
                                      ? Colors.white
                                      : Colors.black,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                context.l10n.mahfaztiRemindsYouToUpdateIt,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: _secondaryTextColor(isDarkMode),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (!_autoEstimateValue) ...[
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: _buildReminderPeriodTabs(isDarkMode, isAr),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            // CARD 2: "Yes, about"
            GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _autoEstimateValue = true);
                _estimateRateFocusNode.requestFocus();
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cardBgColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor, width: 1),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDarkMode ? 0.2 : 0.03,
                      ),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        _buildRadioCircle(_autoEstimateValue, isDarkMode),
                        const SizedBox(width: 12),
                        Text(
                          context.l10n.yesAbout,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: isDarkMode ? Colors.white : Colors.black,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          width: 58,
                          height: 38,
                          decoration: BoxDecoration(
                            color: isDarkMode
                                ? const Color(0xFF27272A)
                                : const Color(0xFFF2F2F7),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: AppAdaptiveTextField(
                            controller: _estimateRateController,
                            focusNode: _estimateRateFocusNode,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: isDarkMode ? Colors.white : Colors.black,
                            ),
                            cursorColor: isDarkMode
                                ? Colors.white
                                : Colors.black,
                            decoration: InputDecoration(
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              errorBorder: InputBorder.none,
                              disabledBorder: InputBorder.none,
                              focusedErrorBorder: InputBorder.none,
                              hintText: '8',
                              hintStyle: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: isDarkMode
                                    ? const Color(0xFF52525B)
                                    : const Color(0xFFC7C7CC),
                              ),
                            ),
                            onTap: () {
                              if (!_autoEstimateValue) {
                                setState(() => _autoEstimateValue = true);
                              }
                            },
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          context.l10n.aYear,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: isDarkMode ? Colors.white : Colors.black,
                          ),
                        ),
                      ],
                    ),
                    if (_autoEstimateValue) ...[
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: _buildDirectionTabs(isDarkMode, isAr),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isDarkMode
                              ? Colors.white.withValues(alpha: 0.04)
                              : const Color(0xFFF4F4F5),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          context.l10n.noteTheEstimatedFigureRecalculates,
                          style: TextStyle(
                            fontSize: 11.5,
                            height: 1.4,
                            fontWeight: FontWeight.w500,
                            color: isDarkMode
                                ? const Color(0xFFA1A1AA)
                                : const Color(0xFF52525B),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),

        // Bottom Continue Button
        Positioned(
          left: 20,
          right: 20,
          bottom: buttonBottom,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                _pushStep(AddAccountStep.details);
              },
              borderRadius: BorderRadius.circular(18),
              child: Container(
                height: 52,
                decoration: BoxDecoration(
                  color: isDarkMode ? Colors.white : Colors.black,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: (isDarkMode ? Colors.white : Colors.black)
                          .withValues(alpha: isDarkMode ? 0.18 : 0.22),
                      blurRadius: 18,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Center(
                  child: Text(
                    context.l10n.continueText,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: isDarkMode ? Colors.black : Colors.white,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildReminderPeriodTabs(bool isDarkMode, bool isAr) {
    final periods = [
      {'id': 'monthly', 'label': context.l10n.monthly},
      {'id': '3_months', 'label': context.l10n.v3Months},
      {'id': '6_months', 'label': context.l10n.v6Months},
      {'id': 'never', 'label': context.l10n.never},
    ];
    final selectedIdx = periods.indexWhere((p) => p['id'] == _reminderPeriod);
    final activeIdx = selectedIdx < 0 ? 0 : selectedIdx;
    final isGlass = PlatformInfo.isIOS26OrHigher();

    if (isGlass) {
      return GlassSegmentedControl(
        selectedIndex: activeIdx,
        onSegmentSelected: (idx) {
          HapticFeedback.selectionClick();
          setState(() => _reminderPeriod = periods[idx]['id']!);
        },
        segments: periods.map((p) => GlassSegment(label: p['label']!)).toList(),
        height: 38,
        useOwnLayer: true,
        backgroundColor: isDarkMode
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.black.withValues(alpha: 0.06),
        indicatorColor: isDarkMode ? const Color(0xFF27272A) : Colors.white,
        selectedTextStyle: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: isDarkMode ? Colors.white : Colors.black,
          fontFamily: isAr ? 'Cairo' : null,
        ),
        unselectedTextStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: isDarkMode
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
        color: isDarkMode ? const Color(0xFF18181B) : const Color(0xFFF4F4F5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDarkMode ? const Color(0xFF27272A) : const Color(0xFFE4E4E7),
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
                start: activeIdx * tabWidth,
                top: 0,
                bottom: 0,
                width: tabWidth,
                child: Container(
                  decoration: BoxDecoration(
                    color: isDarkMode ? const Color(0xFF27272A) : Colors.white,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: isDarkMode
                          ? Colors.white.withValues(alpha: 0.08)
                          : Colors.black.withValues(alpha: 0.06),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: isDarkMode ? 0.35 : 0.08,
                        ),
                        blurRadius: 5,
                        offset: const Offset(0, 1.5),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: periods.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final p = entry.value;
                  final isSelected = activeIdx == idx;
                  return Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _reminderPeriod = p['id']!);
                      },
                      child: Center(
                        child: AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 180),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: isSelected
                                ? (isDarkMode ? Colors.white : Colors.black)
                                : (isDarkMode
                                      ? Colors.white.withValues(alpha: 0.6)
                                      : Colors.black.withValues(alpha: 0.55)),
                            fontFamily: isAr ? 'Cairo' : null,
                          ),
                          child: Text(p['label']!),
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

  Widget _buildDirectionTabs(bool isDarkMode, bool isAr) {
    final dirs = [
      {'id': 'up', 'label': context.l10n.up},
      {'id': 'down', 'label': context.l10n.down},
    ];
    final selectedIdx = dirs.indexWhere((d) => d['id'] == _estimateDirection);
    final activeIdx = selectedIdx < 0 ? 0 : selectedIdx;
    final isGlass = PlatformInfo.isIOS26OrHigher();

    if (isGlass) {
      return GlassSegmentedControl(
        selectedIndex: activeIdx,
        onSegmentSelected: (idx) {
          HapticFeedback.selectionClick();
          setState(() => _estimateDirection = dirs[idx]['id']!);
        },
        segments: dirs.map((d) => GlassSegment(label: d['label']!)).toList(),
        height: 38,
        useOwnLayer: true,
        backgroundColor: isDarkMode
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.black.withValues(alpha: 0.06),
        indicatorColor: isDarkMode ? const Color(0xFF27272A) : Colors.white,
        selectedTextStyle: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: isDarkMode ? Colors.white : Colors.black,
          fontFamily: isAr ? 'Cairo' : null,
        ),
        unselectedTextStyle: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
          color: isDarkMode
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
        color: isDarkMode ? const Color(0xFF18181B) : const Color(0xFFF4F4F5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDarkMode ? const Color(0xFF27272A) : const Color(0xFFE4E4E7),
          width: 0.8,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tabWidth = constraints.maxWidth / dirs.length;
          return Stack(
            children: [
              AnimatedPositionedDirectional(
                duration: const Duration(milliseconds: 220),
                curve: Curves.fastOutSlowIn,
                start: activeIdx * tabWidth,
                top: 0,
                bottom: 0,
                width: tabWidth,
                child: Container(
                  decoration: BoxDecoration(
                    color: isDarkMode ? const Color(0xFF27272A) : Colors.white,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: isDarkMode
                          ? Colors.white.withValues(alpha: 0.08)
                          : Colors.black.withValues(alpha: 0.06),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: isDarkMode ? 0.35 : 0.08,
                        ),
                        blurRadius: 5,
                        offset: const Offset(0, 1.5),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: dirs.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final d = entry.value;
                  final isSelected = activeIdx == idx;
                  return Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _estimateDirection = d['id']!);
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
                                ? (isDarkMode ? Colors.white : Colors.black)
                                : (isDarkMode
                                      ? Colors.white.withValues(alpha: 0.6)
                                      : Colors.black.withValues(alpha: 0.55)),
                            fontFamily: isAr ? 'Cairo' : null,
                          ),
                          child: Text(d['label']!),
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

  String _getReminderPeriodLabel(String period, bool isAr) {
    switch (period) {
      case 'monthly':
        return context.l10n.monthly;
      case '3_months':
        return context.l10n.every3Months;
      case '6_months':
        return context.l10n.every6Months;
      case 'never':
      default:
        return context.l10n.never;
    }
  }

  Widget _buildPropertyConfigSummaryBadge(bool isDarkMode, bool isAr) {
    final isIOS = Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    String label;
    IconData icon;

    if (_selectedPropertyCategory == PropertyCategory.stocksCrypto) {
      final platformLabels = {
        'egx': context.l10n.egxStocks,
        'us_stocks': context.l10n.usStocks,
        'crypto': context.l10n.crypto,
        'other': context.l10n.investmentPortfolio,
      };
      final pLabel =
          platformLabels[_selectedStocksPlatform] ?? (context.l10n.portfolio);
      icon = _selectedStocksPlatform == 'crypto'
          ? CupertinoIcons.bitcoin
          : (_selectedStocksPlatform == 'us_stocks'
                ? CupertinoIcons.globe
                : CupertinoIcons.chart_bar_alt_fill);
      label = context.l10n.portfolioPnlLabel(pLabel);
    } else if (_selectedPropertyCategory == PropertyCategory.moneyMarketFund) {
      icon = CupertinoIcons.chart_pie_fill;
      final parsedRate = _parseValidFundYieldRate(_fundYieldController.text);
      if (parsedRate != null) {
        final formattedRate = parsedRate == parsedRate.roundToDouble()
            ? parsedRate.toInt().toString()
            : parsedRate.toString();
        label = isAr
            ? 'صندوق استثماري · عائد تقديري $formattedRate% سنويًا (للعرض فقط)'
            : 'Money Market Fund · Est. $formattedRate% a year yield (display only)';
      } else {
        label = context.l10n.moneyMarketFundEstYield;
      }
    } else {
      if (_autoEstimateValue) {
        icon = _estimateDirection == 'up'
            ? CupertinoIcons.arrow_up_right
            : CupertinoIcons.arrow_down_right;
        final rate = _estimateRateController.text.trim();
        final sign = _estimateDirection == 'up' ? '+' : '-';
        label = context.l10n.autoEstimatePerYear(
          '$sign${rate.isNotEmpty ? rate : "10"}',
        );
      } else {
        icon = CupertinoIcons.bell_fill;
        label = context.l10n.manualUpdateReminder(
          _getReminderPeriodLabel(_reminderPeriod, isAr),
        );
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isIOS
            ? resolveIosSystemColor(context, CupertinoColors.secondarySystemGroupedBackground)
            : (isDarkMode ? const Color(0xFF18181F) : const Color(0xFFF4F4F6)),
        borderRadius: BorderRadius.circular(14),
        border: isIOS ? null : Border.all(
          color: isDarkMode
              ? Colors.white.withValues(alpha: 0.08)
              : const Color(0xFFE4E4E7),
          width: 0.8,
        ),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: isDarkMode ? Colors.white : Colors.black),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: isDarkMode ? Colors.white : Colors.black,
              ),
            ),
          ),
        ],
      ),
    );
  }

  (double diff, double pct)? _calculatePnL() {
    final worthStr = _balanceController.text.trim().replaceAll(',', '');
    final investedStr = _investedAmountController.text.trim().replaceAll(
      ',',
      '',
    );
    final worth = double.tryParse(worthStr);
    final invested = double.tryParse(investedStr);
    if (worth == null || invested == null || invested <= 0) {
      return null;
    }
    final diff = worth - invested;
    final pct = (diff / invested) * 100;
    return (diff, pct);
  }

  Widget _buildPnLPreviewBadge(bool isDarkMode, bool isAr) {
    final pnl = _calculatePnL();
    if (pnl == null) return const SizedBox.shrink();

    final diff = pnl.$1;
    final pct = pnl.$2;
    final isPositive = diff >= 0;

    final gainColor = isDarkMode
        ? const Color(0xFF4ADE80)
        : const Color(0xFF16A34A);
    final lossColor = isDarkMode
        ? const Color(0xFFF87171)
        : const Color(0xFFDC2626);
    final statusColor = isPositive ? gainColor : lossColor;

    final formattedDiff = MoneyFormatter.format(diff.abs());
    final sign = isPositive ? '+' : '-';
    final pctStr = '$sign${pct.abs().toStringAsFixed(1)}%';

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: statusColor.withValues(alpha: isDarkMode ? 0.12 : 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: statusColor.withValues(alpha: isDarkMode ? 0.35 : 0.25),
          width: 0.8,
        ),
      ),
      child: Row(
        children: [
          Icon(
            isPositive
                ? CupertinoIcons.arrow_up_right
                : CupertinoIcons.arrow_down_right,
            size: 16,
            color: statusColor,
          ),
          const SizedBox(width: 8),
          Text(
            isAr
                ? (isPositive ? 'صافي ربح تقديري: ' : 'صافي خسارة تقديرية: ')
                : (isPositive ? 'Est. Profit: ' : 'Est. Loss: '),
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: _fieldLabelColor(isDarkMode),
            ),
          ),
          Text(
            '$sign$formattedDiff $_selectedCurrency',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: statusColor,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '($pctStr)',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: statusColor,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // STEP 2: E-WALLET SELECTION VIEW
  // ==========================================
  Widget _buildEWalletSelectionView(bool isDarkMode, bool isAr) {
    final cardBgColor = isDarkMode ? const Color(0xFF141418) : Colors.white;
    final borderColor = isDarkMode
        ? Colors.white.withValues(alpha: 0.10)
        : const Color(0xFFE4E4E7);

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 36),
      children: [
        ...kEWalletProviders.map((w) {
          final isSelected = _selectedEWallet == w.id;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _onEWalletSelected(w),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? (isDarkMode
                              ? const Color(0xFF1E1E24)
                              : const Color(0xFFF4F4F6))
                        : cardBgColor,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isSelected
                          ? (isDarkMode ? Colors.white54 : Colors.black87)
                          : borderColor,
                      width: isSelected ? 1.4 : 1.0,
                    ),
                    boxShadow: isDarkMode
                        ? null
                        : [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.02),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                  ),
                  child: Row(
                    children: [
                      // Company Brand Logo
                      _buildEWalletBrandLogo(w.id, isDarkMode, size: 44),
                      const SizedBox(width: 14),

                      // Provider Name Only (No prefix / numbers below)
                      Expanded(
                        child: Text(
                          isAr ? w.titleAr : w.titleEn,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                            color: isDarkMode
                                ? Colors.white
                                : const Color(0xFF09090B),
                          ),
                        ),
                      ),

                      // Trailing Chevron
                      Icon(
                        appForwardIconOf(context),
                        size: 15,
                        color: isDarkMode
                            ? const Color(0xFF71717A)
                            : const Color(0xFFD4D4D8),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  // ==========================================
  // STEP 2: NOTIFICATION METHOD SELECTION VIEW
  // ==========================================
  Widget _buildNotifyMethodSelectionView(bool isDarkMode, bool isAr) {
    final cardBgColor = isDarkMode ? const Color(0xFF141418) : Colors.white;
    final borderColor = isDarkMode
        ? Colors.white.withValues(alpha: 0.07)
        : const Color(0xFFF1F1F4);

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 36),
      children: [
        // Question title card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: cardBgColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: (isDarkMode ? Colors.white : Colors.black)
                          .withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.help_outline_rounded,
                      color: isDarkMode ? Colors.white : Colors.black,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      context.l10n.howDoesYourBankNotifyYou,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: isDarkMode ? Colors.white : Colors.black,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                context.l10n.chooseHowYourBankAlertsYou,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w400,
                  color: _secondaryTextColor(isDarkMode),
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // OPTION 1: SMS
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _onNotifyMethodSelected('sms'),
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: cardBgColor,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: borderColor, width: 1.2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: isDarkMode ? 0.16 : 0.04,
                    ),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: isDarkMode
                          ? const Color(0xFF27272A)
                          : const Color(0xFFF4F4F5),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isDarkMode
                            ? const Color(0xFF3F3F46)
                            : const Color(0xFFE4E4E7),
                      ),
                    ),
                    child: Center(
                      child: Icon(
                        Icons.sms_outlined,
                        size: 24,
                        color: isDarkMode ? Colors.white : Colors.black,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              context.l10n.smsMessages,
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                                color: isDarkMode ? Colors.white : Colors.black,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    (isDarkMode ? Colors.white : Colors.black)
                                        .withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                context.l10n.popular,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: isDarkMode
                                      ? Colors.white70
                                      : Colors.black87,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          context.l10n.textMessagesReceivedFromYourBank,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w400,
                            color: _secondaryTextColor(isDarkMode),
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    appForwardIconOf(context),
                    size: 16,
                    color: isDarkMode
                        ? const Color(0xFF71717A)
                        : const Color(0xFFD4D4D8),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),

        // OPTION 2: NOTIFICATION
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _onNotifyMethodSelected('notification'),
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: cardBgColor,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: borderColor, width: 1.2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: isDarkMode ? 0.16 : 0.04,
                    ),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: isDarkMode
                          ? const Color(0xFF27272A)
                          : const Color(0xFFF4F4F5),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isDarkMode
                            ? const Color(0xFF3F3F46)
                            : const Color(0xFFE4E4E7),
                      ),
                    ),
                    child: Center(
                      child: Icon(
                        Icons.notifications_active_outlined,
                        size: 24,
                        color: isDarkMode ? Colors.white : Colors.black,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.l10n.appPushNotification,
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: isDarkMode ? Colors.white : Colors.black,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          context.l10n.pushNotificationsFromYourMobileBanking,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w400,
                            color: _secondaryTextColor(isDarkMode),
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    appForwardIconOf(context),
                    size: 16,
                    color: isDarkMode
                        ? const Color(0xFF71717A)
                        : const Color(0xFFD4D4D8),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // STEP 3: SMS CARD NUMBERS VIEW
  // ==========================================
  Widget _buildSmsCardNumbersView(bool isDarkMode, bool isAr, bool isIOS) {
    final cardBgColor = isDarkMode ? const Color(0xFF141418) : Colors.white;
    final borderColor = isDarkMode
        ? Colors.white.withValues(alpha: 0.07)
        : const Color(0xFFF1F1F4);

    final viewInsetsBottom = MediaQuery.of(context).viewInsets.bottom;
    final safeAreaBottom = MediaQuery.of(context).padding.bottom;

    final restingBottom = safeAreaBottom > 0
        ? math.max(8.0, safeAreaBottom - 7.0)
        : 4.0;
    final buttonBottom = math.max(restingBottom, viewInsetsBottom + 6.0);

    return Stack(
      children: [
        ListView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            20,
            14,
            20,
            (safeAreaBottom > 0 ? safeAreaBottom + 105 : 113) +
                viewInsetsBottom,
          ),
          children: [
            // Header Instruction Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardBgColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.numberFromBankSms,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: isDarkMode ? Colors.white : Colors.black,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    context.l10n.enterTheLast4DigitsOf,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w400,
                      color: _secondaryTextColor(isDarkMode),
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Number Input Row + Add Button
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: _buildAdaptiveTextField(
                    controller: _smsNumberInputController,
                    focusNode: _smsNumberFocusNode,
                    placeholder: context.l10n.last4DigitsEG8920,
                    isIOS: isIOS,
                    isDarkMode: isDarkMode,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    maxLength: 4,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(4),
                    ],
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _addSmsCardNumber(),
                  ),
                ),
                const SizedBox(width: 10),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _addSmsCardNumber,
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      height: 50,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: isDarkMode ? Colors.white : Colors.black,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.add_rounded,
                              size: 18,
                              color: isDarkMode ? Colors.black : Colors.white,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              context.l10n.add,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: isDarkMode ? Colors.black : Colors.white,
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
            const SizedBox(height: 12),

            // Added Numbers Chips List
            if (_smsCardNumbers.isNotEmpty) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _smsCardNumbers.map((cardNum) {
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: (isDarkMode ? Colors.white : Colors.black)
                          .withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isDarkMode ? Colors.white24 : Colors.black26,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '•••• $cardNum',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.0,
                            color: isDarkMode ? Colors.white : Colors.black,
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () => _removeSmsCardNumber(cardNum),
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: (isDarkMode ? Colors.white : Colors.black)
                                  .withValues(alpha: 0.15),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.close_rounded,
                              size: 13,
                              color: isDarkMode
                                  ? Colors.white70
                                  : Colors.black87,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
            ],

            // Expandable Bank SMS Examples Section
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _showSmsExamples = !_showSmsExamples);
                },
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: (isDarkMode ? Colors.white : Colors.black)
                        .withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.lightbulb_outline_rounded,
                        size: 18,
                        color: _secondaryTextColor(isDarkMode),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          context.l10n.notSureSeeBankSmsExamples,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: _fieldLabelColor(isDarkMode),
                          ),
                        ),
                      ),
                      Icon(
                        _showSmsExamples
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        size: 20,
                        color: _secondaryTextColor(isDarkMode),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Realistic SMS Mockup Examples
            if (_showSmsExamples) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDarkMode
                      ? const Color(0xFF141418)
                      : const Color(0xFFF4F4F6),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSmsExampleItem(
                      bank: 'CIB',
                      sms: context.l10n.cibSmsExample,
                      target: '8920',
                      isDarkMode: isDarkMode,
                      isAr: isAr,
                    ),
                    const Divider(height: 20),
                    _buildSmsExampleItem(
                      bank: context.l10n.nbe,
                      sms: context.l10n.nbeSmsExample,
                      target: '4311',
                      isDarkMode: isDarkMode,
                      isAr: isAr,
                    ),
                    const Divider(height: 20),
                    _buildSmsExampleItem(
                      bank: context.l10n.banqueMisr,
                      sms: context.l10n.banqueMisrSmsExample,
                      target: '7721',
                      isDarkMode: isDarkMode,
                      isAr: isAr,
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
          ],
        ),

        // Floating Action Buttons (متابعة + تخطي دلوقتي)
        Positioned(
          left: 20,
          right: 20,
          bottom: buttonBottom,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _proceedFromSmsStep,
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    height: 52,
                    decoration: BoxDecoration(
                      color: isDarkMode ? Colors.white : Colors.black,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: (isDarkMode ? Colors.white : Colors.black)
                              .withValues(alpha: isDarkMode ? 0.18 : 0.22),
                          blurRadius: 18,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Center(
                      child: Text(
                        context.l10n.continueText,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: isDarkMode ? Colors.black : Colors.white,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              TextButton(
                onPressed: () {
                  HapticFeedback.selectionClick();
                  _pushStep(AddAccountStep.details);
                },
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                ),
                child: Text(
                  context.l10n.skipForNow,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: _secondaryTextColor(isDarkMode),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSmsExampleItem({
    required String bank,
    required String sms,
    required String target,
    required bool isDarkMode,
    required bool isAr,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              bank,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: isDarkMode ? Colors.white70 : Colors.black87,
              ),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: (isDarkMode ? Colors.white : Colors.black).withValues(
                  alpha: 0.1,
                ),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                '${context.l10n.number} $target',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: isDarkMode ? Colors.white : Colors.black,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          sms,
          style: TextStyle(
            fontSize: 12,
            fontFamily: 'monospace',
            color: _secondaryTextColor(isDarkMode),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // STEP 4: FINAL ACCOUNT DETAILS VIEW
  // ==========================================
  Widget _buildAccountDetailsView(bool isDarkMode, bool isAr, bool isIOS) {
    final type = _selectedType;
    final viewInsetsBottom = MediaQuery.of(context).viewInsets.bottom;
    final safeAreaBottom = MediaQuery.of(context).padding.bottom;

    final restingBottom = safeAreaBottom > 0 ? safeAreaBottom + 3.0 : 11.0;
    final buttonBottom = math.max(restingBottom, viewInsetsBottom + 7.0);

    return Stack(
      children: [
        ListView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            (safeAreaBottom > 0 ? safeAreaBottom + 77 : 85) + viewInsetsBottom,
          ),
          children: [
            // 1. HERO ACCOUNT ICON AVATAR & DATE-PICKER POPUP TRIGGER
            _buildHeroAccountIconSection(isDarkMode, isAr),
            const SizedBox(height: 20),

            // Investment / Property Configuration Summary Pill
            if (type.id == 'investment' &&
                _selectedPropertyCategory != null) ...[
              _buildPropertyConfigSummaryBadge(isDarkMode, isAr),
              const SizedBox(height: 16),
            ],

            // 2. BANK OR APP SELECTOR (للديبيت كارد أو الكريدت كارد أو الشهادات البنكية)
            if (type.id == 'bank' ||
                type.id == 'credit_card' ||
                type.id == 'certificate') ...[
              _buildBankSelector(isDarkMode, isAr),
              const SizedBox(height: 18),
            ],

            // 3. ACCOUNT NAME (اسم الحساب)
            Text(
              context.l10n.accountOrWalletName,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: _fieldLabelColor(isDarkMode),
              ),
            ),
            const SizedBox(height: 8),
            _buildAdaptiveTextField(
              controller: _nameController,
              focusNode: _nameFocusNode,
              useGroupedIosStyle: isIOS,
              placeholder: isAr
                  ? type.namePlaceholderAr
                  : type.namePlaceholderEn,
              isIOS: isIOS,
              isDarkMode: isDarkMode,
              textInputAction: TextInputAction.next,
              suffix: _nameController.text.isNotEmpty
                  ? GestureDetector(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        _nameController.clear();
                        _hideNameSuggestions = false;
                        _handleNameChanged('');
                      },
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(end: 12),
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: (isDarkMode ? Colors.white : Colors.black)
                                .withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.close_rounded,
                            size: 14,
                            color: _secondaryTextColor(isDarkMode),
                          ),
                        ),
                      ),
                    )
                  : null,
              onChanged: (value) {
                _hideNameSuggestions = false;
                _handleNameChanged(value);
              },
            ),
            _buildNameSuggestionChips(isDarkMode, isAr, type),
            const SizedBox(height: 18),

            // 4. CURRENCY SELECTOR (العملة)
            _buildCurrencySelectorRow(
              isDarkMode,
              isAr,
              useGroupedIosStyle: isIOS,
            ),
            const SizedBox(height: 18),

            // ==========================================
            // CREDIT CARD SPECIFIC FIELDS
            // حد الائتمان + يوم الفاتورة + يوم الاستحقاق + نسبة الحد الأدنى + الرصيد المتاح
            // ==========================================
            if (type.id == 'credit_card') ...[
              // حد الائتمان (Credit Limit)
              Text(
                context.l10n.creditLimit,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: _fieldLabelColor(isDarkMode),
                ),
              ),
              const SizedBox(height: 8),
              _buildAdaptiveTextField(
                controller: _creditLimitController,
                focusNode: _creditLimitFocusNode,
                placeholder: context.l10n.eG50000,
                isIOS: isIOS,
                isDarkMode: isDarkMode,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: const [MoneyInputFormatter()],
                textInputAction: TextInputAction.next,
                suffix: _buildSuffixPill(_selectedCurrency, isDarkMode),
                onChanged: (_) => setState(() {}),
              ),
              _buildFieldHelpText(
                context.l10n.totalCreditLimitAssignedToThis,
                isDarkMode,
              ),
              const SizedBox(height: 18),

              // صف يوم الفاتورة ويوم استحقاق السداد (حقول أرقام مع شرح)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // يوم الفاتورة
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.l10n.billingDay,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: _fieldLabelColor(isDarkMode),
                          ),
                        ),
                        const SizedBox(height: 8),
                        _buildAdaptiveTextField(
                          controller: _billingDayController,
                          focusNode: _billingDayFocusNode,
                          placeholder: context.l10n.eG25,
                          isIOS: isIOS,
                          isDarkMode: isDarkMode,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          maxLength: 2,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(2),
                          ],
                          suffix: _buildSuffixPill(
                            context.l10n.subscriptionDayHint,
                            isDarkMode,
                          ),
                          onChanged: (val) {
                            final n = int.tryParse(val);
                            if (n != null && n > 31) {
                              _billingDayController.text = '31';
                              _billingDayController.selection =
                                  TextSelection.fromPosition(
                                    const TextPosition(offset: 2),
                                  );
                            }
                            setState(() {});
                          },
                        ),
                        _buildFieldHelpText(
                          context.l10n.monthlyDateWhenYourStatementCloses,
                          isDarkMode,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  // يوم استحقاق السداد
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.l10n.dueDay,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: _fieldLabelColor(isDarkMode),
                          ),
                        ),
                        const SizedBox(height: 8),
                        _buildAdaptiveTextField(
                          controller: _dueDayController,
                          focusNode: _dueDayFocusNode,
                          placeholder: context.l10n.eG15,
                          isIOS: isIOS,
                          isDarkMode: isDarkMode,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          maxLength: 2,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(2),
                          ],
                          suffix: _buildSuffixPill(
                            context.l10n.subscriptionDayHint,
                            isDarkMode,
                          ),
                          onChanged: (val) {
                            final n = int.tryParse(val);
                            if (n != null && n > 31) {
                              _dueDayController.text = '31';
                              _dueDayController.selection =
                                  TextSelection.fromPosition(
                                    const TextPosition(offset: 2),
                                  );
                            }
                            setState(() {});
                          },
                        ),
                        _buildFieldHelpText(
                          context.l10n.monthlyDeadlineToPayBalanceAnd,
                          isDarkMode,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // نسبة الحد الأدنى للسداد (اختياري)
              Row(
                children: [
                  Text(
                    context.l10n.minPayment,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: _fieldLabelColor(isDarkMode),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    context.l10n.optional,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: isDarkMode
                          ? const Color(0xFF71717A)
                          : const Color(0xFFA1A1AA),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _buildAdaptiveTextField(
                controller: _minPaymentController,
                focusNode: _minPaymentFocusNode,
                placeholder: context.l10n.eG5,
                isIOS: isIOS,
                isDarkMode: isDarkMode,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: const [MoneyInputFormatter()],
                textInputAction: TextInputAction.next,
                suffix: _buildSuffixPill('%', isDarkMode),
                onChanged: (_) => setState(() {}),
              ),
              _buildFieldHelpText(
                context.l10n.minimumPercentageRequiredByTheBank,
                isDarkMode,
              ),
              const SizedBox(height: 18),

              // الرصيد المتاح دلوقتي (Current Available Balance)
              Text(
                context.l10n.currentAvailableBalance,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: _fieldLabelColor(isDarkMode),
                ),
              ),
              const SizedBox(height: 8),
              _buildAdaptiveTextField(
                controller: _availableBalanceController,
                focusNode: _availableBalanceFocusNode,
                placeholder: '0.00',
                isIOS: isIOS,
                isDarkMode: isDarkMode,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: const [
                  MoneyInputFormatter(allowNegative: true),
                ],
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                  color: isDarkMode ? Colors.white : Colors.black,
                ),
                suffix: _buildSuffixPill(_selectedCurrency, isDarkMode),
                onChanged: (_) => setState(() {}),
              ),
              _buildFieldHelpText(
                context.l10n.actualRemainingBalanceAvailableToSpend,
                isDarkMode,
              ),
              const SizedBox(height: 18),
              _buildCreditCardDefaultPaymentAccountSection(isDarkMode, isAr),
            ] else if (type.id == 'certificate') ...[
              _buildCertificateSection(isDarkMode, isAr, isIOS),
            ] else if (type.id == 'gold' || type.id == 'silver') ...[
              // ==========================================
              // PRECIOUS METALS (GOLD & SILVER)
              // الوزن + العيار + سعر الشراء + تاريخ الشراء + سعر الجرام اليوم + تحديث تلقائي + القيمة التقديرية
              // ==========================================
              ValueListenableBuilder<int>(
                valueListenable: _metalQuoteRevision,
                builder: (context, revision, child) =>
                    _buildPreciousMetalsSection(isDarkMode, isAr, isIOS, type),
              ),
            ] else ...[
              // ==========================================
              // STANDARD ACCOUNTS & INVESTMENTS
              // رصيد البداية أو القيمة الحالية (غير ظاهر عند إنشاء هدف ادخار)
              // ==========================================
              if (type.id != 'savings') ...[
                Text(
                  isAr
                      ? (type.id == 'investment'
                            ? 'ما هي قيمته الآن؟'
                            : 'رصيد البداية')
                      : (type.id == 'investment'
                            ? context.l10n.whatIsItWorthNow
                            : 'Starting Balance'),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: _fieldLabelColor(isDarkMode),
                  ),
                ),
                const SizedBox(height: 8),
                _buildAdaptiveTextField(
                  controller: _balanceController,
                  focusNode: _balanceFocusNode,
                  useGroupedIosStyle: isIOS,
                  placeholder: '0.00',
                  isIOS: isIOS,
                  isDarkMode: isDarkMode,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: const [MoneyInputFormatter()],
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: isDarkMode ? Colors.white : Colors.black,
                  ),
                  suffix: _buildSuffixPill(
                    _selectedCurrency,
                    isDarkMode,
                    useGroupedIosStyle: isIOS,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                if (type.id == 'cash' ||
                    type.id == 'bank' ||
                    type.id == 'ewallet') ...[
                  const SizedBox(height: 18),
                  Text(
                    context.l10n.startingBalanceSourceOptional,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: _fieldLabelColor(isDarkMode),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (isIOS)
                    _buildOpeningSourceRow(isDarkMode, isAr)
                  else
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                          color: isDarkMode
                              ? Colors.white.withValues(alpha: 0.10)
                              : const Color(0xFFE4E4E7),
                        ),
                      ),
                      tileColor: isDarkMode
                          ? const Color(0xFF141418)
                          : Colors.white,
                      leading: const Icon(Icons.account_balance_wallet_outlined),
                      title: Text(
                        _availableFinancialAccounts
                                .where(
                                  (a) => a.id == _initialFinancialAccountId,
                                )
                                .firstOrNull
                                ?.name ??
                            (context.l10n.balanceFromOutsideYourAccounts),
                      ),
                      trailing: Icon(appForwardIconOf(context)),
                      onTap: () => _pickInitialFundingAccount(
                        isDarkMode,
                        isAr,
                        forOpening: true,
                      ),
                    ),
                ],
              ],
              if (type.id == 'savings') ...[
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                  color: isIOS
                      ? resolveIosSystemColor(context, CupertinoColors.secondarySystemGroupedBackground)
                      : (isDarkMode ? const Color(0xFF18181B) : Colors.white),
                    borderRadius: BorderRadius.circular(18),
                  border: isIOS ? null : Border.all(
                      color: isDarkMode
                          ? Colors.white.withValues(alpha: 0.08)
                          : Colors.black.withValues(alpha: 0.06),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  context.l10n.targetDateOptional,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: _fieldLabelColor(isDarkMode),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  isAr
                                      ? 'سنعرض لك كم تحتاج أن تدخر شهريًا للوصول إليه.'
                                      : "We'll show how much to save each month to make it.",
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: _secondaryTextColor(isDarkMode),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch.adaptive(
                            key: const ValueKey('goal_target_date_switch'),
                            value: _hasGoalTargetDate,
                            onChanged: (v) =>
                                setState(() => _hasGoalTargetDate = v),
                          ),
                        ],
                      ),
                      if (_hasGoalTargetDate) ...[
                        const SizedBox(height: 12),
                        InkWell(
                          key: const ValueKey('goal_target_date_picker_btn'),
                          borderRadius: BorderRadius.circular(12),
                          onTap: () async {
                            final now = DateTime.now();
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _goalTargetDate.isAfter(now)
                                  ? _goalTargetDate
                                  : now.add(const Duration(days: 30)),
                              firstDate: now,
                              lastDate: DateTime(now.year + 30),
                            );
                            if (picked != null && mounted) {
                              setState(() => _goalTargetDate = picked);
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: isIOS
                                  ? resolveIosSystemColor(context, CupertinoColors.tertiarySystemGroupedBackground)
                                  : (isDarkMode
                                        ? const Color(0xFF27272A)
                                        : const Color(0xFFF4F4F5)),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.calendar_today_rounded,
                                  size: 16,
                                  color: isDarkMode
                                      ? Colors.white70
                                      : Colors.black87,
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  DateFormat(
                                    'd MMM yyyy',
                                    isAr ? 'ar' : 'en_US',
                                  ).format(_goalTargetDate),
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: isDarkMode
                                        ? Colors.white
                                        : Colors.black,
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
              ],
              if (type.id == 'investment' &&
                  _selectedPropertyCategory !=
                      PropertyCategory.stocksCrypto) ...[
                const SizedBox(height: 18),
                Row(
                  children: [
                    Text(
                      context.l10n.howMuchDidYouPayLabel,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: _fieldLabelColor(isDarkMode),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _initialFinancialAccountId != null
                          ? '(${context.l10n.requiredForWalletPayment})'
                          : context.l10n.optional,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: _initialFinancialAccountId != null
                            ? const Color(0xFF059669)
                            : (isDarkMode
                                  ? const Color(0xFF71717A)
                                  : const Color(0xFFA1A1AA)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _buildAdaptiveTextField(
                  controller: _assetPurchasePriceController,
                  focusNode: _assetPurchasePriceFocusNode,
                  placeholder: '0.00',
                  isIOS: isIOS,
                  isDarkMode: isDarkMode,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: const [MoneyInputFormatter()],
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: isDarkMode ? Colors.white : Colors.black,
                  ),
                  suffix: _buildSuffixPill(_selectedCurrency, isDarkMode),
                  onChanged: (_) => setState(() {}),
                ),
                if (_initialFinancialAccountId == null)
                  _buildFieldHelpText(
                    context.l10n.leaveBlankIfUnknownPurchaseCost,
                    isDarkMode,
                  ),
                _buildAssetFundingPreviewCard(isDarkMode, isAr),
              ],
            ],

            // Stocks & Crypto: Invested Amount, Live P&L Preview, and Update Reminder
            if (type.id == 'investment' &&
                _selectedPropertyCategory == PropertyCategory.stocksCrypto) ...[
              const SizedBox(height: 18),
              Row(
                children: [
                  Text(
                    context.l10n.totalAmountInvested,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: _fieldLabelColor(isDarkMode),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    context.l10n.optional,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: isDarkMode
                          ? const Color(0xFF71717A)
                          : const Color(0xFFA1A1AA),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _buildAdaptiveTextField(
                controller: _investedAmountController,
                focusNode: _investedAmountFocusNode,
                placeholder: '0.00',
                isIOS: isIOS,
                isDarkMode: isDarkMode,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: const [MoneyInputFormatter()],
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: isDarkMode ? Colors.white : Colors.black,
                ),
                suffix: _buildSuffixPill(_selectedCurrency, isDarkMode),
                onChanged: (_) => setState(() {}),
              ),
              _buildFieldHelpText(
                context.l10n.totalPrincipalInvestedOrDepositedUsed,
                isDarkMode,
              ),
              _buildPnLPreviewBadge(isDarkMode, isAr),
              const SizedBox(height: 18),
              Text(
                context.l10n.howOftenDoYouWantTo,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: _fieldLabelColor(isDarkMode),
                ),
              ),
              const SizedBox(height: 8),
              _buildReminderPeriodTabs(isDarkMode, isAr),
            ],

            // Note field (Optional) for Investment / Property or Extra Field for other types
            if (type.id == 'investment') ...[
              const SizedBox(height: 18),
              Text(
                context.l10n.noteOptional3,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: _fieldLabelColor(isDarkMode),
                ),
              ),
              const SizedBox(height: 8),
              _buildAdaptiveTextField(
                controller: _noteController,
                focusNode: _noteFocusNode,
                placeholder: context.l10n.eGContractIdPropertyLocation,
                isIOS: isIOS,
                isDarkMode: isDarkMode,
                keyboardType: TextInputType.text,
                onChanged: (_) => setState(() {}),
              ),
            ] else if (type.extraFieldLabelAr != null &&
                type.id != 'gold' &&
                type.id != 'silver') ...[
              const SizedBox(height: 18),
              Text(
                isAr ? type.extraFieldLabelAr! : type.extraFieldLabelEn!,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: _fieldLabelColor(isDarkMode),
                ),
              ),
              const SizedBox(height: 8),
              _buildAdaptiveTextField(
                controller: _extraFieldController,
                focusNode: _extraFieldFocusNode,
                placeholder:
                    (isAr
                        ? type.extraFieldPlaceholderAr
                        : type.extraFieldPlaceholderEn) ??
                    '',
                isIOS: isIOS,
                isDarkMode: isDarkMode,
                keyboardType: type.extraFieldKeyboardType,
                inputFormatters: type.id == 'savings'
                    ? const [MoneyInputFormatter()]
                    : null,
                onChanged: (_) => setState(() {}),
              ),
            ],

            // ==========================================
            // ADDITIONAL ACCOUNT OPTIONS (TOGGLES)
            // استبعاد من إجمالي الرصيد / صافي الثروة + مصدر الشراء المبدئي
            // ==========================================
            if (type.id == 'investment') ...[
              const SizedBox(height: 18),
              _buildPurchaseDateCard(isDarkMode, isAr),
              const SizedBox(height: 18),
              _buildMetalFundingSourceSelector(isDarkMode, isAr),
              const SizedBox(height: 18),
              _buildAccountOptionsSection(isDarkMode, isAr, type),
            ] else ...[
              const SizedBox(height: 20),
              _buildAccountOptionsSection(isDarkMode, isAr, type),
            ],

            const SizedBox(height: 24),
          ],
        ),

        // FLOATING ACTION BUTTON
        Positioned(
          left: 20,
          right: 20,
          bottom: buttonBottom,
          child: _buildFloatingSubmitButton(isDarkMode, isAr),
        ),
      ],
    );
  }

  // ==========================================
  // HERO ACCOUNT ICON AVATAR
  // ==========================================
  Widget _buildHeroAccountIconSection(bool isDarkMode, bool isAr) {
    final isIOS =
        Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    final avatarBgColor = isIOS
        ? resolveIosSystemColor(
            context,
            CupertinoColors.secondarySystemGroupedBackground,
          )
        : (isDarkMode ? const Color(0xFF18181C) : Colors.white);
    final borderColor = isDarkMode
        ? Colors.white.withValues(alpha: 0.12)
        : const Color(0xFFE4E4E7);

    return Builder(
      builder: (btnContext) {
        Future<void> openPicker() async {
          HapticFeedback.selectionClick();
          final RenderBox? renderBox =
              btnContext.findRenderObject() as RenderBox?;
          final pickedIcon = await showCupertinoIconPicker(
            context,
            widgetRenderBox: renderBox,
            selectedIcon: _selectedIcon,
            isDarkMode: isDarkMode,
            isAr: isAr,
          );
          if (pickedIcon != null) {
            setState(() {
              _selectedIcon = pickedIcon;
              _hasUserManuallySelectedIcon = true;
              _autoGuessReason = null;
            });
          }
        }

        final isAutoGuessed =
            !_hasUserManuallySelectedIcon && _autoGuessReason != null;
        final matchedBank =
            (_selectedTypeId == 'bank' ||
                _selectedTypeId == 'credit_card' ||
                _selectedTypeId == 'certificate')
            ? _resolveSelectedBank()
            : null;
        final isBankLogoLocked = matchedBank != null;
        final isEWalletLogoLocked =
            _selectedTypeId == 'ewallet' &&
            _selectedEWallet != null &&
            _selectedEWallet != 'other';
        final matchedEWallet = isEWalletLogoLocked
            ? kEWalletProviders
                  .where((w) => w.id == _selectedEWallet)
                  .firstOrNull
            : null;
        final isBrandLogoLocked = isBankLogoLocked || isEWalletLogoLocked;
        final brandPillLabel = isBankLogoLocked
            ? matchedBank.cleanName(isAr)
            : (matchedEWallet != null
                  ? (isAr ? matchedEWallet.titleAr : matchedEWallet.titleEn)
                  : null);
        final VoidCallback? brandPillTap = isBankLogoLocked
            ? _openBankPickerScreen
            : (_stepHistory.contains(AddAccountStep.selectEWallet)
                  ? _onBackTapped
                  : null);

        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              GestureDetector(
                onTap: isBrandLogoLocked ? null : openPicker,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    if (isBrandLogoLocked)
                      SizedBox(
                        width: 60,
                        height: 60,
                        child: Center(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            transitionBuilder: (child, anim) =>
                                ScaleTransition(scale: anim, child: child),
                            child: ClipRRect(
                              key: ValueKey(
                                isBankLogoLocked
                                    ? 'bank_${matchedBank.id}'
                                    : 'ewallet_$_selectedEWallet',
                              ),
                              borderRadius: BorderRadius.circular(16),
                              child: Image.network(
                                isBankLogoLocked
                                    ? matchedBank.effectiveLogoUrl
                                    : 'https://mahfazati.runasp.net/images/wallets/$_selectedEWallet.png',
                                width: 60,
                                height: 60,
                                fit: BoxFit.contain,
                                loadingBuilder: (context, child, progress) {
                                  if (progress == null) return child;
                                  return Icon(
                                    _selectedIcon,
                                    size: 36,
                                    color: isDarkMode
                                        ? Colors.white
                                        : Colors.black,
                                  );
                                },
                                errorBuilder: (context, error, stackTrace) =>
                                    Icon(
                                      _selectedIcon,
                                      size: 36,
                                      color: isDarkMode
                                          ? Colors.white
                                          : Colors.black,
                                    ),
                              ),
                            ),
                          ),
                        ),
                      )
                    else
                      Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          color: avatarBgColor,
                          borderRadius: BorderRadius.circular(22),
                          border: isIOS
                              ? null
                              : Border.all(color: borderColor, width: 1.2),
                          boxShadow: isIOS
                              ? null
                              : [
                                  BoxShadow(
                                    color: Colors.black.withValues(
                                      alpha: isDarkMode ? 0.35 : 0.06,
                                    ),
                                    blurRadius: 18,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                        ),
                        child: Center(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            transitionBuilder: (child, anim) =>
                                ScaleTransition(scale: anim, child: child),
                            child: _selectedEWallet != null &&
                                    !_hasUserManuallySelectedIcon
                                ? _buildEWalletBrandLogo(
                                    _selectedEWallet!,
                                    isDarkMode,
                                    size: 48,
                                  )
                                : Icon(
                                    _selectedIcon,
                                    key: ValueKey(_selectedIcon.codePoint),
                                    size: 40,
                                    color: isDarkMode
                                        ? Colors.white
                                        : Colors.black,
                                  ),
                          ),
                        ),
                      ),

                    // Edit / Auto-guess Badge on Corner
                    if (!isBrandLogoLocked)
                      PositionedDirectional(
                      bottom: -2,
                      end: -2,
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: isDarkMode ? Colors.white : Colors.black,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isDarkMode
                                ? const Color(0xFF09090B)
                                : Colors.white,
                            width: 2.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.25),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Icon(
                          isAutoGuessed
                              ? Icons.auto_awesome
                              : Icons.edit_rounded,
                          size: 13,
                          color: isDarkMode ? Colors.black : Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              if (isBrandLogoLocked && brandPillLabel != null) ...[
                const SizedBox(height: 10),
                GestureDetector(
                  onTap: brandPillTap,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 260),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5.5,
                    ),
                    decoration: BoxDecoration(
                      color: isIOS
                          ? resolveIosSystemColor(
                              context,
                              CupertinoColors.secondarySystemGroupedBackground,
                            )
                          : (isDarkMode
                                ? const Color(0xFF1E1E24)
                                : const Color(0xFFF4F4F6)),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            brandPillLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: isIOS
                                  ? resolveIosSystemColor(
                                      context,
                                      CupertinoColors.label,
                                    )
                                  : (isDarkMode
                                        ? Colors.white
                                        : const Color(0xFF09090B)),
                            ),
                          ),
                        ),
                        if (brandPillTap != null) ...[
                          const SizedBox(width: 4),
                          Icon(
                            appForwardIconOf(context),
                            size: 12,
                            color: isIOS
                                ? resolveIosSystemColor(
                                    context,
                                    CupertinoColors.secondaryLabel,
                                  )
                                : (_secondaryTextColor(isDarkMode)),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ] else if (!isBrandLogoLocked) ...[
                const SizedBox(height: 10),

                // Interactive Hint Pill
                GestureDetector(
                  onTap: openPicker,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 4.5,
                    ),
                    decoration: BoxDecoration(
                      color: (isDarkMode ? Colors.white : Colors.black)
                          .withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: (isDarkMode ? Colors.white : Colors.black)
                            .withValues(alpha: 0.06),
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isAutoGuessed
                              ? Icons.auto_awesome
                              : Icons.touch_app_rounded,
                          size: 12,
                          color: _secondaryTextColor(isDarkMode),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          isAutoGuessed
                              ? (context.l10n.autoSelectedIcon)
                              : (context.l10n.tapToChangeIcon),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: _secondaryTextColor(isDarkMode),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  // ==========================================
  // E-WALLET BRAND LOGO BUILDER
  // ==========================================
  Widget _buildEWalletBrandLogo(
    String providerId,
    bool isDarkMode, {
    double size = 44,
  }) {
    final radius = size * 0.28;
    final netLogo =
        'https://mahfazati.runasp.net/images/wallets/$providerId.png';

    Widget buildWalletFallback() =>
        _buildFallbackWalletIcon(isDarkMode, size, radius);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: isDarkMode
              ? Colors.white.withValues(alpha: 0.12)
              : Colors.black.withValues(alpha: 0.08),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDarkMode ? 0.35 : 0.08),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Image.network(
          netLogo,
          width: size,
          height: size,
          fit: BoxFit.cover,
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            return buildWalletFallback();
          },
          errorBuilder: (context, error, stackTrace) => buildWalletFallback(),
        ),
      ),
    );
  }

  Widget _buildFallbackWalletIcon(bool isDarkMode, double size, double radius) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: isDarkMode
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.black.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: isDarkMode
              ? Colors.white.withValues(alpha: 0.10)
              : Colors.black.withValues(alpha: 0.06),
          width: 0.8,
        ),
      ),
      child: Center(
        child: Icon(
          Icons.account_balance_wallet_rounded,
          size: size * 0.48,
          color: isDarkMode ? Colors.white : Colors.black,
        ),
      ),
    );
  }

  // ==========================================
  // BANK OR APP SELECTOR (اختيار البنك أو التطبيق)
  // ==========================================
  Widget _buildBankSelector(bool isDarkMode, bool isAr) {
    final isIOS = Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    final cardBgColor = isIOS
        ? resolveIosSystemColor(context, CupertinoColors.secondarySystemGroupedBackground)
        : (isDarkMode ? const Color(0xFF141418) : Colors.white);
    final borderColor = isDarkMode
        ? Colors.white.withValues(alpha: 0.10)
        : const Color(0xFFE4E4E7);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.l10n.bankOrApp2,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: _fieldLabelColor(isDarkMode),
          ),
        ),
        const SizedBox(height: 8),
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: _openBankPickerScreen,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: 14,
                vertical: isIOS ? 9 : 12,
              ),
              decoration: BoxDecoration(
                color: cardBgColor,
                borderRadius: BorderRadius.circular(16),
                border: isIOS ? null : Border.all(color: borderColor, width: 1.0),
                boxShadow: isIOS || isDarkMode
                    ? null
                    : [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.02),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
              ),
              child: Row(
                children: [
                  // Bank Squircle Avatar (with real logo if matched)
                  _buildSelectedBankAvatar(isDarkMode),
                  const SizedBox(width: 14),

                  // Title and Subtitle Stack
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _selectedBank ?? (context.l10n.selectBankOrIssuer),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: _selectedBank != null
                                ? FontWeight.w700
                                : FontWeight.w600,
                            letterSpacing: -0.2,
                            color: _selectedBank != null
                                ? (isDarkMode
                                      ? Colors.white
                                      : const Color(0xFF09090B))
                                : isIOS
                                    ? resolveIosSystemColor(context, CupertinoColors.placeholderText)
                                    : (isDarkMode
                                          ? const Color(0xFF71717A)
                                          : const Color(0xFFA1A1AA)),
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          _selectedBank != null
                              ? (context.l10n.tapToChange)
                              : (context.l10n.eGCibNbeBanqueMisr),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: isIOS ? 11.5 : 12,
                            fontWeight: FontWeight.w500,
                            color: _secondaryTextColor(isDarkMode),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Forward Chevron
                  Icon(
                    appForwardIconOf(context),
                    size: 13,
                    color: _chevronColor(isDarkMode),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  EgyptianBank? _resolveSelectedBank() {
    if (_selectedBank == null) return null;
    final query = _selectedBank!.trim().toLowerCase();
    final allBanks = BankRepository().cachedBanks;
    for (final b in allBanks) {
      if (b.nameAr.toLowerCase() == query ||
          b.nameEn.toLowerCase() == query ||
          b.cleanName(true).toLowerCase() == query ||
          b.cleanName(false).toLowerCase() == query ||
          b.shortName.toLowerCase() == query ||
          query.contains(b.shortName.toLowerCase())) {
        return b;
      }
    }
    return null;
  }

  Widget _buildSelectedBankAvatar(bool isDarkMode) {
    final isIOS = Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    final matchedBank = _resolveSelectedBank();

    final avatarSize = isIOS ? 34.0 : 44.0;
    final avatarRadius = isIOS ? 10.0 : 13.0;
    if (isIOS && matchedBank != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(avatarRadius),
        child: Image.network(
          matchedBank.effectiveLogoUrl,
          width: avatarSize,
          height: avatarSize,
          fit: BoxFit.contain,
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            return SizedBox(
              width: avatarSize,
              height: avatarSize,
              child: Center(
                child: Icon(
                  Icons.account_balance_rounded,
                  size: 18,
                  color: isDarkMode ? Colors.white : Colors.black,
                ),
              ),
            );
          },
          errorBuilder: (context, error, stackTrace) => SizedBox(
            width: avatarSize,
            height: avatarSize,
            child: Center(
              child: Icon(
                Icons.account_balance_rounded,
                size: 18,
                color: isDarkMode ? Colors.white : Colors.black,
              ),
            ),
          ),
        ),
      );
    }
    return Container(
      width: avatarSize,
      height: avatarSize,
      decoration: BoxDecoration(
        color: isIOS
            ? resolveIosSystemColor(context, CupertinoColors.tertiarySystemGroupedBackground)
            : (isDarkMode
                  ? Colors.white.withValues(alpha: 0.07)
                  : Colors.black.withValues(alpha: 0.04)),
        borderRadius: BorderRadius.circular(avatarRadius),
        border: isIOS ? null : Border.all(
          color: isDarkMode
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.05),
          width: 0.8,
        ),
        boxShadow: isIOS ? null : matchedBank != null
            ? [
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: isDarkMode ? 0.35 : 0.06,
                  ),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(avatarRadius),
        child: () {
          final bank = matchedBank;
          if (bank != null) {
            final netLogo = bank.effectiveLogoUrl;
            return Padding(
              padding: const EdgeInsets.all(4),
              child: Image.network(
                netLogo,
                width: avatarSize,
                height: avatarSize,
                fit: BoxFit.contain,
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;
                  return Center(
                    child: Icon(
                      Icons.account_balance_rounded,
                      size: isIOS ? 18 : 21,
                      color: isDarkMode ? Colors.white : Colors.black,
                    ),
                  );
                },
                errorBuilder: (context, error, stackTrace) => Center(
                  child: Icon(
                    Icons.account_balance_rounded,
                    size: isIOS ? 18 : 21,
                    color: isDarkMode ? Colors.white : Colors.black,
                  ),
                ),
              ),
            );
          }
          return Center(
            child: Icon(
              Icons.account_balance_rounded,
              size: isIOS ? 18 : 21,
              color: isDarkMode ? Colors.white : Colors.black,
            ),
          );
        }(),
      ),
    );
  }

  Future<void> _openBankPickerScreen() async {
    HapticFeedback.selectionClick();
    final selected = await BankPickerScreen.open(
      context,
      initialBank: _selectedBank,
    );
    if (selected != null && mounted) {
      final formattedName = _selectedTypeId == 'certificate'
          ? context.l10n.certificateNamed(selected)
          : selected;
      setState(() {
        _selectedBank = selected;
        _nameController.text = formattedName;
        _handleNameChanged(formattedName);
        if (!_hasUserManuallySelectedIcon) {
          final guessed = _guessIconFromName(formattedName);
          if (guessed != null) {
            _selectedIcon = guessed;
            _autoGuessReason = selected;
          }
        }
      });
    }
  }

  // ==========================================
  // CURRENCY SELECTOR ROW (العملة)
  // ==========================================
  Widget _buildOpeningSourceRow(bool isDarkMode, bool isAr) {
    final source = _availableFinancialAccounts
        .where((account) => account.id == _initialFinancialAccountId)
        .firstOrNull;
    final cardColor = resolveIosSystemColor(
      context,
      CupertinoColors.secondarySystemGroupedBackground,
    );
    final iconColor = resolveIosSystemColor(
      context,
      CupertinoColors.tertiarySystemGroupedBackground,
    );
    final subtitleColor = resolveIosSystemColor(
      context,
      CupertinoColors.secondaryLabel,
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () =>
            _pickInitialFundingAccount(isDarkMode, isAr, forOpening: true),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: iconColor,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  source?.icon ?? CupertinoIcons.arrow_down_circle,
                  size: 21,
                  color: isDarkMode ? Colors.white : const Color(0xFF09090B),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      source?.name ??
                          context.l10n.balanceFromOutsideYourAccounts,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: isDarkMode
                            ? Colors.white
                            : const Color(0xFF09090B),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      source?.currency ??
                          context.l10n.noDeductionFromAnotherAccount,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: subtitleColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(appForwardIconOf(context), size: 13, color: _chevronColor(isDarkMode)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCurrencySelectorRow(
    bool isDarkMode,
    bool isAr, {
    bool useGroupedIosStyle = false,
  }) {
    final isGroupedIos =
        (Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS) &&
        (useGroupedIosStyle || _currentStep == AddAccountStep.details);
    final cardBgColor = isGroupedIos
        ? resolveIosSystemColor(
            context,
            CupertinoColors.secondarySystemGroupedBackground,
          )
        : (isDarkMode ? const Color(0xFF141418) : Colors.white);
    final borderColor = isDarkMode
        ? Colors.white.withValues(alpha: 0.10)
        : const Color(0xFFE4E4E7);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.l10n.currency,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: _fieldLabelColor(isDarkMode),
          ),
        ),
        const SizedBox(height: 8),
        Builder(
          builder: (context) {
            final currency = kAllCurrencies.firstWhere(
              (c) => c.code == _selectedCurrency,
              orElse: () => AppCurrency(
                code: _selectedCurrency,
                nameEn: _selectedCurrency,
                nameAr: _selectedCurrency,
                flag: '🌐',
                symbol: getCurrencySymbol(_selectedCurrency),
                symbolAr: getCurrencySymbol(_selectedCurrency, isAr: true),
              ),
            );

            return Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () async {
                  HapticFeedback.selectionClick();
                  final picked = await CurrencyPickerScreen.open(
                    context,
                    initialCurrency: _selectedCurrency,
                  );
                  if (picked != null &&
                      mounted &&
                      picked != _selectedCurrency) {
                    setState(() {
                      _selectedCurrency = picked;
                      _metalQuotes = null;
                    });
                    _metalQuoteRevision.value++;
                    if (_selectedTypeId == 'gold' ||
                        _selectedTypeId == 'silver') {
                      _fetchLiveMetalQuotes();
                      _loadHistoricalMetalPrice();
                    } else if (_selectedTypeId == 'investment') {
                      _syncAssetFundingFxRate();
                    }
                  }
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: isGroupedIos ? 9 : 12,
                  ),
                  decoration: BoxDecoration(
                    color: cardBgColor,
                    borderRadius: BorderRadius.circular(16),
                    border: isGroupedIos
                        ? null
                        : Border.all(color: borderColor, width: 1.0),
                    boxShadow: isGroupedIos || isDarkMode
                        ? null
                        : [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.02),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                  ),
                  child: Row(
                    children: [
                      // Flag Avatar Squircle
                      Container(
                        width: isGroupedIos ? 34 : 44,
                        height: isGroupedIos ? 34 : 44,
                        decoration: BoxDecoration(
                          color: isGroupedIos
                              ? resolveIosSystemColor(
                                  context,
                                  CupertinoColors
                                      .tertiarySystemGroupedBackground,
                                )
                              : (isDarkMode
                                    ? Colors.white.withValues(alpha: 0.07)
                                    : Colors.black.withValues(alpha: 0.04)),
                          borderRadius: BorderRadius.circular(
                            isGroupedIos ? 10 : 13,
                          ),
                          border: isGroupedIos
                              ? null
                              : Border.all(
                                  color: isDarkMode
                                      ? Colors.white.withValues(alpha: 0.08)
                                      : Colors.black.withValues(alpha: 0.05),
                                  width: 0.8,
                                ),
                        ),
                        child: Center(
                          child: Text(
                            currency.flag,
                            style: TextStyle(
                              fontSize: isGroupedIos ? 26 : 22,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),

                      // Code & Full Name Stacked Column
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              currency.code,
                              style: TextStyle(
                                fontSize: isGroupedIos ? 15 : 16,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.2,
                                color: isDarkMode
                                    ? Colors.white
                                    : const Color(0xFF09090B),
                              ),
                            ),
                            SizedBox(height: isGroupedIos ? 1 : 2),
                            Text(
                              isAr ? currency.nameAr : currency.nameEn,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: isGroupedIos ? 12 : 13,
                                fontWeight: FontWeight.w500,
                                color: _secondaryTextColor(isDarkMode),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),

                      // Currency Symbol Badge
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: isGroupedIos
                              ? resolveIosSystemColor(
                                  context,
                                  CupertinoColors
                                      .tertiarySystemGroupedBackground,
                                )
                              : (isDarkMode
                                    ? Colors.white.withValues(alpha: 0.08)
                                    : const Color(0xFFF4F4F6)),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Text(
                          isAr ? currency.symbolAr : currency.symbol,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: isDarkMode
                                ? Colors.white
                                : const Color(0xFF09090B),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Forward Arrow
                      Icon(
                        appForwardIconOf(context),
                        size: 13,
                        color: _secondaryTextColor(isDarkMode),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  // ==========================================
  // PRECIOUS METALS (GOLD & SILVER) HELPERS & SECTIONS
  // ==========================================
  double? _getTodayMetalPrice(String typeId, String karat, String currency) {
    if (_metalQuotes != null &&
        _metalQuotes!.currency.toUpperCase() == currency.toUpperCase()) {
      if (typeId == 'silver') {
        final q = _metalQuotes!.silverByKarat[karat];
        if (q != null && q > 0) return q;
      } else {
        final q = _metalQuotes!.goldByKarat[karat];
        if (q != null && q > 0) return q;
      }
    }
    return null;
  }

  bool get _metalPurchaseIsInPast =>
      _metalPurchaseDate != null &&
      DateUtils.dateOnly(
        _metalPurchaseDate!,
      ).isBefore(DateUtils.dateOnly(DateTime.now()));

  double? _historicalMetalPricePerGram;
  int _historicalMetalPriceRequestId = 0;

  Future<void> _loadHistoricalMetalPrice() async {
    final requestId = ++_historicalMetalPriceRequestId;
    final date = _metalPurchaseDate;
    setState(() => _historicalMetalPricePerGram = null);
    if (!_metalPurchaseIsInPast || date == null) return;
    final type = _selectedTypeId;
    final karat = _selectedMetalKarat;
    final currency = _selectedCurrency;
    try {
      final price = await AccountRepository().getHistoricalMetalPricePerGram(
        metalType: type,
        karat: karat,
        currency: currency,
        date: date,
      );
      if (mounted && requestId == _historicalMetalPriceRequestId) {
        setState(() => _historicalMetalPricePerGram = price);
      }
    } catch (_) {}
  }

  void _syncDefaultMetalPurchasePrice(double? marketPrice, double weight) {
    if (_metalPurchasePriceWasEdited) return;
    final suggestedPrice = _metalPurchaseIsInPast
        ? _historicalMetalPricePerGram
        : marketPrice;
    final nextText = suggestedPrice != null && suggestedPrice > 0 && weight > 0
        ? MoneyFormatter.formatForInput(suggestedPrice * weight)
        : '';
    if (_metalPurchasePriceController.text != nextText) {
      _metalPurchasePriceController.value = TextEditingValue(
        text: nextText,
        selection: TextSelection.collapsed(offset: nextText.length),
      );
    }
  }

  String _formatPriceNumber(double value, {int maxDecimals = 2}) {
    if (value == value.roundToDouble() && maxDecimals == 0) {
      return value.toInt().toString();
    }
    final parts = value.toStringAsFixed(maxDecimals).split('.');
    final integerPart = parts[0].replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]},',
    );
    if (parts.length > 1) {
      final decimals = parts[1].replaceFirst(RegExp(r'0+$'), '');
      return decimals.isEmpty ? integerPart : '$integerPart.$decimals';
    }
    return integerPart;
  }

  String _formatMetalDate(DateTime date, bool isAr) {
    const arMonths = [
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
    const enMonths = [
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
    final month = isAr ? arMonths[date.month - 1] : enMonths[date.month - 1];
    return '${date.day} $month ${date.year}';
  }

  Future<void> _selectPurchaseDate(
    BuildContext context,
    bool isDarkMode,
    bool isAr,
  ) async {
    HapticFeedback.selectionClick();
    final now = DateTime.now();
    final initial = _metalPurchaseDate ?? now;
    if (Platform.isIOS) {
      final picked = await showCupertinoCalendarPicker(
        context,
        widgetRenderBox:
            _metalPurchaseDateButtonKey.currentContext?.findRenderObject()
                as RenderBox?,
        initialDate: initial.isAfter(now) ? now : initial,
        minimumDate: DateTime(2000, 1, 1),
        maximumDate: DateUtils.dateOnly(now),
        currentDate: DateUtils.dateOnly(now),
        mainColor: isDarkMode ? Colors.white : const Color(0xFF17181C),
        barrierColor: Colors.transparent,
        dismissBehaviour: CalendarDismissBehavior.onOusideTapOrDateSelect,
        containerDecoration: CalendarContainerDecoration(
          backgroundColor: isDarkMode ? const Color(0xFF242428) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          backgroundType: CalendarBackgroundType.plainColor,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDarkMode ? 0.35 : 0.08),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        headerDecoration: CalendarHeaderDecoration(
          mainColor: isDarkMode ? Colors.white : const Color(0xFF17181C),
          monthDateStyle: TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w700,
            color: isDarkMode ? Colors.white : Colors.black,
          ),
          monthDateArrowColor: isDarkMode ? Colors.white : Colors.black,
          forwardButtonColor: isDarkMode ? Colors.white : Colors.black,
          backwardButtonColor: isDarkMode ? Colors.white : Colors.black,
        ),
        weekdayDecoration: CalendarWeekdayDecoration(
          textStyle: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: isDarkMode ? Colors.grey[400] : Colors.grey[500],
          ),
        ),
        monthPickerDecoration: CalendarMonthPickerDecoration(
          defaultDayStyle: CalendarMonthPickerDefaultDayStyle(
            textStyle: TextStyle(
              fontSize: 18,
              color: isDarkMode ? Colors.white : Colors.black87,
            ),
          ),
          selectedDayStyle: CalendarMonthPickerSelectedDayStyle(
            backgroundCircleColor: isDarkMode
                ? Colors.white
                : const Color(0xFF17181C),
            textStyle: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: isDarkMode ? Colors.black : Colors.white,
            ),
          ),
          currentDayStyle: CalendarMonthPickerCurrentDayStyle(
            textStyle: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: isDarkMode ? Colors.white : const Color(0xFF17181C),
            ),
          ),
          selectedCurrentDayStyle: CalendarMonthPickerSelectedCurrentDayStyle(
            backgroundCircleColor: isDarkMode
                ? Colors.white
                : const Color(0xFF17181C),
            textStyle: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: isDarkMode ? Colors.black : Colors.white,
            ),
          ),
          disabledDayStyle: CalendarMonthPickerDisabledDayStyle(
            textStyle: TextStyle(
              fontSize: 18,
              color: isDarkMode ? Colors.grey[700] : Colors.grey[300],
            ),
          ),
        ),
      );
      if (picked != null && mounted) {
        setState(() => _metalPurchaseDate = picked);
        _loadHistoricalMetalPrice();
      }
      return;
    }
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(now) ? now : initial,
      firstDate: DateTime(2000, 1, 1),
      lastDate: now,
      locale: Locale(isAr ? 'ar' : 'en'),
      builder: (context, child) {
        return Theme(
          data: (isDarkMode ? ThemeData.dark() : ThemeData.light()).copyWith(
            colorScheme: ColorScheme(
              brightness: isDarkMode ? Brightness.dark : Brightness.light,
              primary: isDarkMode ? Colors.white : Colors.black,
              onPrimary: isDarkMode ? Colors.black : Colors.white,
              surface: isDarkMode ? const Color(0xFF18181B) : Colors.white,
              onSurface: isDarkMode ? Colors.white : Colors.black,
              secondary: isDarkMode ? Colors.white : Colors.black,
              onSecondary: isDarkMode ? Colors.black : Colors.white,
              error: const Color(0xFFEF4444),
              onError: Colors.white,
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
    if (picked != null) {
      setState(() {
        _metalPurchaseDate = picked;
      });
      _loadHistoricalMetalPrice();
    }
  }

  Future<void> _refreshCertFxRate() async {
    if (_certFundingSource != 'from_account' || _certSourceAccountId == null) {
      return;
    }
    final src = _availableFinancialAccounts
        .where((a) => a.id == _certSourceAccountId)
        .toList();
    if (src.isEmpty) return;
    final srcCurr = src.first.currency.toUpperCase();
    final certCurr = _selectedCurrency.toUpperCase();
    if (srcCurr == certCurr) {
      setState(() {
        _certExchangeRateController.text = '1.0';
        _certFxLoading = false;
        _certFxFailed = false;
      });
      return;
    }
    setState(() {
      _certFxLoading = true;
      _certFxFailed = false;
    });
    final fetched = await AccountRepository().getExchangeRate(
      certCurr,
      srcCurr,
    );
    if (!mounted) return;
    setState(() {
      _certFxLoading = false;
      if (fetched != null && fetched > 0) {
        _certExchangeRateController.text = fetched.toStringAsFixed(4);
        _certFxFailed = false;
      } else {
        _certExchangeRateController.text = '';
        _certFxFailed = true;
      }
    });
  }

  DateTime _computeCertFirstPayoutDate() {
    if (_certFirstPayoutDate != null) return _certFirstPayoutDate!;
    DateTime addPeriod(DateTime d) {
      switch (_certFrequency) {
        case 'weekly':
          return d.add(const Duration(days: 7));
        case 'quarterly':
          return DateTime(d.year, d.month + 3, d.day);
        case 'semi_annual':
          return DateTime(d.year, d.month + 6, d.day);
        case 'annual':
          return DateTime(d.year + 1, d.month, d.day);
        case 'monthly':
        default:
          return DateTime(d.year, d.month + 1, d.day);
      }
    }

    var next = addPeriod(_certStartDate);
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    int guard = 0;
    while (!next.isAfter(todayDate) && guard < 1200) {
      next = addPeriod(next);
      guard++;
    }
    return next;
  }

  Widget _buildCertificateSection(bool isDarkMode, bool isAr, bool isIOS) {
    final liquidAccounts =
        _availableFinancialAccounts
            .where((a) => a.isLiquidPaymentAccount)
            .toList()
          ..sort((a, b) {
            final aSame =
                a.currency.toUpperCase() == _selectedCurrency.toUpperCase();
            final bSame =
                b.currency.toUpperCase() == _selectedCurrency.toUpperCase();
            if (aSame != bSame) return aSame ? -1 : 1;
            return a.name.toLowerCase().compareTo(b.name.toLowerCase());
          });

    final fundingSourceAccounts =
        _availableFinancialAccounts
            .where(
              (a) =>
                  a.isLiquidPaymentAccount ||
                  (widget.initialFundingSourceAccountId != null &&
                      a.id == widget.initialFundingSourceAccountId),
            )
            .toList()
          ..sort((a, b) {
            final aIsInit =
                widget.initialFundingSourceAccountId != null &&
                a.id == widget.initialFundingSourceAccountId;
            final bIsInit =
                widget.initialFundingSourceAccountId != null &&
                b.id == widget.initialFundingSourceAccountId;
            if (aIsInit != bIsInit) return aIsInit ? -1 : 1;
            final aSame =
                a.currency.toUpperCase() == _selectedCurrency.toUpperCase();
            final bSame =
                b.currency.toUpperCase() == _selectedCurrency.toUpperCase();
            if (aSame != bSame) return aSame ? -1 : 1;
            return a.name.toLowerCase().compareTo(b.name.toLowerCase());
          });

    final principal =
        double.tryParse(
          _certPrincipalController.text.trim().replaceAll(',', ''),
        ) ??
        0.0;
    final rate =
        double.tryParse(_certRateController.text.trim().replaceAll(',', '')) ??
        0.0;
    final periodsPerYear = _certFrequency == 'weekly'
        ? 52
        : (_certFrequency == 'quarterly'
              ? 4
              : (_certFrequency == 'semi_annual'
                    ? 2
                    : (_certFrequency == 'annual' ? 1 : 12)));
    final expectedPerPeriod = principal > 0 && rate > 0
        ? ((principal * (rate / 100.0) / periodsPerYear) * 100)
                  .roundToDouble() /
              100.0
        : 0.0;

    final depositAcc = liquidAccounts
        .where((a) => a.id == _certDepositAccountId)
        .toList();
    final sourceAcc = fundingSourceAccounts
        .where((a) => a.id == _certSourceAccountId)
        .toList();
    final isCrossFunding =
        _certFundingSource == 'from_account' &&
        sourceAcc.isNotEmpty &&
        sourceAcc.first.currency.toUpperCase() !=
            _selectedCurrency.toUpperCase();
    final fxRate =
        double.tryParse(_certExchangeRateController.text.trim()) ?? 1.0;
    final sourceDeduction = isCrossFunding
        ? ((principal * fxRate * 100).roundToDouble() / 100.0)
        : principal;

    final fmt = NumberFormat('#,##0.##', 'en_US');
    final dateFmt = isIOS
        ? DateFormat('d MMM yyyy', isAr ? 'ar' : 'en')
        : DateFormat('yyyy-MM-dd');
    final cardColor = isIOS
        ? resolveIosSystemColor(context, CupertinoColors.secondarySystemGroupedBackground)
        : (isDarkMode ? const Color(0xFF141418) : Colors.white);
    final cardBorderColor = isIOS
        ? Colors.transparent
        : (isDarkMode
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.05));
    final dividerColor = isIOS
        ? (isDarkMode
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.08))
        : (isDarkMode
              ? Colors.white.withValues(alpha: 0.08)
              : const Color(0xFFF1F3F5));
    final neutralIconBg = isDarkMode
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.05);
    final neutralIconColor = isDarkMode
        ? Colors.white
        : const Color(0xFF09090B);
    final mutedColor = isDarkMode ? Colors.grey[400]! : const Color(0xFF8E8E93);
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
    final freqIdx = freqValues.indexOf(_certFrequency).clamp(0, 4);

    Widget certRow({
      required IconData icon,
      Color? iconBg,
      Color? iconColor,
      required String label,
      required String value,
      VoidCallback? onTap,
    }) {
      if (isIOS) {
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
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: iconBg ?? neutralIconBg,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      icon,
                      size: 19,
                      color: iconColor ?? neutralIconColor,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.2,
                        color: isDarkMode ? Colors.white : Colors.black87,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: resolveIosSystemColor(
                        context,
                        CupertinoColors.tertiarySystemGroupedBackground,
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.2,
                        color: isDarkMode ? Colors.white : Colors.black87,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }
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
                    color:
                        iconBg ??
                        (isDarkMode
                            ? const Color(0xFF1E1E24)
                            : const Color(0xFFF2F2F7)),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    icon,
                    size: 17,
                    color:
                        iconColor ??
                        (isDarkMode ? Colors.white : const Color(0xFF111111)),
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
                          color: mutedColor,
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
                          color: isDarkMode ? Colors.white : Colors.black,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onTap != null) ...[
                  const SizedBox(width: 6),
                  Icon(appForwardIconOf(context), size: 15, color: _chevronColor(isDarkMode)),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Principal & Annual Yield Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: cardBorderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.l10n.principalAmount,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: mutedColor,
                ),
              ),
              const SizedBox(height: 8),
              _buildAdaptiveTextField(
                controller: _certPrincipalController,
                focusNode: _certPrincipalFocusNode,
                insetGroupedIosStyle: true,
                placeholder: '100,000',
                isIOS: isIOS,
                isDarkMode: isDarkMode,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: const [MoneyInputFormatter()],
                suffix: _buildSuffixPill(_selectedCurrency, isDarkMode),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 14),
              Text(
                context.l10n.annualYieldRate,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: mutedColor,
                ),
              ),
              const SizedBox(height: 8),
              _buildAdaptiveTextField(
                controller: _certRateController,
                focusNode: _certRateFocusNode,
                insetGroupedIosStyle: true,
                placeholder: '20',
                isIOS: isIOS,
                isDarkMode: isDarkMode,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                suffix: _buildSuffixPill('%', isDarkMode),
                onChanged: (_) => setState(() {}),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 2. Schedule & Auto-Add Card
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: cardBorderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Builder(
                builder: (anchorCtx) => certRow(
                  icon: isIOS
                      ? CupertinoIcons.calendar
                      : Icons.calendar_today_outlined,
                  label: context.l10n.startDate,
                  value: dateFmt.format(_certStartDate),
                  onTap: () async {
                    final picked = isIOS
                        ? await HomeTab.showFloatingDatePicker(
                            context: anchorCtx,
                            initialDate: _certStartDate,
                            isDarkMode: isDarkMode,
                            isAr: isAr,
                            themeColor: isDarkMode
                                ? Colors.white
                                : Colors.black,
                            minimumDate: DateTime(2015),
                            maximumDate: DateTime(2035),
                          )
                        : await showDatePicker(
                            context: anchorCtx,
                            initialDate: _certStartDate,
                            firstDate: DateTime(2015),
                            lastDate: DateTime(2035),
                          );
                    if (picked != null && mounted) {
                      setState(() => _certStartDate = picked);
                    }
                  },
                ),
              ),
              Divider(
                height: isIOS ? 0.5 : 1,
                thickness: isIOS ? 0.5 : null,
                color: dividerColor,
              ),
              Builder(
                builder: (anchorCtx) => certRow(
                  icon: isIOS
                      ? CupertinoIcons.calendar_badge_plus
                      : Icons.event_available_outlined,
                  iconBg: isIOS
                      ? neutralIconBg
                      : const Color(0xFF6366F1).withValues(alpha: 0.12),
                  iconColor: isIOS
                      ? neutralIconColor
                      : const Color(0xFF6366F1),
                  label: context.l10n.firstPayoutDate,
                  value: dateFmt.format(_computeCertFirstPayoutDate()),
                  onTap: () async {
                    final now = DateTime.now();
                    final todayOnly = DateTime(now.year, now.month, now.day);
                    final currentFirst = _computeCertFirstPayoutDate();
                    final safeInit = currentFirst.isBefore(todayOnly)
                        ? todayOnly
                        : currentFirst;
                    final picked = isIOS
                        ? await HomeTab.showFloatingDatePicker(
                            context: anchorCtx,
                            initialDate: safeInit,
                            isDarkMode: isDarkMode,
                            isAr: isAr,
                            themeColor: isDarkMode
                                ? Colors.white
                                : Colors.black,
                            minimumDate: todayOnly,
                            maximumDate: DateTime(2040),
                          )
                        : await showDatePicker(
                            context: anchorCtx,
                            initialDate: safeInit,
                            firstDate: todayOnly,
                            lastDate: DateTime(2040),
                          );
                    if (picked != null && mounted) {
                      setState(() => _certFirstPayoutDate = picked);
                    }
                  },
                ),
              ),
              Divider(
                height: isIOS ? 0.5 : 1,
                thickness: isIOS ? 0.5 : null,
                color: dividerColor,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.l10n.setAnEndDate,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: isDarkMode ? Colors.white : Colors.black,
                        ),
                      ),
                    ),
                    CupertinoSwitch(
                      key: const ValueKey('cert_end_date_switch'),
                      value: _certHasEndDate,
                      onChanged: (v) {
                        HapticFeedback.selectionClick();
                        setState(() => _certHasEndDate = v);
                      },
                    ),
                  ],
                ),
              ),
              if (_certHasEndDate) ...[
                Divider(
                  height: isIOS ? 0.5 : 1,
                  thickness: isIOS ? 0.5 : null,
                  color: dividerColor,
                ),
                Builder(
                  builder: (anchorCtx) => certRow(
                    icon: isIOS
                        ? CupertinoIcons.flag_fill
                        : Icons.flag_outlined,
                    iconBg: isIOS
                        ? neutralIconBg
                        : const Color(0xFFD97706).withValues(alpha: 0.12),
                    iconColor: isIOS
                        ? neutralIconColor
                        : const Color(0xFFD97706),
                    label: context.l10n.maturityEndDate,
                    value: dateFmt.format(_certMaturityDate),
                    onTap: () async {
                      final picked = isIOS
                          ? await HomeTab.showFloatingDatePicker(
                              context: anchorCtx,
                              initialDate:
                                  _certMaturityDate.isBefore(_certStartDate)
                                  ? _certStartDate
                                  : _certMaturityDate,
                              isDarkMode: isDarkMode,
                              isAr: isAr,
                              themeColor: isDarkMode
                                  ? Colors.white
                                  : Colors.black,
                              minimumDate: _certStartDate,
                              maximumDate: DateTime(2050),
                            )
                          : await showDatePicker(
                              context: anchorCtx,
                              initialDate:
                                  _certMaturityDate.isBefore(_certStartDate)
                                  ? _certStartDate
                                  : _certMaturityDate,
                              firstDate: _certStartDate,
                              lastDate: DateTime(2050),
                            );
                      if (picked != null && mounted) {
                        setState(() => _certMaturityDate = picked);
                      }
                    },
                  ),
                ),
              ],
              Divider(height: 1, color: dividerColor),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.payoutFrequency,
                      style: TextStyle(
                        fontSize: 12,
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
                          setState(() => _certFrequency = freqValues[idx]);
                        },
                        segments: freqLabels
                            .map((l) => GlassSegment(label: l))
                            .toList(),
                        height: 36,
                        useOwnLayer: true,
                        backgroundColor: isDarkMode
                            ? const Color(0xFF1E1E24)
                            : Colors.black.withValues(alpha: 0.06),
                        indicatorColor: isDarkMode
                            ? const Color(0xFF2C2C34)
                            : Colors.white,
                        selectedTextStyle: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: isDarkMode ? Colors.white : Colors.black,
                          fontFamily: isAr ? 'Cairo' : null,
                        ),
                        unselectedTextStyle: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: isDarkMode
                              ? Colors.white.withValues(alpha: 0.6)
                              : Colors.black.withValues(alpha: 0.55),
                          fontFamily: isAr ? 'Cairo' : null,
                        ),
                      )
                    else
                      SizedBox(
                        width: double.infinity,
                        child: CupertinoSlidingSegmentedControl<String>(
                          groupValue: _certFrequency,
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
                              setState(() => _certFrequency = v);
                            }
                          },
                        ),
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.l10n.autoAddIncomeOnSchedule,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: isDarkMode ? Colors.white : Colors.black,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            context.l10n.addsYieldToTheDeposit,
                            style: TextStyle(fontSize: 11.5, color: mutedColor),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    CupertinoSwitch(
                      key: const ValueKey('cert_auto_add_switch'),
                      value: _certAutoAddIncome,
                      onChanged: (v) {
                        HapticFeedback.selectionClick();
                        setState(() => _certAutoAddIncome = v);
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 3. Deposit Account (Standalone Prominent Card)
        Row(
          children: [
            Expanded(
              child: Text(
                context.l10n.depositAccountForPayouts,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: _fieldLabelColor(isDarkMode),
                ),
              ),
            ),
            if (depositAcc.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isIOS
                      ? neutralIconBg
                      : const Color(0xFF16A34A).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  context.l10n.required,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isIOS
                        ? mutedColor
                        : (isDarkMode
                              ? const Color(0xFF4ADE80)
                              : const Color(0xFF16A34A)),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Material(
          color: cardColor,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: liquidAccounts.isEmpty
                ? null
                : () async {
                    HapticFeedback.selectionClick();
                    final result =
                        await CreditCardDetailsModal.showAccountPickerSheet(
                          hostContext: context,
                          wallets: liquidAccounts,
                          selectedAccountId: int.tryParse(
                            _certDepositAccountId ?? '',
                          ),
                          isAr: isAr,
                          title: context.l10n.depositAccount,
                        );
                    if (result != null && result.picked && mounted) {
                      setState(() {
                        _certDepositAccountId = result.account?.id;
                        _certValidationError = null;
                      });
                    }
                  },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: isIOS
                    ? (MediaQuery.highContrastOf(context)
                          ? Border.all(
                              color: resolveIosSystemColor(
                                context,
                                CupertinoColors.separator,
                              ),
                              width: 0.8,
                            )
                          : null)
                    : Border.all(
                        color: depositAcc.isEmpty
                            ? const Color(0xFF16A34A).withValues(alpha: 0.55)
                            : cardBorderColor,
                        width: depositAcc.isEmpty ? 1.4 : 1.0,
                      ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: isIOS
                          ? neutralIconBg
                          : const Color(0xFF16A34A).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      depositAcc.isNotEmpty
                          ? depositAcc.first.icon
                          : (isIOS
                                ? CupertinoIcons.building_2_fill
                                : Icons.account_balance_wallet_outlined),
                      size: 20,
                      color: isIOS
                          ? neutralIconColor
                          : (isDarkMode
                                ? const Color(0xFF4ADE80)
                                : const Color(0xFF16A34A)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          depositAcc.isNotEmpty
                              ? depositAcc.first.name
                              : (liquidAccounts.isEmpty
                                    ? (context.l10n.addALiquidAccountFirst)
                                    : (context.l10n.choosePayoutAccount)),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: depositAcc.isNotEmpty || isIOS
                                ? (isDarkMode ? Colors.white : Colors.black)
                                : (isDarkMode
                                      ? const Color(0xFF4ADE80)
                                      : const Color(0xFF16A34A)),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          depositAcc.isNotEmpty
                              ? '${fmt.format(depositAcc.first.balance)} ${depositAcc.first.currency}'
                              : (context.l10n.wherePeriodicPayoutsWillBe),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: mutedColor),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    appForwardIconOf(context),
                    size: 16,
                    color: depositAcc.isEmpty && !isIOS
                        ? (isDarkMode
                              ? const Color(0xFF4ADE80)
                              : const Color(0xFF16A34A))
                        : mutedColor,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 4. Funding Source Card
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: cardBorderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.whereDidThePrincipalCome,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: mutedColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (isIOS)
                      GlassSegmentedControl(
                        selectedIndex: _certFundingSource == 'already_in_bank'
                            ? 0
                            : 1,
                        onSegmentSelected: (idx) {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _certFundingSource = idx == 0
                                ? 'already_in_bank'
                                : 'from_account';
                          });
                          if (idx == 1) _refreshCertFxRate();
                        },
                        segments: [
                          GlassSegment(label: context.l10n.alreadyInBank),
                          GlassSegment(label: context.l10n.fromMyAccount),
                        ],
                        height: 38,
                        useOwnLayer: true,
                        backgroundColor: isDarkMode
                            ? const Color(0xFF1E1E24)
                            : Colors.black.withValues(alpha: 0.06),
                        indicatorColor: isDarkMode
                            ? const Color(0xFF2C2C34)
                            : Colors.white,
                        selectedTextStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isDarkMode ? Colors.white : Colors.black,
                          fontFamily: isAr ? 'Cairo' : null,
                        ),
                        unselectedTextStyle: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: isDarkMode
                              ? Colors.white.withValues(alpha: 0.6)
                              : Colors.black.withValues(alpha: 0.55),
                          fontFamily: isAr ? 'Cairo' : null,
                        ),
                      )
                    else
                      SizedBox(
                        width: double.infinity,
                        child: CupertinoSlidingSegmentedControl<String>(
                          groupValue: _certFundingSource,
                          children: {
                            'already_in_bank': Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Text(
                                context.l10n.alreadyInBank,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            'from_account': Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Text(
                                context.l10n.fromMyAccount,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          },
                          onValueChanged: (v) {
                            if (v == null) return;
                            setState(() => _certFundingSource = v);
                            if (v == 'from_account') _refreshCertFxRate();
                          },
                        ),
                      ),
                    if (_certFundingSource == 'already_in_bank') ...[
                      const SizedBox(height: 8),
                      Text(
                        context.l10n.noWalletWillBeDeducted,
                        style: TextStyle(fontSize: 11.5, color: mutedColor),
                      ),
                    ],
                  ],
                ),
              ),
              if (_certFundingSource == 'from_account') ...[
                Divider(height: 1, color: dividerColor),
                certRow(
                  icon: isIOS
                      ? CupertinoIcons.arrow_right_arrow_left
                      : Icons.swap_horiz_rounded,
                  label: context.l10n.sourceAccount,
                  value: sourceAcc.isNotEmpty
                      ? '${sourceAcc.first.name} · ${fmt.format(sourceAcc.first.balance)} ${sourceAcc.first.currency}'
                      : (context.l10n.selectSourceAccount),
                  onTap: fundingSourceAccounts.isEmpty
                      ? null
                      : () async {
                          final result =
                              await CreditCardDetailsModal.showAccountPickerSheet(
                                hostContext: context,
                                wallets: fundingSourceAccounts,
                                selectedAccountId: int.tryParse(
                                  _certSourceAccountId ?? '',
                                ),
                                isAr: isAr,
                                title: context.l10n.sourceAccount,
                              );
                          if (result != null &&
                              result.picked &&
                              result.account != null &&
                              mounted) {
                            setState(
                              () => _certSourceAccountId = result.account!.id,
                            );
                            _refreshCertFxRate();
                          }
                        },
                ),
                if (isCrossFunding) ...[
                  Divider(height: 1, color: dividerColor),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: AppAdaptiveTextField(
                      key: const ValueKey('cert_fx_rate_field'),
                      controller: _certExchangeRateController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: isAr
                            ? 'سعر الصرف (1 $_selectedCurrency → ${sourceAcc.first.currency})'
                            : 'Exchange rate (1 $_selectedCurrency → ${sourceAcc.first.currency})',
                        helperText: _certFxFailed
                            ? (context.l10n.couldNotFetchRateAutomatically)
                            : null,
                        suffix: _certFxLoading
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : null,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),

        // Validation error banner
        if (_certValidationError != null) ...[
          const SizedBox(height: 12),
          Container(
            key: const ValueKey('cert_validation_error_banner'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFEF4444).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFEF4444)),
            ),
            child: Text(
              _certValidationError!,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFFEF4444),
              ),
            ),
          ),
        ],

        // Live Preview Card before save
        if (principal > 0 && rate > 0) ...[
          const SizedBox(height: 16),
          Container(
            key: const ValueKey('cert_create_preview_card'),
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(
                0xFF10B981,
              ).withValues(alpha: isDarkMode ? 0.14 : 0.10),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(
                  0xFF10B981,
                ).withValues(alpha: isDarkMode ? 0.35 : 0.30),
              ),
            ),
            child: DefaultTextStyle(
              style: TextStyle(
                fontSize: 12.5,
                height: 1.45,
                fontWeight: FontWeight.w500,
                color: isDarkMode
                    ? const Color(0xFFE4E4E7)
                    : const Color(0xFF1F2937),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.certificatePreview,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: isDarkMode
                          ? const Color(0xFF4ADE80)
                          : const Color(0xFF16A34A),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${context.l10n.principal}: ${fmt.format(principal)} $_selectedCurrency',
                  ),
                  Text(
                    '${context.l10n.expectedPayout}: ${fmt.format(expectedPerPeriod)} $_selectedCurrency',
                  ),
                  Text(
                    '${context.l10n.firstExpectedPayout}: ${dateFmt.format(_computeCertFirstPayoutDate())}',
                  ),
                  if (_certHasEndDate)
                    Text(
                      '${context.l10n.maturityDate}: ${dateFmt.format(_certMaturityDate)}',
                    ),
                  if (depositAcc.isNotEmpty)
                    Text(
                      '${context.l10n.depositAccount2}: ${depositAcc.first.name} (${depositAcc.first.currency})',
                    ),
                  if (_certFundingSource == 'from_account' &&
                      sourceAcc.isNotEmpty)
                    Text(
                      '${context.l10n.capitalTransfer}: ${fmt.format(sourceDeduction)} ${sourceAcc.first.currency} (${context.l10n.netWorthImpact0})',
                    )
                  else
                    Text(
                      '${context.l10n.netWorthImpact}: +${fmt.format(principal)} $_selectedCurrency',
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCreditCardDefaultPaymentAccountSection(
    bool isDarkMode,
    bool isAr,
  ) {
    final isIOS = Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    final liquidAccounts =
        _availableFinancialAccounts
            .where((a) => a.isLiquidPaymentAccount)
            .toList()
          ..sort((a, b) {
            final aSame =
                a.currency.toUpperCase() == _selectedCurrency.toUpperCase();
            final bSame =
                b.currency.toUpperCase() == _selectedCurrency.toUpperCase();
            if (aSame != bSame) return aSame ? -1 : 1;
            return a.name.toLowerCase().compareTo(b.name.toLowerCase());
          });

    AccountItem? selectedAccount;
    if (_defaultPaymentAccountId != null) {
      for (final a in liquidAccounts) {
        if (a.id == _defaultPaymentAccountId) {
          selectedAccount = a;
          break;
        }
      }
    }
    final isCrossCurrency =
        selectedAccount != null &&
        selectedAccount.currency.toUpperCase() !=
            _selectedCurrency.toUpperCase();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                context.l10n.whichAccountDoYouUsually,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: _fieldLabelColor(isDarkMode),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              context.l10n.optional,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: isDarkMode
                    ? const Color(0xFF71717A)
                    : const Color(0xFFA1A1AA),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Material(
          color: isIOS
              ? resolveIosSystemColor(context, CupertinoColors.secondarySystemGroupedBackground)
              : (isDarkMode ? const Color(0xFF141418) : Colors.white),
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            key: const ValueKey('cc_default_payment_picker_btn'),
            borderRadius: BorderRadius.circular(16),
            onTap: liquidAccounts.isEmpty
                ? null
                : () async {
                    HapticFeedback.selectionClick();
                    final result =
                        await CreditCardDetailsModal.showAccountPickerSheet(
                          hostContext: context,
                          wallets: liquidAccounts,
                          selectedAccountId: int.tryParse(
                            _defaultPaymentAccountId ?? '',
                          ),
                          isAr: isAr,
                          title: context.l10n.defaultPaymentAccount,
                          subtitle: context.l10n.whichAccountDoYouUsually,
                          includeNoneOption: true,
                        );
                    if (result != null && result.picked && mounted) {
                      setState(
                        () => _defaultPaymentAccountId = result.account?.id,
                      );
                    }
                  },
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: 14,
                vertical: isIOS ? 9 : 12,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: isIOS ? null : Border.all(
                  color: isDarkMode
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.black.withValues(alpha: 0.06),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: isIOS
                          ? resolveIosSystemColor(context, CupertinoColors.tertiarySystemGroupedBackground)
                          : (isDarkMode
                                ? const Color(0xFF2C2C2E)
                                : const Color(0xFFF2F2F7)),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      selectedAccount?.icon ??
                          (Platform.isIOS
                              ? CupertinoIcons.building_2_fill
                              : Icons.account_balance_wallet_outlined),
                      size: 19,
                      color: isDarkMode ? Colors.white : Colors.black,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          selectedAccount != null
                              ? selectedAccount.name
                              : (context.l10n.skipForNow2),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: isDarkMode ? Colors.white : Colors.black,
                          ),
                        ),
                        if (selectedAccount != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            '${NumberFormat('#,##0.##', 'en_US').format(selectedAccount.balance)} ${selectedAccount.currency}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: isDarkMode
                                  ? Colors.grey[400]
                                  : const Color(0xFF8E8E93),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    appForwardIconOf(context),
                    size: 16,
                    color: isDarkMode
                        ? Colors.grey[400]
                        : const Color(0xFF8E8E93),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        if (liquidAccounts.isEmpty)
          _buildFieldHelpText(context.l10n.noCashBankOrE, isDarkMode)
        else if (isCrossCurrency)
          _buildFieldHelpText(
            isAr
                ? 'الحساب المختار بعملة مختلفة (${selectedAccount.currency}). سيتم عرض معاينة التحويل وقت السداد ولن يتم خصم أي مبلغ الآن.'
                : 'Selected account uses ${selectedAccount.currency}. Conversion preview will be shown when paying; nothing is deducted now.',
            isDarkMode,
          )
        else
          _buildFieldHelpText(
            context.l10n.selectingAnAccountOnlyPre,
            isDarkMode,
          ),
      ],
    );
  }

  Widget _buildPreciousMetalsSection(
    bool isDarkMode,
    bool isAr,
    bool isIOS,
    AccountTypeDefinition type,
  ) {
    final isGold = type.id == 'gold';
    final karats = isGold
        ? ['18', '21', '22', '24']
        : ['800', '900', '925', '999'];
    if (!karats.contains(_selectedMetalKarat)) {
      _selectedMetalKarat = isGold ? '21' : '925';
    }

    final todayPrice = _getTodayMetalPrice(
      type.id,
      _selectedMetalKarat,
      _selectedCurrency,
    );
    final weight =
        double.tryParse(
          _metalWeightController.text.trim().replaceAll(',', ''),
        ) ??
        0.0;
    _syncDefaultMetalPurchasePrice(todayPrice, weight);
    final purchasePrice = double.tryParse(
      _metalPurchasePriceController.text.trim().replaceAll(',', ''),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. الوزن بالجرام (Weight in Grams)
        Text(
          context.l10n.weightInGrams,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: _fieldLabelColor(isDarkMode),
          ),
        ),
        const SizedBox(height: 8),
        _buildAdaptiveTextField(
          controller: _metalWeightController,
          focusNode: _metalWeightFocusNode,
          placeholder: context.l10n.eG50,
          isIOS: isIOS,
          isDarkMode: isDarkMode,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.next,
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w900,
            color: isDarkMode ? Colors.white : Colors.black,
          ),
          suffix: _buildSuffixPill(context.l10n.g2, isDarkMode),
          onChanged: (_) => setState(() {
            if (!_metalPurchasePriceWasEdited) {
              _syncDefaultMetalPurchasePrice(
                todayPrice,
                double.tryParse(
                      _metalWeightController.text.trim().replaceAll(',', ''),
                    ) ??
                    0,
              );
            }
          }),
        ),
        _buildFieldHelpText(context.l10n.enterTotalWeightInGramsTo, isDarkMode),
        const SizedBox(height: 18),

        // 2. العيار (Karat Tabs)
        _buildKaratSegmentedTabs(isDarkMode, isAr, isGold, karats),
        const SizedBox(height: 18),

        // 3. سعر الشراء للجرام (Purchase Price per Gram - Optional)
        Row(
          children: [
            Text(
              context.l10n.totalPurchasePrice,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: _fieldLabelColor(isDarkMode),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              context.l10n.optional,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: isDarkMode
                    ? const Color(0xFF71717A)
                    : const Color(0xFFA1A1AA),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _buildAdaptiveTextField(
          controller: _metalPurchasePriceController,
          focusNode: _metalPurchasePriceFocusNode,
          placeholder: _metalPurchaseIsInPast
              ? (context.l10n.enterWhatYouPaidOnThat)
              : (context.l10n.totalForEnteredWeight),
          isIOS: isIOS,
          isDarkMode: isDarkMode,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: const [MoneyInputFormatter()],
          textInputAction: TextInputAction.done,
          suffix: _buildSuffixPill(_selectedCurrency, isDarkMode),
          onChanged: (_) {
            _metalPurchasePriceWasEdited = true;
            setState(() {});
          },
        ),
        _buildFieldHelpText(
          context.l10n.totalPaidForTheEnteredWeight,
          isDarkMode,
        ),
        const SizedBox(height: 18),

        // 4. تاريخ الشراء (Purchase Date Card)
        _buildPurchaseDateCard(isDarkMode, isAr),
        const SizedBox(height: 18),

        // Show the result before the optional account settings.
        _buildMetalEstimatedValueCard(
          isDarkMode,
          isAr,
          weight,
          todayPrice,
          weight > 0 && purchasePrice != null ? purchasePrice / weight : null,
        ),
        const SizedBox(height: 20),
        Text(
          context.l10n.accountSettings,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: isDarkMode ? Colors.white : const Color(0xFF27272A),
          ),
        ),
        const SizedBox(height: 10),
        _buildAutoUpdatePriceTile(isDarkMode, isAr),
        const SizedBox(height: 10),
        _buildMetalFundingSourceSelector(isDarkMode, isAr),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _buildAssetFundingPreviewCard(bool isDarkMode, bool isAr) {
    if (_initialFinancialAccountId == null) return const SizedBox.shrink();
    final wallet = _availableFinancialAccounts
        .where((a) => a.id == _initialFinancialAccountId)
        .firstOrNull;
    if (wallet == null) return const SizedBox.shrink();

    final fromCurr = _selectedCurrency.trim().toUpperCase();
    final toCurr = wallet.currency.trim().toUpperCase();
    final bool needsFx = fromCurr != toCurr;
    final paid = double.tryParse(
      _assetPurchasePriceController.text.trim().replaceAll(',', ''),
    );
    final bool hasPaid = paid != null && paid > 0;
    final positiveGreen = isDarkMode
        ? const Color(0xFF10B981)
        : const Color(0xFF059669);
    final muted = isDarkMode
        ? const Color(0xFF9CA3AF)
        : const Color(0xFF6B7280);

    if (_isLoadingAssetFx) {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: isDarkMode
                ? const Color(0xFF141418)
                : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isDarkMode ? Colors.white10 : const Color(0xFFE4E4E7),
            ),
          ),
          child: Row(
            children: [
              const SizedBox(
                width: 14,
                height: 14,
                child: CupertinoActivityIndicator(radius: 7),
              ),
              const SizedBox(width: 8),
              Text(
                context.l10n.fetchingExchangeRate,
                style: TextStyle(fontSize: 12, color: muted),
              ),
            ],
          ),
        ),
      );
    }

    if (needsFx &&
        (_assetFxFailed || _assetFxRate == null || _assetFxRate! <= 0)) {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: const Color(0xFFEF4444).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: const Color(0xFFEF4444).withValues(alpha: 0.35),
            ),
          ),
          child: Text(
            context.l10n.exchangeRateUnavailableForConversion(fromCurr, toCurr),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFFEF4444),
            ),
          ),
        ),
      );
    }

    if (!hasPaid) return const SizedBox.shrink();

    final rate = needsFx ? _assetFxRate! : 1.0;
    final deduct = double.parse((paid * rate).toStringAsFixed(2));
    final fmt = NumberFormat('#,##0.##', 'en_US');
    final walletSym = getCurrencySymbol(wallet.currency, isAr: isAr);
    final formattedDeduct = isAr
        ? '${fmt.format(deduct)} $walletSym'
        : '$walletSym ${fmt.format(deduct)}';

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: positiveGreen.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: positiveGreen.withValues(alpha: 0.28)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.l10n.willDeductAmountFromWallet(
                formattedDeduct,
                wallet.name,
              ),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: positiveGreen,
              ),
            ),
            if (needsFx) ...[
              const SizedBox(height: 4),
              Text(
                '1 $fromCurr = ${rate.toStringAsFixed(4).replaceFirst(RegExp(r'\.?0+$'), '')} $toCurr',
                style: TextStyle(fontSize: 11.5, color: muted),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMetalFundingSourceSelector(bool isDarkMode, bool isAr) {
    final isIOS = Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    final cardBgColor = isIOS
        ? resolveIosSystemColor(context, CupertinoColors.secondarySystemGroupedBackground)
        : (isDarkMode ? const Color(0xFF141418) : Colors.white);
    final borderColor = isDarkMode
        ? Colors.white.withValues(alpha: 0.10)
        : const Color(0xFFE4E4E7);

    final selectedAcc = _availableFinancialAccounts.firstWhere(
      (a) => a.id == _initialFinancialAccountId,
      orElse: () => const AccountItem(
        id: '',
        name: '',
        type: '',
        balance: 0,
        icon: Icons.money_off,
      ),
    );
    final hasSelected = selectedAcc.id.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              context.l10n.paidFrom,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: _fieldLabelColor(isDarkMode),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              context.l10n.optional,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: isDarkMode
                    ? const Color(0xFF71717A)
                    : const Color(0xFFA1A1AA),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _pickInitialFundingAccount(isDarkMode, isAr),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: 14,
                vertical: isIOS ? 9 : 12,
              ),
              decoration: BoxDecoration(
                color: cardBgColor,
                borderRadius: BorderRadius.circular(16),
                border: isIOS ? null : Border.all(color: borderColor, width: 1.0),
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: isIOS
                          ? resolveIosSystemColor(context, CupertinoColors.tertiarySystemGroupedBackground)
                          : (isDarkMode ? Colors.white : Colors.black)
                              .withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      hasSelected ? selectedAcc.icon : Icons.money_off_rounded,
                      size: 18,
                      color: isDarkMode ? Colors.white : Colors.black,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          hasSelected
                              ? selectedAcc.name
                              : (context.l10n.notFromAnAccountDefault),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: isDarkMode ? Colors.white : Colors.black,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          hasSelected
                              ? (context.l10n.purchaseCostWillBeDeductedFrom)
                              : (context
                                    .l10n
                                    .quantityAddedWithoutChangingAnyCash),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: isDarkMode
                                ? const Color(0xFF71717A)
                                : const Color(0xFFA1A1AA),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    appForwardIconOf(context),
                    size: 13,
                    color: isDarkMode
                        ? const Color(0xFF71717A)
                        : const Color(0xFFA1A1AA),
                  ),
                ],
              ),
            ),
          ),
        ),
        _buildFieldHelpText(
          context.l10n.defaultIsExternalPurchaseNotTouching,
          isDarkMode,
        ),
      ],
    );
  }

  Future<void> _pickInitialFundingAccount(
    bool isDarkMode,
    bool isAr, {
    bool forOpening = false,
  }) async {
    HapticFeedback.selectionClick();
    final isIOS = Platform.isIOS;
    Widget buildSheet(BuildContext ctx) {
      final textColor = isDarkMode ? Colors.white : const Color(0xFF17181C);
      final mutedColor = isDarkMode
          ? const Color(0xFF9A9AA2)
          : const Color(0xFF777981);
      final sheetColor = isDarkMode ? const Color(0xFF16161A) : Colors.white;
      final accounts = forOpening
          ? _availableFinancialAccounts
                .where(
                  (a) =>
                      a.currency.toUpperCase() ==
                      _selectedCurrency.toUpperCase(),
                )
                .toList()
          : _availableFinancialAccounts;
      final sheetHeight = (185.0 + accounts.length * 70.0).clamp(
        255.0,
        MediaQuery.sizeOf(ctx).height * 0.72,
      );

      Widget option({
        required String title,
        required String subtitle,
        required IconData icon,
        required bool selected,
        required String id,
      }) => InkWell(
        onTap: () => Navigator.pop(ctx, id),
        splashFactory: NoSplash.splashFactory,
        overlayColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) {
            return isDarkMode
                ? Colors.white.withValues(alpha: 0.07)
                : Colors.black.withValues(alpha: 0.045);
          }
          return Colors.transparent;
        }),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: isIOS ? 14 : 12,
            vertical: isIOS ? 10 : 12,
          ),
          child: Row(
            children: [
              Container(
                width: isIOS ? 44 : 40,
                height: isIOS ? 44 : 40,
                decoration: BoxDecoration(
                  color: isIOS
                      ? (isDarkMode
                            ? const Color(0xFF34343A)
                            : const Color(0xFFE3E3E8))
                      : (isDarkMode
                            ? Colors.white.withValues(alpha: 0.09)
                            : const Color(0xFFF1F3F4)),
                  borderRadius: BorderRadius.circular(isIOS ? 13 : 10),
                ),
                child: Icon(icon, size: isIOS ? 24 : 20, color: textColor),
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
                        color: textColor,
                        fontSize: isIOS ? 15.5 : 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: mutedColor, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Container(
                width: 23,
                height: 23,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? textColor : Colors.transparent,
                  border: Border.all(
                    color: selected
                        ? textColor
                        : mutedColor.withValues(alpha: 0.35),
                    width: 1.6,
                  ),
                ),
                child: selected
                    ? Icon(
                        Icons.check_rounded,
                        size: 17,
                        color: isDarkMode
                            ? const Color(0xFF1C1C1E)
                            : Colors.white,
                      )
                    : null,
              ),
            ],
          ),
        ),
      );

      final sheet = Column(
        children: [
          if (!isIOS) ...[
            const SizedBox(height: 10),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: mutedColor.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ],
          Padding(
            padding: EdgeInsets.fromLTRB(
              isIOS ? 22 : 20,
              16,
              isIOS ? 22 : 20,
              isIOS ? 14 : 15,
            ),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    forOpening
                        ? (context.l10n.startingBalanceSource)
                        : context.l10n.paidFrom,
                    style: TextStyle(
                      color: textColor,
                      fontSize: isIOS ? 23 : 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    forOpening
                        ? (context.l10n.chooseAnExistingAccountIf)
                        : context.l10n.chooseTheAccountYouPaidFrom,
                    style: TextStyle(
                      color: mutedColor,
                      fontSize: isIOS ? 14 : 12,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView(
              controller: isIOS
                  ? ScrollControllerProvider.of(ctx)?.controller
                  : null,
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                if (isIOS) ...[
                  if (accounts.isNotEmpty)
                    Container(
                      decoration: BoxDecoration(
                        color: isDarkMode
                            ? const Color(0xFF1D1D20)
                            : const Color(0xFFF5F5F6),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        children: [
                          for (var i = 0; i < accounts.length; i++) ...[
                            if (i > 0)
                              Divider(
                                height: 1,
                                indent: isAr ? 14 : 64,
                                endIndent: isAr ? 64 : 14,
                                color: mutedColor.withValues(alpha: 0.14),
                              ),
                            option(
                              title: accounts[i].name,
                              subtitle: accounts[i].currency,
                              icon: accounts[i].icon,
                              selected:
                                  _initialFinancialAccountId == accounts[i].id,
                              id: accounts[i].id,
                            ),
                          ],
                        ],
                      ),
                    ),
                  if (accounts.isNotEmpty) ...[const SizedBox(height: 12)],
                  Container(
                    decoration: BoxDecoration(
                      color: isDarkMode
                          ? const Color(0xFF1D1D20)
                          : const Color(0xFFF5F5F6),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: option(
                      title: forOpening
                          ? (context.l10n.outsideYourAccounts)
                          : context.l10n.notFromAnAccount,
                      subtitle: forOpening
                          ? (context.l10n.noDeductionFromAnotherAccount)
                          : context.l10n.aGiftOrGoldYouAlready,
                      icon: Icons.card_giftcard_rounded,
                      selected: _initialFinancialAccountId == null,
                      id: '',
                    ),
                  ),
                ] else if (accounts.isNotEmpty)
                  Container(
                    decoration: BoxDecoration(
                      color: isIOS
                          ? (isDarkMode
                                ? const Color(0xFF1C1C1F)
                                : const Color(0xFFF7F7F8))
                          : (isDarkMode
                                ? const Color(0xFF29292D)
                                : Colors.white),
                      borderRadius: BorderRadius.circular(isIOS ? 21 : 16),
                      border: Border.all(
                        color: mutedColor.withValues(
                          alpha: isIOS ? 0.22 : 0.15,
                        ),
                      ),
                    ),
                    child: Column(
                      children: [
                        for (var i = 0; i < accounts.length; i++) ...[
                          if (i > 0)
                            Divider(
                              height: 1,
                              indent: isAr ? 16 : 76,
                              endIndent: isAr ? 76 : 16,
                              color: mutedColor.withValues(alpha: 0.16),
                            ),
                          option(
                            title: accounts[i].name,
                            subtitle: accounts[i].currency,
                            icon: accounts[i].icon,
                            selected:
                                _initialFinancialAccountId == accounts[i].id,
                            id: accounts[i].id,
                          ),
                        ],
                      ],
                    ),
                  ),
                if (!isIOS) const SizedBox(height: 16),
                if (!isIOS)
                  Container(
                    decoration: BoxDecoration(
                      color: isIOS
                          ? (isDarkMode
                                ? const Color(0xFF1C1C1F)
                                : const Color(0xFFF7F7F8))
                          : (isDarkMode
                                ? const Color(0xFF29292D)
                                : Colors.white),
                      borderRadius: BorderRadius.circular(isIOS ? 21 : 16),
                      border: Border.all(
                        color: mutedColor.withValues(
                          alpha: isIOS ? 0.22 : 0.15,
                        ),
                      ),
                    ),
                    child: option(
                      title: forOpening
                          ? (context.l10n.outsideYourAccounts)
                          : context.l10n.notFromAnAccount,
                      subtitle: forOpening
                          ? (context.l10n.noDeductionFromAnotherAccount)
                          : context.l10n.aGiftOrGoldYouAlready,
                      icon: Icons.card_giftcard_rounded,
                      selected: _initialFinancialAccountId == null,
                      id: '',
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(height: MediaQuery.paddingOf(ctx).bottom + 8),
        ],
      );
      return isIOS
          ? Material(color: sheetColor, child: sheet)
          : SizedBox(height: sheetHeight, child: sheet);
    }

    final selectedId = isIOS
        ? await GlassModalSheet.present<String>(
            context: context,
            halfSize: 0.69,
            fullSize: 0.87,
            initialState: GlassSheetState.half,
            platformViewBackdrop: false,
            settings: LiquidGlassSettings(
              thickness: 0,
              blur: 0,
              glassColor: isDarkMode ? const Color(0xFF16161A) : Colors.white,
              chromaticAberration: 0,
              lightIntensity: 0,
              ambientStrength: 0,
              fresnelStrength: 0,
              refractiveIndex: 1,
              glowIntensity: 0,
              shadowElevation: 0,
            ),
            builder: buildSheet,
          )
        : await showModalBottomSheet<String>(
            context: context,
            isScrollControlled: true,
            backgroundColor: isDarkMode
                ? const Color(0xFF1C1C1E)
                : const Color(0xFFF7F7F8),
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            clipBehavior: Clip.antiAlias,
            builder: buildSheet,
          );
    if (selectedId != null && mounted) {
      setState(
        () =>
            _initialFinancialAccountId = selectedId.isEmpty ? null : selectedId,
      );
      if (!forOpening) _syncAssetFundingFxRate();
    }
  }

  Widget _buildKaratSegmentedTabs(
    bool isDarkMode,
    bool isAr,
    bool isGold,
    List<String> karats,
  ) {
    final isIOS = Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    final activeBg = isDarkMode ? Colors.white : Colors.black;
    final activeFg = isDarkMode ? Colors.black : Colors.white;
    final inactiveBg = isIOS
        ? resolveIosSystemColor(context, CupertinoColors.secondarySystemGroupedBackground)
        : (isDarkMode ? const Color(0xFF141418) : Colors.white);
    final inactiveBorder = isDarkMode
        ? Colors.white.withValues(alpha: 0.10)
        : const Color(0xFFE4E4E7);
    final inactiveFg = isDarkMode
        ? const Color(0xFFA1A1AA)
        : const Color(0xFF52525B);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              context.l10n.karatPurity2,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: _fieldLabelColor(isDarkMode),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: (isDarkMode ? Colors.white : Colors.black).withValues(
                  alpha: 0.08,
                ),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                isGold
                    ? context.l10n.karatLabel(_selectedMetalKarat)
                    : context.l10n.silverKaratLabel(_selectedMetalKarat),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: isDarkMode ? Colors.white : Colors.black,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: karats.map((k) {
            final isSelected = _selectedMetalKarat == k;
            String subtitle = '';
            if (isGold) {
              subtitle = context.l10n.k;
            } else {
              if (k == '999') {
                subtitle = context.l10n.pure;
              } else if (k == '925') {
                subtitle = context.l10n.sterling;
              } else if (k == '900') {
                subtitle = context.l10n.coins;
              } else {
                subtitle = context.l10n.common;
              }
            }

            return Expanded(
              child: Padding(
                padding: EdgeInsetsDirectional.only(
                  end: k != karats.last ? 8 : 0,
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _selectedMetalKarat = k;
                        if (!_metalPurchaseIsInPast) {
                          _metalPurchasePriceWasEdited = false;
                        }
                      });
                      _loadHistoricalMetalPrice();
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: isSelected ? activeBg : inactiveBg,
                        borderRadius: BorderRadius.circular(12),
                        border: isIOS ? null : Border.all(
                          color: isSelected ? activeBg : inactiveBorder,
                          width: isSelected ? 1.4 : 1.0,
                        ),
                        boxShadow: isIOS ? null : isSelected
                            ? [
                                BoxShadow(
                                  color: Colors.black.withValues(
                                    alpha: isDarkMode ? 0.35 : 0.12,
                                  ),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ]
                            : null,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            k,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: isSelected
                                  ? activeFg
                                  : (isDarkMode ? Colors.white : Colors.black),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: isSelected
                                  ? activeFg.withValues(alpha: 0.85)
                                  : inactiveFg,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildPurchaseDateCard(bool isDarkMode, bool isAr) {
    final isIOS = Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    final cardBgColor = isDarkMode ? const Color(0xFF141418) : Colors.white;
    final borderColor = isDarkMode
        ? Colors.white.withValues(alpha: 0.10)
        : const Color(0xFFE4E4E7);

    if (isIOS) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.purchaseDate,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: isDarkMode ? Colors.white : const Color(0xFF27272A),
            ),
          ),
          const SizedBox(height: 9),
          Material(
            color: Colors.transparent,
            child: InkWell(
              key: _metalPurchaseDateButtonKey,
              onTap: () => _selectPurchaseDate(context, isDarkMode, isAr),
              borderRadius: BorderRadius.circular(22),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: resolveIosSystemColor(
                    context,
                    CupertinoColors.secondarySystemGroupedBackground,
                  ),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      CupertinoIcons.calendar,
                      size: 16,
                      color: isDarkMode
                          ? Colors.white
                          : const Color(0xFF27272A),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _metalPurchaseDate != null
                          ? _formatMetalDate(_metalPurchaseDate!, isAr)
                          : (context.l10n.today),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: isDarkMode
                            ? Colors.white
                            : const Color(0xFF17181C),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              context.l10n.purchaseDate2,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: _fieldLabelColor(isDarkMode),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              context.l10n.optional,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: isDarkMode
                    ? const Color(0xFF71717A)
                    : const Color(0xFFA1A1AA),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _selectPurchaseDate(context, isDarkMode, isAr),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: 14,
                vertical: isIOS ? 9 : 12,
              ),
              decoration: BoxDecoration(
                color: cardBgColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor, width: 1.0),
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: (isDarkMode ? Colors.white : Colors.black)
                          .withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.calendar_today_rounded,
                      size: 18,
                      color: isDarkMode ? Colors.white : Colors.black,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _metalPurchaseDate != null
                              ? _formatMetalDate(_metalPurchaseDate!, isAr)
                              : (context.l10n.tapToSelectPurchaseDate),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: _metalPurchaseDate != null
                                ? FontWeight.w800
                                : FontWeight.w500,
                            color: _metalPurchaseDate != null
                                ? (isDarkMode
                                      ? Colors.white
                                      : const Color(0xFF09090B))
                                : (isDarkMode
                                      ? const Color(0xFF71717A)
                                      : const Color(0xFFA1A1AA)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_metalPurchaseDate != null)
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        setState(() => _metalPurchaseDate = null);
                        _loadHistoricalMetalPrice();
                      },
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: (isDarkMode ? Colors.white : Colors.black)
                              .withValues(alpha: 0.10),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          size: 14,
                          color: _secondaryTextColor(isDarkMode),
                        ),
                      ),
                    )
                  else
                    Icon(
                      appForwardIconOf(context),
                      size: 13,
                      color: isDarkMode
                          ? const Color(0xFF71717A)
                          : const Color(0xFFA1A1AA),
                    ),
                ],
              ),
            ),
          ),
        ),
        _buildFieldHelpText(
          context.l10n.yourPurchaseDateWillBeMarked,
          isDarkMode,
        ),
      ],
    );
  }

  Widget _buildAutoUpdatePriceTile(bool isDarkMode, bool isAr) {
    final isIOS = Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    final cardBgColor = isIOS
        ? resolveIosSystemColor(context, CupertinoColors.secondarySystemGroupedBackground)
        : (isDarkMode ? const Color(0xFF141418) : Colors.white);
    final borderColor = isDarkMode
        ? Colors.white.withValues(alpha: 0.10)
        : const Color(0xFFE4E4E7);

    return Container(
      decoration: BoxDecoration(
        color: cardBgColor,
        borderRadius: BorderRadius.circular(16),
        border: isIOS ? null : Border.all(color: borderColor, width: 1.0),
      ),
      child: _buildToggleOptionTile(
        icon: Icons.sync_rounded,
        title: context.l10n.autoUpdateMarketPrice,
        subtitle: context.l10n.keepTheValueInSyncWith,
        value: _autoUpdateMetalPrice,
        isDarkMode: isDarkMode,
        onChanged: (val) => setState(() => _autoUpdateMetalPrice = val),
      ),
    );
  }

  Widget _buildMetalEstimatedValueCard(
    bool isDarkMode,
    bool isAr,
    double weight,
    double? todayPrice,
    double? purchasePrice,
  ) {
    final isIOS = Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    final cardBgColor = isIOS
        ? resolveIosSystemColor(context, CupertinoColors.secondarySystemGroupedBackground)
        : (isDarkMode ? const Color(0xFF141418) : Colors.white);
    final borderColor = isDarkMode
        ? Colors.white.withValues(alpha: 0.10)
        : const Color(0xFFE4E4E7);

    final bool hasPurchasePrice = purchasePrice != null && purchasePrice > 0;
    final double? totalCost = hasPurchasePrice && weight > 0
        ? (weight * purchasePrice)
        : null;

    final bool hasMarketPrice = todayPrice != null && todayPrice > 0;
    final double? estimatedTotal = hasMarketPrice && weight > 0
        ? (weight * todayPrice)
        : null;

    // Display value: market valuation if available, otherwise cost basis if available, otherwise 0
    final double displayValue = estimatedTotal ?? (totalCost ?? 0.0);

    final double? pnl = (estimatedTotal != null && totalCost != null)
        ? (estimatedTotal - totalCost)
        : null;
    final double? pnlPct = (pnl != null && totalCost != null && totalCost > 0)
        ? (pnl / totalCost) * 100
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.l10n.currentValue2,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: _fieldLabelColor(isDarkMode),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cardBgColor,
            borderRadius: BorderRadius.circular(16),
            border: isIOS ? null : Border.all(color: borderColor, width: 1.0),
            boxShadow: isIOS || isDarkMode
                ? null
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: hasMarketPrice
                              ? const Color(0xFF28856B)
                              : const Color(0xFF92949A),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Text(
                        _isLoadingMetalQuotes
                            ? (context.l10n.updatingPrice)
                            : hasMarketPrice
                            ? (_metalQuotes?.isMetalLive(_selectedTypeId) ==
                                      true
                                  ? (context.l10n.liveMarketPrice)
                                  : (context.l10n.lastSavedPrice))
                            : (hasPurchasePrice
                                  ? (context.l10n.atPurchaseCost)
                                  : (context.l10n.priceUnavailable)),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _secondaryTextColor(isDarkMode),
                        ),
                      ),
                    ],
                  ),
                  if (weight > 0)
                    Text(
                      '${_formatPriceNumber(weight, maxDecimals: 3)} ${context.l10n.g2}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: isDarkMode ? Colors.white : Colors.black,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    _formatPriceNumber(displayValue, maxDecimals: 2),
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.6,
                      color: isDarkMode ? Colors.white : Colors.black,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _selectedCurrency,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: _secondaryTextColor(isDarkMode),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              if (weight > 0 && hasMarketPrice)
                Text(
                  '${_formatPriceNumber(weight, maxDecimals: 3)} ${context.l10n.g2} × ${_formatPriceNumber(todayPrice, maxDecimals: 2)} $_selectedCurrency (تقييم سوقي)',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: isDarkMode
                        ? const Color(0xFF71717A)
                        : const Color(0xFFA1A1AA),
                  ),
                )
              else if (weight > 0 && hasPurchasePrice)
                Text(
                  context.l10n.calculatedFromActualPurchasePriceMarket,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: isDarkMode
                        ? const Color(0xFFF59E0B)
                        : const Color(0xFFD97706),
                  ),
                )
              else if (weight > 0)
                Text(
                  context.l10n.marketValuationUnavailableEnterPurchasePrice,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: isDarkMode
                        ? const Color(0xFF71717A)
                        : const Color(0xFFA1A1AA),
                  ),
                )
              else
                Text(
                  context.l10n.enterWeightInGramsToCalculate,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: isDarkMode
                        ? const Color(0xFF71717A)
                        : const Color(0xFFA1A1AA),
                  ),
                ),

              // Profit/Loss & Cost Breakdown if purchase price is present and market price exists
              if (hasPurchasePrice &&
                  totalCost != null &&
                  pnl != null &&
                  pnlPct != null) ...[
                const SizedBox(height: 12),
                Divider(
                  height: 1,
                  color: isDarkMode
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.black.withValues(alpha: 0.06),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.l10n.totalPurchaseCost,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: _secondaryTextColor(isDarkMode),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${_formatPriceNumber(totalCost, maxDecimals: 2)} $_selectedCurrency',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: isDarkMode ? Colors.white : Colors.black,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color:
                            (pnl >= 0
                                    ? const Color(0xFF10B981)
                                    : const Color(0xFFEF4444))
                                .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color:
                              (pnl >= 0
                                      ? const Color(0xFF10B981)
                                      : const Color(0xFFEF4444))
                                  .withValues(alpha: 0.35),
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            pnl >= 0
                                ? Icons.trending_up_rounded
                                : Icons.trending_down_rounded,
                            size: 14,
                            color: pnl >= 0
                                ? const Color(0xFF10B981)
                                : const Color(0xFFEF4444),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${pnl >= 0 ? '+' : ''}${_formatPriceNumber(pnl, maxDecimals: 2)} (${pnl >= 0 ? '+' : ''}${pnlPct.toStringAsFixed(1)}%)',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: pnl >= 0
                                  ? const Color(0xFF10B981)
                                  : const Color(0xFFEF4444),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // ==========================================
  // FIELD HELP TEXT (Description under fields)
  // ==========================================
  Widget _buildFieldHelpText(String text, bool isDarkMode) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 6, start: 2, end: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1.5),
            child: Icon(
              Icons.info_outline_rounded,
              size: 13,
              color: isDarkMode
                  ? const Color(0xFF71717A)
                  : const Color(0xFFA1A1AA),
            ),
          ),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.35,
                fontWeight: FontWeight.w400,
                color: _secondaryTextColor(isDarkMode),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // FIELD SUFFIX PILL (Currency, %, etc.)
  // ==========================================
  Widget _buildSuffixPill(
    String text,
    bool isDarkMode, {
    bool useGroupedIosStyle = false,
  }) {
    final isGroupedIos =
        (Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS) &&
        (useGroupedIosStyle || _currentStep == AddAccountStep.details);
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: isGroupedIos
              ? resolveIosSystemColor(
                  context,
                  CupertinoColors.tertiarySystemGroupedBackground,
                )
              : (isDarkMode ? Colors.white : Colors.black).withValues(
                  alpha: 0.07,
                ),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: isDarkMode ? Colors.white : const Color(0xFF09090B),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // QUICK NAME SUGGESTION CHIPS
  // ==========================================
  Widget _buildNameSuggestionChips(
    bool isDarkMode,
    bool isAr,
    AccountTypeDefinition type,
  ) {
    if (type.id == 'bank' ||
        type.id == 'credit_card' ||
        type.id == 'certificate' ||
        type.id == 'ewallet') {
      return const SizedBox.shrink();
    }
    final suggestions = _getSuggestionsForType(type.id, isAr);
    if (suggestions.isEmpty) return const SizedBox.shrink();
    final isIosDetails = (Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS) && _currentStep == AddAccountStep.details;
    if (isIosDetails && _hideNameSuggestions) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: EdgeInsets.only(top: isIosDetails ? 10 : 8),
      child: SizedBox(
        height: isIosDetails ? 36 : 30,
        child: OverflowBox(
          alignment: Alignment.center,
          minWidth: isIosDetails ? MediaQuery.sizeOf(context).width : null,
          maxWidth: isIosDetails ? MediaQuery.sizeOf(context).width : null,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: isIosDetails
                ? const EdgeInsetsDirectional.symmetric(horizontal: 20)
                : EdgeInsets.zero,
            physics: const BouncingScrollPhysics(),
            itemCount: suggestions.length,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (context, idx) {
              final text = suggestions[idx];
              final isSelected = _nameController.text.trim() == text;

              final selectedBg = isIosDetails
                  ? resolveIosSystemColor(context, CupertinoColors.systemGrey4)
                  : (isDarkMode ? Colors.white : Colors.black);
              final selectedFg = isIosDetails
                  ? resolveIosSystemColor(context, CupertinoColors.label)
                  : (isDarkMode ? Colors.black : Colors.white);

              final unselectedBg = isIosDetails
                  ? resolveIosSystemColor(context, CupertinoColors.systemGrey5)
                  : (isDarkMode
                        ? Colors.white.withValues(alpha: 0.06)
                        : Colors.black.withValues(alpha: 0.04));
              final unselectedFg = isIosDetails
                  ? resolveIosSystemColor(context, CupertinoColors.label)
                  : (_secondaryTextColor(isDarkMode));
              final unselectedBorder = isDarkMode
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.black.withValues(alpha: 0.06);

              return Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    _nameController.text = text;
                    if (isIosDetails) _hideNameSuggestions = true;
                    _handleNameChanged(text);
                  },
                  borderRadius: BorderRadius.circular(isIosDetails ? 18 : 15),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: EdgeInsets.symmetric(
                      horizontal: isIosDetails ? 13 : 10,
                      vertical: isIosDetails ? 8 : 5,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected ? selectedBg : unselectedBg,
                      borderRadius: BorderRadius.circular(isIosDetails ? 18 : 15),
                      border: isIosDetails
                          ? null
                          : Border.all(
                              color: isSelected
                                  ? Colors.transparent
                                  : unselectedBorder,
                              width: 0.8,
                            ),
                    ),
                    child: Center(
                      child: Text(
                        text,
                        style: TextStyle(
                          fontFamily: isIosDetails
                              ? AppTheme.getFontFamily(
                                  Localizations.localeOf(context),
                                )
                              : null,
                          fontSize: isIosDetails ? 13 : 12,
                          fontWeight: isSelected
                              ? (isIosDetails ? FontWeight.w600 : FontWeight.w700)
                              : (isIosDetails ? FontWeight.w500 : FontWeight.w600),
                          color: isSelected ? selectedFg : unselectedFg,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  List<String> _getSuggestionsForType(String typeId, bool isAr) {
    switch (typeId) {
      case 'cash':
        return isAr
            ? ['محفظة الجيب', 'كاش البيت', 'خزنة الطوارئ', 'فكة العربية']
            : ['Pocket Wallet', 'Home Cash', 'Emergency Safe', 'Car Cash'];
      case 'ewallet':
        return isAr
            ? ['فودافون كاش', 'إنستاباي', 'تيلدا', 'أورانج كاش']
            : ['Vodafone Cash', 'InstaPay', 'Telda', 'Orange Cash'];
      case 'bank':
        return isAr
            ? ['حساب المرتب', 'حساب جاري', 'حساب توفير']
            : ['Salary Account', 'Checking Account', 'Savings Account'];
      case 'credit_card':
        return isAr
            ? ['مشتريات رئيسي', 'كارت السفر', 'كارت الأونلاين']
            : ['Main Purchases', 'Travel Card', 'Online Shopping'];
      case 'savings':
        return isAr
            ? ['صندوق الطوارئ', 'تحويش السفر', 'صندوق الاستثمار']
            : ['Emergency Fund', 'Travel Savings', 'Future Fund'];
      case 'gold':
        return isAr
            ? ['ذهب العائلة', 'ذهب الادخار', 'سبائك ذهب', 'جنيهات ذهب']
            : ['Family Gold', 'Savings Bullion', 'Gold Bars', 'Gold Coins'];
      case 'silver':
        return isAr
            ? ['فضة الادخار', 'سبائك فضة', 'جنيهات فضة', 'مشغولات فضة']
            : [
                'Silver Savings',
                'Silver Bars',
                'Silver Coins',
                'Silver Jewelry',
              ];
      case 'certificate':
        return isAr
            ? ['شهادة 27%', 'شهادة ثلاثية', 'وديعة بنكية', 'شهادة استثمار']
            : [
                '27% Certificate',
                '3-Year CD',
                'Bank Deposit',
                'Investment Certificate',
              ];
      case 'investment':
        return isAr
            ? ['محفظة ثندر', 'صناديق استثمار', 'أسهم البورصة']
            : ['Thndr Portfolio', 'Mutual Funds', 'Stocks'];
      default:
        return [];
    }
  }

  // ==========================================
  // ADAPTIVE TEXT FIELD WIDGET
  // ==========================================
  Widget _buildAdaptiveTextField({
    required TextEditingController controller,
    required FocusNode focusNode,
    required String placeholder,
    required bool isIOS,
    required bool isDarkMode,
    bool useGroupedIosStyle = false,
    bool insetGroupedIosStyle = false,
    TextInputType? keyboardType,
    TextInputAction? textInputAction,
    TextStyle? style,
    EdgeInsetsGeometry? padding,
    Widget? suffix,
    ValueChanged<String>? onChanged,
    ValueChanged<String>? onSubmitted,
    int? maxLength,
    List<TextInputFormatter>? inputFormatters,
  }) {
    if (isIOS) {
      final isGroupedIos =
          useGroupedIosStyle || _currentStep == AddAccountStep.details;
      final cupertinoDeco = BoxDecoration(
        color: isGroupedIos
            ? resolveIosSystemColor(
                context,
                insetGroupedIosStyle
                    ? CupertinoColors.tertiarySystemGroupedBackground
                    : CupertinoColors.secondarySystemGroupedBackground,
              )
            : (isDarkMode ? const Color(0xFF141418) : Colors.white),
        borderRadius: BorderRadius.circular(16),
        border: isGroupedIos
            ? null
            : Border.all(
                color: isDarkMode
                    ? Colors.white.withValues(alpha: 0.10)
                    : const Color(0xFFE4E4E7),
                width: 1.0,
              ),
        boxShadow: isGroupedIos || isDarkMode
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.015),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
      );

      return CupertinoTheme(
        data: CupertinoThemeData(
          brightness: isDarkMode ? Brightness.dark : Brightness.light,
          primaryColor: isDarkMode ? Colors.white : Colors.black,
        ),
        child: AppAdaptiveTextField(
          controller: controller,
          focusNode: focusNode,
          cursorColor: isDarkMode ? Colors.white : const Color(0xFF17181C),
          placeholder: placeholder,
          placeholderStyle: isGroupedIos
              ? TextStyle(
                  fontFamily: AppTheme.getFontFamily(
                    Localizations.localeOf(context),
                  ),
                  fontSize: 15.5,
                  fontWeight: FontWeight.w400,
                  color: resolveIosSystemColor(
                    context,
                    CupertinoColors.placeholderText,
                  ),
                )
              : null,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          cupertinoDecoration: cupertinoDeco,
          padding:
              padding ??
              const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          style:
              style ??
              TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w600,
                color: isDarkMode ? Colors.white : Colors.black,
              ),
          suffix: suffix,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          maxLength: maxLength,
          inputFormatters: inputFormatters,
        ),
      );
    }

    // Android / Material 3 styling
    return AppAdaptiveTextField(
      controller: controller,
      focusNode: focusNode,
      cursorColor: isDarkMode ? Colors.white : const Color(0xFF17181C),
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      keyboardAppearance: isDarkMode ? Brightness.dark : Brightness.light,
      maxLength: maxLength,
      buildCounter: maxLength != null
          ? (
              context, {
              required currentLength,
              required isFocused,
              required maxLength,
            }) => null
          : null,
      inputFormatters: inputFormatters,
      onSubmitted: onSubmitted,
      style:
          style ??
          TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w600,
            color: isDarkMode ? Colors.white : Colors.black,
          ),
      decoration: InputDecoration(
        hintText: placeholder,
        hintStyle: TextStyle(
          fontSize: 14.5,
          color: isDarkMode ? const Color(0xFF71717A) : const Color(0xFFA1A1AA),
        ),
        filled: true,
        fillColor: isDarkMode ? const Color(0xFF141418) : Colors.white,
        contentPadding:
            padding ?? const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        suffixIcon: suffix != null
            ? Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: suffix,
              )
            : null,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: isDarkMode
                ? Colors.white.withValues(alpha: 0.10)
                : const Color(0xFFE4E4E7),
            width: 1,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: isDarkMode
                ? Colors.white.withValues(alpha: 0.10)
                : const Color(0xFFE4E4E7),
            width: 1,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: isDarkMode
                ? Colors.white.withValues(alpha: 0.10)
                : const Color(0xFFE4E4E7),
            width: 1,
          ),
        ),
      ),
      onChanged: onChanged,
    );
  }

  // ==========================================
  // FLOATING SUBMIT BUTTON
  // ==========================================
  Widget _buildFloatingSubmitButton(bool isDarkMode, bool isAr) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _isSubmitting ? null : _submitAccount,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          height: 54,
          decoration: BoxDecoration(
            color: isDarkMode ? Colors.white : Colors.black,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: (isDarkMode ? Colors.white : Colors.black).withValues(
                  alpha: isDarkMode ? 0.18 : 0.22,
                ),
                blurRadius: 20,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Center(
            child: _isSubmitting
                ? AppProgressIndicator.small(
                    color: isDarkMode ? Colors.black : Colors.white,
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.check_rounded,
                        size: 20,
                        color: isDarkMode ? Colors.black : Colors.white,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        context.l10n.saveAccount,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: isDarkMode ? Colors.black : Colors.white,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // ADDITIONAL ACCOUNT OPTIONS (TOGGLES)
  // ==========================================
  Widget _buildAccountOptionsSection(
    bool isDarkMode,
    bool isAr,
    AccountTypeDefinition type,
  ) {
    final isWealthAsset =
        type.id == 'gold' || type.id == 'silver' || type.id == 'investment';
    final isIOS = Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;
    final cardBgColor = isIOS
        ? resolveIosSystemColor(context, CupertinoColors.secondarySystemGroupedBackground)
        : (isDarkMode ? const Color(0xFF141418) : Colors.white);
    final borderColor = isDarkMode
        ? Colors.white.withValues(alpha: 0.10)
        : const Color(0xFFE4E4E7);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.l10n.additionalOptions,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: _fieldLabelColor(isDarkMode),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: cardBgColor,
            borderRadius: BorderRadius.circular(16),
            border: isIOS ? null : Border.all(color: borderColor, width: 1.0),
            boxShadow: isIOS || isDarkMode
                ? null
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.02),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          child: Column(
            children: [
              // 1. Exclude from Total / Net Worth
              _buildToggleOptionTile(
                icon: Icons.visibility_off_outlined,
                title: isWealthAsset
                    ? (context.l10n.excludeFromNetWorth)
                    : (context.l10n.excludeFromTotalBalance),
                subtitle: isWealthAsset
                    ? (context.l10n.balanceWonTCountTowardYour)
                    : (context.l10n.balanceTransactionsWonTCountToward),
                value: _excludeFromTotal,
                isDarkMode: isDarkMode,
                onChanged: (val) => setState(() => _excludeFromTotal = val),
              ),

              // 2. InstaPay Fee Auto-Add (Exclusive for Debit Card / Bank accounts)
              if (type.id == 'bank') ...[
                Divider(
                  height: 1,
                  indent: isAr ? 14 : 62,
                  endIndent: isAr ? 62 : 14,
                  color: isDarkMode
                      ? Colors.white.withValues(alpha: 0.07)
                      : Colors.black.withValues(alpha: 0.06),
                ),
                _buildToggleOptionTile(
                  icon: Icons.bolt_rounded,
                  title: context.l10n.autoAddInstapayTransferFee,
                  subtitle: context.l10n.instapayDeductsA01Fee,
                  value: _autoAddInstapayFee,
                  isDarkMode: isDarkMode,
                  onChanged: (val) => setState(() => _autoAddInstapayFee = val),
                ),
              ],

              // 3. ATM Withdrawals (Exclusive for Cash accounts)
              if (type.id == 'cash') ...[
                Divider(
                  height: 1,
                  indent: isAr ? 14 : 62,
                  endIndent: isAr ? 62 : 14,
                  color: isDarkMode
                      ? Colors.white.withValues(alpha: 0.07)
                      : Colors.black.withValues(alpha: 0.06),
                ),
                _buildToggleOptionTile(
                  icon: Icons.local_atm_rounded,
                  title: context.l10n.depositAtmWithdrawalsHere,
                  subtitle: context.l10n.cashWithdrawalsFromBankWillAuto,
                  value: _receiveAtmWithdrawals,
                  isDarkMode: isDarkMode,
                  onChanged: (val) =>
                      setState(() => _receiveAtmWithdrawals = val),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildToggleOptionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required bool isDarkMode,
    required ValueChanged<bool> onChanged,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onChanged(!value);
        },
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Icon Squircle Avatar
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: (isDarkMode ? Colors.white : Colors.black)
                        .withValues(alpha: value ? 0.12 : 0.05),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: (isDarkMode ? Colors.white : Colors.black)
                          .withValues(alpha: value ? 0.20 : 0.06),
                      width: 0.8,
                    ),
                  ),
                  child: Center(
                    child: Icon(
                      icon,
                      size: 19,
                      color: isDarkMode
                          ? (value ? Colors.white : const Color(0xFFA1A1AA))
                          : (value ? Colors.black : const Color(0xFF71717A)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),

              // Title and Subtitle
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                        color: isDarkMode
                            ? Colors.white
                            : const Color(0xFF09090B),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.35,
                        fontWeight: FontWeight.w500,
                        color: _secondaryTextColor(isDarkMode),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),

              // Adaptive Glass Switch (iOS 26+ Liquid Glass / Cupertino fallback)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: _buildAdaptiveGlassSwitch(
                  value: value,
                  isDarkMode: isDarkMode,
                  onChanged: onChanged,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // ADAPTIVE GLASS SWITCH (iOS 26+ Liquid Glass)
  // ==========================================
  Widget _buildAdaptiveGlassSwitch({
    required bool value,
    required bool isDarkMode,
    required ValueChanged<bool> onChanged,
    Color? activeColor,
  }) {
    if (!Platform.isIOS || !PlatformInfo.isIOS26OrHigher()) {
      return CupertinoSwitch(
        value: value,
        activeTrackColor:
            activeColor ?? (isDarkMode ? Colors.white : Colors.black),
        thumbColor: value ? (isDarkMode ? Colors.black : Colors.white) : null,
        onChanged: (val) {
          HapticFeedback.selectionClick();
          onChanged(val);
        },
      );
    }

    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Transform.flip(
        flipX: isRtl,
        child: GlassSwitch(
          value: value,
          useOwnLayer: true,
          width: 68.0,
          height: 32.0,
          activeColor:
              activeColor ??
              (isDarkMode
                  ? Colors.white.withValues(alpha: 0.85)
                  : Colors.black.withValues(alpha: 0.85)),
          inactiveColor: isDarkMode
              ? Colors.white.withValues(alpha: 0.18)
              : Colors.black.withValues(alpha: 0.10),
          thumbColor: isDarkMode ? Colors.black : Colors.white,
          settings: LiquidGlassSettings(
            thickness: 24,
            blur: 16,
            glassColor: isDarkMode
                ? Colors.white.withValues(alpha: 0.25)
                : Colors.white.withValues(alpha: 0.38),
          ),
          onChanged: (val) {
            HapticFeedback.selectionClick();
            onChanged(val);
          },
        ),
      ),
    );
  }
}
