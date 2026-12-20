import 'package:flutter/cupertino.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:my_wallet/l10n/app_localizations.dart';
import 'package:neo_cupertino/neo_cupertino.dart';

/// Categories for organizing the Hero account selector menu on iOS.
enum HeroAccountMenuGroup {
  spendable,
  invested,
  assets,
  debt,
}

/// Classifies an [AccountItem] into its Hero menu group, or `null` if the
/// account type is intentionally excluded from grouped submenus (for example,
/// `all`, `certificate`, or `savings` which remain accessible via
/// "View all accounts").
HeroAccountMenuGroup? classifyHeroAccountGroup(AccountItem account) {
  if (account.isAll) return null;

  final typeLower = account.type.trim().toLowerCase();

  // Certificates and savings vaults are intentionally left unclassified here
  // and remain accessible via View all accounts without altering their data.
  if (typeLower == 'certificate' || typeLower == 'savings') {
    return null;
  }

  if (account.isMetal || typeLower == 'gold' || typeLower == 'silver') {
    return HeroAccountMenuGroup.assets;
  }

  if (typeLower == 'credit_card' ||
      typeLower == 'credit' ||
      typeLower == 'creditcard') {
    return HeroAccountMenuGroup.debt;
  }

  if (account.isAsset ||
      typeLower == 'portfolio' ||
      typeLower == 'investment' ||
      account.propertyCategory != null) {
    return HeroAccountMenuGroup.invested;
  }

  if (typeLower == 'cash' ||
      typeLower == 'bank' ||
      typeLower == 'debit' ||
      typeLower == 'debit_card' ||
      typeLower == 'ewallet' ||
      typeLower == 'e-wallet' ||
      typeLower == 'e_wallet') {
    return HeroAccountMenuGroup.spendable;
  }

  return null;
}

/// Builds the organized Hero account selector menu actions for iOS:
/// 1. All Accounts
/// 2. Spendable (Cash, Bank/Debit, E-Wallets)
/// 3. Invested (Car, Real Estate, Business, Other, Funds, Stocks/Crypto)
/// 4. Assets (Gold, Silver)
/// 5. Debt (Credit Card)
/// 6. Divider + View all accounts + Add account
List<IosContextMenuItem> buildHeroAccountMenuActions({
  required List<AccountItem> accounts,
  required String selectedAccountId,
  required String allAccountsTitle,
  required bool isAr,
}) {
  final spendable = <AccountItem>[];
  final invested = <AccountItem>[];
  final assets = <AccountItem>[];
  final debt = <AccountItem>[];

  for (final account in accounts) {
    switch (classifyHeroAccountGroup(account)) {
      case HeroAccountMenuGroup.spendable:
        spendable.add(account);
      case HeroAccountMenuGroup.invested:
        invested.add(account);
      case HeroAccountMenuGroup.assets:
        assets.add(account);
      case HeroAccountMenuGroup.debt:
        debt.add(account);
      case null:
        break;
    }
  }

  IosContextMenuAction buildAccountAction(AccountItem account) {
    final isSelected = account.id == selectedAccountId;
    final title = account.isMain ? '${account.name} ⭐' : account.name;
    return IosContextMenuAction(
      id: 'acc_${account.id}',
      title: title,
      iconSystemName: isSelected ? 'checkmark.circle.fill' : 'circle',
      showTrailingCheckmark: isSelected,
    );
  }

  final l10n = lookupAppLocalizations(Locale(isAr ? 'ar' : 'en'));
  final isAllSelected = selectedAccountId == 'all';
  final actions = <IosContextMenuItem>[
    IosContextMenuAction(
      id: 'acc_all',
      title: allAccountsTitle,
      iconSystemName: isAllSelected
          ? 'checkmark.circle.fill'
          : 'square.grid.2x2',
      showTrailingCheckmark: isAllSelected,
    ),
  ];

  if (spendable.isNotEmpty) {
    actions.add(
      IosContextMenuSubmenu(
        title: l10n.spendableLabel,
        iconSystemName: 'banknote',
        children: spendable.map(buildAccountAction).toList(),
      ), 
    );
  }

  if (invested.isNotEmpty) {
    actions.add(
      IosContextMenuSubmenu(
        title: l10n.investedLabel,
        iconSystemName: 'chart.line.uptrend.xyaxis',
        children: invested.map(buildAccountAction).toList(),
      ),
    );
  }

  if (assets.isNotEmpty) {
    actions.add(
      IosContextMenuSubmenu(
        title: l10n.assets,
        iconSystemName: 'sparkles',
        children: assets.map(buildAccountAction).toList(),
      ),
    );
  }

  if (debt.isNotEmpty) {
    actions.add(
      IosContextMenuSubmenu(
        title: l10n.debt,
        iconSystemName: 'creditcard',
        children: debt.map(buildAccountAction).toList(),
      ),
    );
  }

  actions.addAll([
    const IosContextMenuDivider(),
    IosContextMenuAction(
      id: 'manage_accounts',
      title: l10n.viewAllAccounts,
      iconSystemName: 'slider.horizontal.3',
    ),
    IosContextMenuAction(
      id: 'add_account',
      title: l10n.addAccountLower,
      iconSystemName: 'plus',
    ),
  ]);

  return actions;
}
