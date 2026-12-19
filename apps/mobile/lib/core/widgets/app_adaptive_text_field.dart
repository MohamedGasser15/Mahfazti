import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Shared text input for forms and inline numeric fields.
class AppAdaptiveTextField extends StatelessWidget {
  const AppAdaptiveTextField({
    super.key,
    required this.controller,
    this.focusNode,
    this.decoration,
    this.cupertinoDecoration,
    this.placeholder,
    this.placeholderStyle,
    this.padding,
    this.prefix,
    this.suffix,
    this.style,
    this.keyboardType,
    this.textInputAction,
    this.keyboardAppearance,
    this.textAlign = TextAlign.start,
    this.textDirection,
    this.autofocus = false,
    this.obscureText = false,
    this.enabled = true,
    this.readOnly = false,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
    this.inputFormatters,
    this.scrollPadding = const EdgeInsets.all(20),
    this.cursorColor,
    this.cursorWidth = 2,
    this.cursorRadius,
    this.onChanged,
    this.onSubmitted,
    this.onEditingComplete,
    this.onTap,
    this.validator,
    this.isFormField = false,
    this.buildCounter,
    this.autocorrect = true,
    this.enableSuggestions = true,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;

  /// Accepts existing Material [InputDecoration] or Cupertino [BoxDecoration].
  final Object? decoration;
  final BoxDecoration? cupertinoDecoration;
  final String? placeholder;
  final TextStyle? placeholderStyle;
  final EdgeInsetsGeometry? padding;
  final Widget? prefix;
  final Widget? suffix;
  final TextStyle? style;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Brightness? keyboardAppearance;
  final TextAlign textAlign;
  final TextDirection? textDirection;
  final bool autofocus;
  final bool obscureText;
  final bool enabled;
  final bool readOnly;
  final int? maxLines;
  final int? minLines;
  final int? maxLength;
  final List<TextInputFormatter>? inputFormatters;
  final EdgeInsets scrollPadding;
  final Color? cursorColor;
  final double cursorWidth;
  final Radius? cursorRadius;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onEditingComplete;
  final GestureTapCallback? onTap;
  final FormFieldValidator<String>? validator;
  final bool isFormField;
  final InputCounterWidgetBuilder? buildCounter;
  final bool autocorrect;
  final bool enableSuggestions;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final foreground = isDark ? Colors.white : Colors.black;
    final background = isDark ? const Color(0xFF1C1C1E) : Colors.white;
    final muted = isDark ? const Color(0xFFAEAEB2) : const Color(0xFF8E8E93);
    final fontFamily = Theme.of(context).textTheme.bodyMedium?.fontFamily;
    final inputDecoration = decoration is InputDecoration
        ? decoration as InputDecoration
        : null;
    final hint =
        placeholder ?? inputDecoration?.hintText ?? inputDecoration?.labelText;
    final resolvedStyle = (style ?? const TextStyle(fontSize: 15)).copyWith(
      fontFamily: style?.fontFamily ?? fontFamily,
      color: style?.color ?? foreground,
    );
    final isTransparentInput =
        inputDecoration?.filled == false ||
        inputDecoration?.fillColor == Colors.transparent ||
        (inputDecoration?.border == InputBorder.none &&
            inputDecoration?.filled != true);

    if (!isIOS) {
      final materialDecoration =
          (inputDecoration ?? InputDecoration(hintText: hint)).copyWith(
            filled: inputDecoration?.filled ?? !isTransparentInput,
            fillColor: isTransparentInput
                ? Colors.transparent
                : (inputDecoration?.fillColor ?? background),
            hintStyle:
                inputDecoration?.hintStyle ??
                TextStyle(fontFamily: fontFamily, fontSize: 14, color: muted),
            border:
                inputDecoration?.border ??
                OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          );
      if (isFormField || validator != null) {
        return TextFormField(
          controller: controller,
          focusNode: focusNode,
          decoration: materialDecoration,
          style: resolvedStyle,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          keyboardAppearance:
              keyboardAppearance ??
              (isDark ? Brightness.dark : Brightness.light),
          textAlign: textAlign,
          textDirection: textDirection,
          autofocus: autofocus,
          obscureText: obscureText,
          enabled: enabled,
          readOnly: readOnly,
          maxLines: maxLines,
          minLines: minLines,
          maxLength: maxLength,
          inputFormatters: inputFormatters,
          scrollPadding: scrollPadding,
          cursorColor: cursorColor ?? foreground,
          cursorWidth: cursorWidth,
          cursorRadius: cursorRadius,
          onChanged: onChanged,
          onFieldSubmitted: onSubmitted,
          onEditingComplete: onEditingComplete,
          onTap: onTap,
          validator: validator,
          buildCounter: buildCounter,
          autocorrect: autocorrect,
          enableSuggestions: enableSuggestions,
        );
      }
      return TextField(
        controller: controller,
        focusNode: focusNode,
        decoration: materialDecoration,
        style: resolvedStyle,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        keyboardAppearance:
            keyboardAppearance ?? (isDark ? Brightness.dark : Brightness.light),
        textAlign: textAlign,
        textDirection: textDirection,
        autofocus: autofocus,
        obscureText: obscureText,
        enabled: enabled,
        readOnly: readOnly,
        maxLines: maxLines,
        minLines: minLines,
        maxLength: maxLength,
        inputFormatters: inputFormatters,
        scrollPadding: scrollPadding,
        cursorColor: cursorColor ?? foreground,
        cursorWidth: cursorWidth,
        cursorRadius: cursorRadius,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        onEditingComplete: onEditingComplete,
        onTap: onTap,
        buildCounter: buildCounter,
        autocorrect: autocorrect,
        enableSuggestions: enableSuggestions,
      );
    }

    final outlineBorder =
        (inputDecoration?.enabledBorder is OutlineInputBorder
                ? inputDecoration!.enabledBorder as OutlineInputBorder
                : null) ??
            (inputDecoration?.border is OutlineInputBorder
                ? inputDecoration!.border as OutlineInputBorder
                : null);
    final defaultBorderColor = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : Colors.black.withValues(alpha: 0.08);
    final resolvedBorderSide =
        outlineBorder != null && outlineBorder.borderSide != BorderSide.none
            ? outlineBorder.borderSide
            : BorderSide(color: defaultBorderColor, width: 0.8);
    final resolvedCupertinoDecoration =
        cupertinoDecoration ??
        (decoration is BoxDecoration ? decoration as BoxDecoration : null) ??
        (isTransparentInput
            ? const BoxDecoration(color: Colors.transparent)
            : BoxDecoration(
                color: inputDecoration?.fillColor ?? background,
                borderRadius:
                    outlineBorder?.borderRadius ?? BorderRadius.circular(14),
                border: Border.fromBorderSide(resolvedBorderSide),
              ));

    final resolvedPrefix =
        prefix ??
        inputDecoration?.prefixIcon ??
        inputDecoration?.prefix ??
        (inputDecoration?.prefixText != null
            ? Padding(
                padding: const EdgeInsetsDirectional.only(start: 12, end: 4),
                child: Text(
                  inputDecoration!.prefixText!,
                  style: inputDecoration.prefixStyle ??
                      TextStyle(
                        fontFamily: fontFamily,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: muted,
                      ),
                ),
              )
            : null);

    final resolvedSuffix =
        suffix ??
        inputDecoration?.suffixIcon ??
        inputDecoration?.suffix ??
        (inputDecoration?.suffixText != null
            ? Padding(
                padding: const EdgeInsetsDirectional.only(start: 4, end: 12),
                child: Text(
                  inputDecoration!.suffixText!,
                  style: inputDecoration.suffixStyle ??
                      TextStyle(
                        fontFamily: fontFamily,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: muted,
                      ),
                ),
              )
            : null);

    Widget cupertinoField(ValueChanged<String>? changed) => CupertinoTextField(
      controller: controller,
      focusNode: focusNode,
      placeholder: hint,
      placeholderStyle:
          (placeholderStyle ??
                  inputDecoration?.hintStyle ??
                  const TextStyle(fontSize: 14))
              .copyWith(
                fontFamily:
                    placeholderStyle?.fontFamily ??
                    inputDecoration?.hintStyle?.fontFamily ??
                    fontFamily,
                color:
                    placeholderStyle?.color ??
                    inputDecoration?.hintStyle?.color ??
                    muted,
              ),
      prefix: resolvedPrefix,
      suffix: resolvedSuffix,
      padding:
          padding ??
          inputDecoration?.contentPadding ??
          const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: resolvedCupertinoDecoration,
      style: resolvedStyle,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      keyboardAppearance:
          keyboardAppearance ?? (isDark ? Brightness.dark : Brightness.light),
      textAlign: textAlign,
      textDirection: textDirection,
      autofocus: autofocus,
      obscureText: obscureText,
      enabled: enabled,
      readOnly: readOnly,
      maxLines: maxLines,
      minLines: minLines,
      maxLength: maxLength,
      inputFormatters: inputFormatters,
      scrollPadding: scrollPadding,
      cursorColor: cursorColor ?? foreground,
      cursorWidth: cursorWidth,
      cursorRadius: cursorRadius ?? const Radius.circular(2),
      onChanged: changed,
      onSubmitted: onSubmitted,
      onEditingComplete: onEditingComplete,
      onTap: onTap,
      autocorrect: autocorrect,
      enableSuggestions: enableSuggestions,
    );

    Widget withLabelAndError(Widget field, String? error) {
      final label = inputDecoration?.labelText;
      if (label == null && error == null) return field;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (label != null) ...[
            Text(
              label,
              style: TextStyle(
                fontFamily: fontFamily,
                fontSize: 13,
                color: foreground,
              ),
            ),
            const SizedBox(height: 6),
          ],
          field,
          if (error != null) ...[
            const SizedBox(height: 5),
            Text(
              error,
              style: const TextStyle(fontSize: 12, color: Colors.red),
            ),
          ],
        ],
      );
    }

    if (isFormField || validator != null) {
      return FormField<String>(
        initialValue: controller.text,
        validator: validator,
        builder: (state) => withLabelAndError(
          cupertinoField((value) {
            state.didChange(value);
            onChanged?.call(value);
          }),
          state.errorText,
        ),
      );
    }
    return withLabelAndError(cupertinoField(onChanged), null);
  }
}
