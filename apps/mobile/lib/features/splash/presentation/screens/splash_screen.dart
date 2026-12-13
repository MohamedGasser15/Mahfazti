import 'package:flutter/material.dart';
import 'package:my_wallet/core/constants/app_routes.dart';
import 'package:my_wallet/core/data/offline_session_service.dart';

class SplashScreen extends StatefulWidget {
  final Function(Locale) onLocaleChanged;

  const SplashScreen({super.key, required this.onLocaleChanged});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkAuthStatus());
  }

  Future<void> _checkAuthStatus() async {
    if (!mounted) return;
    final destinationFuture = _resolveDestination();
    await Future<void>.delayed(const Duration(seconds: 1));
    final destination = await destinationFuture;
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed(destination);
  }

  Future<String> _resolveDestination() async {
    try {
      final session = await OfflineSessionService.evaluateStartupSession();
      return session.route;
    } catch (_) {
      return AppRoutes.email;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Scaffold(
        backgroundColor: isDark ? Colors.black : Colors.white,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Image.asset(
                    isDark
                        ? 'assets/icons/mahfazti-logo-light.png'
                        : 'assets/icons/mahfazti-logo-dark.png',
                    width: 84,
                    height: 84,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                  ),
                ),
                const SizedBox(width: 18),
                Text(
                  'Mahfazti',
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 36,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -1.3,
                    height: 1,
                  ).copyWith(color: isDark ? Colors.white : Colors.black),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
