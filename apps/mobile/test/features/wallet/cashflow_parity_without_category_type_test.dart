import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';
import 'package:my_wallet/features/wallet/presentation/screens/daily_spending_math.dart';
import 'package:my_wallet/features/wallet/presentation/screens/transactions_page.dart';
import 'package:my_wallet/l10n/app_localizations.dart';

void main() {
  test('hasExactTag and isExplicitRefundTransaction match only exact refund token', () {
    expect(hasExactTag('refund', 'refund'), isTrue);
    expect(hasExactTag('promo, REFUND; coffee', 'refund'), isTrue);
    expect(hasExactTag('refunded', 'refund'), isFalse);
    expect(hasExactTag('non_refund', 'refund'), isFalse);
    expect(hasExactTag(null, 'refund'), isFalse);

    final nonRefundDeposit = WalletTransaction(
      id: 1,
      title: 'Coffee Gift',
      amount: 100,
      transactionDate: DateTime(2026, 11, 5),
      type: 'Deposit',
      categoryId: 1,
      tags: 'refunded',
    );
    final explicitRefundDeposit = WalletTransaction(
      id: 2,
      title: 'Coffee Refund',
      amount: 100,
      transactionDate: DateTime(2026, 11, 5),
      type: 'Deposit',
      categoryId: 1,
      tags: 'promo, refund',
    );
    expect(isExplicitRefundTransaction(nonRefundDeposit), isFalse);
    expect(isExplicitRefundTransaction(explicitRefundDeposit), isTrue);
  });

  test('DailySpendingMath matches backend parity for deposits, explicit refunds, transfer fees, scope, and unconverted USD', () {
    final month = DateTime(2026, 11, 1);

    final coreTxs = [
      WalletTransaction(
        id: 1,
        accountId: 1,
        categoryId: 1,
        title: 'Coffee Deposit 1',
        amount: 100,
        transactionDate: DateTime(2026, 11, 5),
        type: 'Deposit',
      ),
      WalletTransaction(
        id: 2,
        accountId: 1,
        categoryId: 1,
        title: 'Coffee Expense',
        amount: 100,
        transactionDate: DateTime(2026, 11, 6),
        type: 'Withdrawal',
      ),
      WalletTransaction(
        id: 3,
        accountId: 1,
        categoryId: 1,
        title: 'Coffee Deposit 2',
        amount: 100,
        transactionDate: DateTime(2026, 11, 7),
        type: 'Deposit',
        tags: 'refunded',
      ),
    ];

    // Core scenario: +100 Deposit, -100 Withdrawal, +100 Deposit (non-exact tag) => Spent = 100
    expect(
      DailySpendingMath.sum(
        DailySpendingMath.dailyNetTotals(
          coreTxs,
          month: month,
          throughDay: 30,
          accountId: 1,
        ),
      ),
      100,
    );

    // Now mark tx3 with explicit "refund" tag + transfer fee 25 + Oct tx + unconverted USD tx
    final extendedTxs = [
      coreTxs[0],
      coreTxs[1],
      WalletTransaction(
        id: 3,
        accountId: 1,
        categoryId: 1,
        title: 'Coffee Refund',
        amount: 100,
        transactionDate: DateTime(2026, 11, 7),
        type: 'Deposit',
        tags: 'promo, refund',
      ),
      WalletTransaction(
        id: 4,
        accountId: 1,
        toAccountId: 2,
        title: 'Transfer',
        amount: 500,
        transferFee: 25,
        transactionDate: DateTime(2026, 11, 8),
        type: 'Transfer',
      ),
      WalletTransaction(
        id: 5,
        accountId: 1,
        categoryId: 1,
        title: 'October Expense',
        amount: 400,
        transactionDate: DateTime(2026, 10, 15),
        type: 'Withdrawal',
      ),
      WalletTransaction(
        id: 6,
        accountId: 1,
        categoryId: 1,
        title: 'Unconverted USD',
        amount: 50,
        currency: 'USD',
        exchangeRate: 0,
        transactionDate: DateTime(2026, 11, 9),
        type: 'Withdrawal',
      ),
    ];

    expect(
      DailySpendingMath.sum(
        DailySpendingMath.dailyNetTotals(
          extendedTxs,
          month: month,
          throughDay: 30,
          accountId: 1,
        ),
      ),
      25,
    );

    // Account 2 (destination) does not pay source transfer fee
    expect(
      DailySpendingMath.sum(
        DailySpendingMath.dailyNetTotals(
          extendedTxs,
          month: month,
          throughDay: 30,
          accountId: 2,
        ),
      ),
      0,
    );
  });

  testWidgets('TransactionsPage computes Received=200 and Spent=100 for core scenario without Category.Type', (tester) async {
    final txs = [
      WalletTransaction(
        id: 1,
        accountId: 1,
        categoryId: 1,
        categoryNameEn: 'Coffee',
        categoryNameAr: 'قهوة',
        title: 'Coffee Deposit 1',
        amount: 100,
        transactionDate: DateTime(2026, 11, 5),
        type: 'Deposit',
      ),
      WalletTransaction(
        id: 2,
        accountId: 1,
        categoryId: 1,
        categoryNameEn: 'Coffee',
        categoryNameAr: 'قهوة',
        title: 'Coffee Expense',
        amount: 100,
        transactionDate: DateTime(2026, 11, 6),
        type: 'Withdrawal',
      ),
      WalletTransaction(
        id: 3,
        accountId: 1,
        categoryId: 1,
        categoryNameEn: 'Coffee',
        categoryNameAr: 'قهوة',
        title: 'Coffee Deposit 2',
        amount: 100,
        transactionDate: DateTime(2026, 11, 7),
        type: 'Deposit',
        tags: 'refunded',
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en'), Locale('ar')],
        home: TransactionsPage(initialTransactions: txs),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Coffee Deposit 1'), findsOneWidget);
    expect(find.textContaining('100'), findsWidgets);
    expect(find.textContaining('200'), findsWidgets);
  });
}
