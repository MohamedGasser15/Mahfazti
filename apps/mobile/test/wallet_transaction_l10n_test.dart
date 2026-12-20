import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';
import 'package:my_wallet/l10n/app_localizations.dart';

void main() {
  final l10nEn = lookupAppLocalizations(const Locale('en'));
  final l10nAr = lookupAppLocalizations(const Locale('ar'));

  test('WalletTransaction localizes auto-titled category names across locales', () {
    final tx = WalletTransaction(
      id: 1,
      title: 'قهوة',
      amount: 900,
      transactionDate: DateTime(2026, 12, 16),
      type: 'Withdrawal',
      categoryId: 5,
      categoryNameEn: 'Coffee',
      categoryNameAr: 'قهوة',
    );

    expect(tx.localizedDisplayTitle(l10nEn, 'en'), 'Coffee');
    expect(tx.shouldShowCategorySubtitle(l10nEn, 'en'), isFalse);
    expect(tx.localizedDisplayTitle(l10nAr, 'ar'), 'قهوة');
    expect(tx.shouldShowCategorySubtitle(l10nAr, 'ar'), isFalse);
  });

  test('WalletTransaction preserves custom title and shows localized category subtitle', () {
    final tx = WalletTransaction(
      id: 2,
      title: 'Starbucks',
      amount: 120,
      transactionDate: DateTime(2026, 12, 16),
      type: 'Withdrawal',
      categoryId: 5,
      categoryNameEn: 'Coffee',
      categoryNameAr: 'قهوة',
    );

    expect(tx.localizedDisplayTitle(l10nEn, 'en'), 'Starbucks');
    expect(tx.localizedCategoryName(l10nEn, 'en'), 'Coffee');
    expect(tx.shouldShowCategorySubtitle(l10nEn, 'en'), isTrue);
    expect(tx.localizedDisplayTitle(l10nAr, 'ar'), 'Starbucks');
    expect(tx.localizedCategoryName(l10nAr, 'ar'), 'قهوة');
    expect(tx.shouldShowCategorySubtitle(l10nAr, 'ar'), isTrue);
  });

  test('WalletTransaction localizes default transfer and adjustment titles', () {
    final transfer = WalletTransaction(
      id: 3,
      title: 'تحويل بين الحسابات',
      amount: 900,
      transactionDate: DateTime(2026, 12, 16),
      type: 'Transfer',
    );

    expect(transfer.localizedDisplayTitle(l10nEn, 'en'), 'Transfer between accounts');
    expect(transfer.shouldShowCategorySubtitle(l10nEn, 'en'), isFalse);
    expect(transfer.localizedDisplayTitle(l10nAr, 'ar'), 'تحويل بين الحسابات');

    final opening = WalletTransaction(
      id: 4,
      title: 'رصيد افتتاحي',
      amount: 1000,
      transactionDate: DateTime(2026, 12, 16),
      type: 'Deposit',
      tags: 'opening_balance',
    );

    expect(opening.localizedDisplayTitle(l10nEn, 'en'), l10nEn.initialBalanceTitle);
    expect(opening.localizedDisplayTitle(l10nAr, 'ar'), l10nAr.initialBalanceTitle);
  });
}
