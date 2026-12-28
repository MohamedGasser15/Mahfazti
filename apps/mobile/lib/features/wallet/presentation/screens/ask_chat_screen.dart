import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:image_picker/image_picker.dart';
import 'package:my_wallet/core/extensions/context_extensions.dart';
import 'package:flutter/services.dart';

import 'package:my_wallet/core/themes/app_icons.dart';
import 'package:my_wallet/features/wallet/data/repositories/ai_financial_repository.dart';
import 'package:neo_cupertino/neo_cupertino.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/ask_chat_models.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/ask_history_drawer.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/ask_name_sheet.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/mahfouz_mascot.dart';

/// Full-screen conversation with the assistant.
class AskChatScreen extends StatefulWidget {
  final bool embedded;
  final bool animateWelcome;
  final String? firstName;
  final String? initialPrompt;
  final List<AskMessage>? initialMessages;
  final String? conversationId;

  const AskChatScreen({
    super.key,
    this.embedded = false,
    this.animateWelcome = false,
    this.firstName,
    this.initialPrompt,
    this.initialMessages,
    this.conversationId,
  });

  @override
  State<AskChatScreen> createState() => _AskChatScreenState();
}

class _AskChatScreenState extends State<AskChatScreen> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final ScrollController _scroll = ScrollController();
  final GlobalKey _composerKey = GlobalKey();
  double _composerHeight = 0;
  bool _composerMeasureScheduled = false;
  final AiFinancialRepository _aiRepo = AiFinancialRepository();

  final List<AskMessage> _messages = [];
  final TimeOfDay _welcomeTime = TimeOfDay.now();
  late String _assistantName = _readAssistantName();
  late final String _userScope = AskHistoryStore.currentUserScope;
  String? _activeConversationId;
  String? _pendingWelcomeMessage;
  int _conversationEpoch = 0;
  XFile? _selectedPhoto;

  String _readAssistantName() {
    try {
      return SharedPrefs.assistantName;
    } catch (_) {
      return 'محفوظ';
    }
  }

  bool? _liked;
  bool _showDislikeReasons = false;
  Timer? _feedbackScrollTimer;
  bool _copied = false;
  Timer? _copiedTimer;
  bool _isTyping = false;
  bool _showFollowUps = false;
  bool _welcomeTyping = false;
  Timer? _welcomeTimer;

  Timer? _streamTimer;
  String _pendingReply = '';
  int _streamIndex = 0;

  bool _historyOpen = false;
  bool _inputFocused = false;
  bool _isActivelyTyping = false;
  bool _isStreamingReply = false;
  bool _ignoreTextChange = false;
  String _lastInputText = '';
  Timer? _typingIdleTimer;
  MahfouzMood? _transientMood;
  Timer? _transientMoodTimer;

  bool get _isAr => Localizations.localeOf(context).languageCode == 'ar';
  String get _displayName =>
      !_isAr && _assistantName == 'محفوظ' ? 'Mahfouz' : _assistantName;

  String _welcomeText() {
    final greeting = widget.firstName == null
        ? context.l10n.heyThere
        : (_isAr ? 'أهلاً ${widget.firstName}.' : 'Hey ${widget.firstName}.');
    return _isAr
        ? '$greeting أنا $_displayName، مساعدك المالي. اسألني عن مصاريفك أو حساباتك.'
        : '$greeting I’m $_displayName, your money assistant. Ask me about your spending or accounts.';
  }

  void _triggerMascotMood(MahfouzMood mood, Duration duration) {
    if (!mounted) return;
    if (_transientMood != null &&
        mahfouzMoodPriority(mood) < mahfouzMoodPriority(_transientMood!)) {
      return;
    }
    _transientMoodTimer?.cancel();
    setState(() => _transientMood = mood);
    _transientMoodTimer = Timer(duration, () {
      if (!mounted) return;
      setState(() => _transientMood = null);
    });
  }

  void _onFocusChanged() {
    final focused = _focusNode.hasFocus;
    if (_inputFocused == focused) return;
    if (!focused) {
      _typingIdleTimer?.cancel();
      if (mounted) {
        setState(() {
          _inputFocused = false;
          _isActivelyTyping = false;
        });
      }
      return;
    }
    if (mounted) {
      setState(() => _inputFocused = true);
    }
  }

  void _onInputTextChanged() {
    final nextText = _controller.text;
    if (_ignoreTextChange) {
      _lastInputText = nextText;
      return;
    }
    if (nextText == _lastInputText) return;
    _lastInputText = nextText;

    if (!_focusNode.hasFocus) return;

    if (nextText.isEmpty) {
      _typingIdleTimer?.cancel();
      if (_isActivelyTyping && mounted) {
        setState(() => _isActivelyTyping = false);
      }
      return;
    }

    if (!_isActivelyTyping && mounted) {
      setState(() => _isActivelyTyping = true);
    }
    _typingIdleTimer?.cancel();
    _typingIdleTimer = Timer(const Duration(milliseconds: 1200), () {
      if (mounted && _isActivelyTyping) {
        setState(() => _isActivelyTyping = false);
      }
    });
  }

  void _setControllerTextSilently(String value) {
    _ignoreTextChange = true;
    _controller.text = value;
    _lastInputText = value;
    _ignoreTextChange = false;
  }

  void _clearControllerSilently() {
    _ignoreTextChange = true;
    _controller.clear();
    _lastInputText = '';
    _ignoreTextChange = false;
    _typingIdleTimer?.cancel();
    _isActivelyTyping = false;
  }

  Future<void> _pickPhoto(ImageSource source) async {
    final ar = _isAr;
    try {
      final image = await ImagePicker().pickImage(
        source: source,
        imageQuality: 85,
      );
      if (mounted && image != null) {
        setState(() => _selectedPhoto = image);
        _triggerMascotMood(
          MahfouzMood.photoAdded,
          const Duration(milliseconds: 850),
        );
      }
    } catch (_) {
      if (mounted) {
        _triggerMascotMood(
          MahfouzMood.error,
          const Duration(milliseconds: 1000),
        );
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ar
                  ? 'تعذر فتح الصور أو الكاميرا.'
                  : 'Could not open photos or camera.',
            ),
          ),
        );
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _activeConversationId = widget.conversationId;
    _focusNode.addListener(_onFocusChanged);
    _controller.addListener(_onInputTextChanged);
    if (widget.animateWelcome) {
      _welcomeTyping = true;
      _welcomeTimer = Timer(const Duration(milliseconds: 1100), () {
        if (mounted) setState(() => _welcomeTyping = false);
      });
    }

    if (widget.initialMessages != null && widget.initialMessages!.isNotEmpty) {
      _messages.addAll(widget.initialMessages!);
      if (widget.conversationId == null && _messages.first.isWelcome) {
        _pendingWelcomeMessage = _messages.first.text;
      }
      if (widget.conversationId != null &&
          widget.initialMessages!.length <= 1) {
        _loadRemoteMessages(widget.conversationId!);
      }
    } else if (widget.conversationId != null) {
      _loadRemoteMessages(widget.conversationId!);
    }
    // Note: intentionally start a fresh new conversation on app relaunch
    // instead of auto-reloading the last active chat. Previous chats remain
    // accessible from the History drawer, and in-session tab switches stay
    // preserved via AskTab's AutomaticKeepAliveClientMixin.

    if (widget.initialPrompt != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _setControllerTextSilently(widget.initialPrompt!);
        _send();
      });
    } else if (_messages.isNotEmpty && !_messages.last.isUser) {
      _showFollowUps = true;
    }

    if (widget.animateWelcome ||
        (widget.initialPrompt == null && _messages.isEmpty)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _triggerMascotMood(
          MahfouzMood.greeting,
          const Duration(milliseconds: 1750),
        );
      });
    }
  }

  Future<void> _loadRemoteMessages(String convId) async {
    final epoch = _conversationEpoch;
    setState(() => _isTyping = true);
    try {
      final remoteMsgs = await _aiRepo.getMessages(convId);
      if (remoteMsgs.isNotEmpty &&
          mounted &&
          epoch == _conversationEpoch &&
          _activeConversationId == convId) {
        setState(() {
          _messages.clear();
          for (final m in remoteMsgs) {
            _messages.add(AskMessage(text: m.content, isUser: m.isUser));
          }
          if (_messages.isNotEmpty && !_messages.last.isUser) {
            _showFollowUps = true;
          }
        });
        _scrollToBottom(animate: false);
        _saveToHistoryStore();
      }
    } catch (_) {
    } finally {
      if (mounted &&
          epoch == _conversationEpoch &&
          _activeConversationId == convId) {
        setState(() => _isTyping = false);
      }
    }
  }

  void _saveToHistoryStore() {
    if (_messages.isEmpty) return;
    final validMessages = _messages.where((m) => m.text.isNotEmpty).toList();
    if (validMessages.isEmpty) return;

    final firstUser = validMessages.firstWhere(
      (m) => m.isUser,
      orElse: () => validMessages.first,
    );
    AskHistoryStore.save(
      firstUser.text.trim().isNotEmpty
          ? firstUser.text.trim()
          : (_isAr ? 'محادثة' : 'Chat'),
      validMessages,
      id: _activeConversationId,
      userScope: _userScope,
    );
  }

  @override
  void dispose() {
    if (_streamTimer != null &&
        _streamTimer!.isActive &&
        _pendingReply.isNotEmpty &&
        _messages.isNotEmpty) {
      _messages[_messages.length - 1] = AskMessage(
        text: _pendingReply,
        isUser: false,
      );
    }
    _saveToHistoryStore();
    _streamTimer?.cancel();
    _welcomeTimer?.cancel();
    _copiedTimer?.cancel();
    _feedbackScrollTimer?.cancel();
    _typingIdleTimer?.cancel();
    _transientMoodTimer?.cancel();
    _focusNode.removeListener(_onFocusChanged);
    _controller.removeListener(_onInputTextChanged);
    _controller.dispose();
    _focusNode.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _measureComposer() {
    if (_composerMeasureScheduled) return;
    _composerMeasureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _composerMeasureScheduled = false;
      if (!mounted) return;
      final box = _composerKey.currentContext?.findRenderObject();
      if (box is RenderBox &&
          box.hasSize &&
          (box.size.height - _composerHeight).abs() > 0.5) {
        setState(() => _composerHeight = box.size.height);
      }
    });
  }

  void _scrollToBottom({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final target = _scroll.position.maxScrollExtent;
      if (!animate) {
        _scroll.jumpTo(target);
        return;
      }
      _scroll.animateTo(
        target,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _startNewChat() {
    _saveToHistoryStore();
    _conversationEpoch++;
    _activeConversationId = null;
    _pendingWelcomeMessage = null;
    _streamTimer?.cancel();
    HapticFeedback.selectionClick();
    setState(() {
      _messages.clear();
      _liked = null;
      _showDislikeReasons = false;
      _isTyping = false;
      _isStreamingReply = false;
      _showFollowUps = false;
      _clearControllerSilently();
    });
    _triggerMascotMood(
      MahfouzMood.greeting,
      const Duration(milliseconds: 1700),
    );
  }

  Future<void> _openNameSheet() async {
    HapticFeedback.selectionClick();
    _focusNode.unfocus();
    final name = await showAssistantNameSheet(context, isAr: _isAr);
    if (name != null && mounted) {
      setState(() => _assistantName = name);
      _triggerMascotMood(
        MahfouzMood.success,
        const Duration(milliseconds: 1100),
      );
    }
  }

  Future<void> _openHistory() async {
    if (_historyOpen) return;
    HapticFeedback.selectionClick();
    _focusNode.unfocus();
    _saveToHistoryStore();
    final isAr = _isAr;
    setState(() => _historyOpen = true);
    Object? picked;
    try {
      picked = await showGeneralDialog<Object>(
        context: context,
        barrierDismissible: true,
        barrierLabel: isAr ? 'إغلاق المحادثات' : 'Close chats',
        barrierColor: Colors.black.withValues(alpha: 0.45),
        transitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (dialogContext, _, _) => Align(
          alignment: isAr ? Alignment.centerRight : Alignment.centerLeft,
          child: SizedBox(
            width: math.min(MediaQuery.sizeOf(dialogContext).width * 0.82, 370),
            height: double.infinity,
            child: AskHistoryDrawer(isAr: isAr),
          ),
        ),
        transitionBuilder: (_, animation, _, child) => SlideTransition(
          position:
              Tween<Offset>(
                begin: Offset(isAr ? 1 : -1, 0),
                end: Offset.zero,
              ).animate(
                CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
              ),
          child: child,
        ),
      );
    } finally {
      if (mounted) setState(() => _historyOpen = false);
    }
    if (!mounted) return;
    if (picked is AskConversation) _loadConversation(picked);
    if (picked == AskHistoryAction.newChat) _startNewChat();
  }

  void _loadConversation(AskConversation conversation) {
    _conversationEpoch++;
    _activeConversationId = conversation.id;
    _pendingWelcomeMessage =
        conversation.id == null &&
            conversation.messages.isNotEmpty &&
            conversation.messages.first.isWelcome
        ? conversation.messages.first.text
        : null;
    _streamTimer?.cancel();
    setState(() {
      _messages
        ..clear()
        ..addAll(conversation.messages);
      _liked = null;
      _showDislikeReasons = false;
      _isTyping = false;
      _isStreamingReply = false;
      _showFollowUps =
          conversation.messages.isNotEmpty &&
          !conversation.messages.last.isUser;
    });
    _scrollToBottom();

    if (conversation.id != null && conversation.messages.length <= 1) {
      _loadRemoteMessages(conversation.id!);
    }
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _isTyping || _isStreamingReply) return;
    final epoch = _conversationEpoch;
    final newWelcome = _messages.isEmpty && _activeConversationId == null
        ? _welcomeText()
        : null;
    if (newWelcome != null) _pendingWelcomeMessage = newWelcome;
    final welcomeMessage = _activeConversationId == null
        ? _pendingWelcomeMessage
        : null;

    HapticFeedback.selectionClick();
    _streamTimer?.cancel();
    if (_transientMood == MahfouzMood.greeting) {
      _transientMoodTimer?.cancel();
      _transientMood = null;
    }
    setState(() {
      if (newWelcome != null) {
        _messages.add(
          AskMessage(text: newWelcome, isUser: false, isWelcome: true),
        );
      }
      _messages.add(AskMessage(text: text, isUser: true));
      _clearControllerSilently();
      _liked = null;
      _showDislikeReasons = false;
      _isTyping = true;
      _isStreamingReply = false;
      _showFollowUps = false;
    });
    _scrollToBottom();

    try {
      final response = await _aiRepo.sendMessage(
        text,
        conversationId: _activeConversationId,
        language: _isAr ? 'ar' : 'en',
        welcomeMessage: welcomeMessage,
      );
      if (!mounted || epoch != _conversationEpoch) return;
      _activeConversationId = response.conversationId;
      _pendingWelcomeMessage = null;

      setState(() {
        _isTyping = false;
        _messages.add(const AskMessage(text: '', isUser: false));
      });
      _scrollToBottom();
      _streamReply(response.reply);
    } catch (e) {
      if (!mounted || epoch != _conversationEpoch) return;
      final cleanMsg = e.toString().replaceAll('Exception: ', '');
      setState(() {
        _isTyping = false;
        _isStreamingReply = false;
        _messages.add(
          AskMessage(
            text: _isAr
                ? 'عذراً، حدث خطأ أثناء الاتصال بمحفظتي AI:\n$cleanMsg'
                : 'Sorry, could not connect to Mahfazti AI:\n$cleanMsg',
            isUser: false,
          ),
        );
      });
      _triggerMascotMood(MahfouzMood.error, const Duration(milliseconds: 1100));
      _scrollToBottom();
      _saveToHistoryStore();
    }
  }

  void _streamReply(String text) {
    _streamTimer?.cancel();
    _pendingReply = text;
    _streamIndex = 0;
    if (mounted && !_isStreamingReply) {
      setState(() => _isStreamingReply = true);
    }

    _streamTimer = Timer.periodic(const Duration(milliseconds: 16), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final remaining = _pendingReply.length - _streamIndex;
      if (remaining <= 0) {
        timer.cancel();
        setState(() {
          _messages[_messages.length - 1] = AskMessage(
            text: _pendingReply,
            isUser: false,
          );
          _isStreamingReply = false;
          _showFollowUps = true;
        });
        _triggerMascotMood(
          MahfouzMood.success,
          const Duration(milliseconds: 850),
        );
        _saveToHistoryStore();
        _scrollToBottom();
        return;
      }
      final step = remaining > 80 ? 4 : (remaining > 24 ? 2 : 1);
      setState(() {
        _streamIndex = math.min(_pendingReply.length, _streamIndex + step);
        _messages[_messages.length - 1] = AskMessage(
          text: _pendingReply.substring(0, _streamIndex),
          isUser: false,
        );
      });
      _scrollToBottom(animate: false);
    });
  }

  List<String> _getDynamicFollowUps(bool isAr) {
    String lastUserText = '';
    for (int i = _messages.length - 1; i >= 0; i--) {
      if (_messages[i].isUser) {
        lastUserText = _messages[i].text.toLowerCase();
        break;
      }
    }

    final List<String> candidates = [];

    // Contextual checks based on what the user asked
    if (lastUserText.contains('لخص') ||
        lastUserText.contains('ملخص') ||
        lastUserText.contains('شهر') ||
        lastUserText.contains('summary') ||
        lastUserText.contains('month')) {
      if (isAr) {
        candidates.addAll([
          'إيه أكتر تصنيف صرفت فيه؟',
          'ازاي أوفّر الشهر الجاي؟',
          'قارن مصاريفي بالشهر اللي فات',
          'حطلي خطة ميزانية للشهر الجديد',
        ]);
      } else {
        candidates.addAll([
          'Which category cost the most?',
          'How can I save next month?',
          'Compare with last month',
          'Plan a budget for next month',
        ]);
      }
    } else if (lastUserText.contains('وفر') ||
        lastUserText.contains('توفير') ||
        lastUserText.contains('ميزان') ||
        lastUserText.contains('تحويش') ||
        lastUserText.contains('save') ||
        lastUserText.contains('budget')) {
      if (isAr) {
        candidates.addAll([
          'قسّم دخلي بقاعدة 50/30/20',
          'إيه المصاريف اللي ممكن استغنى عنها؟',
          'إزاي أعمل صندوق طوارئ؟',
          'أقدر أحوّش كام كل شهر؟',
        ]);
      } else {
        candidates.addAll([
          'Apply the 50/30/20 budget rule',
          'Which expenses can I cut down?',
          'How to build an emergency fund?',
          'How much can I realistically save?',
        ]);
      }
    } else if (lastUserText.contains('استثمار') ||
        lastUserText.contains('دهب') ||
        lastUserText.contains('ذهب') ||
        lastUserText.contains('شهادات') ||
        lastUserText.contains('تضخم') ||
        lastUserText.contains('بورصة') ||
        lastUserText.contains('invest') ||
        lastUserText.contains('gold')) {
      if (isAr) {
        candidates.addAll([
          'إيه الفرق بين الدهب والشهادات؟',
          'إزاي أحمي فلوسي من التضخم؟',
          'أنسب طريقة لتوزيع مدخراتي',
          'أبدأ استثمار بمبلغ كام؟',
        ]);
      } else {
        candidates.addAll([
          'Gold vs bank certificates?',
          'How to protect savings from inflation?',
          'Best way to diversify my savings',
          'Minimum amount to start investing?',
        ]);
      }
    } else if (lastUserText.contains('أكبر') ||
        lastUserText.contains('فين') ||
        lastUserText.contains('مصروف') ||
        lastUserText.contains('صرف') ||
        lastUserText.contains('expense') ||
        lastUserText.contains('spend')) {
      if (isAr) {
        candidates.addAll([
          'أقدر أصرف كام الأسبوع ده؟',
          'إزاي أقلل مصاريف الأكل والخروج؟',
          'لخّص الشهر ده',
          'إيه أكبر بند أخد من فلوسي؟',
        ]);
      } else {
        candidates.addAll([
          'How much can I spend this week?',
          'Tips to cut dining & takeout costs',
          'Summarize this month',
          'What was my single biggest expense?',
        ]);
      }
    }

    final pool = isAr
        ? [
            'إيه أكبر مصروف عندي؟',
            'فين بتروح فلوسي؟',
            'ازاي أوفّر أكتر؟',
            'لخّص الشهر ده',
            'أقدر أصرف كام الأسبوع ده؟',
            'إزاي أعمل ميزانية شهرية؟',
          ]
        : [
            'What is my biggest expense?',
            'Where is my money going?',
            'How can I save more?',
            'Summarize this month',
            'How much can I spend this week?',
            'How do I build a monthly budget?',
          ];

    for (final p in pool) {
      if (!candidates.contains(p)) {
        candidates.add(p);
      }
    }

    // Filter out questions the user has already asked in this chat
    final userQuestions = _messages
        .where((m) => m.isUser)
        .map((m) => m.text.trim().toLowerCase())
        .toSet();

    final result = candidates
        .where((c) {
          final cl = c.trim().toLowerCase();
          return !userQuestions.any(
            (uq) =>
                uq == cl ||
                (uq.length > 5 && cl.contains(uq)) ||
                (cl.length > 5 && uq.contains(cl)),
          );
        })
        .take(3)
        .toList();

    return result.isNotEmpty ? result : candidates.take(3).toList();
  }

  void _askNow(String prompt) {
    _controller.value = TextEditingValue(
      text: prompt,
      selection: TextSelection.collapsed(offset: prompt.length),
    );
    _send();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = _isAr;
    final isIOS = Platform.isIOS;

    final bg = isDark ? const Color(0xFF1B1B1F) : const Color(0xFFF8F8FA);
    final textPrimary = isDark ? Colors.white : const Color(0xFF09090B);
    final textMuted = isDark
        ? const Color(0xFFB4B4BC)
        : const Color(0xFF71717A);
    final textSecondary = isDark
        ? const Color(0xFFB4B4BC)
        : const Color(0xFF52525B);
    final border = isDark ? const Color(0xFF3A3A40) : const Color(0xFFE4E4E7);
    final card = isDark ? const Color(0xFF2A2A30) : Colors.white;

    final media = MediaQuery.of(context);
    // Transient iOS keyboard metrics can exceed the available Flutter viewport.
    final keyboardInset = math.min(
      media.viewInsets.bottom,
      media.size.height * 0.55,
    );
    // Keep the composer above the floating navigation while the keyboard
    // animates away, including intermediate non-zero inset values.
    final restingClearance = widget.embedded
        ? 78.0 + media.viewPadding.bottom
        : 36.0;
    final bottomClearance = _historyOpen
        ? restingClearance
        : math.max(restingClearance, keyboardInset + 12);
    final historyComposerOffset = widget.embedded
        ? math.max(0.0, restingClearance - media.viewPadding.bottom - 10)
        : 0.0;
    final listBottomPadding =
        (_composerHeight > 0 ? _composerHeight : bottomClearance + 72) + 16;
    _measureComposer();

    final greeting = _welcomeText();

    return Scaffold(
      backgroundColor: bg,
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          SafeArea(
            bottom: false,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _focusNode.unfocus(),
              child: _messages.isEmpty
                  ? _buildEmpty(
                      isDark: isDark,
                      isAr: isAr,
                      greeting: greeting,
                      textPrimary: textPrimary,
                      textSecondary: textSecondary,
                      textMuted: textMuted,
                      border: border,
                      card: card,
                      bottomPadding: listBottomPadding,
                    )
                  : _buildChat(
                      isDark: isDark,
                      isAr: isAr,
                      isIOS: isIOS,
                      textPrimary: textPrimary,
                      textMuted: textMuted,
                      border: border,
                      card: card,
                      bottomPadding: listBottomPadding,
                    ),
            ),
          ),
          AnimatedPositioned(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            left: 0,
            right: 0,
            bottom: _historyOpen ? -historyComposerOffset : 0,
            child: NotificationListener<SizeChangedLayoutNotification>(
              onNotification: (_) {
                _measureComposer();
                return false;
              },
              child: SizeChangedLayoutNotifier(
                child: KeyedSubtree(
                  key: _composerKey,
                  child: _buildComposer(
                    isDark: isDark,
                    isAr: isAr,
                    isIOS: isIOS,
                    textPrimary: textPrimary,
                    textMuted: textMuted,
                    border: border,
                    bottomClearance: bottomClearance,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Container(
                height: media.padding.top + 132,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      bg,
                      bg.withValues(alpha: 0.85),
                      bg.withValues(alpha: 0),
                    ],
                    stops: const [0.22, 0.56, 1.0],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: media.padding.top,
            left: 0,
            right: 0,
            child: _buildHeader(
              isDark: isDark,
              isAr: isAr,
              isIOS: isIOS,
              textPrimary: textPrimary,
              textMuted: textMuted,
              border: border,
              card: card,
              keyboardOpen: keyboardInset > 80,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader({
    required bool isDark,
    required bool isAr,
    required bool isIOS,
    required Color textPrimary,
    required Color textMuted,
    required Color border,
    required Color card,
    required bool keyboardOpen,
  }) {
    final mascotMood = resolveMahfouzMood(
      isFocusedOrKeyboardOpen: _inputFocused || keyboardOpen,
      isActivelyTyping: _isActivelyTyping,
      isThinking: _isTyping,
      isReplying: _isStreamingReply,
      transientMood: _transientMood,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _HeaderButton(
            icon: Icons.menu_rounded,
            onTap: _openHistory,
            border: border,
            card: card,
            color: textPrimary,
          ),
          Expanded(
            child: Column(
              children: [
                MahfouzMascot(
                  mood: mascotMood,
                  size: 84,
                  isRtl: isAr,
                  interactive: true,
                ),
                const SizedBox(height: 2),
                GestureDetector(
                  key: const Key('chat_rename_assistant_button'),
                  behavior: HitTestBehavior.opaque,
                  onTap: isIOS ? null : _openNameSheet,
                  child: isIOS
                      ? LayoutBuilder(
                          builder: (context, constraints) {
                            final painter = TextPainter(
                              text: TextSpan(
                                text: _displayName,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              textDirection: Directionality.of(context),
                              textScaler: MediaQuery.textScalerOf(context),
                              maxLines: 1,
                            )..layout();
                            final width = math.min(
                              math.max(painter.width + 40, 72.0),
                              constraints.maxWidth,
                            );
                            painter.dispose();
                            return GestureDetector(
                              onTap: _openNameSheet,
                              child: Semantics(
                                button: true,
                                label: _displayName,
                                child: LiquidGlassContainer(
                                  width: width,
                                  height: 36,
                                  shape: const LiquidGlassShape.capsule(),
                                  alignment: Alignment.center,
                                  child: Text(
                                    _displayName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        )
                      : Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: card,
                            borderRadius: BorderRadius.circular(30),
                            border: Border.all(color: border),
                          ),
                          child: Text(
                            _displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: textPrimary,
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
          _HeaderButton(
            icon: Icons.edit_note_rounded,
            onTap: _startNewChat,
            border: border,
            card: card,
            color: textPrimary,
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty({
    required bool isDark,
    required bool isAr,
    required String greeting,
    required Color textPrimary,
    required Color textSecondary,
    required Color textMuted,
    required Color border,
    required Color card,
    required double bottomPadding,
  }) {
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      padding: EdgeInsets.fromLTRB(20, 154, 20, bottomPadding),
      children: [
        Center(
          child: Text(
            '${isAr ? 'اليوم' : 'Today'} ${MaterialLocalizations.of(context).formatTimeOfDay(_welcomeTime)}',
            style: TextStyle(color: textMuted, fontSize: 13),
          ),
        ),
        const SizedBox(height: 18),
        if (_welcomeTyping)
          _TypingBubble(
            isDark: isDark,
            isIOS: Platform.isIOS,
            border: border,
            card: card,
            textMuted: textMuted,
          )
        else
          Align(
            alignment: isAr ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF303036)
                    : const Color(0xFFEEEEF1),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Text(
                greeting,
                style: TextStyle(
                  fontSize: 16,
                  height: 1.45,
                  color: textPrimary,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildChat({
    required bool isDark,
    required bool isAr,
    required bool isIOS,
    required Color textPrimary,
    required Color textMuted,
    required Color border,
    required Color card,
    required double bottomPadding,
  }) {
    final followUps = _getDynamicFollowUps(isAr);

    return ListView(
      controller: _scroll,
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(20, 144, 20, bottomPadding),
      children: [
        for (final message in _messages)
          _ChatBubble(
            message: message,
            isDark: isDark,
            isIOS: isIOS,
            textPrimary: textPrimary,
            border: border,
            card: card,
          ),
        if (_isTyping)
          _TypingBubble(
            isDark: isDark,
            isIOS: isIOS,
            border: border,
            card: card,
            textMuted: textMuted,
          ),
        if (_showFollowUps && followUps.isNotEmpty) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(Icons.auto_awesome_rounded, size: 14, color: textMuted),
              const SizedBox(width: 6),
              Text(
                context.l10n.tryNext,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.3,
                  color: textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final followUp in followUps)
                _SuggestionPill(
                  label: followUp,
                  isDark: isDark,
                  isIOS: isIOS,
                  showArrow: true,
                  onTap: () => _askNow(followUp),
                ),
            ],
          ),
        ],
        if (!_isTyping &&
            !_isStreamingReply &&
            _messages.isNotEmpty &&
            !_messages.last.isUser) ...[
          const SizedBox(height: 14),
          Row(
            children: [
              _ActionIcon(
                icon: _copied
                    ? AppIcons.check(isIOS: isIOS)
                    : AppIcons.copy(isIOS: isIOS),
                active: _copied,
                color: textMuted,
                onTap: _copyLastReply,
              ),
              const SizedBox(width: 12),
              Text(
                _liked == null
                    ? context.l10n.helpful
                    : (isAr ? 'شكرًا' : 'Thanks'),
                style: TextStyle(fontSize: 13, color: textMuted),
              ),
              const SizedBox(width: 8),
              _ActionIcon(
                key: const Key('chat_feedback_like'),
                icon: AppIcons.thumbUp(isIOS: isIOS),
                active: _liked == true,
                color: textMuted,
                onTap: () {
                  HapticFeedback.selectionClick();
                  final nextLiked = _liked == true ? null : true;
                  _feedbackScrollTimer?.cancel();
                  setState(() {
                    _liked = nextLiked;
                    _showDislikeReasons = false;
                  });
                  if (nextLiked == true) {
                    _triggerMascotMood(
                      MahfouzMood.success,
                      const Duration(milliseconds: 1100),
                    );
                  }
                },
              ),
              const SizedBox(width: 4),
              _ActionIcon(
                key: const Key('chat_feedback_dislike'),
                icon: AppIcons.thumbDown(isIOS: isIOS),
                active: _liked == false,
                color: textMuted,
                onTap: () {
                  HapticFeedback.selectionClick();
                  final nextLiked = _liked == false ? null : false;
                  _feedbackScrollTimer?.cancel();
                  setState(() {
                    _liked = nextLiked;
                    _showDislikeReasons = nextLiked == false;
                  });
                  if (_showDislikeReasons) {
                    _feedbackScrollTimer = Timer(
                      const Duration(milliseconds: 230),
                      () {
                        if (mounted && _showDislikeReasons) _scrollToBottom();
                      },
                    );
                  }
                },
              ),
            ],
          ),
          AnimatedSize(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _showDislikeReasons
                ? Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(6, 8, 6, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAr ? 'إيه اللي مكنش مظبوط؟' : 'What went wrong?',
                          style: TextStyle(color: textMuted, fontSize: 13),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 7,
                          runSpacing: 7,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            for (final reason
                                in (isAr
                                    ? [
                                        'أرقام غلط',
                                        'مفهمش سؤالي',
                                        'الرد مش مفيد',
                                        'أسلوب الرد',
                                        'سبب آخر',
                                      ]
                                    : [
                                        'Wrong numbers',
                                        'Missed my question',
                                        'Not helpful',
                                        'The tone',
                                        'Other',
                                      ]))
                              _FeedbackReasonChip(
                                label: reason,
                                isDark: isDark,
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  setState(() => _showDislikeReasons = false);
                                },
                              ),
                            CupertinoButton(
                              key: const Key('chat_feedback_skip'),
                              minimumSize: const Size(44, 36),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              onPressed: () =>
                                  setState(() => _showDislikeReasons = false),
                              child: Text(
                                isAr ? 'تخطي' : 'Skip',
                                style: TextStyle(
                                  color: textMuted,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ],
    );
  }

  void _copyLastReply() {
    final reply = _messages.lastWhere(
      (m) => !m.isUser,
      orElse: () => const AskMessage(text: '', isUser: false),
    );
    if (reply.text.isEmpty) return;
    Clipboard.setData(ClipboardData(text: reply.text));
    HapticFeedback.selectionClick();
    setState(() => _copied = true);
    _triggerMascotMood(MahfouzMood.success, const Duration(milliseconds: 1000));
    _copiedTimer?.cancel();
    _copiedTimer = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  Widget _buildComposer({
    required bool isDark,
    required bool isAr,
    required bool isIOS,
    required Color textPrimary,
    required Color textMuted,
    required Color border,
    required double bottomClearance,
  }) {
    final surface = isDark ? const Color(0xFF2A2A30) : Colors.white;
    final borderColor = border;

    final inputContent = Row(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        NeoSingleTapContextMenu(
          isDark: isDark,
          actions: [
            NeoContextMenuAction(
              id: 'photos',
              title: isAr ? 'الصور' : 'Photos',
              iconSystemName: 'photo.on.rectangle',
              icon: CupertinoIcons.photo_on_rectangle,
            ),
            NeoContextMenuAction(
              id: 'camera',
              title: isAr ? 'الكاميرا' : 'Camera',
              iconSystemName: 'camera',
              icon: CupertinoIcons.camera,
            ),
          ],
          onSelected: (action) {
            if (action == 'photos') _pickPhoto(ImageSource.gallery);
            if (action == 'camera') _pickPhoto(ImageSource.camera);
          },
          child: Semantics(
            label: isAr ? 'إضافة صورة' : 'Add photo',
            button: true,
            child: SizedBox(
              width: 48,
              height: 48,
              child: Icon(CupertinoIcons.add, color: textPrimary, size: 25),
            ),
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 3, bottom: 5),
            child: TextField(
              key: const Key('ask_chat_input'),
              controller: _controller,
              focusNode: _focusNode,
              textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              textCapitalization: TextCapitalization.sentences,
              onSubmitted: (_) => _send(),
              keyboardAppearance: isDark ? Brightness.dark : Brightness.light,
              cursorColor: textPrimary,
              style: TextStyle(
                fontSize: 15,
                height: 1.3,
                fontWeight: FontWeight.w500,
                color: textPrimary,
              ),
              decoration: InputDecoration(
                filled: false,
                fillColor: Colors.transparent,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                isCollapsed: true,
                contentPadding: EdgeInsets.zero,
                hint: SizedBox(
                  width: double.infinity,
                  child: Text(
                    isAr
                        ? 'اسأل $_displayName عن مصاريفك وحساباتك...'
                        : 'Ask $_displayName about your spending and accounts...',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      height: 1.35,
                      fontWeight: FontWeight.w400,
                      color: textMuted,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _controller,
          builder: (context, value, _) {
            final hasText =
                value.text.trim().isNotEmpty &&
                !_isTyping &&
                !_isStreamingReply;
            return GestureDetector(
              onTap: hasText ? _send : null,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: hasText
                      ? textPrimary
                      : (isDark
                            ? Colors.white.withValues(alpha: 0.10)
                            : Colors.black.withValues(alpha: 0.06)),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Icon(
                    AppIcons.sendUp(isIOS: isIOS),
                    size: 16,
                    color: hasText
                        ? (isDark ? Colors.black : Colors.white)
                        : textMuted,
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 8, 16, bottomClearance),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_selectedPhoto != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.file(
                      File(_selectedPhoto!.path),
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isAr
                          ? 'معاينة فقط — إرسال الصور قريبًا'
                          : 'Preview only — image sending coming soon',
                      style: TextStyle(fontSize: 12, color: textMuted),
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      setState(() => _selectedPhoto = null);
                      _triggerMascotMood(
                        MahfouzMood.photoRemoved,
                        const Duration(milliseconds: 700),
                      );
                    },
                    icon: Icon(Icons.close, color: textMuted),
                  ),
                ],
              ),
            ),
          isIOS
              ? LiquidGlassContainer(
                  shape: const LiquidGlassShape.roundedRectangle(27),
                  padding: const EdgeInsets.fromLTRB(5, 4, 8, 4),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: inputContent,
                  ),
                )
              : Container(
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: borderColor, width: 1),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: isDark ? 0.35 : 0.08,
                        ),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
                  child: inputContent,
                ),
        ],
      ),
    );
  }
}

/// Small round header action.
class _HeaderButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final Color border;
  final Color card;
  final Color color;

  const _HeaderButton({
    required this.icon,
    required this.onTap,
    required this.border,
    required this.card,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    if (Platform.isIOS) {
      final dark = Theme.of(context).brightness == Brightness.dark;
      final isHistory = icon == Icons.menu_rounded;
      final label = isHistory
          ? (Localizations.localeOf(context).languageCode == 'ar'
                ? 'المحادثات السابقة'
                : 'Chat history')
          : (Localizations.localeOf(context).languageCode == 'ar'
                ? 'محادثة جديدة'
                : 'New chat');
      return NeoNativeGlassButton(
        symbol: isHistory ? 'line.3.horizontal' : 'square.and.pencil',
        brightness: dark ? Brightness.dark : Brightness.light,
        label: label,
        onPressed: onTap,
        fallback: GlassButton(
          width: 44,
          height: 44,
          shape: const LiquidOval(),
          useOwnLayer: true,
          settings: dark
              ? LiquidGlassSettings.ios27Dark
              : LiquidGlassSettings.ios27Light,
          onTap: onTap,
          icon: Icon(icon, size: 20, color: color),
        ),
      );
    }
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: card,
          shape: BoxShape.circle,
          border: Border.all(color: border, width: 1),
        ),
        child: Icon(icon, size: 17, color: color),
      ),
    );
  }
}

/// A single chat message bubble.
class _ChatBubble extends StatelessWidget {
  final AskMessage message;
  final bool isDark;
  final bool isIOS;
  final Color textPrimary;
  final Color border;
  final Color card;

  const _ChatBubble({
    required this.message,
    required this.isDark,
    required this.isIOS,
    required this.textPrimary,
    required this.border,
    required this.card,
  });

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;
    final maxWidth = MediaQuery.of(context).size.width * 0.78;

    if (isUser) {
      return Align(
        alignment: AlignmentDirectional.centerEnd,
        child: Container(
          constraints: BoxConstraints(maxWidth: maxWidth),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: textPrimary,
            borderRadius: const BorderRadiusDirectional.only(
              topStart: Radius.circular(20),
              topEnd: Radius.circular(20),
              bottomStart: Radius.circular(20),
              bottomEnd: Radius.circular(6),
            ),
          ),
          child: _FormattedMessageText(
            text: message.text,
            style: TextStyle(
              fontSize: 15,
              height: 1.45,
              fontWeight: FontWeight.w500,
              color: isDark ? Colors.black : Colors.white,
            ),
          ),
        ),
      );
    }

    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        constraints: BoxConstraints(maxWidth: maxWidth),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: card,
          borderRadius: const BorderRadiusDirectional.only(
            topStart: Radius.circular(20),
            topEnd: Radius.circular(20),
            bottomStart: Radius.circular(6),
            bottomEnd: Radius.circular(20),
          ),
          border: Border.all(color: border, width: 1),
        ),
        child: _FormattedMessageText(
          text: message.text,
          style: TextStyle(
            fontSize: 15,
            height: 1.45,
            fontWeight: FontWeight.w500,
            color: isDark ? Colors.white : const Color(0xFF09090B),
          ),
        ),
      ),
    );
  }
}

/// Renders message text parsing markdown bold (**text**) and bullet lists cleanly.
class _FormattedMessageText extends StatelessWidget {
  final String text;
  final TextStyle style;

  const _FormattedMessageText({required this.text, required this.style});

  @override
  Widget build(BuildContext context) {
    // Clean list bullets: turn leading "* " or "- " into a clean bullet "• "
    final cleanText = text.replaceAll(RegExp(r'(^|\n)[\*\-]\s+'), r'$1• ');

    // Match **bold**
    final boldRegex = RegExp(r'\*\*(.*?)\*\*');
    final spans = <TextSpan>[];
    int lastMatchEnd = 0;

    for (final match in boldRegex.allMatches(cleanText)) {
      if (match.start > lastMatchEnd) {
        spans.add(
          TextSpan(
            text: cleanText.substring(lastMatchEnd, match.start),
            style: style,
          ),
        );
      }

      final boldContent = match.group(1) ?? '';
      spans.add(
        TextSpan(
          text: boldContent,
          style: style.copyWith(fontWeight: FontWeight.w800),
        ),
      );

      lastMatchEnd = match.end;
    }

    if (lastMatchEnd < cleanText.length) {
      spans.add(
        TextSpan(text: cleanText.substring(lastMatchEnd), style: style),
      );
    }

    if (spans.isEmpty) {
      return Text(cleanText, style: style);
    }

    return Text.rich(TextSpan(children: spans), style: style);
  }
}

/// Three bouncing dots while the assistant "thinks".
class _TypingBubble extends StatefulWidget {
  final bool isDark;
  final bool isIOS;
  final Color border;
  final Color card;
  final Color textMuted;

  const _TypingBubble({
    required this.isDark,
    required this.isIOS,
    required this.border,
    required this.card,
    required this.textMuted,
  });

  @override
  State<_TypingBubble> createState() => _TypingBubbleState();
}

class _TypingBubbleState extends State<_TypingBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dots = AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(width: 5),
              Opacity(
                opacity:
                    0.25 +
                    0.75 *
                        ((math.sin(_controller.value * 2 * math.pi - i * 0.7) +
                                1) /
                            2),
                child: Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: widget.textMuted,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );

    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: widget.card,
          borderRadius: const BorderRadiusDirectional.only(
            topStart: Radius.circular(20),
            topEnd: Radius.circular(20),
            bottomStart: Radius.circular(6),
            bottomEnd: Radius.circular(20),
          ),
          border: Border.all(color: widget.border, width: 1),
        ),
        child: dots,
      ),
    );
  }
}

/// Suggestion pill.
class _SuggestionPill extends StatelessWidget {
  final String label;
  final bool isDark;
  final bool isIOS;
  final VoidCallback onTap;
  final bool showArrow;

  const _SuggestionPill({
    required this.label,
    required this.isDark,
    required this.isIOS,
    required this.onTap,
    this.showArrow = false,
  });

  @override
  Widget build(BuildContext context) {
    final border = isDark ? const Color(0xFF27272A) : const Color(0xFFE4E4E7);
    final textColor = isDark
        ? const Color(0xFFE4E4E7)
        : const Color(0xFF27272A);

    void handleTap() {
      HapticFeedback.selectionClick();
      onTap();
    }

    return GestureDetector(
      onTap: handleTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF141418) : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: border, width: 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: textColor,
                ),
              ),
            ),
            if (showArrow) ...[
              const SizedBox(width: 6),
              Icon(
                AppIcons.arrowUpRight(isIOS: isIOS),
                size: 13,
                color: textColor.withValues(alpha: 0.7),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The Mahfazti mark, themed for light/dark.
class AskLogo extends StatelessWidget {
  final double size;
  final bool isDark;

  const AskLogo({super.key, required this.size, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.28),
      child: Image.asset(
        isDark
            ? 'assets/icons/mahfazti-logo-dark.png'
            : 'assets/icons/mahfazti-logo-light.png',
        width: size,
        height: size,
        filterQuality: FilterQuality.high,
      ),
    );
  }
}

/// Small icon action used under the assistant reply.
class _ActionIcon extends StatelessWidget {
  final IconData icon;
  final bool active;
  final Color color;
  final VoidCallback onTap;

  const _ActionIcon({
    super.key,
    required this.icon,
    required this.active,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: active ? color.withValues(alpha: 0.14) : Colors.transparent,
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          size: 18,
          color: active ? color : color.withValues(alpha: 0.75),
        ),
      ),
    );
  }
}

class _FeedbackReasonChip extends StatelessWidget {
  const _FeedbackReasonChip({
    required this.label,
    required this.isDark,
    required this.onTap,
  });

  final String label;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF29292E) : const Color(0xFFEEEEF1),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              color: isDark ? const Color(0xFFE4E4E7) : const Color(0xFF3F3F46),
            ),
          ),
        ),
      ),
    );
  }
}
