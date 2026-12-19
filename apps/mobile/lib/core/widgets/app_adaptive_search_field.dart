import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// A search field with the same visual language on every search surface.
class AppAdaptiveSearchField extends StatelessWidget {
  const AppAdaptiveSearchField({
    super.key,
    required this.controller,
    required this.placeholder,
    this.focusNode,
    this.autofocus = false,
    this.onChanged,
    this.onSubmitted,
    this.androidPlaceholder,
    this.backgroundColor,
    this.textColor,
    this.hintColor,
    this.border,
    this.centerContent = false,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final String placeholder;
  final String? androidPlaceholder;
  final bool autofocus;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final Color? backgroundColor;
  final Color? textColor;
  final Color? hintColor;
  final BoxBorder? border;
  final bool centerContent;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final foreground = textColor ?? (isDark ? Colors.white : Colors.black);
    final muted =
        hintColor ??
        (isDark ? const Color(0xFFAEAEB2) : const Color(0xFF8E8E93));
    final background =
        backgroundColor ?? (isDark ? const Color(0xFF1C1C1E) : Colors.white);
    final fontFamily = Theme.of(context).textTheme.bodyMedium?.fontFamily;
    final textStyle = TextStyle(
      fontFamily: fontFamily,
      fontSize: 15.5,
      fontWeight: FontWeight.w500,
      color: foreground,
    );

    if (isIOS) {
      return CupertinoTextField(
        controller: controller,
        focusNode: focusNode,
        autofocus: autofocus,
        autocorrect: false,
        enableSuggestions: false,
        keyboardAppearance: isDark ? Brightness.dark : Brightness.light,
        textInputAction: TextInputAction.search,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        cursorColor: foreground,
        textAlignVertical:
            centerContent ? TextAlignVertical.center : null,
        padding: centerContent
            ? const EdgeInsetsDirectional.fromSTEB(6, 0, 12, 0)
            : const EdgeInsetsDirectional.fromSTEB(6, 13, 12, 13),
        prefix: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 0, 6, 0),
          child: centerContent
              ? SizedBox(
                  height: 50,
                  child: Center(
                    child: Icon(CupertinoIcons.search, size: 18, color: muted),
                  ),
                )
              : Icon(CupertinoIcons.search, size: 18, color: muted),
        ),
        clearButtonMode: OverlayVisibilityMode.editing,
        placeholder: placeholder,
        placeholderStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: muted,
        ),
        style: textStyle,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(14),
          border:
              border ??
              (isDark
                  ? Border.all(
                      color: Colors.white.withValues(alpha: 0.10),
                      width: 0.8,
                    )
                  : null),
        ),
      );
    }

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => TextField(
        controller: controller,
        focusNode: focusNode,
        autofocus: autofocus,
        autocorrect: false,
        enableSuggestions: false,
        textInputAction: TextInputAction.search,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        cursorColor: foreground,
        style: textStyle,
        decoration: InputDecoration(
          hintText: androidPlaceholder ?? placeholder,
          hintStyle: TextStyle(
            fontFamily: fontFamily,
            fontSize: 14,
            color: muted,
          ),
          prefixIcon: Icon(Icons.search_rounded, size: 20, color: muted),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  icon: Icon(Icons.close_rounded, size: 18, color: muted),
                  onPressed: () {
                    controller.clear();
                    onChanged?.call('');
                    focusNode?.requestFocus();
                  },
                ),
          filled: true,
          fillColor: background,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 13),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: isDark
                ? BorderSide(
                    color: Colors.white.withValues(alpha: 0.10),
                    width: 0.8,
                  )
                : BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: foreground.withValues(alpha: 0.18)),
          ),
        ),
      ),
    );
  }
}
