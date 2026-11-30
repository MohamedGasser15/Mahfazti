import 'dart:io';
import 'package:flutter/material.dart';
import 'package:my_wallet/core/widgets/native_ios_tab_bar.dart';
import 'package:my_wallet/core/extensions/context_extensions.dart';
import 'package:my_wallet/core/utils/navigation_service.dart';
import 'package:my_wallet/features/wallet/presentation/screens/analytics_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/ask_tab.dart';
import 'package:my_wallet/features/wallet/presentation/screens/budgets_tab.dart';
import 'package:my_wallet/features/wallet/presentation/screens/home_tab.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;
  final PageController _pageController = PageController();
  final ValueNotifier<int> _openMonthlyBudgetTrigger = ValueNotifier<int>(0);

  @override
  void dispose() {
    _openMonthlyBudgetTrigger.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _navigateToTab(int index) {
    setState(() => _currentIndex = index);
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeInOutCubic,
    );
  }

  void _openMonthlyBudgetSetup() {
    _navigateToTab(2);
    Future.delayed(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      _openMonthlyBudgetTrigger.value++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final isIOS = Platform.isIOS;
    final l10n = context.l10n;

    final isRtl = Directionality.of(context) == TextDirection.rtl;

    final baseTabItems = [
      NativeTabBarItem(
        icon: 'wallet.bifold',
        selectedIcon: 'wallet.bifold.fill',
        title: l10n.wallet,
      ),
      NativeTabBarItem(
        icon: 'chart.line.uptrend.xyaxis',
        selectedIcon: 'chart.line.uptrend.xyaxis',
        title: l10n.analytics,
      ),
      NativeTabBarItem(
        icon: 'chart.bar.xaxis',
        selectedIcon: 'chart.bar.xaxis',
        title: l10n.budgets,
      ),
      NativeTabBarItem(
        icon: 'sparkles',
        selectedIcon: 'sparkles',
        title: isRtl ? 'اسأل' : 'Ask',
      ),
    ];
    final displayItems = isRtl ? baseTabItems.reversed.toList() : baseTabItems;
    final activeIndex = isRtl ? 3 - _currentIndex : _currentIndex;

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBody: isIOS,
      resizeToAvoidBottomInset: !isIOS,
      bottomNavigationBar: isIOS
          ? null
          : _buildAndroidNavigationBar(context, isDarkMode),
      body: Stack(
        children: [
          PageView(
            controller: _pageController,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              RepaintBoundary(
                child: HomeTab(
                  onNavigateToTab: _navigateToTab,
                  onOpenMonthlyBudgetSetup: _openMonthlyBudgetSetup,
                ),
              ),
              const RepaintBoundary(child: AnalyticsScreen()),
              RepaintBoundary(
                child: BudgetsTab(
                  openMonthlyBudgetTrigger: _openMonthlyBudgetTrigger,
                ),
              ),
              const RepaintBoundary(child: AskTab()),
            ],
          ),
          if (isIOS)
            ValueListenableBuilder<bool>(
              valueListenable: NavigationService.isModalOpenNotifier,
              builder: (context, isModalOpen, child) {
                return AnimatedPositioned(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.fastOutSlowIn,
                  left: 2,
                  right: 2,
                  bottom: isModalOpen ? -110.0 : 0.0,
                  child: IgnorePointer(ignoring: isModalOpen, child: child!),
                );
              },
              child: NativeIosTabBar(
                key: ValueKey('tab_bar_${isRtl}_$isDarkMode'),
                items: displayItems,
                currentIndex: activeIndex,
                isDark: isDarkMode,
                tintColor: isDarkMode ? Colors.white : const Color(0xFF18181B),
                onTap: (index) {
                  final targetIndex = isRtl ? (3 - index) : index;
                  _navigateToTab(targetIndex);
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _askIcon(double size) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.26),
      child: Image.asset(
        'assets/icons/siri_ai.png',
        width: size,
        height: size,
        filterQuality: FilterQuality.high,
        errorBuilder: (_, _, _) => Icon(Icons.auto_awesome_rounded, size: size),
      ),
    );
  }

  Widget _buildAndroidNavigationBar(BuildContext context, bool isDarkMode) {
    final l10n = context.l10n;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';

    return Container(
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF141418) : Colors.white,
        border: Border(
          top: BorderSide(
            color: isDarkMode
                ? const Color(0xFF27272A)
                : const Color(0xFFE4E4E7),
            width: 0.8,
          ),
        ),
      ),
      child: NavigationBarTheme(
        data: NavigationBarThemeData(
          height: 68,
          backgroundColor: Colors.transparent,
          elevation: 0,
          indicatorColor: isDarkMode ? Colors.white : const Color(0xFFF4F4F5),
          indicatorShape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: isDarkMode
                ? BorderSide.none
                : const BorderSide(color: Color(0xFFE4E4E7), width: 0.8),
          ),
          iconTheme: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return IconThemeData(
                color: isDarkMode ? Colors.black : const Color(0xFF18181B),
                size: 22,
              );
            }
            return IconThemeData(
              color: isDarkMode ? Colors.white54 : const Color(0xFF71717A),
              size: 22,
            );
          }),
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return TextStyle(
                color: isDarkMode ? Colors.white : const Color(0xFF18181B),
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
              );
            }
            return TextStyle(
              color: isDarkMode ? Colors.white54 : const Color(0xFF71717A),
              fontSize: 12,
              fontWeight: FontWeight.w500,
              letterSpacing: 0.2,
            );
          }),
        ),
        child: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: (index) {
            _navigateToTab(index);
          },
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.account_balance_wallet_outlined),
              selectedIcon: const Icon(Icons.account_balance_wallet_rounded),
              label: l10n.wallet,
            ),
            NavigationDestination(
              icon: const Icon(Icons.show_chart_rounded),
              selectedIcon: const Icon(Icons.ssid_chart_rounded),
              label: l10n.analytics,
            ),
            NavigationDestination(
              icon: const Icon(Icons.savings_outlined),
              selectedIcon: const Icon(Icons.savings_rounded),
              label: l10n.budgets,
            ),
            NavigationDestination(
              icon: _askIcon(24),
              selectedIcon: _askIcon(26),
              label: context.l10n.ask,
            ),
          ],
        ),
      ),
    );
  }
}
