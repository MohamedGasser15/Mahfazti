import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:neo_cupertino/neo_cupertino.dart';
import 'package:my_wallet/core/constants/app_routes.dart';
import 'package:my_wallet/core/constants/currency_constants.dart';
import 'package:my_wallet/core/extensions/context_extensions.dart';
import 'package:my_wallet/core/services/app_lock_service.dart';
import 'package:my_wallet/core/services/biometric_service.dart';
import 'package:my_wallet/core/services/hide_balance_service.dart';
import 'package:my_wallet/core/services/message_service.dart';
import 'package:my_wallet/core/services/theme_service.dart';
import 'package:my_wallet/core/themes/app_icons.dart';
import 'package:my_wallet/core/themes/ios_system_colors.dart';
import 'package:my_wallet/core/utils/app_responsive.dart';
import 'package:my_wallet/core/utils/language_service.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/core/widgets/app_back_button.dart';
import 'package:my_wallet/features/auth/data/repositories/auth_repository.dart';
import 'package:my_wallet/features/profile/data/models/user_profile.dart';
import 'package:my_wallet/features/profile/data/repositories/profile_repository.dart';
import 'package:my_wallet/features/profile/presentation/screens/profile_edit_screen.dart';
import 'package:my_wallet/features/settings/presentation/screens/categories_management_screen.dart';
import 'package:my_wallet/features/subscription/presentation/screens/plans_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/currency_picker_screen.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

class SettingsContent extends StatefulWidget {
  final Function(Locale) onLocaleChanged;
  final ScrollController? scrollController;

  const SettingsContent({
    super.key,
    required this.onLocaleChanged,
    this.scrollController,
  });

  @override
  State<SettingsContent> createState() => _SettingsContentState();
}

class _SettingsContentState extends State<SettingsContent> {
  ScrollController? _internalScrollController;
  ScrollController get _effectiveScrollController =>
      widget.scrollController ??
      (_internalScrollController ??= ScrollController());

  bool _isEnglish = true;
  String _currentTheme = 'system';
  String _currencyCode = 'USD';
  UserProfile? _profile;
  bool _isLoadingProfile = true;
  bool _isClosingAccount = false;
  bool _isCheckingCloseAccount = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _loadCurrency();
    _loadProfile();

    ThemeService.themeNotifier.addListener(_onThemeChanged);
  }

  void _onThemeChanged() {
    if (mounted) {
      _loadCurrentTheme();
    }
  }

  @override
  void dispose() {
    _internalScrollController?.dispose();
    ThemeService.themeNotifier.removeListener(_onThemeChanged);
    super.dispose();
  }

  // Load Currency
  Future<void> _loadCurrency() async {
    final code = await SharedPrefs.getCurrency();
    if (mounted) {
      setState(() {
        _currencyCode = code ?? 'USD';
      });
    }
  }

  // Load Profile with fast cache-first approach
  Future<void> _loadProfile({bool forceRefresh = false}) async {
    if (_profile != null && !forceRefresh) return;

    final cached = await ProfileRepository().getCachedProfile();
    if (cached != null && !forceRefresh) {
      if (mounted) {
        setState(() {
          _profile = cached;
          _isLoadingProfile = false;
        });
      }
    } else {
      if (mounted) {
        setState(() => _isLoadingProfile = true);
      }
    }

    try {
      final fresh = await ProfileRepository().getProfile();
      if (mounted && fresh != _profile) {
        setState(() => _profile = fresh);
      }
    } catch (_) {
      // Keep cached data if API fails
    } finally {
      if (mounted) {
        setState(() => _isLoadingProfile = false);
      }
    }
  }

  void _onProfileUpdated() {
    _loadProfile(forceRefresh: true);
  }

  String _getInitials(String? name) {
    if (name == null || name.trim().isEmpty) return '';
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return parts[0].isNotEmpty ? parts[0][0].toUpperCase() : '';
    }
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  // Currency Selection Full Screen Page
  Future<void> _openCurrencySelection() async {
    final picked = await CurrencyPickerScreen.open(
      context,
      initialCurrency: _currencyCode,
    );
    if (picked != null && mounted) {
      try {
        await AuthRepository().setUserCurrency(picked);
        await SharedPrefs.setCurrency(picked);
        setState(() => _currencyCode = picked);
        if (!mounted) return;
        MessageService.showSuccess(
          context: context,
          message: context.l10n.currencySavedSuccess,
        );
      } catch (e) {
        if (!mounted) return;
        MessageService.showError(context: context, message: e.toString());
      }
    }
  }

  Future<void> _loadSettings() async {
    final locale = await LanguageService.getSavedLocale();
    await _loadCurrentTheme();
    if (mounted) {
      setState(() {
        _isEnglish = LanguageService.isEnglish(locale);
      });
    }
  }

  Future<void> _loadCurrentTheme() async {
    final theme = await ThemeService.getSavedTheme();
    if (mounted) {
      setState(() {
        _currentTheme = theme;
      });
    }
  }

  Future<void> _switchToArabic() async {
    await LanguageService.switchToArabic();
    if (mounted) {
      setState(() {
        _isEnglish = false;
      });
    }
    widget.onLocaleChanged(LanguageService.arabic);
  }

  Future<void> _switchToEnglish() async {
    await LanguageService.switchToEnglish();
    if (mounted) {
      setState(() {
        _isEnglish = true;
      });
    }
    widget.onLocaleChanged(LanguageService.english);
  }

  Future<void> _setTheme(String theme) async {
    await ThemeService.saveTheme(theme);
  }

  // External Links
  Future<void> _openStore() async {
    const appStoreUrl = 'https://apps.apple.com/app/idYOUR_APP_ID';
    const playStoreUrl =
        'https://play.google.com/store/apps/details?id=YOUR_PACKAGE_NAME';

    try {
      if (Platform.isIOS) {
        if (await canLaunchUrl(Uri.parse(appStoreUrl))) {
          await launchUrl(Uri.parse(appStoreUrl));
        }
      } else {
        if (await canLaunchUrl(Uri.parse(playStoreUrl))) {
          await launchUrl(Uri.parse(playStoreUrl));
        }
      }
    } catch (e) {
      if (!mounted) return;
      _showErrorSnackbar('${context.l10n.cannotOpenStore}: $e');
    }
  }

  Future<void> _openPrivacyPolicy() async {
    const url = 'https://yourwebsite.com/privacy';
    await _launchUrl(url);
  }

  Future<void> _openTerms() async {
    const url = 'https://yourwebsite.com/terms';
    await _launchUrl(url);
  }

  Future<void> _launchUrl(String url) async {
    try {
      if (await canLaunchUrl(Uri.parse(url))) {
        await launchUrl(Uri.parse(url));
      } else {
        if (!mounted) return;
        _showErrorSnackbar(context.l10n.cannotOpenUrl);
      }
    } catch (e) {
      if (!mounted) return;
      _showErrorSnackbar('${context.l10n.error}: $e');
    }
  }

  void _showErrorSnackbar(String message) {
    MessageService.showError(context: context, message: message);
  }

  // Adaptive Glass Switch with RTL/LTR normalization
  Widget _buildAdaptiveGlassSwitch({
    required bool value,
    required ValueChanged<bool> onChanged,
    required bool isDarkMode,
    Color? activeColor,
  }) {
    if (!Platform.isIOS || !PlatformInfo.isIOS26OrHigher()) {
      return CupertinoSwitch(
        value: value,
        activeTrackColor:
            activeColor ??
            (isDarkMode
                ? CupertinoColors.activeGreen
                : const Color(0xFF10B981)),
        thumbColor: value
            ? (isDarkMode ? const Color(0xFF09090B) : Colors.white)
            : null,
        onChanged: onChanged,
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
                  ? const Color(0xFF6366F1).withValues(alpha: 0.75)
                  : const Color(0xFF10B981).withValues(alpha: 0.85)),
          inactiveColor: isDarkMode
              ? Colors.white.withValues(alpha: 0.18)
              : Colors.black.withValues(alpha: 0.10),
          thumbColor: Colors.white,
          settings: LiquidGlassSettings(
            thickness: 24,
            blur: 16,
            glassColor: isDarkMode
                ? Colors.white.withValues(alpha: 0.25)
                : Colors.white.withValues(alpha: 0.38),
          ),
          onChanged: onChanged,
        ),
      ),
    );
  }

  // Theme Dropdown (iOS Native UIMenu / Android Material PopupMenuButton)
  Widget _buildThemeDropdown(bool isDarkMode) {
    if (Platform.isIOS) {
      return _buildIosThemeDropdown(isDarkMode);
    } else {
      return _buildAndroidThemeDropdown(isDarkMode);
    }
  }

  Widget _buildIosThemeDropdown(bool isDarkMode) {
    final l10n = context.l10n;
    String themeLabel;
    if (_currentTheme == ThemeService.dark) {
      themeLabel = l10n.dark;
    } else if (_currentTheme == ThemeService.light) {
      themeLabel = l10n.light;
    } else {
      themeLabel = l10n.system;
    }

    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF27272A) : const Color(0xFFF4F4F5),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isDarkMode ? const Color(0xFF3F3F46) : const Color(0xFFE4E4E7),
          width: 1,
        ),
      ),
      child: NeoSingleTapContextMenu(
        actions: [
          NeoContextMenuAction(
            id: ThemeService.light,
            title: l10n.light,
            iconSystemName: 'sun.max',
            icon: CupertinoIcons.sun_max,
            showTrailingCheckmark: _currentTheme == ThemeService.light,
          ),
          NeoContextMenuAction(
            id: ThemeService.dark,
            title: l10n.dark,
            iconSystemName: 'moon',
            icon: CupertinoIcons.moon,
            showTrailingCheckmark: _currentTheme == ThemeService.dark,
          ),
          const NeoContextMenuDivider(),
          NeoContextMenuAction(
            id: ThemeService.system,
            title: l10n.system,
            iconSystemName: 'circle.lefthalf.filled',
            icon: CupertinoIcons.circle_lefthalf_fill,
            showTrailingCheckmark: _currentTheme == ThemeService.system,
          ),
        ],
        onSelected: (id) {
          HapticFeedback.selectionClick();
          setState(() => _currentTheme = id);
          _setTheme(id);
        },
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              themeLabel,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isDarkMode ? Colors.white : const Color(0xFF09090B),
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 16,
              color: isDarkMode
                  ? const Color(0xFFA1A1AA)
                  : const Color(0xFF71717A),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAndroidThemeDropdown(bool isDarkMode) {
    final l10n = context.l10n;
    String themeLabel;
    if (_currentTheme == ThemeService.dark) {
      themeLabel = l10n.dark;
    } else if (_currentTheme == ThemeService.light) {
      themeLabel = l10n.light;
    } else {
      themeLabel = l10n.system;
    }

    return Theme(
      data: Theme.of(context).copyWith(
        popupMenuTheme: PopupMenuThemeData(
          color: isDarkMode ? const Color(0xFF1E1E24) : Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 8,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: isDarkMode
                  ? const Color(0xFF2E2E36)
                  : const Color(0xFFE4E4E7),
              width: 1,
            ),
          ),
          shadowColor: Colors.black.withValues(alpha: 0.25),
        ),
      ),
      child: PopupMenuButton<String>(
        tooltip: themeLabel,
        offset: const Offset(0, 36),
        position: PopupMenuPosition.under,
        elevation: 8,
        color: isDarkMode ? const Color(0xFF1E1E24) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: isDarkMode
                ? const Color(0xFF2E2E36)
                : const Color(0xFFE4E4E7),
            width: 1,
          ),
        ),
        splashRadius: 18,
        padding: EdgeInsets.zero,
        onSelected: (id) {
          HapticFeedback.selectionClick();
          setState(() => _currentTheme = id);
          _setTheme(id);
        },
        itemBuilder: (context) => [
          PopupMenuItem<String>(
            value: ThemeService.light,
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Expanded(
                  child: Text(
                    l10n.light,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: _currentTheme == ThemeService.light
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: isDarkMode
                          ? Colors.white
                          : const Color(0xFF09090B),
                    ),
                  ),
                ),
                if (_currentTheme == ThemeService.light) ...[
                  const SizedBox(width: 8),
                  Icon(
                    Icons.check_rounded,
                    size: 18,
                    color: isDarkMode ? Colors.white : const Color(0xFF09090B),
                  ),
                ],
              ],
            ),
          ),
          PopupMenuItem<String>(
            value: ThemeService.dark,
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Expanded(
                  child: Text(
                    l10n.dark,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: _currentTheme == ThemeService.dark
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: isDarkMode
                          ? Colors.white
                          : const Color(0xFF09090B),
                    ),
                  ),
                ),
                if (_currentTheme == ThemeService.dark) ...[
                  const SizedBox(width: 8),
                  Icon(
                    Icons.check_rounded,
                    size: 18,
                    color: isDarkMode ? Colors.white : const Color(0xFF09090B),
                  ),
                ],
              ],
            ),
          ),
          const PopupMenuDivider(height: 1),
          PopupMenuItem<String>(
            value: ThemeService.system,
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Expanded(
                  child: Text(
                    l10n.system,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: _currentTheme == ThemeService.system
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: isDarkMode
                          ? Colors.white
                          : const Color(0xFF09090B),
                    ),
                  ),
                ),
                if (_currentTheme == ThemeService.system) ...[
                  const SizedBox(width: 8),
                  Icon(
                    Icons.check_rounded,
                    size: 18,
                    color: isDarkMode ? Colors.white : const Color(0xFF09090B),
                  ),
                ],
              ],
            ),
          ),
        ],
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: isDarkMode
                ? const Color(0xFF27272A)
                : const Color(0xFFF4F4F5),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isDarkMode
                  ? const Color(0xFF3F3F46)
                  : const Color(0xFFE4E4E7),
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                themeLabel,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isDarkMode ? Colors.white : const Color(0xFF09090B),
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 16,
                color: isDarkMode
                    ? const Color(0xFFA1A1AA)
                    : const Color(0xFF71717A),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Language Button (iOS Native UIMenu / Android Material PopupMenuButton)
  Widget _buildLanguageButton() {
    if (Platform.isIOS) {
      return _buildIosLanguageButton();
    } else {
      return _buildAndroidLanguageButton();
    }
  }

  Widget _buildIosLanguageButton() {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final currentLanguageLabel = _isEnglish
        ? context.l10n.english
        : context.l10n.arabic;

    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF27272A) : const Color(0xFFF4F4F5),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isDarkMode ? const Color(0xFF3F3F46) : const Color(0xFFE4E4E7),
          width: 1,
        ),
      ),
      child: NeoSingleTapContextMenu(
        actions: [
          NeoContextMenuAction(
            id: 'ar',
            title: 'العربية',
            iconSystemName: 'globe',
            icon: CupertinoIcons.globe,
            showTrailingCheckmark: !_isEnglish,
          ),
          NeoContextMenuAction(
            id: 'en',
            title: 'English',
            iconSystemName: 'globe',
            icon: CupertinoIcons.globe,
            showTrailingCheckmark: _isEnglish,
          ),
        ],
        onSelected: (id) {
          HapticFeedback.selectionClick();
          if (id == 'ar') {
            _switchToArabic();
          } else if (id == 'en') {
            _switchToEnglish();
          }
        },
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              currentLanguageLabel,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isDarkMode ? Colors.white : const Color(0xFF09090B),
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 16,
              color: isDarkMode
                  ? const Color(0xFFA1A1AA)
                  : const Color(0xFF71717A),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAndroidLanguageButton() {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final currentLanguageLabel = _isEnglish
        ? context.l10n.english
        : context.l10n.arabic;

    return Theme(
      data: Theme.of(context).copyWith(
        popupMenuTheme: PopupMenuThemeData(
          color: isDarkMode ? const Color(0xFF1E1E24) : Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 8,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: isDarkMode
                  ? const Color(0xFF2E2E36)
                  : const Color(0xFFE4E4E7),
              width: 1,
            ),
          ),
          shadowColor: Colors.black.withValues(alpha: 0.25),
        ),
      ),
      child: PopupMenuButton<bool>(
        tooltip: context.l10n.selectLanguage,
        offset: const Offset(0, 36),
        position: PopupMenuPosition.under,
        elevation: 8,
        color: isDarkMode ? const Color(0xFF1E1E24) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: isDarkMode
                ? const Color(0xFF2E2E36)
                : const Color(0xFFE4E4E7),
            width: 1,
          ),
        ),
        splashRadius: 18,
        padding: EdgeInsets.zero,
        onSelected: (isEnglish) {
          HapticFeedback.selectionClick();
          if (isEnglish) {
            _switchToEnglish();
          } else {
            _switchToArabic();
          }
        },
        itemBuilder: (context) => [
          PopupMenuItem<bool>(
            value: false,
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Expanded(
                  child: Text(
                    context.l10n.arabic,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: !_isEnglish
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: isDarkMode
                          ? Colors.white
                          : const Color(0xFF09090B),
                    ),
                  ),
                ),
                if (!_isEnglish) ...[
                  const SizedBox(width: 8),
                  Icon(
                    Icons.check_rounded,
                    size: 18,
                    color: isDarkMode ? Colors.white : const Color(0xFF09090B),
                  ),
                ],
              ],
            ),
          ),
          const PopupMenuDivider(height: 1),
          PopupMenuItem<bool>(
            value: true,
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Expanded(
                  child: Text(
                    context.l10n.english,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: _isEnglish
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: isDarkMode
                          ? Colors.white
                          : const Color(0xFF09090B),
                    ),
                  ),
                ),
                if (_isEnglish) ...[
                  const SizedBox(width: 8),
                  Icon(
                    Icons.check_rounded,
                    size: 18,
                    color: isDarkMode ? Colors.white : const Color(0xFF09090B),
                  ),
                ],
              ],
            ),
          ),
        ],
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: isDarkMode
                ? const Color(0xFF27272A)
                : const Color(0xFFF4F4F5),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isDarkMode
                  ? const Color(0xFF3F3F46)
                  : const Color(0xFFE4E4E7),
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                currentLanguageLabel,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isDarkMode ? Colors.white : const Color(0xFF09090B),
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 16,
                color: isDarkMode
                    ? const Color(0xFFA1A1AA)
                    : const Color(0xFF71717A),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _getCurrencyName(String code) {
    final isAr = Directionality.of(context) == TextDirection.rtl;
    for (final c in kAllCurrencies) {
      if (c.code == code) {
        return isAr ? c.nameAr : c.nameEn;
      }
    }
    switch (code) {
      case 'USD':
        return context.l10n.currencyUSD;
      case 'EUR':
        return context.l10n.currencyEUR;
      case 'EGP':
        return context.l10n.currencyEGP;
      case 'SAR':
        return context.l10n.currencySAR;
      case 'AED':
        return context.l10n.currencyAED;
      case 'KWD':
        return context.l10n.currencyKWD;
      default:
        return code;
    }
  }

  // Section Container Helper
  Widget _buildSectionContainer({
    required bool isDarkMode,
    required String title,
    required List<Widget> children,
  }) {
    final cardBg = Platform.isIOS
        ? resolveIosSystemColor(
            context,
            CupertinoColors.secondarySystemGroupedBackground,
          )
        : (isDarkMode ? const Color(0xFF141418) : Colors.white);
    final borderColor = isDarkMode
        ? const Color(0xFF27272A)
        : const Color(0xFFE4E4E7);
    final headerColor = isDarkMode
        ? const Color(0xFFA1A1AA)
        : const Color(0xFF71717A);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, right: 4, bottom: 8),
          child: Text(
            title.toUpperCase(),
            style: TextStyle(
              color: headerColor,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Platform.isIOS
                ? null
                : Border.all(color: borderColor, width: 1),
            boxShadow: Platform.isIOS || isDarkMode
                ? null
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.02),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(children: children),
        ),
      ],
    );
  }

  // Setting Item Helper
  Widget _buildSettingTile({
    required bool isDarkMode,
    required IconData icon,
    required Color iconColor,
    required String title,
    String? subtitle,
    Widget? trailing,
    VoidCallback? onTap,
    bool isDanger = false,
    bool showDivider = true,
  }) {
    final pureRed = isDarkMode
        ? const Color(0xFFEF4444)
        : const Color(0xFFDC2626);
    final titleColor = isDanger
        ? pureRed
        : (isDarkMode ? Colors.white : const Color(0xFF09090B));
    final subColor = isDanger
        ? pureRed.withValues(alpha: 0.75)
        : (isDarkMode ? const Color(0xFFA1A1AA) : const Color(0xFF71717A));
    final dividerColor = Platform.isIOS
        ? resolveIosSystemColor(context, CupertinoColors.separator)
        : (isDarkMode ? const Color(0xFF27272A) : const Color(0xFFF1F1F5));
    final chevronColor = isDanger
        ? pureRed
        : (isDarkMode ? const Color(0xFF71717A) : const Color(0xFFA1A1AA));

    final effectiveIconColor = isDanger
        ? pureRed
        : (isDarkMode ? Colors.white : const Color(0xFF09090B));
    final effectiveIconBg = isDanger
        ? pureRed.withValues(alpha: isDarkMode ? 0.15 : 0.10)
        : Platform.isIOS
        ? resolveIosSystemColor(
            context,
            CupertinoColors.tertiarySystemGroupedBackground,
          )
        : (isDarkMode ? const Color(0xFF27272A) : const Color(0xFFF4F4F5));

    return Column(
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            splashFactory: Platform.isIOS ? NoSplash.splashFactory : null,
            splashColor: Platform.isIOS
                ? Colors.transparent
                : (isDarkMode ? Colors.white : Colors.black).withValues(
                    alpha: 0.05,
                  ),
            highlightColor: (isDarkMode ? Colors.white : Colors.black)
                .withValues(alpha: 0.03),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: effectiveIconBg,
                      borderRadius: BorderRadius.circular(11),
                      border: Platform.isIOS
                          ? null
                          : Border.all(
                              color: isDarkMode
                                  ? const Color(0xFF3F3F46)
                                  : const Color(0xFFE4E4E7),
                              width: 0.8,
                            ),
                    ),
                    child: Center(
                      child: Icon(icon, size: 19, color: effectiveIconColor),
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
                            color: titleColor,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.1,
                          ),
                        ),
                        if (subtitle != null && subtitle.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            style: TextStyle(
                              color: subColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (trailing != null)
                    trailing
                  else if (onTap != null)
                    Icon(
                      appForwardIconOf(context),
                      size: 13,
                      color: chevronColor,
                    ),
                ],
              ),
            ),
          ),
        ),
        if (showDivider)
          Padding(
            padding: Platform.isIOS
                ? const EdgeInsetsDirectional.only(start: 68)
                : const EdgeInsets.only(left: 68, right: 16),
            child: Divider(
              height: Platform.isIOS
                  ? 1 / MediaQuery.devicePixelRatioOf(context)
                  : 1,
              thickness: Platform.isIOS
                  ? 1 / MediaQuery.devicePixelRatioOf(context)
                  : 1,
              color: dividerColor,
            ),
          ),
      ],
    );
  }

  // Profile Header Card
  Widget _buildProfileHeader(bool isDarkMode) {
    final cardBg = Platform.isIOS
        ? resolveIosSystemColor(
            context,
            CupertinoColors.secondarySystemGroupedBackground,
          )
        : (isDarkMode ? const Color(0xFF141418) : Colors.white);
    final borderColor = isDarkMode
        ? const Color(0xFF27272A)
        : const Color(0xFFE4E4E7);
    final titleColor = isDarkMode ? Colors.white : const Color(0xFF09090B);
    final subtitleColor = isDarkMode
        ? const Color(0xFFA1A1AA)
        : const Color(0xFF71717A);
    final pillBg = Platform.isIOS
        ? resolveIosSystemColor(
            context,
            CupertinoColors.tertiarySystemGroupedBackground,
          )
        : (isDarkMode ? const Color(0xFF27272A) : const Color(0xFFF4F4F5));
    final pillBorder = isDarkMode
        ? const Color(0xFF3F3F46)
        : const Color(0xFFE4E4E7);
    final pillText = isDarkMode ? Colors.white : const Color(0xFF09090B);

    final initials = _getInitials(_profile?.fullName);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(24),
        border: Platform.isIOS
            ? null
            : Border.all(color: borderColor, width: 1),
        boxShadow: Platform.isIOS || isDarkMode
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: Row(
        children: [
          // Avatar with monochrome ring
          Container(
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isDarkMode
                  ? const Color(0xFF27272A)
                  : const Color(0xFFE4E4E7),
            ),
            child: Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDarkMode
                    ? const Color(0xFF18181B)
                    : const Color(0xFFF4F4F5),
                image: _profile?.profileImageUrl != null
                    ? DecorationImage(
                        image: NetworkImage(_profile!.profileImageUrl!),
                        fit: BoxFit.cover,
                      )
                    : null,
              ),
              child: _profile?.profileImageUrl == null
                  ? Center(
                      child: initials.isNotEmpty
                          ? Text(
                              initials,
                              style: TextStyle(
                                color: titleColor,
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.5,
                              ),
                            )
                          : Icon(
                              Icons.person_rounded,
                              size: 34,
                              color: titleColor,
                            ),
                    )
                  : null,
            ),
          ),
          const SizedBox(width: 16),
          // Name, Email & Edit Button
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _isLoadingProfile
                      ? context.l10n.loading
                      : (_profile?.fullName.isNotEmpty == true
                            ? _profile!.fullName
                            : context.l10n.user),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: titleColor,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  _profile?.email ?? context.l10n.emailPlaceholder,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: subtitleColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                  ),
                ),
                const SizedBox(height: 10),
                // Manage / Edit pill button
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      Navigator.push(
                        context,
                        Platform.isIOS
                            ? CupertinoPageRoute(
                                builder: (context) => ProfileEditScreen(
                                  onProfileUpdated: _onProfileUpdated,
                                ),
                              )
                            : MaterialPageRoute(
                                builder: (context) => ProfileEditScreen(
                                  onProfileUpdated: _onProfileUpdated,
                                ),
                              ),
                      );
                    },
                    borderRadius: BorderRadius.circular(20),
                    splashFactory: Platform.isIOS
                        ? NoSplash.splashFactory
                        : null,
                    splashColor: Platform.isIOS ? Colors.transparent : null,
                    highlightColor: (isDarkMode ? Colors.white : Colors.black)
                        .withValues(alpha: 0.06),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: pillBg,
                        borderRadius: BorderRadius.circular(20),
                        border: Platform.isIOS
                            ? null
                            : Border.all(color: pillBorder, width: 1),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            AppIcons.edit(isIOS: Platform.isIOS),
                            size: 13,
                            color: pillText,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            context.l10n.manage,
                            style: TextStyle(
                              color: pillText,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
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
      ),
    );
  }

  // Subscription / Plans Section
  Widget _buildSubscriptionSection(bool isDarkMode) {
    final badgeColor = isDarkMode
        ? const Color(0xFFF59E0B)
        : const Color(0xFFB45309);
    final badgeBg = badgeColor.withValues(alpha: isDarkMode ? 0.16 : 0.10);

    return _buildSectionContainer(
      isDarkMode: isDarkMode,
      title: context.l10n.subscription,
      children: [
        _buildSettingTile(
          isDarkMode: isDarkMode,
          icon: AppIcons.plans(isIOS: Platform.isIOS),
          iconColor: badgeColor,
          title: context.l10n.plansAndSubscriptions,
          subtitle: context.l10n.plansAndSubscriptionsSubtitle,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'PRO',
                  style: TextStyle(
                    color: badgeColor,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                appForwardIconOf(context),
                size: 13,
                color: isDarkMode
                    ? const Color(0xFF71717A)
                    : const Color(0xFFA1A1AA),
              ),
            ],
          ),
          onTap: () => PlansScreen.open(context),
          showDivider: false,
        ),
      ],
    );
  }

  // App Settings Section
  Widget _buildAppSettings(bool isDarkMode) {
    return _buildSectionContainer(
      isDarkMode: isDarkMode,
      title: context.l10n.app,
      children: [
        _buildSettingTile(
          isDarkMode: isDarkMode,
          icon: AppIcons.appearance(isDark: isDarkMode, isIOS: Platform.isIOS),
          iconColor: isDarkMode
              ? const Color(0xFF8B5CF6)
              : const Color(0xFFF59E0B),
          title: context.l10n.darkMode,
          subtitle: isDarkMode ? context.l10n.dark : context.l10n.light,
          trailing: _buildThemeDropdown(isDarkMode),
        ),
        _buildSettingTile(
          isDarkMode: isDarkMode,
          icon: AppIcons.currency(isIOS: Platform.isIOS),
          iconColor: const Color(0xFF10B981),
          title: context.l10n.currency,
          subtitle: _getCurrencyName(_currencyCode),
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: isDarkMode
                  ? const Color(0xFF27272A)
                  : const Color(0xFFF4F4F5),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isDarkMode
                    ? const Color(0xFF3F3F46)
                    : const Color(0xFFE4E4E7),
                width: 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _currencyCode,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: isDarkMode ? Colors.white : const Color(0xFF09090B),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  appForwardIconOf(context),
                  size: 11,
                  color: isDarkMode
                      ? const Color(0xFFA1A1AA)
                      : const Color(0xFF71717A),
                ),
              ],
            ),
          ),
          onTap: _openCurrencySelection,
          showDivider: true,
        ),
        _buildSettingTile(
          isDarkMode: isDarkMode,
          icon: AppIcons.categories(isIOS: Platform.isIOS),
          iconColor: const Color(0xFF06B6D4),
          title: context.l10n.manageCategories,
          subtitle: context.l10n.manageCategoriesSubtitle,
          onTap: () {
            Navigator.push(
              context,
              Platform.isIOS
                  ? CupertinoPageRoute(
                      builder: (context) => const CategoriesManagementScreen(),
                    )
                  : MaterialPageRoute(
                      builder: (context) => const CategoriesManagementScreen(),
                    ),
            );
          },
          showDivider: false,
        ),
      ],
    );
  }

  // Profile Settings Section
  Widget _buildProfileSettings(bool isDarkMode) {
    return _buildSectionContainer(
      isDarkMode: isDarkMode,
      title: context.l10n.profileSettings,
      children: [
        _buildSettingTile(
          isDarkMode: isDarkMode,
          icon: AppIcons.profile(isIOS: Platform.isIOS),
          iconColor: const Color(0xFF3B82F6),
          title: context.l10n.personalDetails,
          subtitle: context.l10n.updateYourPersonalInformation,
          onTap: () {
            Navigator.push(
              context,
              Platform.isIOS
                  ? CupertinoPageRoute(
                      builder: (context) => ProfileEditScreen(
                        onProfileUpdated: _onProfileUpdated,
                      ),
                    )
                  : MaterialPageRoute(
                      builder: (context) => ProfileEditScreen(
                        onProfileUpdated: _onProfileUpdated,
                      ),
                    ),
            );
          },
        ),
        _buildSettingTile(
          isDarkMode: isDarkMode,
          icon: AppIcons.language(isIOS: Platform.isIOS),
          iconColor: const Color(0xFF06B6D4),
          title: context.l10n.appLanguage,
          subtitle: context.l10n.changeAppLanguage,
          trailing: _buildLanguageButton(),
          showDivider: false,
        ),
      ],
    );
  }

  // Security Settings Section
  Widget _buildSecuritySettings(bool isDarkMode) {
    final hideService = Provider.of<HideBalanceService>(context);
    final appLockService = Provider.of<AppLockService>(context);

    return _buildSectionContainer(
      isDarkMode: isDarkMode,
      title: context.l10n.security,
      children: [
        _buildSettingTile(
          isDarkMode: isDarkMode,
          icon: AppIcons.hideBalance(isIOS: Platform.isIOS),
          iconColor: const Color(0xFFF59E0B),
          title: context.l10n.hideBalances,
          subtitle: context.l10n.hideYourBalancesForPrivacy,
          trailing: _buildAdaptiveGlassSwitch(
            value: hideService.isHidden,
            isDarkMode: isDarkMode,
            onChanged: (value) => hideService.setHidden(value),
          ),
          showDivider: true,
        ),
        _buildSettingTile(
          isDarkMode: isDarkMode,
          icon: AppIcons.security(isIOS: Platform.isIOS),
          iconColor: const Color(0xFF6366F1),
          title: context.l10n.appLock,
          subtitle: context.l10n.appLockSubtitle,
          trailing: _buildAdaptiveGlassSwitch(
            value: appLockService.isEnabled,
            isDarkMode: isDarkMode,
            onChanged: (value) async {
              final success = await appLockService.setAppLock(
                value,
                localizedReason: context.l10n.appLockPrompt,
              );
              if (!success && mounted) {
                final isAvailable =
                    await BiometricService.isDeviceLockAvailable();
                if (!isAvailable && mounted) {
                  MessageService.showWarning(
                    context: context,
                    message: context.l10n.appLockDeviceNotSupported,
                  );
                } else if (mounted) {
                  MessageService.showError(
                    context: context,
                    message: context.l10n.biometricAuthenticationFailed,
                  );
                }
              }
            },
          ),
          showDivider: false,
        ),
      ],
    );
  }

  // About Us Section
  Widget _buildAboutUsSection(bool isDarkMode) {
    return _buildSectionContainer(
      isDarkMode: isDarkMode,
      title: context.l10n.aboutUs,
      children: [
        _buildSettingTile(
          isDarkMode: isDarkMode,
          icon: AppIcons.rate(isIOS: Platform.isIOS),
          iconColor: const Color(0xFFF59E0B),
          title: context.l10n.rateUsOnAppStorePlayStore,
          onTap: _openStore,
        ),
        _buildSettingTile(
          isDarkMode: isDarkMode,
          icon: AppIcons.privacy(isIOS: Platform.isIOS),
          iconColor: const Color(0xFF64748B),
          title: context.l10n.privacyPolicy,
          onTap: _openPrivacyPolicy,
        ),
        _buildSettingTile(
          isDarkMode: isDarkMode,
          icon: AppIcons.terms(isIOS: Platform.isIOS),
          iconColor: const Color(0xFF64748B),
          title: context.l10n.termsConditions,
          onTap: _openTerms,
          showDivider: false,
        ),
      ],
    );
  }

  // Close Account Section
  Widget _buildCloseAccountSection(bool isDarkMode) {
    return _buildSectionContainer(
      isDarkMode: isDarkMode,
      title: context.l10n.account,
      children: [
        _buildSettingTile(
          isDarkMode: isDarkMode,
          icon: AppIcons.delete(isIOS: Platform.isIOS),
          iconColor: const Color(0xFFEF4444),
          title: context.l10n.closeAccount,
          subtitle: context.l10n.permanentlyDeleteYourAccount,
          isDanger: true,
          onTap: _isClosingAccount || _isCheckingCloseAccount
              ? null
              : () => _showCloseAccountDialog(isDarkMode),
          showDivider: false,
        ),
      ],
    );
  }

  Future<void> _showCloseAccountDialog(bool isDarkMode) async {
    if (_isCheckingCloseAccount || _isClosingAccount) return;
    setState(() => _isCheckingCloseAccount = true);
    try {
      final requiresPassword = await AuthRepository()
          .closeAccountRequiresPassword();
      if (!mounted) return;
      if (Platform.isIOS) {
        await _showIosCloseAccountDialog(isDarkMode, requiresPassword);
      } else {
        final passwordController = TextEditingController();
        await _showAndroidCloseAccountDialog(
          isDarkMode,
          passwordController,
          requiresPassword,
        );
        passwordController.dispose();
      }
    } catch (_) {
      if (mounted) {
        MessageService.showError(
          context: context,
          message: context.l10n.closeAccountFailed,
        );
      }
    } finally {
      if (mounted) setState(() => _isCheckingCloseAccount = false);
    }
  }

  Future<void> _showIosCloseAccountDialog(
    bool isDarkMode,
    bool requiresPassword,
  ) async {
    var confirmed = false;
    final actions = [
      DialogAction(
        title: context.l10n.cancel,
        role: DialogActionRole.cancel,
        onPressed: () {},
      ),
      DialogAction(
        title: context.l10n.closeAccountContinue,
        role: DialogActionRole.primary,
        onPressed: () => confirmed = true,
      ),
    ];
    String? password;
    if (requiresPassword) {
      password = await NeoAlertDialog.inputShow(
        context: context,
        title: context.l10n.confirmCloseAccountTitle,
        message: context.l10n.closeAccountConfirmation,
        isDark: isDarkMode,
        input: NeoAlertDialogInput(
          placeholder: context.l10n.closeAccountPasswordHint,
          obscureText: true,
        ),
        actions: actions,
      );
    } else {
      await NeoAlertDialog.show(
        context: context,
        title: context.l10n.confirmCloseAccountTitle,
        message: context.l10n.closeAccountConfirmation,
        isDark: isDarkMode,
        actions: actions,
      );
    }
    if (confirmed && mounted) {
      await _showFinalCloseConfirmation(isDarkMode, password ?? '');
    }
  }

  Future<void> _showAndroidCloseAccountDialog(
    bool isDarkMode,
    TextEditingController passwordController,
    bool requiresPassword,
  ) async {
    final dialogBg = isDarkMode ? const Color(0xFF141418) : Colors.white;

    var confirmed = false;
    var password = '';
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: dialogBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(
            color: isDarkMode
                ? const Color(0xFF27272A)
                : const Color(0xFFE4E4E7),
            width: 1,
          ),
        ),
        title: Text(
          context.l10n.closeAccount,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: isDarkMode ? Colors.white : const Color(0xFF09090B),
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              context.l10n.closeAccountConfirmation,
              style: TextStyle(
                color: isDarkMode
                    ? const Color(0xFFA1A1AA)
                    : const Color(0xFF71717A),
              ),
            ),
            if (requiresPassword) ...[
              const SizedBox(height: 16),
              TextField(
                controller: passwordController,
                obscureText: true,
                decoration: InputDecoration(
                  hintText: context.l10n.closeAccountPasswordHint,
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              context.l10n.cancel,
              style: TextStyle(
                color: isDarkMode
                    ? const Color(0xFFA1A1AA)
                    : const Color(0xFF71717A),
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              password = passwordController.text;
              confirmed = true;
              Navigator.pop(context);
            },
            child: Text(
              context.l10n.closeAccountContinue,
              style: TextStyle(
                color: isDarkMode ? Colors.white : Colors.black,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed && mounted) {
      await _showFinalCloseConfirmation(isDarkMode, password);
    }
  }

  Future<void> _showFinalCloseConfirmation(
    bool isDarkMode,
    String password,
  ) async {
    if (Platform.isIOS) {
      var confirmed = false;
      await NeoAlertDialog.show(
        context: context,
        title: context.l10n.closeAccountFinalTitle,
        message: context.l10n.closeAccountFinalMessage,
        isDark: isDarkMode,
        actions: [
          DialogAction(
            title: context.l10n.cancel,
            role: DialogActionRole.cancel,
            onPressed: () {},
          ),
          DialogAction(
            title: context.l10n.closeAccountFinalAction,
            role: DialogActionRole.destructive,
            onPressed: () => confirmed = true,
          ),
        ],
      );
      if (confirmed && mounted) await _closeAccount(password);
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: isDarkMode ? const Color(0xFF141418) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(
            color: isDarkMode
                ? const Color(0xFF27272A)
                : const Color(0xFFE4E4E7),
          ),
        ),
        title: Text(
          context.l10n.closeAccountFinalTitle,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: isDarkMode ? Colors.white : const Color(0xFF09090B),
          ),
        ),
        content: Text(
          context.l10n.closeAccountFinalMessage,
          style: TextStyle(
            color: isDarkMode
                ? const Color(0xFFA1A1AA)
                : const Color(0xFF71717A),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(context.l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              context.l10n.closeAccountFinalAction,
              style: TextStyle(
                color: isDarkMode
                    ? const Color(0xFFEF4444)
                    : const Color(0xFFDC2626),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) await _closeAccount(password);
  }

  Future<void> _closeAccount(String password) async {
    if (_isClosingAccount) return;
    setState(() => _isClosingAccount = true);
    MessageService.showInfo(
      context: context,
      message: context.l10n.closeAccountDeleting,
    );
    try {
      await AuthRepository().closeAccount(
        password: password.isEmpty ? null : password,
      );
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRoutes.email,
        (route) => false,
      );
    } catch (error) {
      if (!mounted) return;
      MessageService.showError(
        context: context,
        message: error.toString().replaceFirst('Exception: ', '').trim().isEmpty
            ? context.l10n.closeAccountFailed
            : error.toString().replaceFirst('Exception: ', ''),
      );
    } finally {
      if (mounted) setState(() => _isClosingAccount = false);
    }
  }

  Widget _buildLogoutButton(bool isDarkMode) {
    final pureRed = isDarkMode
        ? const Color(0xFFEF4444)
        : const Color(0xFFDC2626);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _showLogoutDialog(isDarkMode),
        borderRadius: BorderRadius.circular(16),
        splashFactory: Platform.isIOS ? NoSplash.splashFactory : null,
        splashColor: Platform.isIOS ? Colors.transparent : null,
        highlightColor: pureRed.withValues(alpha: 0.1),
        child: Container(
          height: 52,
          decoration: BoxDecoration(
            color: pureRed.withValues(alpha: isDarkMode ? 0.12 : 0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: pureRed.withValues(alpha: isDarkMode ? 0.25 : 0.20),
              width: 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                AppIcons.logout(isIOS: Platform.isIOS),
                color: pureRed,
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                context.l10n.logout,
                style: TextStyle(
                  color: pureRed,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showLogoutDialog(bool isDarkMode) {
    if (Platform.isIOS) {
      NeoAlertDialog.show(
        context: context,
        title: context.l10n.logout,
        message: context.l10n.logoutConfirmation,
        actions: [
          NeoDialogAction(
            title: context.l10n.cancel,
            role: NeoDialogActionRole.cancel,
            onPressed: () {},
          ),
          NeoDialogAction(
            title: context.l10n.logout,
            role: NeoDialogActionRole.destructive,
            onPressed: () {
              _logout();
            },
          ),
        ],
      );
    } else {
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(context.l10n.logout),
          content: Text(context.l10n.logoutConfirmation),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(context.l10n.cancel),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                _logout();
              },
              child: Text(
                context.l10n.logout,
                style: const TextStyle(color: Colors.red),
              ),
            ),
          ],
        ),
      );
    }
  }

  void _logout() async {
    try {
      await AuthRepository().logout();
    } catch (_) {
      await SharedPrefs.removeAuthToken();
      await SharedPrefs.removeUserData();
    }

    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(
      context,
      AppRoutes.email,
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return SingleChildScrollView(
      controller: _effectiveScrollController,
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: ResponsiveWrapper(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // iOS Authentic Large Title with smooth fade and upward drift on scroll
            AnimatedBuilder(
              animation: _effectiveScrollController,
              builder: (context, child) {
                final offset = _effectiveScrollController.hasClients
                    ? _effectiveScrollController.offset
                    : 0.0;
                final isAr =
                    Localizations.localeOf(context).languageCode == 'ar';
                final t = (offset / 55.0).clamp(0.0, 1.0);
                final curve = Curves.easeOutCubic.transform(t);
                final deltaX = isAr ? -curve * 90.0 : curve * 90.0;
                final deltaY = offset > 0 ? -offset * 0.35 : 0.0;
                final scale = 1.0 - curve * 0.35;
                final opacity = (1.0 - (offset - 15.0) / 40.0).clamp(0.0, 1.0);

                return Transform.translate(
                  offset: Offset(deltaX, deltaY),
                  child: Transform.scale(
                    scale: scale,
                    alignment: isAr
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Opacity(opacity: opacity, child: child),
                  ),
                );
              },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 2, 4, 16),
                child: Text(
                  context.l10n.settings,
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                    height: 1.15,
                    color: isDarkMode ? Colors.white : const Color(0xFF09090B),
                  ),
                ),
              ),
            ),

            // Profile Card Header
            _buildProfileHeader(isDarkMode),
            const SizedBox(height: 24),

            // Subscription / Plans Section
            _buildSubscriptionSection(isDarkMode),
            const SizedBox(height: 24),

            // App Section
            _buildAppSettings(isDarkMode),
            const SizedBox(height: 24),

            // Profile Settings Section
            _buildProfileSettings(isDarkMode),
            const SizedBox(height: 24),

            // Security Section
            _buildSecuritySettings(isDarkMode),
            const SizedBox(height: 24),

            // About Us Section
            _buildAboutUsSection(isDarkMode),
            const SizedBox(height: 24),

            // Close Account Section
            _buildCloseAccountSection(isDarkMode),
            const SizedBox(height: 28),

            // Logout Button
            _buildLogoutButton(isDarkMode),
            const SizedBox(height: 36),
          ],
        ),
      ),
    );
  }
}
