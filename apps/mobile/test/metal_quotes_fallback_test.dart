import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/features/wallet/data/models/metal_models.dart';

void main() {
  test('derives missing gold karats from 24k and preserves supplied prices', () {
    final quotes = MetalQuotesModel.fromJson({
      'currency': 'EGP',
      'goldPricePerGramByKarat': {'24': 4000, '21': 3550},
    });

    expect(quotes.goldByKarat['24'], 4000);
    expect(quotes.goldByKarat['22'], 3666.67);
    expect(quotes.goldByKarat['21'], 3550);
    expect(quotes.goldByKarat['18'], 3000);
  });
}
