import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:my_wallet/core/services/api_service.dart';
import 'package:my_wallet/core/services/push_notification_service.dart';
import 'package:my_wallet/features/wallet/data/models/asset_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/account_repository.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
  });

  group('Asset Account Models & Properties', () {
    test('AccountItem asset getters and fields', () {
      final car = AccountItem(
        id: 'car_1',
        name: 'ميكروباص تويوتا',
        type: 'investment',
        balance: 450000.0,
        icon: Icons.directions_car_rounded,
        propertyCategory: 'car',
        purchasePrice: 420000.0,
        purchaseDate: DateTime(2025, 1, 15),
        lastValuationDate: DateTime(2026, 2, 1),
        excludeFromTotal: false,
      );

      expect(car.isAsset, isTrue);
      expect(car.isMetal, isFalse);
      expect(car.isFinancialAccount, isFalse);
      expect(car.purchasePrice, equals(420000.0));
      expect(car.propertyCategory, equals('car'));

      final json = car.toJson();
      expect(json['propertyCategory'], equals('car'));
      expect(json['purchasePrice'], equals(420000.0));
      expect(json['purchaseDate'], contains('2025-01-15'));
      expect(json['lastValuationDate'], contains('2026-02-01'));

      final fromJson = AccountItem.fromJson(json);
      expect(fromJson.id, equals('car_1'));
      expect(fromJson.name, equals('ميكروباص تويوتا'));
      expect(fromJson.isAsset, isTrue);
      expect(fromJson.purchasePrice, equals(420000.0));
      expect(fromJson.purchaseDate?.year, equals(2025));
      expect(fromJson.lastValuationDate?.year, equals(2026));
    });

    test('Financial accounts vs Asset accounts classification', () {
      const bank = AccountItem(
        id: 'bank_1',
        name: 'البنك الأهلي',
        type: 'bank',
        balance: 50000.0,
        icon: Icons.account_balance,
      );
      const cash = AccountItem(
        id: 'cash_1',
        name: 'كاش في اليد',
        type: 'cash',
        balance: 10000.0,
        icon: Icons.wallet,
      );
      const gold = AccountItem(
        id: 'gold_1',
        name: 'سبيكة ذهب',
        type: 'gold',
        balance: 80000.0,
        icon: Icons.diamond,
      );
      const apt = AccountItem(
        id: 'apt_1',
        name: 'شقة التجمع',
        type: 'investment',
        propertyCategory: 'apartment',
        balance: 2500000.0,
        icon: Icons.apartment,
      );

      expect(bank.isFinancialAccount, isTrue);
      expect(bank.isAsset, isFalse);
      expect(cash.isFinancialAccount, isTrue);
      expect(cash.isAsset, isFalse);
      expect(gold.isMetal, isTrue);
      expect(gold.isFinancialAccount, isFalse);
      expect(apt.isAsset, isTrue);
      expect(apt.isFinancialAccount, isFalse);
    });

    test('AssetTransactionItem & AssetAccountDetailsModel serialization', () {
      final now = DateTime(2026, 3, 1, 12, 0);
      final tx = AssetTransactionItem(
        id: 101,
        accountId: 1,
        type: 'Income',
        amount: 8500.0,
        currency: 'EGP',
        transactionDate: now,
        title: 'إيجار شقة',
        financialAccountId: 5,
        financialAccountName: 'حساب البنك',
        createdAt: now,
      );

      final txJson = tx.toJson();
      expect(txJson['type'], equals('Income'));
      expect(txJson['amount'], equals(8500.0));
      expect(txJson['financialAccountId'], equals(5));

      final restoredTx = AssetTransactionItem.fromJson(txJson);
      expect(restoredTx.id, equals(101));
      expect(restoredTx.title, equals('إيجار شقة'));

      const acc = AccountItem(
        id: '1',
        name: 'شقة التجمع',
        type: 'investment',
        propertyCategory: 'apartment',
        balance: 3000000.0,
        icon: Icons.apartment,
      );

      final details = AssetAccountDetailsModel(
        account: acc,
        currentValue: 3000000.0,
        totalInvestedCapital: 2800000.0,
        totalRevenues: 50000.0,
        totalExpenses: 12000.0,
        netOperatingProfit: 38000.0,
        valueDifference: 200000.0,
        transactions: [tx],
      );

      final detailsJson = details.toJson();
      expect(detailsJson['currentValue'], equals(3000000.0));
      expect(detailsJson['netOperatingProfit'], equals(38000.0));
      expect(detailsJson['transactions'], isNotEmpty);

      final restoredDetails = AssetAccountDetailsModel.fromJson(detailsJson);
      expect(restoredDetails.currentValue, equals(3000000.0));
      expect(restoredDetails.netOperatingProfit, equals(38000.0));
      expect(restoredDetails.transactions.length, equals(1));
    });
  });

  group('AccountRepository Asset Workflows (Local / Offline)', () {
    late AccountRepository repo;

    setUp(() async {
      repo = AccountRepository();

      // Seed initial local accounts: 1 Main Wallet, 1 Bank Account
      final initialAccounts = [
        const AccountItem(
          id: '1',
          name: 'المحفظة الرئيسية',
          type: 'cash',
          isMain: true,
          balance: 20000.0,
          icon: Icons.wallet,
        ),
        const AccountItem(
          id: '2',
          name: 'البنك التجاري',
          type: 'bank',
          balance: 100000.0,
          icon: Icons.account_balance,
        ),
      ];

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'wallet_custom_accounts_guest',
        '[${initialAccounts.map((a) => a.toJson()).map((m) => '''
{
  "id": "${m['id']}",
  "name": "${m['name']}",
  "type": "${m['type']}",
  "balance": ${m['balance']},
  "icon": ${m['icon']},
  "isMain": ${m['isMain']},
  "currency": "EGP"
}''').join(',')}]',
      );
    });

    test('Car workflow: income & maintenance do not alter car valuation; valuation update is explicit', () async {
      // 1. Add car account with initial value 400,000
      await repo.createAccount(
        const AccountItem(
          id: 'car_10',
          name: 'ميكروباص خط المرج',
          type: 'investment',
          propertyCategory: 'car',
          balance: 400000.0,
          purchasePrice: 400000.0,
          icon: Icons.directions_car,
        ),
      );

      // 2. Record Microbus daily revenue of 1,200 EGP into Bank (id: 2)
      await repo.addAssetTransaction('car_10', {
        'type': 'Income',
        'amount': 1200.0,
        'title': 'إيراد وردية صباحية',
        'financialAccountId': 2,
      });

      // 3. Record Car maintenance expense of 450 EGP from Bank (id: 2)
      await repo.addAssetTransaction('car_10', {
        'type': 'Expense',
        'amount': 450.0,
        'title': 'بنزين وتغيير زيت',
        'financialAccountId': 2,
      });

      // 4. Verify asset details:
      // - Valuation remains 400,000 (NOT changed by income or expense!)
      // - Revenues = 1,200, Expenses = 450, Net Operating Profit = 750
      final details = await repo.getAssetAccountDetails('car_10');
      expect(details.currentValue, equals(400000.0));
      expect(details.totalRevenues, equals(1200.0));
      expect(details.totalExpenses, equals(450.0));
      expect(details.netOperatingProfit, equals(750.0));

      // 5. Verify bank balance changed by (+1,200 - 450) = +750 (from 100,000 to 100,750)
      final accounts = await repo.getAccounts();
      final bank = accounts.firstWhere((a) => a.id == '2');
      expect(bank.balance, equals(100750.0));

      // 6. Explicitly update car market valuation to 430,000
      await repo.addAssetTransaction('car_10', {
        'type': 'Valuation',
        'amount': 430000.0,
        'title': 'تقييم سوقي جديد',
      });

      final updatedDetails = await repo.getAssetAccountDetails('car_10');
      expect(updatedDetails.currentValue, equals(430000.0));
      expect(updatedDetails.valueDifference, equals(30000.0)); // 430,000 - 400,000 purchase price
    });

    test('Business workflow: Add Capital & Withdraw Capital adjust financial wallet cleanly', () async {
      // 1. Add Business asset: Barber Salon with 150,000 initial value
      await repo.createAccount(
        const AccountItem(
          id: 'biz_1',
          name: 'صالون الحلاقة',
          type: 'investment',
          propertyCategory: 'business',
          balance: 150000.0,
          purchasePrice: 150000.0,
          icon: Icons.storefront,
        ),
      );

      // 2. Add Capital of 30,000 from Bank (id: 2)
      await repo.addAssetTransaction('biz_1', {
        'type': 'AddCapital',
        'amount': 30000.0,
        'title': 'شراء كراسي ومعدات جديدة',
        'financialAccountId': 2,
      });

      // Bank balance should be 100,000 - 30,000 = 70,000
      var accounts = await repo.getAccounts();
      var bank = accounts.firstWhere((a) => a.id == '2');
      expect(bank.balance, equals(70000.0));

      // 3. Withdraw Capital of 10,000 back to Bank (id: 2)
      await repo.addAssetTransaction('biz_1', {
        'type': 'WithdrawCapital',
        'amount': 10000.0,
        'title': 'سحب سيولة نقدية للمحفظة',
        'financialAccountId': 2,
      });

      accounts = await repo.getAccounts();
      bank = accounts.firstWhere((a) => a.id == '2');
      expect(bank.balance, equals(80000.0)); // 70,000 + 10,000

      // Details verification:
      // Invested Capital = 150,000 initial + 30,000 add - 10,000 withdraw = 170,000
      final details = await repo.getAssetAccountDetails('biz_1');
      expect(details.totalInvestedCapital, equals(170000.0));
    });

    test('Money Market Fund: Top up & Withdraw adjust invested capital without consumer expense tags', () async {
      // 1. Create MMF account with 50,000
      await repo.createAccount(
        const AccountItem(
          id: 'mmf_1',
          name: 'صندوق الذهب والنقد',
          type: 'investment',
          propertyCategory: 'fund',
          balance: 50000.0,
          purchasePrice: 50000.0,
          annualYieldRate: 21.5,
          icon: Icons.pie_chart,
        ),
      );

      // 2. Top up 25,000 from Bank (id: 2)
      await repo.addAssetTransaction('mmf_1', {
        'type': 'TopUp',
        'amount': 25000.0,
        'title': 'إيداع إضافي',
        'financialAccountId': 2,
      });

      // 3. Withdraw 5,000 to Bank (id: 2)
      await repo.addAssetTransaction('mmf_1', {
        'type': 'Withdraw',
        'amount': 5000.0,
        'title': 'سحب جزئي',
        'financialAccountId': 2,
      });

      // Bank balance should be 100,000 - 25,000 + 5,000 = 80,000
      final accounts = await repo.getAccounts();
      final bank = accounts.firstWhere((a) => a.id == '2');
      expect(bank.balance, equals(80000.0));

      // Fund Invested Capital should be 50,000 + 25,000 - 5,000 = 70,000
      final details = await repo.getAssetAccountDetails('mmf_1');
      expect(details.totalInvestedCapital, equals(70000.0));
    });

    test('Selling an asset archives it as sold, transfers full proceeds to financial wallet, and zeroes asset value', () async {
      await repo.createAccount(
        const AccountItem(
          id: 'car_sell',
          name: 'سيارة للبيع',
          type: 'investment',
          propertyCategory: 'car',
          balance: 350000.0,
          purchasePrice: 300000.0,
          icon: Icons.directions_car,
        ),
      );

      // Sell car for 380,000 into Bank (id: 2)
      await repo.addAssetTransaction('car_sell', {
        'type': 'Sell',
        'amount': 380000.0,
        'title': 'بيع السيارة نقداً',
        'financialAccountId': 2,
      });

      final activeAccounts = await repo.getAccounts();
      expect(activeAccounts.any((a) => a.id == 'car_sell'), isFalse);

      final allAccounts = await repo.getAccounts(includeArchived: true);
      final car = allAccounts.firstWhere((a) => a.id == 'car_sell');
      final bank = allAccounts.firstWhere((a) => a.id == '2');

      // Asset is archived as sold and balance becomes 0
      expect(car.balance, equals(0.0));
      expect(car.status, equals('sold'));
      expect(car.isSold, isTrue);
      expect(car.soldPrice, equals(380000.0));
      // Bank balance receives 380,000 (100,000 + 380,000 = 480,000)
      expect(bank.balance, equals(480000.0));

      // Subsequent sells or new transactions on sold asset are rejected
      expect(
        () => repo.addAssetTransaction('car_sell', {
          'type': 'Sell',
          'amount': 380000.0,
          'financialAccountId': 2,
        }),
        throwsA(isA<Exception>()),
      );
      expect(
        () => repo.addAssetTransaction('car_sell', {
          'type': 'Income',
          'amount': 500.0,
          'financialAccountId': 2,
        }),
        throwsA(isA<Exception>()),
      );
    });

    test('3-Choice Deletion: transferToDefault vs writeOff', () async {
      // 1. Asset 1 with 60,000 balance -> transferToDefault
      await repo.createAccount(
        const AccountItem(
          id: 'asset_del_1',
          name: 'أصل سيتم نقله',
          type: 'investment',
          propertyCategory: 'other',
          balance: 60000.0,
          icon: Icons.category,
        ),
      );

      // Delete with transferToDefault
      await repo.deleteAssetWithOption('asset_del_1', 'transferToDefault');

      var accounts = await repo.getAccounts();
      expect(accounts.any((a) => a.id == 'asset_del_1'), isFalse);
      // Main wallet (id: 1) should have received the 60,000 (from 20,000 to 80,000)
      final mainWallet = accounts.firstWhere((a) => a.id == '1');
      expect(mainWallet.balance, equals(80000.0));

      // 2. Asset 2 with 40,000 balance -> writeOff
      await repo.createAccount(
        const AccountItem(
          id: 'asset_del_2',
          name: 'أصل تالف',
          type: 'investment',
          propertyCategory: 'other',
          balance: 40000.0,
          icon: Icons.category,
        ),
      );

      await repo.deleteAssetWithOption('asset_del_2', 'writeOff');

      accounts = await repo.getAccounts();
      expect(accounts.any((a) => a.id == 'asset_del_2'), isFalse);
      // Main wallet balance should still be 80,000 (not modified by writeOff)
      final mainWalletAfter = accounts.firstWhere((a) => a.id == '1');
      expect(mainWalletAfter.balance, equals(80000.0));
    });

    test('3-Choice Deletion: Rejects invalid options, invalid target, and missing financial account', () async {
      await repo.createAccount(
        const AccountItem(
          id: 'asset_opt_guard',
          name: 'أصل لحماية خيارات الحذف',
          type: 'investment',
          propertyCategory: 'apartment',
          balance: 500000.0,
          currency: 'EGP',
          icon: Icons.apartment,
        ),
      );

      // 1. Invalid / Empty option rejected
      expect(
        () => repo.deleteAssetWithOption('asset_opt_guard', ''),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => repo.deleteAssetWithOption('asset_opt_guard', 'deleteOnly'),
        throwsA(isA<ArgumentError>()),
      );

      // Asset still intact
      var accounts = await repo.getAccounts();
      expect(accounts.any((a) => a.id == 'asset_opt_guard'), isTrue);

      // 2. Non-existent TargetFinancialAccountId rejected (does not fall back)
      final mainBefore = accounts.firstWhere((a) => a.id == '1').balance;
      expect(
        () => repo.deleteAssetWithOption('asset_opt_guard', 'transferToDefault', targetFinancialAccountId: '9999'),
        throwsA(isA<ArgumentError>()),
      );

      // Asset still intact and main account untouched
      accounts = await repo.getAccounts();
      expect(accounts.any((a) => a.id == 'asset_opt_guard'), isTrue);
      expect(accounts.firstWhere((a) => a.id == '1').balance, equals(mainBefore));

      // 3. Asset with no financial account at all fails and rolls back
      // Clear preferences to have ONLY an asset and a gold account
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'wallet_custom_accounts_guest',
        jsonEncode([
          const AccountItem(
            id: 'gold_sole',
            name: 'ذهب فقط',
            type: 'gold',
            balance: 50000.0,
            icon: Icons.diamond,
          ).toJson(),
          const AccountItem(
            id: 'asset_sole',
            name: 'أصل بدون محفظة',
            type: 'investment',
            propertyCategory: 'business',
            balance: 300000.0,
            icon: Icons.store,
          ).toJson(),
        ]),
      );

      expect(
        () => repo.deleteAssetWithOption('asset_sole', 'transferToDefault'),
        throwsA(isA<Exception>()),
      );

      accounts = await repo.getAccounts();
      // Asset must NOT have been deleted
      expect(accounts.any((a) => a.id == 'asset_sole'), isTrue);
      final assetSole = accounts.firstWhere((a) => a.id == 'asset_sole');
      expect(assetSole.balance, equals(300000.0));
    });

    test('Prevent Creating Money: Over-withdrawal and invalid amounts rejected', () async {
      await repo.createAccount(
        const AccountItem(
          id: 'fund_withdraw_test',
          name: 'صندوق سيولة تجربة',
          type: 'investment',
          propertyCategory: 'fund',
          balance: 15000.0,
          currency: 'EGP',
          icon: Icons.savings,
        ),
      );

      // 1. Amount <= 0 rejected
      expect(
        () => repo.addAssetTransaction('fund_withdraw_test', {
          'type': 'Withdraw',
          'amount': 0.0,
          'financialAccountId': 1,
        }),
        throwsA(isA<Exception>()),
      );
      expect(
        () => repo.addAssetTransaction('fund_withdraw_test', {
          'type': 'Withdraw',
          'amount': -500.0,
          'financialAccountId': 1,
        }),
        throwsA(isA<Exception>()),
      );

      // 2. Amount > balance rejected
      expect(
        () => repo.addAssetTransaction('fund_withdraw_test', {
          'type': 'Withdraw',
          'amount': 25000.0,
          'financialAccountId': 1,
        }),
        throwsA(isA<Exception>()),
      );

      // Verify asset balance untouched
      final accounts = await repo.getAccounts();
      final fund = accounts.firstWhere((a) => a.id == 'fund_withdraw_test');
      expect(fund.balance, equals(15000.0));
    });

    test('Account Type & Category Protection', () async {
      // 1. Attempting asset transaction on bank account fails
      expect(
        () => repo.addAssetTransaction('2', {
          'type': 'Valuation',
          'amount': 200000.0,
        }),
        throwsA(isA<Exception>()),
      );

      // 2. Unknown transaction type fails
      expect(
        () => repo.addAssetTransaction('car_sell', {
          'type': 'RandomTypeXYZ',
          'amount': 1000.0,
        }),
        throwsA(isA<Exception>()),
      );

      // 3. Category mismatch: MMF cannot have Income / Expense
      expect(
        () => repo.addAssetTransaction('fund_withdraw_test', {
          'type': 'Income',
          'amount': 500.0,
          'financialAccountId': 1,
        }),
        throwsA(isA<Exception>()),
      );

      // 4. Category mismatch: Car cannot have TopUp / Withdraw
      expect(
        () => repo.addAssetTransaction('car_sell', {
          'type': 'TopUp',
          'amount': 5000.0,
          'financialAccountId': 1,
        }),
        throwsA(isA<Exception>()),
      );
    });

    test('Deletion Recomputation: Deleting older valuation preserves newer valuation', () async {
      await repo.createAccount(
        AccountItem(
          id: 'apt_recompute',
          name: 'شقة تجربة الحذف',
          type: 'investment',
          propertyCategory: 'apartment',
          balance: 2000000.0,
          lastValuationDate: DateTime(2025, 12, 1),
          currency: 'EGP',
          icon: Icons.apartment,
        ),
      );

      // Valuation 1: 2,200,000 on Jan 1
      final v1 = await repo.addAssetTransaction('apt_recompute', {
        'type': 'Valuation',
        'amount': 2200000.0,
        'transactionDate': DateTime(2026, 1, 1).toIso8601String(),
      });

      // Valuation 2: 2,500,000 on Feb 1
      await repo.addAssetTransaction('apt_recompute', {
        'type': 'Valuation',
        'amount': 2500000.0,
        'transactionDate': DateTime(2026, 2, 1).toIso8601String(),
      });

      var accounts = await repo.getAccounts();
      var apt = accounts.firstWhere((a) => a.id == 'apt_recompute');
      expect(apt.balance, equals(2500000.0));

      // Delete Valuation 1 (older)
      await repo.deleteAssetTransaction('apt_recompute', v1.id);

      accounts = await repo.getAccounts();
      apt = accounts.firstWhere((a) => a.id == 'apt_recompute');
      // Crucial: Newer valuation (2,500,000) must remain preserved!
      expect(apt.balance, equals(2500000.0));
    });

    test('Deletion Recomputation: Deleting a sale restores pre-sale valuation, active status, and reverses financial account', () async {
      await repo.createAccount(
        const AccountItem(
          id: 'car_presale_test',
          name: 'سيارة للبيع والحذف',
          type: 'investment',
          propertyCategory: 'car',
          balance: 300000.0,
          currency: 'EGP',
          icon: Icons.directions_car,
        ),
      );

      final bankBefore = (await repo.getAccounts()).firstWhere((a) => a.id == '2').balance;

      // Sell the car for 350,000 (different from 300,000 valuation)
      final sellTx = await repo.addAssetTransaction('car_presale_test', {
        'type': 'Sell',
        'amount': 350000.0,
        'financialAccountId': 2,
        'transactionDate': DateTime(2026, 3, 1).toIso8601String(),
      });

      var accounts = await repo.getAccounts(includeArchived: true);
      var car = accounts.firstWhere((a) => a.id == 'car_presale_test');
      var bank = accounts.firstWhere((a) => a.id == '2');
      expect(car.balance, equals(0.0));
      expect(car.status, equals('sold'));
      expect(car.isSold, isTrue);
      expect(car.soldPrice, equals(350000.0));
      expect(bank.balance, equals(bankBefore + 350000.0));

      // Now delete the sale transaction!
      await repo.deleteAssetTransaction('car_presale_test', sellTx.id);

      accounts = await repo.getAccounts();
      car = accounts.firstWhere((a) => a.id == 'car_presale_test');
      bank = accounts.firstWhere((a) => a.id == '2');

      // Crucial: pre-sale valuation (300,000) and active status are restored
      expect(car.balance, equals(300000.0));
      expect(car.status, equals('active'));
      expect(car.isArchived, isFalse);
      // Bank balance is exactly reversed by 350,000
      expect(bank.balance, equals(bankBefore));
    });

    test('Asset Sale Lifecycle: partial sell rejected, FX sell undone at exact saved proceeds, and delete-option guards', () async {
      await repo.createAccount(
        const AccountItem(
          id: 'usd_apt',
          name: 'شقة بالدولار',
          type: 'investment',
          propertyCategory: 'apartment',
          balance: 100000.0,
          purchasePrice: 80000.0,
          currency: 'USD',
          icon: Icons.apartment,
        ),
      );

      // Partial sale is blocked
      expect(
        () => repo.addAssetTransaction('usd_apt', {
          'type': 'Sell',
          'amount': 50000.0,
          'isPartialSale': true,
          'financialAccountId': 2,
          'exchangeRate': 50.0,
        }),
        throwsA(isA<Exception>()),
      );

      // Full FX sale: 100,000 USD * 50 = 5,000,000 EGP
      final bankBefore = (await repo.getAccounts()).firstWhere((a) => a.id == '2').balance;
      final fxSale = await repo.addAssetTransaction('usd_apt', {
        'type': 'Sell',
        'amount': 110000.0,
        'financialAccountId': 2,
        'exchangeRate': 50.0,
      });

      final details = await repo.getAssetAccountDetails('usd_apt');
      expect(details.hasReliableCostBasis, isTrue);
      expect(details.realizedProfitLoss, equals(30000.0)); // 110k - 80k
      expect(details.saleProceedsAmount, equals(5500000.0));
      expect(details.saleProceedsCurrency, equals('EGP'));

      await repo.deleteAssetTransaction('usd_apt', fxSale.id);
      final bankAfterUndo = (await repo.getAccounts()).firstWhere((a) => a.id == '2').balance;
      expect(bankAfterUndo, equals(bankBefore));

      // Zero balance cannot transferToDefault
      await repo.createAccount(
        const AccountItem(
          id: 'zero_asset',
          name: 'أصل قيمته صفر',
          type: 'investment',
          propertyCategory: 'other',
          balance: 0.0,
          currency: 'EGP',
          icon: Icons.category,
        ),
      );
      expect(
        () => repo.deleteAssetWithOption('zero_asset', 'transferToDefault'),
        throwsA(isA<Exception>()),
      );

      // writeOff with history preserves as removed; without history deletes permanently
      await repo.createAccount(
        const AccountItem(
          id: 'hist_asset',
          name: 'أصل بسجل',
          type: 'investment',
          propertyCategory: 'car',
          balance: 250000.0,
          currency: 'EGP',
          icon: Icons.directions_car,
        ),
      );
      await repo.addAssetTransaction('hist_asset', {
        'type': 'Valuation',
        'amount': 260000.0,
      });
      await repo.deleteAssetWithOption('hist_asset', 'writeOff');

      final activeAfterWriteOff = await repo.getAccounts();
      expect(activeAfterWriteOff.any((a) => a.id == 'hist_asset'), isFalse);

      final allAfterWriteOff = await repo.getAccounts(includeArchived: true);
      final archivedRemoved = allAfterWriteOff.firstWhere((a) => a.id == 'hist_asset');
      expect(archivedRemoved.status, equals('removed'));
      expect(archivedRemoved.balance, equals(0.0));
    });

    test('Two-Currency Transaction: Exchange rate applied and accurately reversed on deletion', () async {
      // Create USD asset account
      await repo.createAccount(
        const AccountItem(
          id: 'usd_fund',
          name: 'US Tech Fund',
          type: 'investment',
          propertyCategory: 'fund',
          balance: 1000.0,
          currency: 'USD',
          icon: Icons.trending_up,
        ),
      );

      // Financial account 2 is in EGP
      final bankBefore = (await repo.getAccounts()).firstWhere((a) => a.id == '2').balance;

      // Withdraw $200 from USD fund into EGP bank at exchange rate 50.0
      // 200 * 50.0 = 10,000 EGP
      final tx = await repo.addAssetTransaction('usd_fund', {
        'type': 'Withdraw',
        'amount': 200.0,
        'exchangeRate': 50.0,
        'financialAccountId': 2,
      });

      expect(tx.exchangeRate, equals(50.0));
      expect(tx.financialAccountAmount, equals(10000.0));

      var accounts = await repo.getAccounts();
      var usdFund = accounts.firstWhere((a) => a.id == 'usd_fund');
      var bank = accounts.firstWhere((a) => a.id == '2');

      // Asset reduced by $200 ($1000 -> $800)
      expect(usdFund.balance, equals(800.0));
      // Bank increased by 10,000 EGP
      expect(bank.balance, equals(bankBefore + 10000.0));

      // Now delete the withdrawal transaction
      await repo.deleteAssetTransaction('usd_fund', tx.id);

      accounts = await repo.getAccounts();
      usdFund = accounts.firstWhere((a) => a.id == 'usd_fund');
      bank = accounts.firstWhere((a) => a.id == '2');

      // Asset balance restored to 1000
      expect(usdFund.balance, equals(1000.0));
      // Bank balance restored without drift
      expect(bank.balance, equals(bankBefore));
    });

    test('Cost Basis Reliability: creating asset without explicit purchasePrice does not copy balance, and legacy copied rows are unreliable', () async {
      await repo.createAccount(
        const AccountItem(
          id: 'est_apt',
          name: 'شقة تقديرية',
          type: 'investment',
          propertyCategory: 'apartment',
          balance: 2000000.0,
          currency: 'EGP',
          icon: Icons.apartment,
        ),
      );

      final details = await repo.getAssetAccountDetails('est_apt');
      expect(details.purchasePrice, isNull);
      expect(details.hasReliableCostBasis, isFalse);

      // Legacy account where balance == purchasePrice but hasExplicitPurchasePrice == false
      await repo.createAccount(
        const AccountItem(
          id: 'legacy_car',
          name: 'سيارة قديمة',
          type: 'investment',
          propertyCategory: 'car',
          balance: 300000.0,
          purchasePrice: 300000.0,
          hasExplicitPurchasePrice: false,
          currency: 'EGP',
          icon: Icons.directions_car,
        ),
      );

      // Simulate legacy flag false
      final accounts = await repo.getAccounts();
      final idx = accounts.indexWhere((a) => a.id == 'legacy_car');
      accounts[idx] = accounts[idx].copyWith(hasExplicitPurchasePrice: false);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'wallet_custom_accounts_guest',
        jsonEncode(accounts.map((a) => a.toJson()).toList()),
      );

      await repo.addAssetTransaction('legacy_car', {
        'type': 'Sell',
        'amount': 350000.0,
        'financialAccountId': 2,
      });

      final legacyDetails = await repo.getAssetAccountDetails('legacy_car');
      expect(legacyDetails.hasReliableCostBasis, isFalse);
      expect(legacyDetails.realizedProfitLoss, isNull);
    });

    test('DeleteAssetWithOption drift guard rejects mismatched expected value or rate', () async {
      await repo.createAccount(
        const AccountItem(
          id: 'drift_car',
          name: 'Drift Car',
          type: 'investment',
          propertyCategory: 'car',
          balance: 10000.0,
          currency: 'USD',
          icon: Icons.directions_car,
        ),
      );

      expect(
        () => repo.deleteAssetWithOption(
          'drift_car',
          'transferToDefault',
          exchangeRate: 50.0,
          expectedAssetValue: 9000.0,
          expectedExchangeRate: 50.0,
        ),
        throwsA(isA<Exception>()),
      );

      expect(
        () => repo.deleteAssetWithOption(
          'drift_car',
          'transferToDefault',
          exchangeRate: 48.0,
          expectedAssetValue: 10000.0,
          expectedExchangeRate: 50.0,
        ),
        throwsA(isA<Exception>()),
      );

      final accounts = await repo.getAccounts();
      expect(accounts.any((a) => a.id == 'drift_car'), isTrue);
    });

    test('CreateAsset (local): deducts paid amount (same & FX), blocks missing paid/FX, and distinguishes owned vs paid initial tx', () async {
      // 1. Same-currency payment deducts purchasePrice (400k), not balance (450k)
      await repo.createAccount(
        const AccountItem(
          id: 'paid_car',
          name: 'Paid Car',
          type: 'investment',
          propertyCategory: 'car',
          balance: 450000.0,
          purchasePrice: 400000.0,
          hasExplicitPurchasePrice: true,
          initialFinancialAccountId: '2', // Bank starts at 100,000? Let's top up or expect negative/exact delta
          currency: 'EGP',
          icon: Icons.directions_car,
        ),
      );

      var bankAfter = (await repo.getAccounts()).firstWhere((a) => a.id == '2');
      expect(bankAfter.balance, equals(100000.0 - 400000.0));
      final paidDetails = await repo.getAssetAccountDetails('paid_car');
      expect(paidDetails.hasReliableCostBasis, isTrue);
      expect(paidDetails.transactions.single.type, equals('Buy'));

      // 2. Cross-currency payment deducts purchasePrice * initialExchangeRate
      await repo.createAccount(
        const AccountItem(
          id: 'paid_usd_fund',
          name: 'USD Fund',
          type: 'investment',
          propertyCategory: 'fund',
          balance: 100.0,
          purchasePrice: 100.0,
          hasExplicitPurchasePrice: true,
          initialFinancialAccountId: '1', // Main wallet starts at 20,000 EGP
          initialExchangeRate: 50.0,
          currency: 'USD',
          icon: Icons.pie_chart,
        ),
      );
      var mainAfter = (await repo.getAccounts()).firstWhere((a) => a.id == '1');
      expect(mainAfter.balance, equals(20000.0 - 5000.0));

      // 3. Wallet selected without purchasePrice -> throws
      expect(
        () => repo.createAccount(
          const AccountItem(
            id: 'missing_paid',
            name: 'Missing Paid',
            type: 'investment',
            propertyCategory: 'car',
            balance: 100000.0,
            initialFinancialAccountId: '1',
            currency: 'EGP',
            icon: Icons.directions_car,
          ),
        ),
        throwsA(isA<Exception>()),
      );

      // 4. Cross-currency wallet selected without exchange rate -> throws
      expect(
        () => repo.createAccount(
          const AccountItem(
            id: 'missing_fx',
            name: 'Missing FX',
            type: 'investment',
            propertyCategory: 'car',
            balance: 1000.0,
            purchasePrice: 1000.0,
            hasExplicitPurchasePrice: true,
            initialFinancialAccountId: '1',
            currency: 'USD',
            icon: Icons.directions_car,
          ),
        ),
        throwsA(isA<Exception>()),
      );

      // 5. "Not from an account" with known cost -> Valuation tx, hasReliableCostBasis == true
      await repo.createAccount(
        const AccountItem(
          id: 'owned_known',
          name: 'Owned Known',
          type: 'investment',
          propertyCategory: 'apartment',
          balance: 2000000.0,
          purchasePrice: 1500000.0,
          hasExplicitPurchasePrice: true,
          currency: 'EGP',
          icon: Icons.apartment,
        ),
      );
      final ownedKnownDetails = await repo.getAssetAccountDetails('owned_known');
      expect(ownedKnownDetails.hasReliableCostBasis, isTrue);
      expect(ownedKnownDetails.transactions.single.type, equals('Valuation'));
      expect(ownedKnownDetails.transactions.single.title, equals('تقييم افتتاحي'));

      // 6. "Not from an account" without cost -> Valuation tx, hasReliableCostBasis == false
      await repo.createAccount(
        const AccountItem(
          id: 'owned_unknown',
          name: 'Owned Unknown',
          type: 'investment',
          propertyCategory: 'apartment',
          balance: 2000000.0,
          currency: 'EGP',
          icon: Icons.apartment,
        ),
      );
      final ownedUnknownDetails = await repo.getAssetAccountDetails('owned_unknown');
      expect(ownedUnknownDetails.hasReliableCostBasis, isFalse);
      expect(ownedUnknownDetails.transactions.single.type, equals('Valuation'));
    });

    test('Business & Fund (local): 100k paid at creation + 20k added later yields 120k cost basis (same & cross currency)', () async {
      // 1. Business (same currency): worth 120k, paid 100k at creation, +20k AddCapital -> 120k (not 220k)
      await repo.createAccount(
        const AccountItem(
          id: 'biz_120k',
          name: 'مشروع ١٢٠ ألف',
          type: 'investment',
          propertyCategory: 'business',
          balance: 120000.0,
          purchasePrice: 100000.0,
          hasExplicitPurchasePrice: true,
          initialFinancialAccountId: '2',
          currency: 'EGP',
          icon: Icons.store,
        ),
      );
      await repo.addAssetTransaction('biz_120k', {
        'type': 'AddCapital',
        'amount': 20000.0,
        'financialAccountId': 2,
      });

      final bizDetails = await repo.getAssetAccountDetails('biz_120k');
      expect(bizDetails.totalInvestedCapital, equals(120000.0));
      expect(bizDetails.hasReliableCostBasis, isTrue);

      // 2. Fund (cross-currency USD -> EGP): paid 1,000 USD at creation (rate 50), +200 USD TopUp -> 1,200 USD cost basis
      await repo.createAccount(
        const AccountItem(
          id: 'fund_fx_1200',
          name: 'صندوق دولاري',
          type: 'investment',
          propertyCategory: 'fund',
          balance: 1200.0,
          purchasePrice: 1000.0,
          hasExplicitPurchasePrice: true,
          initialFinancialAccountId: '1',
          initialExchangeRate: 50.0,
          currency: 'USD',
          icon: Icons.pie_chart,
        ),
      );
      await repo.addAssetTransaction('fund_fx_1200', {
        'type': 'TopUp',
        'amount': 200.0,
        'exchangeRate': 50.0,
        'financialAccountId': 1,
      });

      final fundDetails = await repo.getAssetAccountDetails('fund_fx_1200');
      expect(fundDetails.totalInvestedCapital, equals(1200.0));
      expect(fundDetails.hasReliableCostBasis, isTrue);
    });

    test(
      'Business & Fund (local): deleting subsequent AddCapital/TopUp counts initial funding once and blocks deleting initial funding',
      () async {
        SharedPreferences.setMockInitialValues({
          'wallet_custom_accounts_guest': jsonEncode([
            const AccountItem(
              id: '50',
              name: 'EGP Bank',
              type: 'bank',
              balance: 500000.0,
              currency: 'EGP',
              icon: Icons.account_balance,
              isMain: true,
            ).toJson(),
          ]),
        });

        final repo = AccountRepository();

        // 1. Same-currency Business: 100,000 paid from EGP Bank
        final biz = await repo.createAccount(
          const AccountItem(
            id: 'biz_del_test',
            name: 'Local Bakery',
            type: 'investment',
            balance: 100000.0,
            currency: 'EGP',
            icon: Icons.business_center,
            propertyCategory: 'business',
            purchasePrice: 100000.0,
            hasExplicitPurchasePrice: true,
            initialFinancialAccountId: '50',
            initialExchangeRate: 1.0,
          ),
        );

        // Add subsequent AddCapital of 20,000 -> CurrentValue becomes 120,000, TotalInvestedCapital 120,000, Bank 380,000
        await repo.addAssetTransaction(biz.id, {
          'type': 'AddCapital',
          'amount': 20000.0,
          'financialAccountId': 50,
          'title': 'Expansion',
        });

        var bizDetails = await repo.getAssetAccountDetails(biz.id);
        expect(bizDetails.currentValue, equals(120000.0));
        expect(bizDetails.totalInvestedCapital, equals(120000.0));
        var accounts = await repo.getAccounts();
        expect(accounts.firstWhere((a) => a.id == '50').balance, equals(380000.0));

        // Delete the subsequent AddCapital tx
        final addCapTx = bizDetails.transactions.firstWhere(
          (t) => t.type == 'AddCapital' && !t.isInitialFunding,
        );
        final deletedBiz = await repo.deleteAssetTransaction(biz.id, addCapTx.id);
        expect(deletedBiz, isTrue);

        bizDetails = await repo.getAssetAccountDetails(biz.id);
        expect(bizDetails.currentValue, equals(100000.0));
        expect(bizDetails.totalInvestedCapital, equals(100000.0));
        accounts = await repo.getAccounts();
        expect(accounts.firstWhere((a) => a.id == '50').balance, equals(400000.0));

        // Deleting initial funding tx directly must throw & leave balances intact
        final initBizTx = bizDetails.transactions.firstWhere((t) => t.isInitialFunding);
        await expectLater(
          () => repo.deleteAssetTransaction(biz.id, initBizTx.id),
          throwsException,
        );
        bizDetails = await repo.getAssetAccountDetails(biz.id);
        expect(bizDetails.currentValue, equals(100000.0));
        expect(bizDetails.totalInvestedCapital, equals(100000.0));
        accounts = await repo.getAccounts();
        expect(accounts.firstWhere((a) => a.id == '50').balance, equals(400000.0));

        // 2. Cross-currency Fund (USD) funded from EGP Bank at rate 50.0
        final fund = await repo.createAccount(
          const AccountItem(
            id: 'fund_del_test',
            name: 'USD MMF',
            type: 'investment',
            balance: 1000.0,
            currency: 'USD',
            icon: Icons.trending_up,
            propertyCategory: 'fund',
            purchasePrice: 1000.0,
            hasExplicitPurchasePrice: true,
            initialFinancialAccountId: '50',
            initialExchangeRate: 50.0,
          ),
        );

        // Add subsequent TopUp 200 USD (10,000 EGP) -> Fund 1,200 USD, Bank 340,000 EGP
        await repo.addAssetTransaction(fund.id, {
          'type': 'TopUp',
          'amount': 200.0,
          'exchangeRate': 50.0,
          'financialAccountId': 50,
          'title': 'Monthly TopUp',
        });

        var fundDetails = await repo.getAssetAccountDetails(fund.id);
        expect(fundDetails.currentValue, equals(1200.0));
        expect(fundDetails.totalInvestedCapital, equals(1200.0));
        accounts = await repo.getAccounts();
        expect(accounts.firstWhere((a) => a.id == '50').balance, equals(340000.0));

        // Delete subsequent TopUp
        final topUpTx = fundDetails.transactions.firstWhere(
          (t) => t.type == 'TopUp' && !t.isInitialFunding,
        );
        final deletedFund = await repo.deleteAssetTransaction(fund.id, topUpTx.id);
        expect(deletedFund, isTrue);

        fundDetails = await repo.getAssetAccountDetails(fund.id);
        expect(fundDetails.currentValue, equals(1000.0));
        expect(fundDetails.totalInvestedCapital, equals(1000.0));
        accounts = await repo.getAccounts();
        expect(accounts.firstWhere((a) => a.id == '50').balance, equals(350000.0));

        // Deleting initial funding tx of fund must also throw
        final initFundTx = fundDetails.transactions.firstWhere((t) => t.isInitialFunding);
        await expectLater(
          () => repo.deleteAssetTransaction(fund.id, initFundTx.id),
          throwsException,
        );
        accounts = await repo.getAccounts();
        expect(accounts.firstWhere((a) => a.id == '50').balance, equals(350000.0));
      },
    );

    test('Car, Apartment, Business, and Other: capital movements separate from market value, optional valuation, and guards', () async {
      final repo = AccountRepository();
      for (final cat in ['car', 'apartment', 'business', 'other']) {
        final assetId = 'asset_$cat';
        SharedPreferences.setMockInitialValues({
          'wallet_custom_accounts_guest': jsonEncode([
            const AccountItem(
              id: '10',
              name: 'Main Bank',
              type: 'bank',
              balance: 500000.0,
              currency: 'EGP',
              icon: Icons.account_balance,
              isMain: true,
            ).toJson(),
            AccountItem(
              id: assetId,
              name: 'My $cat',
              type: 'investment',
              propertyCategory: cat,
              balance: 100000.0,
              purchasePrice: 100000.0,
              hasExplicitPurchasePrice: true,
              totalInvestedAmount: 100000.0,
              currency: 'EGP',
              icon: Icons.directions_car,
            ).toJson(),
          ]),
        });

        // Operating income & expense change bank & net operating profit, NOT market value
        await repo.addAssetTransaction(assetId, {
          'type': 'Income',
          'amount': 12000.0,
          'financialAccountId': 10,
        });
        await repo.addAssetTransaction(assetId, {
          'type': 'Expense',
          'amount': 2000.0,
          'financialAccountId': 10,
        });

        // TopUp without newAssetValue -> increases asset balance by 30,000 (to 130,000), updates totalInvestedCapital & bank, pendingCapitalAdjustment stays 0, Net Worth invariant
        await repo.addAssetTransaction(assetId, {
          'type': 'TopUp',
          'amount': 30000.0,
          'financialAccountId': 10,
        });
        var details = await repo.getAssetAccountDetails(assetId);
        expect(details.currentValue, equals(130000.0));
        expect(details.totalInvestedCapital, equals(130000.0));
        expect(details.netOperatingProfit, equals(10000.0));
        var accs = await repo.getAccounts();
        var updatedAsset = accs.firstWhere((a) => a.id == assetId);
        var updatedBank = accs.firstWhere((a) => a.id == '10');
        expect(updatedAsset.pendingCapitalAdjustment, equals(0.0));
        // Bank (500k + 10k operating - 30k topup = 480k) + Asset (130k) == 610k (unchanged from 510k + 100k!)
        expect(updatedBank.balance + updatedAsset.balance + updatedAsset.pendingCapitalAdjustment, equals(610000.0));

        // Legacy Withdraw with optional newAssetValue -> updates totalInvestedCapital, bank, AND market value, resets pendingCapitalAdjustment
        final withdrawTx = await repo.addAssetTransaction(assetId, {
          'type': 'Withdraw',
          'amount': 15000.0,
          'financialAccountId': 10,
          'newAssetValue': 125000.0,
        });
        expect(withdrawTx.linkedAssetTransactionId, isNotNull);
        details = await repo.getAssetAccountDetails(assetId);
        expect(details.currentValue, equals(125000.0));
        expect(details.totalInvestedCapital, equals(115000.0));
        expect(details.transactions.any((t) => t.type == 'Valuation' && t.amount == 125000.0 && t.linkedAssetTransactionId == withdrawTx.id), isTrue);

        // Deleting the Withdraw tx also removes its linked Valuation and restores asset value to 130,000 & pendingCapitalAdjustment to 0
        expect(await repo.deleteAssetTransaction(assetId, withdrawTx.id), isTrue);
        details = await repo.getAssetAccountDetails(assetId);
        expect(details.currentValue, equals(130000.0));
        expect(details.totalInvestedCapital, equals(130000.0));
        expect(details.transactions.any((t) => t.id == withdrawTx.linkedAssetTransactionId), isFalse);
        accs = await repo.getAccounts();
        expect(accs.firstWhere((a) => a.id == assetId).pendingCapitalAdjustment, equals(0.0));

        // Over-withdrawal > recoverable capital (130,000) rejected
        await expectLater(
          () => repo.addAssetTransaction(assetId, {
            'type': 'WithdrawCapital',
            'amount': 130001.0,
            'financialAccountId': 10,
          }),
          throwsException,
        );
      }

      // Cross-currency TopUp (USD asset from EGP bank at rate 50.0) & exact reversal on deletion
      SharedPreferences.setMockInitialValues({
        'wallet_custom_accounts_guest': jsonEncode([
          const AccountItem(
            id: '10',
            name: 'EGP Bank',
            type: 'bank',
            balance: 200000.0,
            currency: 'EGP',
            icon: Icons.account_balance,
            isMain: true,
          ).toJson(),
          const AccountItem(
            id: 'usd_car',
            name: 'USD Car',
            type: 'investment',
            propertyCategory: 'car',
            balance: 10000.0,
            purchasePrice: 10000.0,
            hasExplicitPurchasePrice: true,
            totalInvestedAmount: 10000.0,
            currency: 'USD',
            icon: Icons.directions_car,
          ).toJson(),
        ]),
      });
      final fxTx = await repo.addAssetTransaction('usd_car', {
        'type': 'TopUp',
        'amount': 1000.0,
        'exchangeRate': 50.0,
        'financialAccountId': 10,
      });
      var fxAccs = await repo.getAccounts();
      expect(fxAccs.firstWhere((a) => a.id == '10').balance, equals(150000.0));
      expect(await repo.deleteAssetTransaction('usd_car', fxTx.id), isTrue);
      fxAccs = await repo.getAccounts();
      expect(fxAccs.firstWhere((a) => a.id == '10').balance, equals(200000.0));

      // Stocks & Crypto isolation in local mode
      SharedPreferences.setMockInitialValues({
        'wallet_custom_accounts_guest': jsonEncode([
          const AccountItem(
            id: '10',
            name: 'EGP Bank',
            type: 'bank',
            balance: 100000.0,
            currency: 'EGP',
            icon: Icons.account_balance,
            isMain: true,
          ).toJson(),
          const AccountItem(
            id: 'stocks_1',
            name: 'EGX',
            type: 'investment',
            propertyCategory: 'stocks_crypto',
            investmentPlatform: 'egx',
            balance: 50000.0,
            currency: 'EGP',
            icon: Icons.candlestick_chart,
          ).toJson(),
        ]),
      });
      for (final badType in ['TopUp', 'Withdraw', 'AddCapital', 'WithdrawCapital']) {
        await expectLater(
          () => repo.addAssetTransaction('stocks_1', {
            'type': badType,
            'amount': 1000.0,
            'financialAccountId': 10,
          }),
          throwsException,
        );
      }

      // Low-balance withdrawal edge case: market value (60k) < totalInvestedAmount (100k)
      SharedPreferences.setMockInitialValues({
        'wallet_custom_accounts_guest': jsonEncode([
          const AccountItem(
            id: '10',
            name: 'EGP Bank',
            type: 'bank',
            balance: 100000.0,
            currency: 'EGP',
            icon: Icons.account_balance,
            isMain: true,
          ).toJson(),
          const AccountItem(
            id: 'dep_car',
            name: 'Depreciated Car',
            type: 'investment',
            propertyCategory: 'car',
            balance: 60000.0,
            purchasePrice: 100000.0,
            hasExplicitPurchasePrice: true,
            totalInvestedAmount: 100000.0,
            currency: 'EGP',
            icon: Icons.directions_car,
          ).toJson(),
        ]),
      });

      // Withdrawing 80k without newAssetValue rejected (would create +20k phantom Net Worth)
      await expectLater(
        () => repo.addAssetTransaction('dep_car', {
          'type': 'WithdrawCapital',
          'amount': 80000.0,
          'financialAccountId': 10,
        }),
        throwsException,
      );

      // Withdrawing 60k without newAssetValue succeeds and preserves Net Worth at 160k
      await repo.addAssetTransaction('dep_car', {
        'type': 'WithdrawCapital',
        'amount': 60000.0,
        'financialAccountId': 10,
      });
      final lowAccs = await repo.getAccounts();
      final lowBank = lowAccs.firstWhere((a) => a.id == '10');
      final lowCar = lowAccs.firstWhere((a) => a.id == 'dep_car');
      expect(lowBank.balance, equals(160000.0));
      expect(lowCar.balance, equals(0.0));
      expect(lowCar.pendingCapitalAdjustment, equals(0.0));
      expect(lowBank.balance + (lowCar.balance + lowCar.pendingCapitalAdjustment), equals(160000.0));
    });

    test('Recording order (not transactionDate) governs local asset value and deletion reconstruction', () async {
      SharedPreferences.setMockInitialValues({
        'wallet_custom_accounts_guest': jsonEncode([
          const AccountItem(
            id: '10',
            name: 'EGP Bank',
            type: 'bank',
            balance: 200000.0,
            currency: 'EGP',
            icon: Icons.account_balance,
            isMain: true,
          ).toJson(),
          const AccountItem(
            id: '20',
            name: 'Car 1',
            type: 'investment',
            propertyCategory: 'car',
            balance: 50000.0,
            purchasePrice: 50000.0,
            hasExplicitPurchasePrice: true,
            totalInvestedAmount: 50000.0,
            currency: 'EGP',
            icon: Icons.directions_car,
          ).toJson(),
          const AccountItem(
            id: '21',
            name: 'Car 2',
            type: 'investment',
            propertyCategory: 'car',
            balance: 50000.0,
            purchasePrice: 50000.0,
            hasExplicitPurchasePrice: true,
            totalInvestedAmount: 50000.0,
            currency: 'EGP',
            icon: Icons.directions_car,
          ).toJson(),
        ]),
      });

      final today = DateTime.now();
      final yesterday = today.subtract(const Duration(days: 1));
      final twoDaysAgo = today.subtract(const Duration(days: 2));

      // Scenario 1: Deposit 9,000 then Record value 100,000 -> 100,000
      await repo.addAssetTransaction('20', {
        'type': 'AddCapital',
        'amount': 9000.0,
        'financialAccountId': 10,
        'transactionDate': today.toIso8601String(),
      });
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await repo.addAssetTransaction('20', {
        'type': 'Valuation',
        'amount': 100000.0,
        'transactionDate': today.toIso8601String(),
      });
      expect((await repo.getAssetAccountDetails('20')).currentValue, equals(100000.0));

      // Scenario 2: Record value 100,000 (today), then Deposit 9,000 (yesterday) -> 109,000
      await repo.addAssetTransaction('21', {
        'type': 'Valuation',
        'amount': 100000.0,
        'transactionDate': today.toIso8601String(),
      });
      await Future<void>.delayed(const Duration(milliseconds: 5));
      final backdatedDep = await repo.addAssetTransaction('21', {
        'type': 'AddCapital',
        'amount': 9000.0,
        'financialAccountId': 10,
        'transactionDate': yesterday.toIso8601String(),
      });
      final details21AfterDep = await repo.getAssetAccountDetails('21');
      expect(details21AfterDep.currentValue, equals(109000.0));
      expect(details21AfterDep.valueHistory.last.value, equals(109000.0));
      expect(details21AfterDep.valueHistory.last.date.day, equals(today.day));

      // Withdraw 4,000 (2 days ago) -> 105,000
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await repo.addAssetTransaction('21', {
        'type': 'WithdrawCapital',
        'amount': 4000.0,
        'financialAccountId': 10,
        'transactionDate': twoDaysAgo.toIso8601String(),
      });
      expect((await repo.getAssetAccountDetails('21')).currentValue, equals(105000.0));

      // Delete backdated 9,000 deposit -> reconstructs to 100,000 - 4,000 = 96,000
      expect(await repo.deleteAssetTransaction('21', backdatedDep.id), isTrue);
      expect((await repo.getAssetAccountDetails('21')).currentValue, equals(96000.0));
    });

    test('Offline Archive Caching: load active + archived -> refresh Home (active only) -> go offline -> Archived stays available & sold never returns to active', () async {
      bool isOffline = false;
      final serverActive = [
        {
          'id': 1,
          'name': 'Main Wallet',
          'type': 'cash',
          'balance': 5000.0,
          'isMain': true,
          'currency': 'EGP',
          'status': 'active',
        },
        {
          'id': 2,
          'name': 'Active Car',
          'type': 'investment',
          'propertyCategory': 'car',
          'balance': 300000.0,
          'currency': 'EGP',
          'status': 'active',
        },
      ];
      final serverArchived = [
        {
          'id': 3,
          'name': 'Sold Apartment',
          'type': 'investment',
          'propertyCategory': 'apartment',
          'balance': 0.0,
          'currency': 'EGP',
          'status': 'sold',
          'soldPrice': 1500000.0,
        },
      ];

      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            if (isOffline) {
              return handler.reject(
                DioException(
                  requestOptions: options,
                  type: DioExceptionType.connectionError,
                  message: 'Offline',
                ),
              );
            }
            final includeArchived =
                options.queryParameters['includeArchived'] == true ||
                options.queryParameters['includeArchived'] == 'true';
            return handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: includeArchived
                    ? [...serverActive, ...serverArchived]
                    : serverActive,
              ),
            );
          },
        ),
      );
      ApiService().dioForTesting = dio;

      // 1. Load active + archived from server
      final initialAll = await repo.getAccounts(includeArchived: true);
      expect(initialAll.length, equals(3));

      // 2. Home refresh (active only)
      final homeActive = await repo.getAccounts(includeArchived: false);
      expect(homeActive.length, equals(2));
      expect(homeActive.any((a) => a.id == '3'), isFalse);

      // 3. Go offline -> Archived must still be available, active must NOT contain sold asset
      isOffline = true;
      final offlineActive = await repo.getAccounts(includeArchived: false);
      expect(offlineActive.any((a) => a.id == '3'), isFalse);
      expect(offlineActive.length, equals(2));

      final offlineAll = await repo.getAccounts(includeArchived: true);
      expect(offlineAll.any((a) => a.id == '3' && a.isSold), isTrue);
    });

    test('PushNotificationService dispatches and consumes asset_valuation_reminder payload', () async {
      final received = <Map<String, dynamic>>[];
      final sub = PushNotificationService.onNotificationTap.listen(received.add);
      addTearDown(sub.cancel);

      PushNotificationService.handleNotificationTap({
        'type': 'asset_valuation_reminder',
        'accountId': '102',
      });
      await Future<void>.delayed(Duration.zero);

      expect(received.length, 1);
      expect(received.first['type'], 'asset_valuation_reminder');
      expect(received.first['accountId'], '102');

      final pending = PushNotificationService.consumePendingNotificationData();
      expect(pending?['accountId'], '102');
      expect(PushNotificationService.consumePendingNotificationData(), isNull);
    });
  });
}
