import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/presentation/screens/ask_chat_screen.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/ask_chat_models.dart';

class AskTab extends StatefulWidget {
  const AskTab({super.key, this.onIntroChanged});
  final ValueChanged<bool>? onIntroChanged;
  @override
  State<AskTab> createState() => _AskTabState();
}

class _AskTabState extends State<AskTab> with AutomaticKeepAliveClientMixin {
  bool? _seen;
  bool _animateWelcome = false;
  String? _firstName;
  late final String _scope;
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scope = AskHistoryStore.currentUserScope;
    try {
      final data =
          jsonDecode(SharedPrefs.userData ?? '{}') as Map<String, dynamic>;
      final name = (data['fullName'] ?? data['userName'] ?? '')
          .toString()
          .trim();
      if (name.isNotEmpty) _firstName = name.split(RegExp(r'\s+')).first;
    } catch (_) {}
    try {
      _seen = SharedPrefs.getBoolValue('ask_intro_seen_$_scope') ?? false;
    } catch (_) {
      _seen = false;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onIntroChanged?.call(!(_seen ?? false));
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_seen == true) return;
    precacheImage(
      const AssetImage('assets/icons/mahfouz_mono.png'),
      context,
    );
    precacheImage(const AssetImage('assets/icons/mahfouz_body.png'), context);
    precacheImage(const AssetImage('assets/icons/mahfouz_arm.png'), context);
  }

  Future<void> _continue() async {
    setState(() {
      _seen = true;
      _animateWelcome = true;
    });
    widget.onIntroChanged?.call(false);
    await SharedPrefs.setBool('ask_intro_seen_$_scope', true);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_seen!) {
      return AskChatScreen(
        embedded: true,
        firstName: _firstName,
        animateWelcome: _animateWelcome,
      );
    }
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    final fg = dark ? Colors.white : const Color(0xFF18181B);
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: dark
                ? [
                    const Color(0xFF09090B),
                    const Color(0xFF27272A),
                    const Color(0xFF111114),
                  ]
                : [
                    const Color(0xFF18181B),
                    const Color(0xFF77777D),
                    const Color(0xFFF9F9FA),
                  ],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(24, 20, 24, 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - 44).clamp(
                    0,
                    double.infinity,
                  ),
                ),
                child: TweenAnimationBuilder<double>(
                  duration: const Duration(milliseconds: 480),
                  curve: Curves.easeOutCubic,
                  tween: Tween(begin: 0, end: 1),
                  builder: (context, value, child) => Opacity(
                    opacity: value,
                    child: Transform.translate(
                      offset: Offset(0, 14 * (1 - value)),
                      child: child,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(height: 20),
                      Align(
                        alignment: Alignment.center,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 260),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 16,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.16),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.16),
                                  ),
                                  borderRadius: BorderRadius.circular(22),
                                ),
                                child: Text(
                                  ar
                                      ? 'أقدر أساعدك في إيه؟'
                                      : 'How can I help?',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 19,
                                    height: 1.25,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: 5,
                                  right: 26,
                                ),
                                child: Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.25),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const _WavingMascot(),
                      const SizedBox(height: 40),
                      Text(
                        ar ? 'اتعرف على محفوظ' : 'Meet Mahfouz',
                        style: TextStyle(
                          color: fg,
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        ar
                            ? 'مساعدك المالي. اسأله عن مصاريفك وحساباتك وخططك.'
                            : 'Your money assistant. Ask about your spending, accounts and plans.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: dark
                              ? Colors.white70
                              : const Color(0xFF66666D),
                          fontSize: 16,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 28),
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: fg,
                            foregroundColor: dark ? Colors.black : Colors.white,
                          ),
                          onPressed: _continue,
                          child: Text(
                            ar ? 'متابعة' : 'Continue',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WavingMascot extends StatefulWidget {
  const _WavingMascot();

  @override
  State<_WavingMascot> createState() => _WavingMascotState();
}

class _WavingMascotState extends State<_WavingMascot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = reduceMotion ? 1.0 : _controller.value;
        final wave = math.sin(t * math.pi * 5) * (1 - t);
        final lift = math.sin(t * math.pi) * 7;
        return SizedBox(
          width: 285,
          height: 285,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                bottom: 29,
                child: Container(
                  width: 120,
                  height: 14,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(100),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.20),
                        blurRadius: 18,
                        spreadRadius: 3,
                      ),
                    ],
                  ),
                ),
              ),
              Transform.translate(
                offset: Offset(0, -lift),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Image.asset(
                      'assets/icons/mahfouz_body.png',
                      width: 285,
                      height: 285,
                      fit: BoxFit.contain,
                      cacheWidth: 600,
                    ),
                    Transform.rotate(
                      alignment: const Alignment(-0.5, 0.1),
                      angle: wave * 0.22,
                      child: Image.asset(
                        'assets/icons/mahfouz_arm.png',
                        width: 285,
                        height: 285,
                        fit: BoxFit.contain,
                        cacheWidth: 600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
