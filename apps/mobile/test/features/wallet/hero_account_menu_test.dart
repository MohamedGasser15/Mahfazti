import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/hero_account_menu.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:neo_cupertino/neo_cupertino.dart';

void main() {
  group('HeroAccountMenu Classification & Ordering', () {
    test('classifies every account type accurately and leaves certificate & savings unclassified', () {
      expect(
        classifyHeroAccountGroup(const AccountItem(
          id: 'all',
          name: 'All Accounts',
          type: 'all',
          balance: 0,
          icon: Icons.wallet,
          isAll: true,
        )),
        isNull,
      );

      for (final type in ['cash', 'bank', 'debit', 'debit_card', 'ewallet']) {
        expect(
          classifyHeroAccountGroup(AccountItem(
            id: type,
            name: type,
            type: type,
            balance: 100,
            icon: Icons.wallet,
          )),
          HeroAccountMenuGroup.spendable,
          reason: '$type should be Spendable',
        );
      }

      for (final cat in ['car', 'apartment', 'business', 'other', 'fund', 'stocksCrypto']) {
        expect(
          classifyHeroAccountGroup(AccountItem(
            id: cat,
            name: cat,
            type: 'investment',
            propertyCategory: cat,
            balance: 1000,
            icon: Icons.trending_up,
          )),
          HeroAccountMenuGroup.invested,
          reason: '$cat should be Invested',
        );
      }
      expect(
        classifyHeroAccountGroup(const AccountItem(
          id: 'portfolio', name: 'Thndr', type: 'portfolio',
          balance: 1000, icon: Icons.trending_up,
        )),
        HeroAccountMenuGroup.invested,
      );

      for (final metal in ['gold', 'silver']) {
        expect(
          classifyHeroAccountGroup(AccountItem(
            id: metal,
            name: metal,
            type: metal,
            balance: 5000,
            icon: Icons.diamond,
          )),
          HeroAccountMenuGroup.assets,
          reason: '$metal should be Assets',
        );
      }

      expect(
        classifyHeroAccountGroup(const AccountItem(
          id: 'cc',
          name: 'Visa Platinum',
          type: 'credit_card',
          balance: -2000,
          icon: Icons.credit_card,
        )),
        HeroAccountMenuGroup.debt,
      );

      // Certificate & Savings Vault are intentionally unclassified
      expect(
        classifyHeroAccountGroup(const AccountItem(
          id: 'cert',
          name: '27% Certificate',
          type: 'certificate',
          balance: 50000,
          icon: Icons.savings,
        )),
        isNull,
      );
      expect(
        classifyHeroAccountGroup(const AccountItem(
          id: 'sav',
          name: 'Savings Vault',
          type: 'savings',
          balance: 10000,
          icon: Icons.savings,
        )),
        isNull,
      );
    });

    test('builds grouped menu in exact order, hides empty groups, pins View all & Add account, marks selected & main', () {
      final accounts = [
        const AccountItem(
          id: 'all',
          name: 'All Accounts',
          type: 'all',
          balance: 10000,
          icon: Icons.wallet,
          isAll: true,
        ),
        const AccountItem(
          id: '1',
          name: 'Cash Wallet',
          type: 'cash',
          balance: 5000,
          icon: Icons.wallet,
          isMain: true,
        ),
        const AccountItem(
          id: '2',
          name: 'CIB Debit',
          type: 'bank',
          balance: 5000,
          icon: Icons.account_balance,
        ),
        const AccountItem(
          id: '3',
          name: 'Kia Car',
          type: 'investment',
          propertyCategory: 'car',
          balance: 800000,
          icon: Icons.directions_car,
        ),
        const AccountItem(
          id: '4',
          name: 'Gold 21k',
          type: 'gold',
          balance: 60000,
          icon: Icons.diamond,
        ),
        const AccountItem(
          id: '5',
          name: 'CIB Credit',
          type: 'credit_card',
          balance: -3000,
          icon: Icons.credit_card,
        ),
        const AccountItem(
          id: '6',
          name: 'Bank Certificate',
          type: 'certificate',
          balance: 100000,
          icon: Icons.savings,
        ),
      ];

      final enItems = buildHeroAccountMenuActions(
        accounts: accounts,
        selectedAccountId: '3',
        allAccountsTitle: 'All Accounts',
        isAr: false,
      );

      // 1. All Accounts + 4 submenus + Divider + View all accounts + Add account = 8 items
      expect(enItems.length, 8);
      final allAction = enItems[0] as IosContextMenuAction;
      expect(allAction.id, 'acc_all');
      expect(allAction.showTrailingCheckmark, isFalse);

      final spendableSub = enItems[1] as IosContextMenuSubmenu;
      expect(spendableSub.title, 'Spendable');
      expect(spendableSub.children.length, 2);
      expect((spendableSub.children[0] as IosContextMenuAction).title, 'Cash Wallet ⭐');

      final investedSub = enItems[2] as IosContextMenuSubmenu;
      expect(investedSub.title, 'Invested');
      expect(investedSub.children.length, 1);
      final carAction = investedSub.children[0] as IosContextMenuAction;
      expect(carAction.id, 'acc_3');
      expect(carAction.showTrailingCheckmark, isTrue);

      final assetsSub = enItems[3] as IosContextMenuSubmenu;
      expect(assetsSub.title, 'Assets');
      expect(assetsSub.children.length, 1);

      final debtSub = enItems[4] as IosContextMenuSubmenu;
      expect(debtSub.title, 'Debt');
      expect(debtSub.children.length, 1);

      expect(enItems[5], isA<IosContextMenuDivider>());
      expect((enItems[6] as IosContextMenuAction).id, 'manage_accounts');
      expect((enItems[6] as IosContextMenuAction).title, 'View all accounts');
      expect((enItems[7] as IosContextMenuAction).id, 'add_account');
      expect((enItems[7] as IosContextMenuAction).title, 'Add account');

      // Empty submenus hidden when only All Accounts + Certificate exist
      final emptySubmenuCase = buildHeroAccountMenuActions(
        accounts: [accounts.first, accounts.last],
        selectedAccountId: 'all',
        allAccountsTitle: 'كل الحسابات',
        isAr: true,
      );
      expect(emptySubmenuCase.length, 4);
      expect((emptySubmenuCase[0] as IosContextMenuAction).showTrailingCheckmark, isTrue);
      expect(emptySubmenuCase[1], isA<IosContextMenuDivider>());
      expect((emptySubmenuCase[2] as IosContextMenuAction).title, 'عرض كل الحسابات');
      expect((emptySubmenuCase[3] as IosContextMenuAction).title, 'إضافة حساب');
    });
  });
}
