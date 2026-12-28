import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:my_wallet/core/extensions/context_extensions.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/presentation/screens/ask_chat_screen.dart'
    show AskLogo;
import 'package:neo_cupertino/neo_cupertino.dart';

/// Lets the user rename the assistant. Returns the saved name (or null when
/// dismissed without saving).
Future<String?> showAssistantNameSheet(
  BuildContext context, {
  required bool isAr,
}) async {
  if (Platform.isIOS) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sheetColor = isDark
        ? const Color(0xFF16161A)
        : const Color(0xFFF7F8F8);
    final sheetController = GlassModalSheetController();
    return await GlassModalSheet.show<String>(
      context: context,
      controller: sheetController,
      useRootNavigator: true,
      platformViewBackdrop: true,
      halfSize: 0.54,
      fullSize: 0.86,
      initialState: GlassSheetState.full,
      topBorderRadius: 38,
      fullTopBorderRadius: 38,
      bottomMargin: 0,
      bottomBorderRadius: 0,
      fullBottomBorderRadius: 0,
      showDragIndicator: true,
      dragIndicatorColor: isDark
          ? Colors.white.withValues(alpha: 0.35)
          : const Color(0x33000000),
      barrierColor: isDark ? const Color(0x80000000) : const Color(0x33000000),
      interactionScale: 1.0,
      stretch: 0,
      enableInteractionGlow: false,
      enableSaturationGlow: false,
      fillThreshold: 1.0,
      expandedColor: const Color(0xFFF7F8F8),
      expandedDarkColor: const Color(0xFF16161A),
      quality: GlassQuality.minimal,
      settings: LiquidGlassSettings(
        thickness: 0,
        blur: 0,
        glassColor: sheetColor,
        chromaticAberration: 0,
        lightIntensity: 0,
        ambientStrength: 0,
        fresnelStrength: 0,
        refractiveIndex: 1,
        glowIntensity: 0,
        shadowElevation: 0,
      ),
      builder: (sheetContext) => Material(
        type: MaterialType.transparency,
        child: Stack(
          fit: StackFit.expand,
          children: [
            NeoOpaqueSurface(color: sheetColor, topRadius: 38),
            _AssistantNameSheet(
              isAr: isAr,
              controller: sheetController,
              isGlass: true,
            ),
          ],
        ),
      ),
    );
  } else {
    return await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: _AssistantNameSheet(isAr: isAr),
      ),
    );
  }
}

class _AssistantNameSheet extends StatefulWidget {
  final bool isAr;
  final GlassModalSheetController? controller;
  final bool isGlass;

  const _AssistantNameSheet({
    required this.isAr,
    this.controller,
    this.isGlass = false,
  });

  @override
  State<_AssistantNameSheet> createState() => _AssistantNameSheetState();
}

class _AssistantNameSheetState extends State<_AssistantNameSheet>
    with WidgetsBindingObserver {
  late final TextEditingController _controller = TextEditingController(
    text: _customName(),
  );
  final FocusNode _focusNode = FocusNode();
  bool _isSaving = false;
  bool _wasKeyboardOpen = false;
  bool _hasText = false;

  String? _customName() {
    try {
      final name = SharedPrefs.assistantName;
      return name == 'محفوظ' ? null : name;
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    _hasText = _controller.text.isNotEmpty;
    _controller.addListener(_onTextChanged);
    WidgetsBinding.instance.addObserver(this);
    _focusNode.addListener(_handleFocusChange);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _focusNode.requestFocus();
    });
  }

  void _onTextChanged() {
    final next = _controller.text.isNotEmpty;
    if (next != _hasText && mounted) {
      setState(() => _hasText = next);
    }
  }

  void _handleFocusChange() {
    if (!widget.isGlass || widget.controller == null) return;
    if (_focusNode.hasFocus) {
      if (widget.controller!.currentState != GlassSheetState.full) {
        widget.controller!.snapToState(GlassSheetState.full);
      }
    }
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    if (!widget.isGlass || !mounted) return;
    final bottomInset = View.of(context).viewInsets.bottom;
    final isKeyboardOpen = bottomInset > 0;
    if (_wasKeyboardOpen && !isKeyboardOpen) {
      if (widget.controller?.currentState == GlassSheetState.full) {
        widget.controller?.snapToState(GlassSheetState.half);
      }
      _focusNode.unfocus();
    }
    _wasKeyboardOpen = isKeyboardOpen;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _focusNode.removeListener(_handleFocusChange);
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_isSaving) return;
    HapticFeedback.selectionClick();
    setState(() => _isSaving = true);
    final value = _controller.text.trim();
    await SharedPrefs.setAssistantName(value);
    if (!mounted) return;
    Navigator.of(context).pop(value.isEmpty ? 'محفوظ' : value);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final card = isDark ? const Color(0xFF141418) : Colors.white;
    final border = isDark ? const Color(0xFF27272A) : const Color(0xFFE4E4E7);
    final textPrimary = isDark ? Colors.white : const Color(0xFF09090B);
    final textMuted = isDark
        ? const Color(0xFFA1A1AA)
        : const Color(0xFF71717A);
    final surface = isDark ? const Color(0xFF1A1A1E) : const Color(0xFFF3F3F6);

    final mediaQuery = MediaQuery.of(context);
    final viewInsets = mediaQuery.viewInsets.bottom;
    final safeBottom = mediaQuery.padding.bottom;
    final sheetScrollController = widget.isGlass
        ? ScrollControllerProvider.of(context)?.controller
        : null;

    final content = SingleChildScrollView(
      controller: sheetScrollController,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.manual,
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        widget.isGlass ? 12 : 12,
        20,
        widget.isGlass
            ? (viewInsets > 0 ? viewInsets + 24 : safeBottom + 24)
            : 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!widget.isGlass)
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          SizedBox(
            height: 44,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 52),
                  child: Text(
                    context.l10n.nameYourAssistant,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                      color: textPrimary,
                    ),
                  ),
                ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: widget.isGlass
                      ? GlassButton(
                          key: const Key('ask_name_sheet_close'),
                          width: 44,
                          height: 44,
                          shape: const LiquidOval(),
                          useOwnLayer: true,
                          quality: GlassQuality.premium,
                          settings: isDark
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
                            Navigator.of(context).pop();
                          },
                          icon: Icon(
                            CupertinoIcons.xmark,
                            size: 20,
                            color: isDark
                                ? Colors.white
                                : const Color(0xFF18181B),
                          ),
                        )
                      : IconButton(
                          key: const Key('ask_name_sheet_close'),
                          tooltip: context.l10n.close,
                          onPressed: () => Navigator.of(context).pop(),
                          constraints: const BoxConstraints.tightFor(
                            width: 40,
                            height: 40,
                          ),
                          padding: EdgeInsets.zero,
                          style: IconButton.styleFrom(
                            backgroundColor: surface,
                            foregroundColor: textPrimary,
                          ),
                          icon: const Icon(Icons.close_rounded, size: 19),
                        ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Center(child: AskLogo(size: 52, isDark: isDark)),
          const SizedBox(height: 12),
          Text(
            context.l10n.callItWhateverYouWantIt,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.5, height: 1.4, color: textMuted),
          ),
          const SizedBox(height: 18),
          if (widget.isGlass)
            GlassTextField(
              controller: _controller,
              focusNode: _focusNode,
              placeholder: widget.isAr ? 'محفوظ' : 'Mahfouz',
              height: 52,
              useOwnLayer: true,
              quality: GlassQuality.standard,
              shape: const LiquidRoundedSuperellipse(borderRadius: 16),
              settings: isDark
                  ? LiquidGlassSettings.ios27Dark
                  : LiquidGlassSettings.ios27Light,
              prefixIcon: Icon(
                CupertinoIcons.sparkles,
                size: 18,
                color: textMuted,
              ),
              suffixIcon: _hasText
                  ? Icon(
                      CupertinoIcons.xmark_circle_fill,
                      size: 18,
                      color: textMuted,
                    )
                  : null,
              onSuffixTap: _hasText
                  ? () {
                      HapticFeedback.selectionClick();
                      _controller.clear();
                    }
                  : null,
              inputFormatters: [LengthLimitingTextInputFormatter(24)],
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _save(),
              keyboardAppearance: isDark ? Brightness.dark : Brightness.light,
              textStyle: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: textPrimary,
              ),
              placeholderStyle: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: textMuted,
              ),
            )
          else
            Container(
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: border, width: 1),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: TextField(
                controller: _controller,
                focusNode: _focusNode,
                inputFormatters: [LengthLimitingTextInputFormatter(24)],
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _save(),
                maxLines: 1,
                textAlign: TextAlign.center,
                textCapitalization: TextCapitalization.words,
                keyboardAppearance: isDark ? Brightness.dark : Brightness.light,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: textPrimary,
                ),
                decoration: InputDecoration(
                  filled: false,
                  fillColor: Colors.transparent,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  isCollapsed: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  hintText: widget.isAr ? 'محفوظ' : 'Mahfouz',
                  hintStyle: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: textMuted,
                  ),
                ),
              ),
            ),
          const SizedBox(height: 10),
          Text(
            context.l10n.leaveItEmptyToGoBack,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: textMuted),
          ),
          const SizedBox(height: 18),
          if (widget.isGlass)
            GlassButton.custom(
              height: 50,
              useOwnLayer: true,
              quality: GlassQuality.premium,
              shape: const LiquidRoundedSuperellipse(borderRadius: 16),
              settings: isDark
                  ? LiquidGlassSettings.ios27Dark.copyWith(
                      glassColor: const Color(0xE6FFFFFF),
                      frostOpacity: 0.9,
                    )
                  : LiquidGlassSettings.ios27Light.copyWith(
                      glassColor: const Color(0xE609090B),
                      frostOpacity: 0.9,
                    ),
              onTap: _isSaving ? () {} : _save,
              child: Center(
                child: _isSaving
                    ? CupertinoActivityIndicator(
                        radius: 10,
                        color: isDark ? Colors.black : Colors.white,
                      )
                    : Text(
                        context.l10n.save,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                          color: isDark ? Colors.black : Colors.white,
                        ),
                      ),
              ),
            )
          else
            SizedBox(
              height: 50,
              child: FilledButton(
                onPressed: _isSaving ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: textPrimary,
                  disabledBackgroundColor: textPrimary.withValues(alpha: 0.75),
                  foregroundColor: isDark ? Colors.black : Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: _isSaving
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: isDark ? Colors.black : Colors.white,
                        ),
                      )
                    : Text(
                        context.l10n.save,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
        ],
      ),
    );

    if (widget.isGlass) {
      return content;
    }

    return Container(
      decoration: BoxDecoration(
        color: card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border.all(color: border, width: 1),
      ),
      child: content,
    );
  }
}
