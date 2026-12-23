import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:neo_cupertino/neo_cupertino.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:my_wallet/core/extensions/context_extensions.dart';
import 'package:my_wallet/core/themes/app_icons.dart';
import 'package:my_wallet/core/widgets/app_progress_indicator.dart';
import 'package:my_wallet/features/wallet/data/models/voice_expense_model.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';

class VoiceExpenseButton extends StatefulWidget {
  final Function(VoiceExpenseResult result) onResult;
  final bool isDarkMode;

  final bool isCircular;

  const VoiceExpenseButton({
    super.key,
    required this.onResult,
    required this.isDarkMode,
    this.isCircular = false,
    this.isInHero = false,
  });

  final bool isInHero;

  @override
  State<VoiceExpenseButton> createState() => _VoiceExpenseButtonState();
}

class _VoiceExpenseButtonState extends State<VoiceExpenseButton>
    with SingleTickerProviderStateMixin {
  final SpeechToText _speech = SpeechToText();
  final WalletRepository _repo = WalletRepository();

  bool _isListening = false;
  bool _isProcessing = false;
  bool _hasProcessed = false;
  String _recognizedText = '';
  bool _speechInitialized = false;
  bool _usingOnDevice = false;
  bool _retryingRecognition = false;
  bool _didFallbackToNetwork = false;
  DateTime? _lastStartTapAt;
  Timer? _listenWatchdog;
  Future<void>? _initialization;
  bool _starting = false;

  late bool _isArabic;
  late String _selectedLocale;
  late AnimationController _pulseController;

  bool _localeInitialized = false;

  @override
  void initState() {
    super.initState();
    _isArabic = true;
    _selectedLocale = 'ar_EG';

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    _initialization = _initSpeech();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_localeInitialized) {
      final appLocale = Localizations.localeOf(context);
      _isArabic = appLocale.languageCode == 'ar';
      _selectedLocale = _isArabic ? 'ar_EG' : 'en_US';
      _localeInitialized = true;
    }
  }

  void _startPulse() {
    if (!_pulseController.isAnimating) {
      _pulseController.repeat(reverse: true);
    }
  }

  void _stopPulse() {
    if (_pulseController.isAnimating) {
      _pulseController.stop();
    }
    _pulseController.value = 0;
  }

  void _cancelWatchdog() {
    _listenWatchdog?.cancel();
    _listenWatchdog = null;
  }

  void _resetListeningState() {
    _cancelWatchdog();
    _stopPulse();
    _usingOnDevice = false;
    _retryingRecognition = false;
    _didFallbackToNetwork = false;
    if (mounted) {
      setState(() => _isListening = false);
    } else {
      _isListening = false;
    }
  }

  Future<void> _safeStopSpeech() async {
    try {
      await _speech.stop().timeout(const Duration(seconds: 2));
    } catch (_) {}
  }

  Future<void> _safeCancelSpeech() async {
    try {
      await _speech.cancel().timeout(const Duration(seconds: 2));
    } catch (_) {}
  }

  Future<void> _initSpeech() async {
    try {
      final available = await _speech
          .initialize(
            onError: (error) {
              debugPrint('Speech error: ${error.errorMsg}');
              if (_usingOnDevice &&
                  !_didFallbackToNetwork &&
                  _recognizedText.isEmpty &&
                  _isListening &&
                  !_hasProcessed) {
                _didFallbackToNetwork = true;
                _retryingRecognition = true;
                _usingOnDevice = false;
                Future.microtask(() async {
                  try {
                    await _safeCancelSpeech();
                    if (mounted && _isListening && !_hasProcessed) {
                      await _listen(onDevice: false);
                    }
                  } catch (_) {
                    _resetListeningState();
                  } finally {
                    _retryingRecognition = false;
                  }
                });
                return;
              }
              if (_recognizedText.isNotEmpty &&
                  _isListening &&
                  !_hasProcessed) {
                _stopAndProcess();
              } else {
                _resetListeningState();
              }
            },
            onStatus: (status) {
              debugPrint('Speech status: $status');
              if (!_retryingRecognition &&
                  !_hasProcessed &&
                  (status == 'done' || status == 'notListening') &&
                  _isListening) {
                _stopAndProcess();
              }
            },
          )
          .timeout(const Duration(seconds: 8));
      if (mounted) setState(() => _speechInitialized = available);
    } catch (_) {
      if (mounted) setState(() => _speechInitialized = false);
    }
  }

  void _toggleLanguage() {
    if (_isListening) return;
    setState(() {
      _isArabic = !_isArabic;
      _selectedLocale = _isArabic ? 'ar_EG' : 'en_US';
    });
  }

  Future<void> _startListening() async {
    final now = DateTime.now();
    if (_starting || _isListening || _isProcessing || _retryingRecognition) {
      return;
    }
    if (_lastStartTapAt != null &&
        now.difference(_lastStartTapAt!) < const Duration(milliseconds: 500)) {
      return;
    }
    _lastStartTapAt = now;

    _starting = true;
    try {
      await _initialization;
      if (!_speechInitialized && mounted) {
        _initialization = _initSpeech();
        await _initialization;
      }
    } finally {
      _starting = false;
    }
    if (!mounted) return;
    if (!_speechInitialized) {
      widget.onResult(
        VoiceExpenseResult(
          isSuccess: false,
          errorMessage: context.l10n.voiceAnalysisFailed,
        ),
      );
      return;
    }

    setState(() {
      _isListening = true;
      _recognizedText = '';
      _hasProcessed = false;
    });
    _startPulse();
    _cancelWatchdog();
    _listenWatchdog = Timer(const Duration(seconds: 13), () {
      if (mounted && _isListening && !_hasProcessed) {
        _stopAndProcess();
      }
    });

    _didFallbackToNetwork = false;
    _usingOnDevice = true;
    try {
      await _listen(onDevice: true);
      if (!_retryingRecognition &&
          !_didFallbackToNetwork &&
          !_hasProcessed &&
          _speech.isNotListening &&
          mounted &&
          _isListening &&
          _recognizedText.isEmpty) {
        _didFallbackToNetwork = true;
        _usingOnDevice = false;
        await _safeCancelSpeech();
        await _listen(onDevice: false);
      }
    } catch (_) {
      if (!_didFallbackToNetwork && !_hasProcessed && mounted && _isListening) {
        _didFallbackToNetwork = true;
        _usingOnDevice = false;
        try {
          await _safeCancelSpeech();
          await _listen(onDevice: false);
        } catch (_) {
          _resetListeningState();
        }
      } else {
        _resetListeningState();
      }
    }
  }

  Future<void> _listen({required bool onDevice}) async {
    await _speech.listen(
      onResult: (result) {
        if (!mounted || !_isListening || _hasProcessed || _retryingRecognition) {
          return;
        }
        if (mounted) setState(() => _recognizedText = result.recognizedWords);
        if (result.finalResult && !_hasProcessed) {
          _stopAndProcess();
        }
      },
      localeId: _selectedLocale,
      listenFor: const Duration(seconds: 10),
      pauseFor: const Duration(seconds: 3),
      listenOptions: SpeechListenOptions(
        partialResults: true,
        cancelOnError: true,
        onDevice: onDevice,
      ),
    );
  }

  Future<void> _stopAndProcess() async {
    if (_hasProcessed) return;
    if (!_isListening && _recognizedText.isEmpty) return;

    final serverErrorMsg = context.l10n.serverConnectionFailed;
    _hasProcessed = true;
    _cancelWatchdog();
    _stopPulse();
    _usingOnDevice = false;
    _retryingRecognition = false;
    _didFallbackToNetwork = false;

    if (mounted) {
      setState(() {
        _isListening = false;
        _isProcessing = _recognizedText.isNotEmpty;
      });
    }

    await _safeStopSpeech();
    if (!mounted) return;

    if (_recognizedText.isNotEmpty) {
      try {
        final clientRequestId =
            'voice-${DateTime.now().microsecondsSinceEpoch}-${_recognizedText.hashCode}';
        final result = await _repo
            .parseVoiceText(
              _recognizedText,
              language: _isArabic ? 'ar' : 'en',
              clientRequestId: clientRequestId,
            )
            .timeout(const Duration(seconds: 15));
        if (!mounted) return;
        widget.onResult(
          VoiceExpenseResult(
            amount: result.amount,
            transactionType: result.transactionType,
            categoryId: result.categoryId,
            categoryNameAr: result.categoryNameAr,
            categoryNameEn: result.categoryNameEn,
            title: result.title,
            note: null,
            isSuccess: result.isSuccess,
            errorMessage: result.errorMessage,
            suggestedAccountId: result.suggestedAccountId,
            analysisId: result.analysisId,
            parseSource: result.parseSource,
            transactionDate: result.transactionDate,
          ),
        );
      } catch (e) {
        if (!mounted) return;
        widget.onResult(
          VoiceExpenseResult(isSuccess: false, errorMessage: serverErrorMsg),
        );
      }
    }

    if (mounted) setState(() => _isProcessing = false);
  }

  @override
  void dispose() {
    _cancelWatchdog();
    _pulseController.dispose();
    _safeStopSpeech();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDarkMode;

    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, child) {
        if (widget.isCircular) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              (widget.isInHero && Platform.isIOS)
                  ? GestureDetector(
                      onLongPress: _toggleLanguage,
                      child: GlassButton.custom(
                        onTap: _isListening ? _stopAndProcess : _startListening,
                        width: 52,
                        height: 52,
                        shape: const LiquidOval(),
                        useOwnLayer: true,
                        settings: LiquidGlassSettings(
                          thickness: 16,
                          blur: 10,
                          glassColor: _isListening
                              ? const Color(0xFFF43F5E).withValues(alpha: 0.28)
                              : (isDark
                                    ? Colors.white.withValues(alpha: 0.18)
                                    : Colors.white.withValues(alpha: 0.22)),
                        ),
                        glowColor: _isListening
                            ? const Color(0xFFF43F5E)
                            : null,
                        child: Center(
                          child: _isProcessing
                              ? const AppProgressIndicator.small(
                                  color: Colors.white,
                                )
                              : Icon(
                                  _isListening
                                      ? AppIcons.stop(isIOS: Platform.isIOS)
                                      : AppIcons.mic(isIOS: Platform.isIOS),
                                  color: _isListening
                                      ? const Color(0xFFF43F5E)
                                      : Colors.white,
                                  size: 22,
                                ),
                        ),
                      ),
                    )
                  : Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: _isListening ? _stopAndProcess : _startListening,
                        onLongPress: _toggleLanguage,
                        borderRadius: BorderRadius.circular(28),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: _isListening
                                ? const Color(
                                    0xFFF43F5E,
                                  ).withValues(alpha: 0.22)
                                : (isDark
                                      ? const Color(0xFF18181B)
                                      : const Color(0xFFF4F4F5)),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _isListening
                                  ? const Color(0xFFF43F5E)
                                  : (isDark
                                        ? const Color(0xFF27272A)
                                        : const Color(0xFFE4E4E7)),
                              width: _isListening ? 1.5 : 1.0,
                            ),
                            boxShadow: _isListening
                                ? [
                                    BoxShadow(
                                      color: const Color(0xFFF43F5E).withValues(
                                        alpha: 0.25 * _pulseController.value,
                                      ),
                                      blurRadius: 10,
                                      spreadRadius: 2,
                                    ),
                                  ]
                                : null,
                          ),
                          child: Center(
                            child: _isProcessing
                                ? AppProgressIndicator.small(
                                    color: isDark ? Colors.white : Colors.black,
                                  )
                                : Icon(
                                    _isListening
                                        ? AppIcons.stop(isIOS: Platform.isIOS)
                                        : AppIcons.mic(isIOS: Platform.isIOS),
                                    color: _isListening
                                        ? const Color(0xFFF43F5E)
                                        : (isDark
                                              ? Colors.white
                                              : Colors.black),
                                    size: 22,
                                  ),
                          ),
                        ),
                      ),
                    ),
              const SizedBox(height: 6),
              Text(
                _isListening ? context.l10n.listening : context.l10n.voice,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: widget.isInHero
                      ? FontWeight.w700
                      : FontWeight.w600,
                  color: _isListening
                      ? const Color(0xFFF43F5E)
                      : (widget.isInHero
                            ? Colors.white
                            : (isDark ? Colors.grey[400] : Colors.grey[600])),
                  shadows: (widget.isInHero && !isDark && !_isListening)
                      ? [
                          Shadow(
                            color: Colors.black.withValues(alpha: 0.60),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ]
                      : null,
                ),
              ),
            ],
          );
        }

        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: _isListening ? _stopAndProcess : _startListening,
            borderRadius: BorderRadius.circular(14),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: _isListening
                    ? const Color(0xFFF43F5E).withValues(alpha: 0.18)
                    : (isDark
                          ? const Color(0xFF18181B)
                          : const Color(0xFFF4F4F5)),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _isListening
                      ? const Color(0xFFF43F5E)
                      : (isDark
                            ? const Color(0xFF27272A)
                            : const Color(0xFFE4E4E7)),
                  width: _isListening ? 1.5 : 1.0,
                ),
                boxShadow: _isListening
                    ? [
                        BoxShadow(
                          color: const Color(
                            0xFFF43F5E,
                          ).withValues(alpha: 0.25 * _pulseController.value),
                          blurRadius: 10,
                          spreadRadius: 2,
                        ),
                      ]
                    : null,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _isProcessing
                      ? AppProgressIndicator(
                          size: 16,
                          strokeWidth: 2,
                          color: isDark ? Colors.white : Colors.black,
                        )
                      : Icon(
                          _isListening
                              ? AppIcons.stop(isIOS: Platform.isIOS)
                              : AppIcons.mic(isIOS: Platform.isIOS),
                          color: _isListening
                              ? const Color(0xFFF43F5E)
                              : (isDark ? Colors.white : Colors.black),
                          size: 16,
                        ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      _isListening
                          ? context.l10n.listening
                          : context.l10n.voice,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _isListening
                            ? const Color(0xFFF43F5E)
                            : (isDark ? Colors.white : Colors.black),
                        letterSpacing: -0.1,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _toggleLanguage,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF27272A)
                            : const Color(0xFFE4E4E7),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        _isArabic ? 'AR' : 'EN',
                        style: TextStyle(
                          fontSize: 8,
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white70 : Colors.black87,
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
  }
}
