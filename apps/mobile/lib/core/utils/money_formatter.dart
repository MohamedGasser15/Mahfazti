import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

/// Centralized utility for formatting, parsing, and live-formatting monetary
/// amounts and prices across the app.
///
/// Rules:
/// - Always uses Western/English digits (`0-9`) and `,` thousand separators.
/// - Hides `.00` when the fractional part rounds to zero (`1200.0` -> `1,200`).
/// - Shows fractional digits when non-zero (`1200.01` -> `1,200.01`,
///   `1200.5` -> `1,200.50`).
class MoneyFormatter {
  MoneyFormatter._();

  static final NumberFormat _intFormat = NumberFormat('#,##0', 'en_US');

  static const Map<String, String> _digitMap = {
    '٠': '0',
    '١': '1',
    '٢': '2',
    '٣': '3',
    '٤': '4',
    '٥': '5',
    '٦': '6',
    '٧': '7',
    '٨': '8',
    '٩': '9',
    '۰': '0',
    '۱': '1',
    '۲': '2',
    '۳': '3',
    '۴': '4',
    '۵': '5',
    '۶': '6',
    '۷': '7',
    '۸': '8',
    '۹': '9',
  };

  /// Converts Eastern Arabic / Persian digits to ASCII `0-9` and normalizes
  /// Arabic decimal separator `٫` to `.`.
  static String normalizeDigits(String input) {
    if (input.isEmpty) return input;
    final buffer = StringBuffer();
    for (var i = 0; i < input.length; i++) {
      final ch = input[i];
      if (ch == '٫') {
        buffer.write('.');
      } else {
        buffer.write(_digitMap[ch] ?? ch);
      }
    }
    return buffer.toString();
  }

  /// Formats a numeric monetary amount for display.
  ///
  /// - `1200` -> `"1,200"`
  /// - `1200.0` -> `"1,200"`
  /// - `1200.01` -> `"1,200.01"`
  /// - `1200.5` -> `"1,200.50"`
  /// - `-1200.5` -> `"-1,200.50"`
  static String format(
    num? value, {
    int maxDecimals = 2,
    bool showDecimalsIfZero = false,
  }) {
    if (value == null || value.isNaN || value.isInfinite) {
      return '0';
    }

    final decimals = maxDecimals < 0 ? 0 : maxDecimals;
    // Round to target decimal places to avoid floating-point artifacts like
    // 1200.0000000001 or -0.00.
    final fixed = value.toStringAsFixed(decimals);
    final rounded = double.tryParse(fixed) ?? 0.0;
    if (rounded == 0) {
      return showDecimalsIfZero && decimals > 0
          ? '0.${'0' * decimals}'
          : '0';
    }

    final isNegative = rounded < 0;
    final absFixed = rounded.abs().toStringAsFixed(decimals);

    if (decimals == 0) {
      final intVal = int.tryParse(absFixed) ?? rounded.abs().round();
      final formattedInt = _intFormat.format(intVal);
      return isNegative ? '-$formattedInt' : formattedInt;
    }

    final dotIndex = absFixed.indexOf('.');
    final intPartStr = dotIndex == -1 ? absFixed : absFixed.substring(0, dotIndex);
    var fracPartStr = dotIndex == -1 ? '' : absFixed.substring(dotIndex + 1);

    final intPart = int.tryParse(intPartStr) ?? 0;
    final formattedInt = _intFormat.format(intPart);

    final hasNonZeroFrac = fracPartStr.split('').any((c) => c != '0');
    if (!hasNonZeroFrac && !showDecimalsIfZero) {
      return isNegative ? '-$formattedInt' : formattedInt;
    }

    // For >2 decimals (e.g. crypto/gold), trim extra trailing zeros beyond 2
    // decimal places while keeping at least 2 when non-zero.
    if (decimals > 2 && hasNonZeroFrac) {
      while (fracPartStr.length > 2 && fracPartStr.endsWith('0')) {
        fracPartStr = fracPartStr.substring(0, fracPartStr.length - 1);
      }
    }

    final result = '$formattedInt.$fracPartStr';
    return isNegative ? '-$result' : result;
  }

  /// Formats a numeric value for pre-populating an input field.
  ///
  /// Unlike [format], this trims trailing zeros after the decimal point
  /// (e.g. `1200.5` -> `"1,200.5"`, `1200.0` -> `"1,200"`).
  static String formatForInput(num? value, {int maxDecimals = 2}) {
    if (value == null || value.isNaN || value.isInfinite) {
      return '';
    }
    final formatted = format(value, maxDecimals: maxDecimals);
    if (!formatted.contains('.')) return formatted;
    var trimmed = formatted;
    while (trimmed.endsWith('0')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    if (trimmed.endsWith('.')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  /// Parses a user-entered or formatted money string into a `double?`.
  ///
  /// Handles thousand separators (`,`), spaces, and Eastern Arabic/Persian
  /// digits.
  static double? parse(String? text) {
    if (text == null) return null;
    var cleaned = normalizeDigits(text).trim();
    if (cleaned.isEmpty) return null;
    cleaned = cleaned.replaceAll(',', '').replaceAll('،', '').replaceAll(' ', '');
    if (cleaned.isEmpty || cleaned == '.' || cleaned == '-') return null;
    return double.tryParse(cleaned);
  }
}

/// Live [TextInputFormatter] for monetary & price fields.
///
/// - Normalizes Arabic/Persian digits to English `0-9`.
/// - Inserts `,` thousand separators on the integer part as the user types.
/// - Preserves cursor position accurately when editing in the middle.
/// - Restricts input to valid digits and at most one decimal point with up to
///   [maxDecimals] fractional digits.
class MoneyInputFormatter extends TextInputFormatter {
  final int maxDecimals;
  final bool allowDecimal;
  final bool allowNegative;

  const MoneyInputFormatter({
    this.maxDecimals = 2,
    this.allowDecimal = true,
    this.allowNegative = false,
  });

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final rawText = MoneyFormatter.normalizeDigits(newValue.text);
    if (rawText.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    // Count significant chars (digits, optional leading '-', and first '.')
    // before cursor in the incoming newValue so we can restore the cursor.
    final rawCursor = newValue.selection.end.clamp(0, rawText.length);
    var significantBeforeCursor = 0;
    var seenDotForCursor = false;

    final cleanBuffer = StringBuffer();
    var isNegative = false;
    var seenDot = false;
    var decimalCount = 0;

    for (var i = 0; i < rawText.length; i++) {
      final ch = rawText[i];
      if (allowNegative && ch == '-' && i == 0) {
        isNegative = true;
        if (i < rawCursor) significantBeforeCursor++;
        continue;
      }
      final isDigit = ch.codeUnitAt(0) >= 48 && ch.codeUnitAt(0) <= 57;
      final isDot = allowDecimal && maxDecimals > 0 && ch == '.';

      if (isDigit) {
        if (seenDot) {
          if (decimalCount >= maxDecimals) continue;
          decimalCount++;
        }
        cleanBuffer.write(ch);
        if (i < rawCursor) significantBeforeCursor++;
      } else if (isDot && !seenDot) {
        seenDot = true;
        if (cleanBuffer.isEmpty) {
          cleanBuffer.write('0');
          if (i < rawCursor) significantBeforeCursor++;
        }
        cleanBuffer.write('.');
        if (i < rawCursor) {
          seenDotForCursor = true;
          significantBeforeCursor++;
        }
      } else if (ch == '،' && allowDecimal && maxDecimals > 0 && !seenDot) {
        // Treat Arabic comma as decimal separator ONLY if user typed it when
        // no decimal point exists yet (e.g. Arabic keyboard without '.').
        seenDot = true;
        if (cleanBuffer.isEmpty) {
          cleanBuffer.write('0');
          if (i < rawCursor) significantBeforeCursor++;
        }
        cleanBuffer.write('.');
        if (i < rawCursor) {
          seenDotForCursor = true;
          significantBeforeCursor++;
        }
      }
    }

    var clean = cleanBuffer.toString();
    if (clean.isEmpty) {
      if (isNegative) {
        return const TextEditingValue(
          text: '-',
          selection: TextSelection.collapsed(offset: 1),
        );
      }
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    // Split integer and decimal parts.
    final dotIndex = clean.indexOf('.');
    var intPart = dotIndex == -1 ? clean : clean.substring(0, dotIndex);
    final fracPart = dotIndex == -1 ? null : clean.substring(dotIndex + 1);

    // Strip redundant leading zeros on integer part (e.g. "05" -> "5").
    if (intPart.length > 1) {
      final beforeLen = intPart.length;
      intPart = intPart.replaceFirst(RegExp(r'^0+'), '');
      if (intPart.isEmpty) intPart = '0';
      final stripped = beforeLen - intPart.length;
      if (stripped > 0 && !seenDotForCursor) {
        significantBeforeCursor =
            (significantBeforeCursor - stripped).clamp(0, clean.length + 1);
      }
    }

    final formattedInt = _formatIntegerPart(intPart);
    final unsigned = fracPart != null ? '$formattedInt.$fracPart' : formattedInt;
    final formatted = isNegative ? '-$unsigned' : unsigned;

    // Map significantBeforeCursor back to an index in `formatted`.
    var newOffset = 0;
    var counted = 0;
    while (newOffset < formatted.length && counted < significantBeforeCursor) {
      if (formatted[newOffset] != ',') {
        counted++;
      }
      newOffset++;
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: newOffset),
    );
  }

  static String _formatIntegerPart(String digits) {
    if (digits.length <= 3) return digits;
    final buffer = StringBuffer();
    final len = digits.length;
    for (var i = 0; i < len; i++) {
      if (i > 0 && (len - i) % 3 == 0) {
        buffer.write(',');
      }
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }
}
