import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/utils/money_formatter.dart';

void main() {
  group('MoneyFormatter.format', () {
    test('formats integers with thousand separators and no .00', () {
      expect(MoneyFormatter.format(0), '0');
      expect(MoneyFormatter.format(5), '5');
      expect(MoneyFormatter.format(1200), '1,200');
      expect(MoneyFormatter.format(1200.0), '1,200');
      expect(MoneyFormatter.format(1200.00), '1,200');
      expect(MoneyFormatter.format(1234567), '1,234,567');
    });

    test('shows decimals when non-zero', () {
      expect(MoneyFormatter.format(1200.01), '1,200.01');
      expect(MoneyFormatter.format(1200.5), '1,200.50');
      expect(MoneyFormatter.format(0.05), '0.05');
      expect(MoneyFormatter.format(0.5), '0.50');
    });

    test('handles rounding to zero and negative zero', () {
      expect(MoneyFormatter.format(1200.001), '1,200');
      expect(MoneyFormatter.format(-0.001), '0');
      expect(MoneyFormatter.format(-1200), '-1,200');
      expect(MoneyFormatter.format(-1200.5), '-1,200.50');
    });

    test('supports custom maxDecimals', () {
      expect(MoneyFormatter.format(0.0025, maxDecimals: 4), '0.0025');
      expect(MoneyFormatter.format(1200.5, maxDecimals: 4), '1,200.50');
      expect(MoneyFormatter.format(1200.0, maxDecimals: 4), '1,200');
      expect(MoneyFormatter.format(1200.75, maxDecimals: 0), '1,201');
    });

    test('handles null, NaN, and infinity safely', () {
      expect(MoneyFormatter.format(null), '0');
      expect(MoneyFormatter.format(double.nan), '0');
      expect(MoneyFormatter.format(double.infinity), '0');
    });
  });

  group('MoneyFormatter.parse', () {
    test('parses formatted strings and Arabic digits', () {
      expect(MoneyFormatter.parse('1,200'), 1200.0);
      expect(MoneyFormatter.parse('1,200.50'), 1200.5);
      expect(MoneyFormatter.parse('١٢٠٠'), 1200.0);
      expect(MoneyFormatter.parse('١٢٠٠٫٥'), 1200.5);
      expect(MoneyFormatter.parse(''), isNull);
      expect(MoneyFormatter.parse(null), isNull);
      expect(MoneyFormatter.parse('.'), isNull);
    });
  });

  group('MoneyInputFormatter', () {
    const formatter = MoneyInputFormatter();

    TextEditingValue apply(String oldText, String newText, {int? cursor}) {
      return formatter.formatEditUpdate(
        TextEditingValue(
          text: oldText,
          selection: TextSelection.collapsed(offset: oldText.length),
        ),
        TextEditingValue(
          text: newText,
          selection: TextSelection.collapsed(offset: cursor ?? newText.length),
        ),
      );
    }

    test('inserts thousand separators while typing', () {
      final v1 = apply('120', '1200');
      expect(v1.text, '1,200');
      expect(v1.selection.baseOffset, 5);

      final v2 = apply('1,200', '1,20000');
      expect(v2.text, '120,000');
      expect(v2.selection.baseOffset, 7);
    });

    test('allows decimals up to maxDecimals', () {
      final v1 = apply('1,200', '1,200.');
      expect(v1.text, '1,200.');

      final v2 = apply('1,200.', '1,200.5');
      expect(v2.text, '1,200.5');

      final v3 = apply('1,200.50', '1,200.509');
      expect(v3.text, '1,200.50');
    });

    test('converts leading dot to 0.', () {
      final v = apply('', '.5');
      expect(v.text, '0.5');
    });

    test('converts Eastern Arabic digits to Western digits', () {
      final v = apply('', '١٢٥٠');
      expect(v.text, '1,250');
    });

    test('preserves cursor position when editing in the middle', () {
      // "1,234" -> insert '9' after '1' => "19,234", cursor after '9' (index 2)
      final v = apply('1,234', '19,234', cursor: 2);
      expect(v.text, '19,234');
      expect(v.selection.baseOffset, 2);
    });
  });
}
